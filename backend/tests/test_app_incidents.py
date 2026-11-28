"""Phase 2 of the app integration: the Flutter app's incidents (types, POIs) and votes."""

import uuid

import pytest
from sqlalchemy import select

from app.models import ActivityEvent, Report
from app.services.trending import TrendingWindow, trending_select
from tests.factories import make_report, make_user

# Near Sucs, where demo data never goes (see test_feed_geo.py).
SPOT = (41.7012, 0.4321)
BBOX = f"{SPOT[1] - 0.001},{SPOT[0] - 0.001},{SPOT[1] + 0.001},{SPOT[0] + 0.001}"

APP_INCIDENT = {  # what the app sends: no title, no category
    "incident_type": "contenidorPle",
    "latitude": SPOT[0],
    "longitude": SPOT[1],
    "poi_id": "osm-node-123456",
    "description": "Ple des de dilluns",
}


async def create(client, headers, **overrides):
    return await client.post("/reports", headers=headers, json=APP_INCIDENT | overrides)


async def events(db_session, report_id) -> list[str]:
    rows = await db_session.scalars(
        select(ActivityEvent.event_type)
        .where(ActivityEvent.report_id == uuid.UUID(str(report_id)))
        .order_by(ActivityEvent.id)
    )
    return list(rows.all())


# --- Creating and editing ------------------------------------------------------------------


async def test_create_like_the_app(client, anna, as_user):
    r = await create(client, as_user(anna))
    assert r.status_code == 201, r.text
    body = r.json()
    assert body["incident_type"] == "contenidorPle"
    assert body["category"] == "bins"  # derived
    assert body["title"] == "Contenidor ple"  # the type's label
    assert body["poi_id"] == "osm-node-123456"
    assert (body["like_count"], body["no_support_count"], body["my_vote"]) == (0, 0, None)


@pytest.mark.parametrize(
    ("incident_type", "category"),
    [
        ("contenidorTrencat", "bins"),
        ("paradaMalmesa", "furniture"),
        ("calcada", "potholes"),
        ("enllumenat", "lighting"),
        ("abocament", "other"),
    ],
)
async def test_category_is_derived(client, anna, as_user, incident_type, category):
    r = await create(client, as_user(anna), incident_type=incident_type)
    assert r.json()["category"] == category


async def test_street_incident_has_no_poi(client, anna, as_user):
    body = {k: v for k, v in APP_INCIDENT.items() if k != "poi_id"} | {"incident_type": "calcada"}
    r = await client.post("/reports", headers=as_user(anna), json=body)
    assert r.json()["poi_id"] is None


async def test_older_clients_can_still_send_a_category(client, anna, as_user):
    body = {"title": "Pintades", "category": "graffiti", "latitude": SPOT[0], "longitude": SPOT[1]}
    r = await client.post("/reports", headers=as_user(anna), json=body)
    assert r.status_code == 201
    assert r.json()["incident_type"] == "altres" and r.json()["category"] == "graffiti"


@pytest.mark.parametrize(
    ("body", "error"),
    [
        ({"incident_type": None}, "incident_type_required"),
        ({"incident_type": "enllumenat", "category": "bins"}, "category_conflicts"),
        ({"incident_type": "volcano"}, "incident_type"),
        ({"poi_id": "x" * 101}, "poi_id"),
    ],
)
async def test_invalid_app_incident(client, anna, as_user, body, error):
    r = await create(client, as_user(anna), **body)
    assert r.status_code == 422 and error in r.text


async def test_change_type_updates_category(client, anna, as_user):
    report_id = (await create(client, as_user(anna))).json()["id"]
    r = await client.patch(
        f"/reports/{report_id}", headers=as_user(anna), json={"incident_type": "residusFora"}
    )
    assert r.status_code == 200
    assert (r.json()["incident_type"], r.json()["category"]) == ("residusFora", "bins")
    r = await client.patch(
        f"/reports/{report_id}", headers=as_user(anna), json={"incident_type": "enllumenat"}
    )
    assert r.json()["category"] == "lighting"


# --- Votes ---------------------------------------------------------------------------------


async def vote(client, headers, report_id, value):
    return await client.put(f"/reports/{report_id}/vote", headers=headers, json={"vote": value})


async def test_vote_flow(client, db_session, anna, bernat, as_user):
    report_id = (await create(client, as_user(anna))).json()["id"]
    me = as_user(bernat)

    r = await vote(client, me, report_id, "support")
    assert r.status_code == 200
    assert r.json() == {"my_vote": "support", "like_count": 1, "no_support_count": 0}

    # Changing your mind replaces the vote: never both.
    r = await vote(client, me, report_id, "no_support")
    assert r.json() == {"my_vote": "no_support", "like_count": 0, "no_support_count": 1}

    r = await vote(client, me, report_id, None)
    assert r.json() == {"my_vote": None, "like_count": 0, "no_support_count": 0}

    assert await events(db_session, report_id) == ["report_created", "liked", "rejected"]


async def test_vote_is_idempotent(client, db_session, anna, bernat, as_user):
    report_id = (await create(client, as_user(anna))).json()["id"]
    for _ in range(3):
        r = await vote(client, as_user(bernat), report_id, "no_support")
    assert r.json()["no_support_count"] == 1
    assert (await events(db_session, report_id)).count("rejected") == 1


async def test_counts_and_my_vote_per_viewer(client, db_session, anna, bernat, as_user):
    carla = await make_user(db_session, "carla")
    report_id = (await create(client, as_user(anna))).json()["id"]
    await vote(client, as_user(bernat), report_id, "support")
    await vote(client, as_user(carla), report_id, "no_support")

    async def seen_by(headers=None):
        return (await client.get(f"/reports/{report_id}", headers=headers)).json()

    for viewer, expected in (
        (as_user(bernat), "support"),
        (as_user(carla), "no_support"),
        (as_user(anna), None),
        (None, None),
    ):
        body = await seen_by(viewer)
        assert (body["like_count"], body["no_support_count"]) == (1, 1)
        assert body["my_vote"] == expected
        assert body["liked_by_me"] == (expected == "support")


async def test_cannot_vote_own_report(client, anna, as_user):
    report_id = (await create(client, as_user(anna))).json()["id"]
    r = await vote(client, as_user(anna), report_id, "support")
    assert r.status_code == 422 and r.json()["detail"] == "cannot_vote_own_report"
    # Removing a vote you never had is harmless.
    assert (await vote(client, as_user(anna), report_id, None)).status_code == 200


async def test_vote_errors(client, anna, as_user):
    report_id = (await create(client, as_user(anna))).json()["id"]
    assert (
        await client.put(f"/reports/{report_id}/vote", json={"vote": "support"})
    ).status_code == 401
    assert (await vote(client, as_user(anna), uuid.uuid4(), "support")).status_code == 404
    assert (await vote(client, as_user(anna), report_id, "maybe")).status_code == 422


async def test_old_like_endpoints_share_the_same_vote(client, anna, bernat, as_user):
    report_id = (await create(client, as_user(anna))).json()["id"]
    me = as_user(bernat)

    await vote(client, me, report_id, "no_support")
    r = await client.post(f"/reports/{report_id}/like", headers=me)  # like replaces it
    assert r.json() == {"liked": True, "like_count": 1}
    assert (await client.get(f"/reports/{report_id}", headers=me)).json()["no_support_count"] == 0

    await vote(client, me, report_id, "no_support")
    await client.delete(f"/reports/{report_id}/like", headers=me)  # unlike keeps a rejection
    body = (await client.get(f"/reports/{report_id}", headers=me)).json()
    assert (body["my_vote"], body["no_support_count"]) == ("no_support", 1)


async def test_no_support_does_not_make_a_report_trend(client, db_session, anna, bernat, as_user):
    report_id = (await create(client, as_user(anna))).json()["id"]
    await vote(client, as_user(bernat), report_id, "no_support")
    rows = (
        await db_session.execute(
            trending_select(TrendingWindow.WEEK, None).where(Report.id == uuid.UUID(report_id))
        )
    ).all()
    assert rows == []


# --- The map: everything the app needs in one request ----------------------------------------


async def test_map_pins_have_what_the_app_needs(client, db_session, anna, bernat, as_user):
    report_id = (await create(client, as_user(anna))).json()["id"]
    await vote(client, as_user(bernat), report_id, "support")

    r = await client.get("/reports/map", params={"bbox": BBOX}, headers=as_user(bernat))
    assert r.status_code == 200, r.text
    (pin,) = [p for p in r.json()["pins"] if p["id"] == report_id]
    expected = {
        "incident_type": "contenidorPle",
        "poi_id": "osm-node-123456",
        "description": "Ple des de dilluns",
        "status": "open",
        "like_count": 1,
        "no_support_count": 0,
        "my_vote": "support",
    }
    assert {k: pin[k] for k in expected} == expected
    assert pin["author"]["username"] == "anna"
    assert pin["latitude"] == pytest.approx(SPOT[0])
    assert "created_at" in pin and "cover_photo_url" in pin


async def test_map_filters_by_type_and_neighborhood(client, db_session, anna):
    hood = f"Barri {uuid.uuid4().hex[:6]}"
    bins = await make_report(
        db_session, anna, lat=SPOT[0], lng=SPOT[1], category="bins", neighborhood=hood
    )
    light = await make_report(
        db_session, anna, lat=SPOT[0], lng=SPOT[1], category="lighting", neighborhood=hood
    )
    await make_report(db_session, anna, lat=SPOT[0], lng=SPOT[1], category="lighting")

    async def ids(**params):
        r = await client.get("/reports/map", params={"bbox": BBOX} | params)
        return {p["id"] for p in r.json()["pins"]}

    assert await ids(neighborhood=hood) == {str(bins.id), str(light.id)}
    assert await ids(neighborhood=hood, incident_type="enllumenat") == {str(light.id)}


async def test_reports_list_filters_by_neighborhood(client, db_session, anna):
    hood = f"Barri {uuid.uuid4().hex[:6]}"
    mine = await make_report(db_session, anna, neighborhood=hood)
    await make_report(db_session, anna, neighborhood="Altre barri")
    r = await client.get("/reports", params={"neighborhood": hood})
    assert [i["id"] for i in r.json()["items"]] == [str(mine.id)]
