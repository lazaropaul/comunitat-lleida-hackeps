"""POST /actions, the daily challenge, and a user's totals (/me/points, /me/actions)."""

from datetime import timedelta

import pytest

from app.models import Place
from app.models.enums import CivicActionType as A
from app.services.points_engine import challenge_for, madrid_midnight
from app.services.qr import make_code
from tests.factories import make_report
from tests.points.conftest import BUS, OTHER_BUS, SHOP, a_day_with, at_noon

RESULT_KEYS = {
    "action",
    "base_points",
    "streak_bonus",
    "surprise_bonus",
    "verified_bonus",
    "challenge_bonus",
    "total",
    "verified",
    "place",
    "occurred_at",
    "points",
    "balance",
    "level",
    "streak_days",
}


async def act(client, headers, action, qr_code=None):
    body = {"action": action} if qr_code is None else {"action": action, "qr_code": qr_code}
    return await client.post("/actions", headers=headers, json=body)


# --- Registering actions -------------------------------------------------------------------


async def test_first_action(client, anna, as_user, now):
    r = await act(client, as_user(anna), "recycle")
    assert r.status_code == 201, r.text
    body = r.json()
    assert set(body) == RESULT_KEYS
    assert body | {"occurred_at": None} == {
        "action": "recycle",
        "base_points": 10,
        "streak_bonus": 0,  # no streak before today's first action
        "surprise_bonus": 0,
        "verified_bonus": 0,
        "challenge_bonus": 0,
        "total": 10,
        "verified": False,
        "place": None,
        "occurred_at": None,
        "points": 35,  # 25 welcome points + 10
        "balance": 35,
        "level": 1,
        "streak_days": 1,
    }


async def test_surprise_bonus(client, anna, as_user, now, surprise):
    surprise(0.05, 0.96)  # ×5
    r = await act(client, as_user(anna), "walk")
    assert (r.json()["surprise_bonus"], r.json()["total"]) == (20, 25)


async def test_needs_a_profile(client, make_token, now):
    assert (await act(client, None, "recycle")).status_code == 401
    r = await client.post(
        "/actions", headers={"Authorization": f"Bearer {make_token()}"}, json={"action": "walk"}
    )
    assert (r.status_code, r.json()["detail"]) == (403, "onboarding_required")


@pytest.mark.parametrize("action", ["report", "confirm_report", "report_resolved"])
async def test_automatic_actions_are_rejected(client, anna, as_user, now, action):
    r = await act(client, as_user(anna), action)
    assert (r.status_code, r.json()["detail"]) == (422, "action_is_automatic")


@pytest.mark.parametrize(
    "body",
    [{"action": "fly"}, {}, {"action": "walk", "extra": 1}, {"action": "walk", "qr_code": 5}],
)
async def test_invalid_body(client, anna, as_user, now, body):
    assert (await client.post("/actions", headers=as_user(anna), json=body)).status_code == 422


# --- QR codes ------------------------------------------------------------------------------


async def test_verified_bus_trip(client, anna, as_user, now):
    r = await act(client, as_user(anna), "public_transport", BUS)
    assert r.status_code == 201, r.text
    body = r.json()
    assert (body["verified"], body["base_points"], body["verified_bonus"], body["total"]) == (
        True,
        8,
        8,
        16,
    )
    assert body["place"] == {"id": "L3-12", "kind": "bus", "name": "Parada Rambla Ferran"}


async def test_local_shop_needs_a_qr_code(client, anna, as_user, now):
    r = await act(client, as_user(anna), "local_shop")
    assert (r.status_code, r.json()["detail"]) == (422, "qr_required")
    r = await act(client, as_user(anna), "local_shop", "   ")  # blank counts as none
    assert r.json()["detail"] == "qr_required"

    r = await act(client, as_user(anna), "local_shop", SHOP)
    assert r.status_code == 201
    assert (r.json()["total"], r.json()["place"]["name"]) == (24, "Fleca Cappont")


@pytest.mark.parametrize(
    ("action", "code"),
    [
        ("public_transport", SHOP),  # the wrong kind
        ("local_shop", BUS),
        ("recycle", BUS),  # nothing verifies recycling
        ("public_transport", "lleida:bus:L3-12:Parada Rambla Ferran"),  # old, unsigned
        ("public_transport", "lleida:bus:L3-12:0123456789abcdef"),  # bad signature
        ("public_transport", make_code("bus", "L3-12", "another-secret")),
        ("public_transport", make_code("bus", "no-such-stop")),  # signed, but unknown
    ],
)
async def test_invalid_qr(client, anna, as_user, now, action, code):
    r = await act(client, as_user(anna), action, code)
    assert (r.status_code, r.json()["detail"]) == (422, "invalid_qr")


async def test_inactive_place_is_invalid(client, db_session, anna, as_user, now):
    (await db_session.get(Place, "L3-12")).active = False
    await db_session.flush()
    assert (await act(client, as_user(anna), "public_transport", BUS)).json()["detail"] == (
        "invalid_qr"
    )


# --- Limits --------------------------------------------------------------------------------


@pytest.mark.parametrize(("action", "limit"), [("recycle", 3), ("walk", 10), ("share_stats", 1)])
async def test_daily_limits(client, anna, as_user, now, action, limit):
    for _ in range(limit):
        assert (await act(client, as_user(anna), action)).status_code == 201
    r = await act(client, as_user(anna), action)
    assert (r.status_code, r.json()["detail"]) == (429, "daily_limit_reached")


async def test_verified_bus_trips_dont_use_the_daily_limit(client, anna, as_user, clock_at):
    start = clock_at(at_noon(a_day_with(A.SHARE_STATS)))
    for _ in range(3):
        assert (await act(client, as_user(anna), "public_transport")).status_code == 201
    assert (await act(client, as_user(anna), "public_transport")).status_code == 429
    assert (await act(client, as_user(anna), "public_transport", BUS)).status_code == 201
    clock_at(start + timedelta(minutes=1))
    assert (await act(client, as_user(anna), "public_transport", OTHER_BUS)).status_code == 201


async def test_limits_are_per_user(client, anna, bernat, as_user, now):
    assert (await act(client, as_user(anna), "share_stats")).status_code == 201
    assert (await act(client, as_user(bernat), "share_stats")).status_code == 201


async def test_daily_limit_resets_at_madrid_midnight(client, anna, as_user, clock_at):
    day = a_day_with(A.SHARE_STATS)
    midnight = madrid_midnight(day + timedelta(days=1))  # 23:00 UTC in winter
    clock_at(midnight - timedelta(minutes=30))
    for _ in range(3):
        assert (await act(client, as_user(anna), "recycle")).status_code == 201
    clock_at(midnight - timedelta(minutes=1))
    assert (await act(client, as_user(anna), "recycle")).status_code == 429
    # Still the same UTC day, but a new day in Lleida.
    clock_at(midnight + timedelta(minutes=10))
    r = await act(client, as_user(anna), "recycle")
    assert r.status_code == 201
    assert (r.json()["streak_bonus"], r.json()["streak_days"]) == (1, 2)


async def test_same_bus_stop_once_an_hour(client, anna, as_user, clock_at):
    start = clock_at(at_noon(a_day_with(A.SHARE_STATS)))
    assert (await act(client, as_user(anna), "public_transport", BUS)).status_code == 201
    clock_at(start + timedelta(minutes=59))
    r = await act(client, as_user(anna), "public_transport", BUS)
    assert (r.status_code, r.json()["detail"]) == (429, "place_used_recently")
    clock_at(start + timedelta(minutes=61))
    assert (await act(client, as_user(anna), "public_transport", BUS)).status_code == 201


async def test_same_shop_once_a_day(client, anna, bernat, as_user, clock_at):
    day = a_day_with(A.SHARE_STATS)
    clock_at(madrid_midnight(day) + timedelta(hours=9))
    assert (await act(client, as_user(anna), "local_shop", SHOP)).status_code == 201
    assert (await act(client, as_user(bernat), "local_shop", SHOP)).status_code == 201
    clock_at(madrid_midnight(day) + timedelta(hours=23, minutes=50))
    r = await act(client, as_user(anna), "local_shop", SHOP)
    assert (r.status_code, r.json()["detail"]) == (429, "place_used_recently")
    other = make_code("comerc", "mercat-pla")
    assert (await act(client, as_user(anna), "local_shop", other)).status_code == 201
    clock_at(madrid_midnight(day + timedelta(days=1)) + timedelta(minutes=5))
    assert (await act(client, as_user(anna), "local_shop", SHOP)).status_code == 201


# --- Streaks -------------------------------------------------------------------------------


async def test_streak_bonus_uses_the_streak_before_the_action(
    client, anna, as_user, now, add_action
):
    for days in (3, 2, 1):
        await add_action(anna, now - timedelta(days=days))
    r = await act(client, as_user(anna), "recycle")
    assert (r.json()["streak_bonus"], r.json()["streak_days"]) == (3, 4)
    r = await act(client, as_user(anna), "recycle")  # the second today: streak is now 4
    assert (r.json()["streak_bonus"], r.json()["streak_days"]) == (4, 4)


async def test_freeze_keeps_the_streak(client, anna, as_user, now, add_action):
    for days in range(8, 1, -1):  # 7 days, then yesterday missed
        await add_action(anna, now - timedelta(days=days))
    points = (await client.get("/me/points", headers=as_user(anna))).json()
    assert (points["streak_days"], points["streak_freezes"]) == (7, 0)
    r = await act(client, as_user(anna), "walk")
    assert (r.json()["streak_bonus"], r.json()["streak_days"]) == (4, 8)  # 5 × 70%


async def test_streak_lost(client, anna, as_user, now, add_action):
    await add_action(anna, now - timedelta(days=3))
    await add_action(anna, now - timedelta(days=2))
    points = (await client.get("/me/points", headers=as_user(anna))).json()
    assert points["streak_days"] == 0
    assert (await act(client, as_user(anna), "recycle")).json()["streak_bonus"] == 0


# --- Daily challenge -----------------------------------------------------------------------


async def test_challenge_bonus(client, anna, as_user, clock_at):
    clock_at(at_noon(a_day_with(A.RECYCLE)))
    challenge = (await client.get("/challenges/today", headers=as_user(anna))).json()
    assert challenge == {
        "action": "recycle",
        "goal": 2,
        "progress": 0,
        "reward_points": 20,
        "completed": False,
    }
    assert (await act(client, as_user(anna), "recycle")).json()["challenge_bonus"] == 0
    second = (await act(client, as_user(anna), "recycle")).json()
    assert (second["challenge_bonus"], second["total"]) == (20, 31)  # 10 + streak 1 + 20
    assert (await act(client, as_user(anna), "recycle")).json()["challenge_bonus"] == 0

    challenge = (await client.get("/challenges/today", headers=as_user(anna))).json()
    assert (challenge["progress"], challenge["completed"]) == (2, True)
    assert (await client.get("/challenges/today")).json()["progress"] == 0  # anonymous


async def test_challenge_counts_automatic_actions(
    client, db_session, anna, bernat, as_user, clock_at
):

    clock_at(at_noon(a_day_with(A.CONFIRM_REPORT)))
    reports = [await make_report(db_session, anna, minutes=i) for i in range(2)]
    for report in reports:
        r = await client.put(
            f"/reports/{report.id}/vote", headers=as_user(bernat), json={"vote": "support"}
        )
        assert r.status_code == 200
    actions = (await client.get("/me/actions", headers=as_user(bernat))).json()["items"]
    assert [a["challenge_bonus"] for a in actions] == [25, 0]


async def test_challenge_is_the_same_for_everyone(client, anna, bernat, as_user, now):
    mine = (await client.get("/challenges/today", headers=as_user(anna))).json()
    theirs = (await client.get("/challenges/today", headers=as_user(bernat))).json()
    anonymous = (await client.get("/challenges/today")).json()
    assert mine == theirs == anonymous
    assert mine["action"] == challenge_for(now.date()).action.value


# --- Totals --------------------------------------------------------------------------------


async def test_new_user_points(client, anna, as_user, now):
    r = await client.get("/me/points", headers=as_user(anna))
    assert r.status_code == 200
    assert r.json() == {
        "points": 25,
        "balance": 25,
        "level": 1,
        "next_level_points": 100,
        "streak_days": 0,
        "streak_freezes": 0,
        "actions_today": 0,
    }
    assert (await client.get("/me/points")).status_code == 401


async def test_points_and_level_up(client, anna, as_user, now, add_action):
    await add_action(anna, now - timedelta(days=40), total=290)
    r = await act(client, as_user(anna), "recycle")
    assert (r.json()["points"], r.json()["level"]) == (325, 3)
    points = (await client.get("/me/points", headers=as_user(anna))).json()
    assert (points["level"], points["next_level_points"], points["actions_today"]) == (3, 700, 1)


async def test_my_actions_newest_first_with_totals_after_each(client, anna, as_user, clock_at):
    start = clock_at(at_noon(a_day_with(A.SHARE_STATS)))
    await act(client, as_user(anna), "recycle")  # 10 → 35
    clock_at(start + timedelta(days=1))
    await act(client, as_user(anna), "walk")  # 5 + 1 streak → 41
    clock_at(start + timedelta(days=1, minutes=5))
    await act(client, as_user(anna), "public_transport", BUS)  # 8 + 2 + 8 → 59

    r = await client.get("/me/actions", headers=as_user(anna))
    assert r.status_code == 200
    items = r.json()["items"]
    assert [i["action"] for i in items] == ["public_transport", "walk", "recycle"]
    assert [i["points"] for i in items] == [59, 41, 35]
    assert [i["streak_days"] for i in items] == [2, 2, 1]
    assert items[0]["place"]["id"] == "L3-12" and items[1]["place"] is None
    assert set(items[0]) == RESULT_KEYS

    limited = await client.get("/me/actions?limit=1", headers=as_user(anna))
    assert len(limited.json()["items"]) == 1
    assert (await client.get("/me/actions?limit=0", headers=as_user(anna))).status_code == 422
