"""Rankings read the points_daily continuous aggregate.

Inside the rolled-back test transaction nothing can be materialized, so these work
through real-time aggregation (materialized_only = false), which is also what serves the
newest points in production.
"""

from datetime import timedelta

from sqlalchemy import text

from app.models.enums import CivicActionType as A
from tests.factories import make_user

HOOD_A = "Zona de proves A"
HOOD_B = "Zona de proves B"


async def users(db_session, *specs):
    return [await make_user(db_session, name, neighborhood=hood) for name, hood in specs]


async def test_rankings_read_the_continuous_aggregate(db_session):
    materialized_only = await db_session.scalar(
        text(
            "SELECT materialized_only FROM timescaledb_information.continuous_aggregates "
            "WHERE view_name = 'points_daily'"
        )
    )
    assert materialized_only is False


async def test_neighborhood_ranking(client, db_session, now, add_action):
    carla, dani, ester, ferran = await users(
        db_session,
        ("carla", HOOD_A),
        ("dani", HOOD_A),
        ("ester", HOOD_B),
        ("ferran", None),
    )
    await add_action(carla, now, total=30)
    await add_action(carla, now - timedelta(days=3), total=20)
    await add_action(dani, now - timedelta(days=10), total=5)
    await add_action(ester, now, total=100)
    await add_action(ferran, now, total=500)  # no neighbourhood: not counted
    await add_action(dani, now - timedelta(days=40), total=1000)  # outside the window

    r = await client.get("/rankings/neighborhoods")
    assert r.status_code == 200
    assert r.json()["items"] == [
        {"neighborhood": HOOD_B, "points": 100, "active_neighbours": 1},
        {"neighborhood": HOOD_A, "points": 55, "active_neighbours": 2},
    ]
    week = (await client.get("/rankings/neighborhoods?days=7")).json()["items"]
    assert week[1] == {"neighborhood": HOOD_A, "points": 50, "active_neighbours": 1}
    assert (await client.get("/rankings/neighborhoods?days=0")).status_code == 422


async def test_points_from_the_api_show_up_immediately(client, anna, as_user, db_session, now):
    anna.neighborhood = HOOD_A
    await db_session.flush()
    r = await client.post("/actions", headers=as_user(anna), json={"action": "recycle"})
    assert r.status_code == 201
    ranking = (await client.get("/rankings/users", headers=as_user(anna))).json()
    assert ranking["me"]["points"] == 10 and ranking["items"][0]["user"]["username"] == "anna"


async def test_city_ranking(client, db_session, as_user, now, add_action):
    carla, dani, ester, ferran = await users(
        db_session,
        ("carla", HOOD_A),
        ("dani", HOOD_A),
        ("ester", HOOD_B),
        ("ferran", None),
    )
    await add_action(carla, now, total=40)
    await add_action(dani, now - timedelta(days=1), total=70)
    await add_action(ester, now, total=40)
    await add_action(ester, now - timedelta(days=31), total=999)  # outside 30 days

    r = await client.get("/rankings/users", headers=as_user(carla))
    assert r.status_code == 200
    body = r.json()
    assert [(i["position"], i["user"]["username"], i["points"]) for i in body["items"]] == [
        (1, "dani", 70),
        (2, "carla", 40),  # a tie shares the position
        (2, "ester", 40),
    ]
    assert set(body["items"][0]["user"]) >= {"id", "username", "display_name", "avatar_url"}
    assert body["me"]["position"] == 2 and body["me"]["user"]["username"] == "carla"

    # Someone without points comes after everyone with points.
    assert (await client.get("/rankings/users", headers=as_user(ferran))).json()["me"] == {
        "position": 4,
        "user": body["me"]["user"] | {"id": str(ferran.id), "username": "ferran"},
        "points": 0,
    }
    anonymous = (await client.get("/rankings/users")).json()
    assert anonymous["me"] is None and len(anonymous["items"]) == 3

    top = (await client.get("/rankings/users?limit=1", headers=as_user(ester))).json()
    assert [i["user"]["username"] for i in top["items"]] == ["dani"]
    assert top["me"]["points"] == 40  # still there when not in the list
    assert len((await client.get("/rankings/users?days=60")).json()["items"]) == 3


async def test_neighborhood_scope(client, db_session, as_user, now, add_action):
    carla, dani, ester, ferran = await users(
        db_session, ("carla", HOOD_A), ("dani", HOOD_A), ("ester", HOOD_B), ("ferran", None)
    )
    for user, total in ((carla, 10), (dani, 20), (ester, 30)):
        await add_action(user, now, total=total)

    # Defaults to yours.
    mine = (await client.get("/rankings/users?scope=neighborhood", headers=as_user(carla))).json()
    assert [i["user"]["username"] for i in mine["items"]] == ["dani", "carla"]
    assert mine["me"]["position"] == 2

    other = await client.get(
        "/rankings/users", params={"scope": "neighborhood", "neighborhood": HOOD_B}
    )
    assert [i["user"]["username"] for i in other.json()["items"]] == ["ester"]

    # Carla doesn't live there: no `me`.
    visiting = await client.get(
        "/rankings/users",
        params={"scope": "neighborhood", "neighborhood": HOOD_B},
        headers=as_user(carla),
    )
    assert visiting.json()["me"] is None

    for headers in (as_user(ferran), None):
        r = await client.get("/rankings/users?scope=neighborhood", headers=headers)
        assert (r.status_code, r.json()["detail"]) == (422, "neighborhood_required")
    assert (await client.get("/rankings/users?scope=street")).status_code == 422


async def test_welcome_points_dont_rank(client, anna, as_user, now):
    body = (await client.get("/rankings/users", headers=as_user(anna))).json()
    assert body["me"]["points"] == 0
    assert all(i["user"]["username"] != "anna" for i in body["items"])


async def test_days_are_madrid_days(client, db_session, now, add_action, clock_at):
    from app.services.points_engine import madrid_day, madrid_midnight

    [carla] = await users(db_session, ("carla", HOOD_A))
    today_start = madrid_midnight(madrid_day(now))
    await add_action(carla, today_start + timedelta(minutes=5), A.WALK, total=7)  # today
    await add_action(carla, today_start - timedelta(minutes=5), A.WALK, total=3)  # yesterday
    r = await client.get("/rankings/users?days=1")
    assert [i["points"] for i in r.json()["items"]] == [7]
    r = await client.get("/rankings/users?days=2")
    assert [i["points"] for i in r.json()["items"]] == [10]
