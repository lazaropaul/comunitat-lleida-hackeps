"""Points on public profiles: GET /users/{username} and /users/by-id/{id}."""

from datetime import timedelta

from app.models.enums import CivicActionType as A
from tests.factories import make_user

PROFILE_POINT_KEYS = {"points", "level", "streak_days", "week_stats"}
NO_WEEK = {"bus_trips": 0, "recycled_kg": 0.0, "reports": 0, "resolved_reports": 0}


async def test_someone_elses_points(client, anna, bernat, as_user, now, add_action):
    # Active today and the 3 days before: a streak of 4.
    for days in range(4):
        await add_action(anna, now - timedelta(days=days), A.RECYCLE)
    await add_action(anna, now - timedelta(hours=2), A.PUBLIC_TRANSPORT)
    await add_action(anna, now - timedelta(days=1), A.REPORT)
    await add_action(anna, now - timedelta(days=1), A.REPORT_RESOLVED)
    # Before the 7 days, and before a gap: in the points, not in the week or the streak.
    await add_action(anna, now - timedelta(days=9), A.WALK, total=300)

    for path in ("/users/anna", f"/users/by-id/{anna.id}"):
        for headers in (None, as_user(bernat)):
            r = await client.get(path, headers=headers)
            assert r.status_code == 200, r.text
            body = r.json()
            assert {k: body[k] for k in PROFILE_POINT_KEYS} == {
                "points": 25 + 4 * 10 + 8 + 20 + 30 + 300,
                "level": 3,
                "streak_days": 4,
                "week_stats": {
                    "bus_trips": 1,
                    "recycled_kg": 4.8,
                    "reports": 1,
                    "resolved_reports": 1,
                },
            }

    # The same numbers Anna sees for herself.
    mine = (await client.get("/me/points", headers=as_user(anna))).json()
    week = (await client.get("/me/stats/weekly", headers=as_user(anna))).json()
    profile = (await client.get("/users/anna", headers=as_user(bernat))).json()
    assert (profile["points"], profile["level"], profile["streak_days"]) == (
        mine["points"],
        mine["level"],
        mine["streak_days"],
    )
    assert profile["week_stats"] == week


async def test_points_are_what_was_earned_not_the_balance(
    client, db_session, anna, now, add_action
):
    from app.models import Voucher

    await add_action(anna, now - timedelta(hours=1), A.LOCAL_SHOP, total=100)
    db_session.add(
        Voucher(
            code="LL-ABC-123",
            user_id=anna.id,
            reward_id="r1",
            cost=60,
            created_at=now,
            expires_at=now + timedelta(days=30),
        )
    )
    await db_session.flush()
    body = (await client.get("/users/anna")).json()
    assert (body["points"], body["level"]) == (125, 2)


async def test_a_user_with_no_actions(client, bernat, as_user, now):
    r = await client.get("/users/bernat", headers=as_user(bernat))
    body = r.json()
    assert body["is_me"] is True
    assert {k: body[k] for k in PROFILE_POINT_KEYS} == {
        "points": 25,  # the welcome points
        "level": 1,
        "streak_days": 0,
        "week_stats": NO_WEEK,
    }


async def test_streak_from_yesterday_still_counts(client, anna, now, add_action):
    """No action yet today: yesterday's streak is still alive, as on /me/points."""
    await add_action(anna, now - timedelta(days=1), A.WALK)
    await add_action(anna, now - timedelta(days=2), A.WALK)
    assert (await client.get("/users/anna")).json()["streak_days"] == 2


async def test_a_broken_streak_is_zero(client, anna, now, add_action):
    await add_action(anna, now - timedelta(days=3), A.WALK)
    body = (await client.get("/users/anna")).json()
    assert (body["streak_days"], body["points"]) == (0, 30)


async def test_only_their_own_actions(client, db_session, anna, now, add_action):
    carla = await make_user(db_session, "carla")
    await add_action(carla, now, A.RECYCLE, total=500)
    body = (await client.get("/users/anna")).json()
    assert (body["points"], body["streak_days"], body["week_stats"]) == (25, 0, NO_WEEK)
