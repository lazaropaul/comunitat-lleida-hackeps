"""Containers added by citizens: GET /pois, POST /pois, DELETE /pois/{id}.

The database may hold demo containers (scripts/seed_pois.py), so these tests look at a
spot near Sucs where demo data never goes, or filter by their own ids.
"""

from datetime import UTC, datetime, timedelta

import pytest
from sqlalchemy import delete, select

from app.core import clock
from app.models import Poi, User
from app.models.enums import PoiLayer
from app.services.pois import DAILY_LIMIT
from tests.conftest import MODERATOR, bearer

SPOT = (41.6950, 0.4500)
BBOX = f"{SPOT[1] - 0.002},{SPOT[0] - 0.002},{SPOT[1] + 0.002},{SPOT[0] + 0.002}"

# What the app's map_screen.dart builds for a glass container (Poi.toJson).
APP_POI = {
    "id": "user-1764420000000000",
    "layer": "vidre",
    "lat": SPOT[0],
    "lon": SPOT[1],
    "name": None,
    "tags": {
        "amenity": "recycling",
        "recycling_type": "container",
        "source": "user",
        "created_at": "2026-11-29T10:00:00.000Z",
        "recycling:glass_bottles": "yes",
        "note": "Al costat de la farmàcia",
    },
}
# Every key the app's Poi.fromJson reads, plus what the server adds.
POI_KEYS = {"id", "layer", "lat", "lon", "name", "tags", "author", "created_at"}

counter = iter(range(10**9))


def new_id() -> str:
    return f"user-test{next(counter)}"


async def create(client, headers, **overrides):
    body = APP_POI | {"id": new_id()} | overrides
    return await client.post("/pois", headers=headers, json=body)


async def in_bbox(client, headers=None, **params):
    r = await client.get("/pois", headers=headers, params={"bbox": BBOX} | params)
    assert r.status_code == 200, r.text
    return r.json()


@pytest.fixture
def clock_at(monkeypatch):
    def _set(moment: datetime) -> datetime:
        monkeypatch.setattr(clock, "utcnow", lambda: moment)
        return moment

    return _set


# --- Creating ------------------------------------------------------------------------------


async def test_create_like_the_app(client, anna, as_user):
    r = await client.post("/pois", headers=as_user(anna), json=APP_POI)
    assert r.status_code == 201, r.text
    body = r.json()
    assert set(body) == POI_KEYS
    assert body["id"] == APP_POI["id"]
    assert (body["layer"], body["name"]) == ("vidre", None)
    assert (body["lat"], body["lon"]) == pytest.approx(SPOT)
    assert body["tags"] == APP_POI["tags"]
    assert body["author"]["username"] == "anna"
    assert body["author"]["id"] == str(anna.id)


async def test_created_poi_is_on_the_map(client, anna, as_user):
    created = (await create(client, as_user(anna), name="Contenidor de vidre")).json()
    items = (await in_bbox(client))["items"]
    assert items == [created]


@pytest.mark.parametrize("layer", list(PoiLayer))
async def test_every_app_layer(client, anna, as_user, layer):
    r = await create(client, as_user(anna), layer=layer.value)
    assert (r.status_code, r.json()["layer"]) == (201, layer.value)


@pytest.mark.parametrize("source", [None, "osm", "ajuntament"])
async def test_source_is_always_user(client, anna, as_user, source):
    tags = {"amenity": "recycling"} | ({"source": source} if source else {})
    r = await create(client, as_user(anna), tags=tags)
    assert r.status_code == 201, r.text
    assert r.json()["tags"] == {"amenity": "recycling", "source": "user"}


async def test_name(client, anna, as_user):
    r = await create(client, as_user(anna), name="  Illa de la plaça  ")
    assert r.json()["name"] == "Illa de la plaça"
    assert (await create(client, as_user(anna), name="   ")).json()["name"] is None
    no_name = {k: v for k, v in APP_POI.items() if k != "name"} | {"id": new_id()}
    r = await client.post("/pois", headers=as_user(anna), json=no_name)
    assert (r.status_code, r.json()["name"]) == (201, None)
    assert (await create(client, as_user(anna), name="x" * 120)).status_code == 201
    assert (await create(client, as_user(anna), name="x" * 121)).status_code == 422


async def test_needs_a_profile(client, make_token):
    assert (await create(client, None)).status_code == 401
    r = await create(client, bearer(make_token()))
    assert (r.status_code, r.json()["detail"]) == (403, "onboarding_required")


@pytest.mark.parametrize(
    "poi_id",
    [
        "user-1",
        "user-" + "9" * 60,
        "user-abc_DEF-09",
    ],
)
async def test_valid_ids(client, anna, as_user, poi_id):
    r = await create(client, as_user(anna), id=poi_id)
    assert (r.status_code, r.json()["id"]) == (201, poi_id)


@pytest.mark.parametrize(
    "poi_id",
    [
        "osm-node-123456",
        "user-",
        "user-" + "9" * 61,
        "User-1",
        "user-1 2",
        "user-1/2",
        "user-1.2",
        "user-àlex",
        " user-1",
        "user-1\n",
        "",
    ],
)
async def test_invalid_ids(client, anna, as_user, poi_id):
    assert (await create(client, as_user(anna), id=poi_id)).status_code == 422


@pytest.mark.parametrize(
    "overrides",
    [
        {"layer": "contenidor"},
        {"layer": "BUSSTOP"},
        {"lat": 91},
        {"lon": "a"},
        {"tags": None},
        {"tags": ["amenity=recycling"]},
        {"tags": "amenity=recycling"},
        {"position": [41.6, 0.6]},  # an unknown field
    ],
)
async def test_invalid_fields(client, anna, as_user, overrides):
    assert (await create(client, as_user(anna), **overrides)).status_code == 422


@pytest.mark.parametrize("missing", ["id", "layer", "lat", "lon", "tags"])
async def test_required_fields(client, anna, as_user, missing):
    body = {k: v for k, v in APP_POI.items() if k != missing}
    assert (await client.post("/pois", headers=as_user(anna), json=body)).status_code == 422


@pytest.mark.parametrize(("lat", "lon"), [(40.4168, -3.7038), (41.6146, 0.80), (41.80, 0.62)])
async def test_outside_lleida(client, anna, as_user, lat, lon):
    r = await create(client, as_user(anna), lat=lat, lon=lon)
    assert r.status_code == 422
    assert "location_outside_lleida" in r.text


# --- Tags ----------------------------------------------------------------------------------


async def test_tag_count(client, anna, as_user):
    # 29 + source = 30: fine, whether the app sends source or not.
    tags = {f"k{i}": "v" for i in range(29)}
    assert (await create(client, as_user(anna), tags=tags)).status_code == 201
    r = await create(client, as_user(anna), tags=tags | {"source": "user"})
    assert (r.status_code, len(r.json()["tags"])) == (201, 30)
    # 30 others + source = 31.
    r = await create(client, as_user(anna), tags=tags | {"k29": "v"})
    assert r.status_code == 422 and "too_many_tags" in r.text
    r = await create(client, as_user(anna), tags=tags | {"k29": "v", "source": "user"})
    assert r.status_code == 422


async def test_tag_lengths(client, anna, as_user):
    ok = {"k" * 64: "v" * 200}
    r = await create(client, as_user(anna), tags=ok)
    assert (r.status_code, r.json()["tags"]) == (201, ok | {"source": "user"})
    assert (await create(client, as_user(anna), tags={"k" * 65: "v"})).status_code == 422
    assert (await create(client, as_user(anna), tags={"k": "v" * 201})).status_code == 422
    assert (await create(client, as_user(anna), tags={"": "v"})).status_code == 422


@pytest.mark.parametrize("value", [3, 1.5, True, None, ["yes"], {"a": "b"}])
async def test_tag_values_are_strings(client, anna, as_user, value):
    assert (await create(client, as_user(anna), tags={"capacity": value})).status_code == 422


async def test_empty_tags(client, anna, as_user):
    r = await create(client, as_user(anna), tags={})
    assert (r.status_code, r.json()["tags"]) == (201, {"source": "user"})


# --- Same id, daily limit ------------------------------------------------------------------


async def test_same_id_is_409(client, anna, bernat, as_user):
    assert (await create(client, as_user(anna), id="user-42")).status_code == 201
    for user in (anna, bernat):
        r = await create(client, as_user(user), id="user-42", layer="paper")
        assert (r.status_code, r.json()["detail"]) == (409, "poi_exists")
    poi = (await in_bbox(client))["items"]
    assert [(p["id"], p["layer"], p["author"]["username"]) for p in poi] == [
        ("user-42", "vidre", "anna")
    ]


async def test_daily_limit_resets_at_madrid_midnight(client, anna, bernat, as_user, clock_at):
    # 23:30 in Madrid (UTC+1 in winter) on 10 January: still the 10th there.
    clock_at(datetime(2099, 1, 10, 22, 30, tzinfo=UTC))
    for _ in range(DAILY_LIMIT):
        assert (await create(client, as_user(anna))).status_code == 201
    r = await create(client, as_user(anna))
    assert (r.status_code, r.json()["detail"]) == (429, "daily_limit_reached")
    # Someone else's limit is their own.
    assert (await create(client, as_user(bernat))).status_code == 201

    # 23:05 UTC: still the 10th in UTC, but already the 11th in Madrid.
    clock_at(datetime(2099, 1, 10, 23, 5, tzinfo=UTC))
    r = await create(client, as_user(anna))
    assert r.status_code == 201, r.text
    assert r.json()["created_at"].startswith("2099-01-10T23:05")


async def test_daily_limit_counts_only_today(client, db_session, anna, as_user, clock_at):
    clock_at(datetime(2099, 2, 1, 11, tzinfo=UTC))
    for _ in range(DAILY_LIMIT - 1):
        await create(client, as_user(anna))
    # A deleted one no longer counts.
    created = (await create(client, as_user(anna))).json()
    assert (await create(client, as_user(anna))).status_code == 429
    r = await client.delete(f"/pois/{created['id']}", headers=as_user(anna))
    assert r.status_code == 204
    assert (await create(client, as_user(anna))).status_code == 201
    assert (await create(client, as_user(anna))).status_code == 429
    # The next day starts from zero.
    clock_at(datetime(2099, 2, 2, 11, tzinfo=UTC))
    assert (await create(client, as_user(anna))).status_code == 201


async def test_a_duplicate_is_409_even_at_the_limit(client, anna, as_user, clock_at):
    """A retried upload hears that it's already saved, not that the day is full."""
    clock_at(datetime(2099, 3, 1, 11, tzinfo=UTC))
    for i in range(DAILY_LIMIT):
        await create(client, as_user(anna), id=f"user-retry{i}")
    r = await create(client, as_user(anna), id="user-retry0")
    assert (r.status_code, r.json()["detail"]) == (409, "poi_exists")


# --- The map -------------------------------------------------------------------------------


async def test_map_only_inside_the_bbox(client, anna, as_user):
    inside = (await create(client, as_user(anna))).json()
    # ~1 km away, outside BBOX.
    await create(client, as_user(anna), lat=SPOT[0] + 0.01, lon=SPOT[1])
    body = await in_bbox(client)
    assert body == {"items": [inside], "truncated": False}


async def test_map_newest_first_and_truncated(client, anna, bernat, as_user, clock_at):
    start = datetime(2099, 4, 1, 9, tzinfo=UTC)
    ids = []
    for minutes, user in enumerate([anna, bernat, anna]):
        clock_at(start + timedelta(minutes=minutes))
        ids.append((await create(client, as_user(user))).json()["id"])
    body = await in_bbox(client)
    assert [p["id"] for p in body["items"]] == ids[::-1]
    assert body["truncated"] is False
    body = await in_bbox(client, limit=2)
    assert [p["id"] for p in body["items"]] == ids[:0:-1]
    assert body["truncated"] is True


async def test_map_is_public_but_checks_tokens(client, anna, as_user, make_token):
    await create(client, as_user(anna))
    anonymous = await in_bbox(client)
    assert len(anonymous["items"]) == 1
    assert await in_bbox(client, headers=as_user(anna)) == anonymous
    # A token without a profile is fine: it's optional.
    assert await in_bbox(client, headers=bearer(make_token())) == anonymous
    r = await client.get("/pois", params={"bbox": BBOX}, headers=bearer("not-a-token"))
    assert r.status_code == 401


async def test_map_empty_area(client):
    assert await in_bbox(client) == {"items": [], "truncated": False}


@pytest.mark.parametrize(
    "bbox",
    [
        "0.6,41.6,0.61",  # three numbers
        "a,b,c,d",
        "0.61,41.6,0.6,41.61",  # min > max
        "0.0,41.0,1.5,41.5",  # wider than 1 degree
        "0.6,-91,0.61,41.6",
    ],
)
async def test_map_invalid_bbox(client, bbox):
    assert (await client.get("/pois", params={"bbox": bbox})).status_code == 422


@pytest.mark.parametrize("params", [{}, {"bbox": BBOX, "limit": 0}, {"bbox": BBOX, "limit": 1001}])
async def test_map_invalid_params(client, params):
    assert (await client.get("/pois", params=params)).status_code == 422


async def test_deleted_account_keeps_its_containers(client, db_session, anna, as_user):
    created = (await create(client, as_user(anna))).json()
    await db_session.execute(delete(User).where(User.id == anna.id))
    db_session.expunge_all()
    items = (await in_bbox(client))["items"]
    assert items == [created | {"author": None}]


# --- Deleting ------------------------------------------------------------------------------


async def exists(db_session, poi_id) -> bool:
    return await db_session.scalar(select(Poi.id).where(Poi.id == poi_id)) is not None


async def test_author_deletes(client, db_session, anna, as_user):
    poi_id = (await create(client, as_user(anna))).json()["id"]
    r = await client.delete(f"/pois/{poi_id}", headers=as_user(anna))
    assert r.status_code == 204 and r.content == b""
    assert not await exists(db_session, poi_id)
    assert (await in_bbox(client))["items"] == []
    r = await client.delete(f"/pois/{poi_id}", headers=as_user(anna))
    assert (r.status_code, r.json()["detail"]) == (404, "poi_not_found")


async def test_others_cannot_delete(client, db_session, anna, bernat, as_user):
    poi_id = (await create(client, as_user(anna))).json()["id"]
    r = await client.delete(f"/pois/{poi_id}", headers=as_user(bernat))
    assert (r.status_code, r.json()["detail"]) == (403, "not_allowed")
    # Another permission isn't enough.
    r = await client.delete(f"/pois/{poi_id}", headers=as_user(bernat, ["vouchers:validate"]))
    assert r.status_code == 403
    assert await exists(db_session, poi_id)


async def test_staff_deletes(client, db_session, anna, bernat, as_user):
    poi_id = (await create(client, as_user(anna))).json()["id"]
    r = await client.delete(f"/pois/{poi_id}", headers=as_user(bernat, MODERATOR))
    assert r.status_code == 204
    assert not await exists(db_session, poi_id)


async def test_only_staff_deletes_a_deleted_accounts_container(
    client, db_session, anna, bernat, as_user
):
    poi_id = (await create(client, as_user(anna))).json()["id"]
    await db_session.execute(delete(User).where(User.id == anna.id))
    db_session.expunge_all()
    assert (await client.delete(f"/pois/{poi_id}", headers=as_user(bernat))).status_code == 403
    r = await client.delete(f"/pois/{poi_id}", headers=as_user(bernat, MODERATOR))
    assert r.status_code == 204


async def test_delete_needs_a_profile(client, anna, as_user, make_token):
    poi_id = (await create(client, as_user(anna))).json()["id"]
    assert (await client.delete(f"/pois/{poi_id}")).status_code == 401
    r = await client.delete(f"/pois/{poi_id}", headers=bearer(make_token(permissions=MODERATOR)))
    assert (r.status_code, r.json()["detail"]) == (403, "onboarding_required")


async def test_delete_missing(client, anna, as_user):
    r = await client.delete("/pois/user-nope", headers=as_user(anna, MODERATOR))
    assert (r.status_code, r.json()["detail"]) == (404, "poi_not_found")
