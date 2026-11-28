"""Steps 7 and 8: feed, explore (trending), map and nearby. Against the real database.

The database may also hold demo data (scripts/seed.py), so these tests only make
claims about their own reports: unique coordinates, ids filtered, or 2099 timestamps.
"""

from datetime import timedelta

import pytest
from sqlalchemy import func, select

from app.models import ActivityEvent, Report
from app.services.trending import TrendingWindow, trending_select
from tests.factories import make_follow, make_report, make_user

# A spot near Sucs, at the edge of the municipality, where demo data never goes.
EDGE = (41.7012, 0.4321)


# --- Feed ----------------------------------------------------------------------------------


async def test_feed_has_followed_users_and_own_reports(client, db_session, anna, bernat, as_user):
    carla = await make_user(db_session, "carla")
    own = await make_report(db_session, anna, minutes=1, title="La meva")
    followed = await make_report(db_session, bernat, minutes=2, title="D'en Bernat")
    await make_report(db_session, carla, minutes=3, title="De la Carla")  # not followed
    await make_follow(db_session, anna, bernat)

    r = await client.get("/feed", headers=as_user(anna))
    assert r.status_code == 200
    assert [i["title"] for i in r.json()["items"]] == ["D'en Bernat", "La meva"]
    assert {i["id"] for i in r.json()["items"]} == {str(own.id), str(followed.id)}


async def test_feed_pagination(client, db_session, anna, bernat, as_user):
    await make_follow(db_session, anna, bernat)
    for m in range(5):
        await make_report(db_session, bernat, minutes=m, title=f"Report {m}")

    titles, cursor = [], None
    while True:
        params = {"limit": 2} | ({"cursor": cursor} if cursor else {})
        page = (await client.get("/feed", headers=as_user(anna), params=params)).json()
        titles += [i["title"] for i in page["items"]]
        cursor = page["next_cursor"]
        if not cursor:
            break
    assert titles == [f"Report {m}" for m in reversed(range(5))]


async def test_feed_requires_login(client):
    assert (await client.get("/feed")).status_code == 401


async def test_empty_feed(client, anna, as_user):
    assert (await client.get("/feed", headers=as_user(anna))).json()["items"] == []


# --- Explore (trending) --------------------------------------------------------------------


async def trending_ids(db_session, ids, window=TrendingWindow.WEEK) -> list[tuple[str, int]]:
    """Run the real trending query, narrowed to the given reports."""
    query = trending_select(window, None).where(Report.id.in_(ids))
    rows = (await db_session.execute(query)).all()
    return [(str(r.id), r.trending_score) for r in rows]


async def test_trending_order_and_score(client, db_session, anna, bernat, as_user):
    carla = await make_user(db_session, "carla")
    hot = await make_report(db_session, anna, title="Hot")
    warm = await make_report(db_session, anna, title="Warm")
    cold = await make_report(db_session, anna, title="Cold")

    for fan in (bernat, carla):
        await client.post(f"/reports/{hot.id}/like", headers=as_user(fan))
    await client.post(f"/reports/{warm.id}/like", headers=as_user(bernat))
    await client.post(f"/reports/{warm.id}/comments", headers=as_user(carla), json={"body": "x"})

    ranked = await trending_ids(db_session, [hot.id, warm.id, cold.id])
    # hot: 2 likers × 2 = 4. warm: 1 × 2 + 1 commenter = 3. cold: no activity, not listed.
    assert ranked == [(str(hot.id), 4), (str(warm.id), 3)]


async def test_trending_ignores_undone_likes_and_repeats(client, db_session, anna, bernat, as_user):
    report = await make_report(db_session, anna)
    for _ in range(3):
        await client.post(f"/reports/{report.id}/like", headers=as_user(bernat))
        await client.delete(f"/reports/{report.id}/like", headers=as_user(bernat))
    assert await trending_ids(db_session, [report.id]) == []

    for _ in range(3):
        await client.post(
            f"/reports/{report.id}/comments", headers=as_user(bernat), json={"body": "x"}
        )
    assert await trending_ids(db_session, [report.id]) == [(str(report.id), 1)]  # one person


async def test_trending_window(client, db_session, anna, bernat):
    report = await make_report(db_session, anna)
    ten_days_ago = (await db_session.scalar(select(func.now()))) - timedelta(days=10)
    db_session.add(
        ActivityEvent(
            event_type="commented",
            actor_id=bernat.id,
            report_id=report.id,
            occurred_at=ten_days_ago,
        )
    )
    await db_session.flush()
    assert await trending_ids(db_session, [report.id], TrendingWindow.WEEK) == []
    assert await trending_ids(db_session, [report.id], TrendingWindow.MONTH) == [
        (str(report.id), 1)
    ]


async def test_explore_endpoint(client, db_session, anna, bernat, as_user):
    report = await make_report(db_session, anna, category="noise")
    await client.post(f"/reports/{report.id}/like", headers=as_user(bernat))

    r = await client.get("/explore", params={"window": "24h", "limit": 50}, headers=as_user(bernat))
    assert r.status_code == 200
    mine = [i for i in r.json() if i["id"] == str(report.id)]
    if mine:  # with lots of demo data it may rank below the top 50
        assert mine[0]["recent_likes"] == 1 and mine[0]["liked_by_me"] is True
    assert (await client.get("/explore", params={"window": "1y"})).status_code == 422


# --- Map -----------------------------------------------------------------------------------


def bbox_around(lat, lng, d=0.001) -> str:
    return f"{lng - d},{lat - d},{lng + d},{lat + d}"


async def test_map_pins_in_bbox(client, db_session, anna):
    inside = await make_report(db_session, anna, lat=EDGE[0], lng=EDGE[1], category="trees")
    near_edge = await make_report(
        db_session, anna, lat=EDGE[0] + 0.0005, lng=EDGE[1], category="bins", minutes=1
    )
    await make_report(db_session, anna, lat=EDGE[0] + 0.01, lng=EDGE[1])  # ~1 km away

    r = await client.get("/reports/map", params={"bbox": bbox_around(*EDGE)})
    assert r.status_code == 200, r.text
    body = r.json()
    assert {p["id"] for p in body["pins"]} == {str(inside.id), str(near_edge.id)}
    assert body["truncated"] is False
    pin = next(p for p in body["pins"] if p["id"] == str(inside.id))
    assert pin["latitude"] == pytest.approx(EDGE[0]) and pin["longitude"] == pytest.approx(EDGE[1])
    assert pin["category"] == "trees"

    filtered = await client.get(
        "/reports/map", params={"bbox": bbox_around(*EDGE), "category": "bins"}
    )
    assert [p["id"] for p in filtered.json()["pins"]] == [str(near_edge.id)]


async def test_map_truncated(client, db_session, anna):
    for m in range(3):
        await make_report(db_session, anna, lat=EDGE[0], lng=EDGE[1], minutes=m)
    body = (
        await client.get("/reports/map", params={"bbox": bbox_around(*EDGE), "limit": 2})
    ).json()
    assert len(body["pins"]) == 2 and body["truncated"] is True


@pytest.mark.parametrize(
    "bbox",
    [
        "nonsense",
        "1,2,3",
        "0.7,41.6,0.6,41.7",  # min > max
        "-10,30,10,50",  # far too big
        "0.6,41.6,0.7,abc",
    ],
)
async def test_map_invalid_bbox(client, bbox):
    assert (await client.get("/reports/map", params={"bbox": bbox})).status_code == 422


async def test_map_route_is_not_swallowed_by_report_id(client):
    r = await client.get("/reports/map", params={"bbox": bbox_around(*EDGE)})
    assert r.status_code == 200


# --- Nearby --------------------------------------------------------------------------------


async def test_nearby_sorted_by_distance(client, db_session, anna):
    # ~0.001° latitude ≈ 111 m
    far = await make_report(db_session, anna, lat=EDGE[0] + 0.003, lng=EDGE[1], title="far")
    close = await make_report(db_session, anna, lat=EDGE[0] + 0.001, lng=EDGE[1], title="close")
    await make_report(db_session, anna, lat=EDGE[0] + 0.02, lng=EDGE[1], title="out")  # ~2.2 km

    r = await client.get(
        "/reports/nearby", params={"lat": EDGE[0], "lng": EDGE[1], "radius_m": 500}
    )
    assert r.status_code == 200, r.text
    items = r.json()
    assert [i["id"] for i in items] == [str(close.id), str(far.id)]
    assert items[0]["distance_m"] == pytest.approx(111, abs=2)
    assert items[1]["distance_m"] == pytest.approx(333, abs=4)


async def test_nearby_filters_for_duplicate_check(client, db_session, anna):
    """Before creating a report, the app can ask: is there already an open one like it?"""
    await make_report(db_session, anna, lat=EDGE[0], lng=EDGE[1], category="lighting")
    await make_report(
        db_session, anna, lat=EDGE[0], lng=EDGE[1], category="lighting", status="resolved"
    )
    r = await client.get(
        "/reports/nearby",
        params={
            "lat": EDGE[0],
            "lng": EDGE[1],
            "radius_m": 50,
            "category": "lighting",
            "status": "open",
        },
    )
    assert [i["status"] for i in r.json()] == ["open"]


@pytest.mark.parametrize(
    "params",
    [
        {"lat": 41.6, "lng": 0.6, "radius_m": 5},
        {"lat": 41.6, "lng": 0.6, "radius_m": 50_000},
        {"lat": 100, "lng": 0.6},
        {"lng": 0.6},
    ],
)
async def test_nearby_invalid(client, params):
    assert (await client.get("/reports/nearby", params=params)).status_code == 422
