"""Reports: create, read, update, delete, list and photos. Against the real database."""

import uuid

import pytest
from sqlalchemy import select

from app.models import ActivityEvent, MediaFile
from tests.conftest import MODERATOR, bearer
from tests.factories import make_like, make_report, make_user
from tests.test_storage import image_bytes

VALID = {
    "title": "Paperera plena",
    "description": "Desborda des de fa dies",
    "category": "bins",
    "latitude": 41.6146,
    "longitude": 0.6237,
    "address": "Plaça de la Paeria",
    "neighborhood": "Centre Històric",
}


async def events_for(db_session, report_id):
    return (
        await db_session.scalars(
            select(ActivityEvent.event_type)
            .where(ActivityEvent.report_id == uuid.UUID(str(report_id)))
            .order_by(ActivityEvent.occurred_at, ActivityEvent.id)
        )
    ).all()


async def media_paths(db_session, report_id):
    """Paths of the files stored in the database for this report's photos."""
    return (
        await db_session.scalars(
            select(MediaFile.path).where(MediaFile.path.startswith(f"reports/{report_id}/"))
        )
    ).all()


async def create(client, headers, **overrides):
    return await client.post("/reports", headers=headers, json=VALID | overrides)


# --- Create --------------------------------------------------------------------------------


async def test_create_report(client, db_session, anna, as_user):
    r = await create(client, as_user(anna))
    assert r.status_code == 201, r.text
    body = r.json()
    assert body["title"] == "Paperera plena" and body["category"] == "bins"
    assert body["status"] == "open" and body["like_count"] == 0
    assert body["latitude"] == pytest.approx(41.6146)
    assert body["longitude"] == pytest.approx(0.6237)
    assert body["author"]["username"] == "anna"
    assert body["photos"] == [] and body["cover_photo_url"] is None
    assert body["is_mine"] and body["can_edit"] and body["can_delete"]
    assert await events_for(db_session, body["id"]) == ["report_created"]


async def test_create_requires_login_and_profile(client, make_token, new_sub):
    assert (await client.post("/reports", json=VALID)).status_code == 401
    r = await client.post("/reports", json=VALID, headers=bearer(make_token(new_sub)))
    assert r.status_code == 403 and r.json()["detail"] == "onboarding_required"


@pytest.mark.parametrize(
    "overrides",
    [
        {"latitude": 41.3874, "longitude": 2.1686},  # Barcelona
        {"latitude": 0, "longitude": 0},
    ],
)
async def test_create_outside_lleida_is_422(client, anna, as_user, overrides):
    r = await create(client, as_user(anna), **overrides)
    assert r.status_code == 422
    assert "location_outside_lleida" in r.text


async def test_create_in_raimat_is_allowed(client, anna, as_user):
    # Raimat is part of the municipality, about 12 km west of the centre.
    r = await create(client, as_user(anna), latitude=41.6634, longitude=0.5050)
    assert r.status_code == 201


@pytest.mark.parametrize(
    "overrides",
    [
        {"category": "aliens"},
        {"title": "ab"},
        {"title": "x" * 121},
        {"latitude": 91},
        {"description": "x" * 2001},
        {"status": "resolved"},  # status can't be set on create
        {"author_id": str(uuid.uuid4())},  # nor the author
    ],
)
async def test_create_invalid_is_422(client, anna, as_user, overrides):
    assert (await create(client, as_user(anna), **overrides)).status_code == 422


async def test_create_without_optional_fields(client, anna, as_user):
    body = {k: VALID[k] for k in ("title", "category", "latitude", "longitude")}
    r = await client.post("/reports", headers=as_user(anna), json=body)
    assert r.status_code == 201
    assert r.json()["description"] is None and r.json()["neighborhood"] is None


# --- Read ----------------------------------------------------------------------------------


async def test_get_report_anonymous(client, anna, as_user):
    report_id = (await create(client, as_user(anna))).json()["id"]
    r = await client.get(f"/reports/{report_id}")
    assert r.status_code == 200
    body = r.json()
    assert body["description"] == VALID["description"]
    assert not body["is_mine"] and not body["can_edit"] and not body["can_change_status"]


async def test_get_report_flags_for_moderator(client, anna, bernat, as_user):
    report_id = (await create(client, as_user(anna))).json()["id"]
    body = (await client.get(f"/reports/{report_id}", headers=as_user(bernat, MODERATOR))).json()
    assert body["can_change_status"] and body["can_delete"]
    assert not body["can_edit"] and not body["is_mine"]


async def test_get_unknown_report(client):
    r = await client.get(f"/reports/{uuid.uuid4()}")
    assert r.status_code == 404 and r.json()["detail"] == "report_not_found"
    assert (await client.get("/reports/not-a-uuid")).status_code == 422


# --- Update --------------------------------------------------------------------------------


async def test_author_updates_fields(client, db_session, anna, as_user):
    created = (await create(client, as_user(anna))).json()
    r = await client.patch(
        f"/reports/{created['id']}",
        headers=as_user(anna),
        json={
            "title": "Paperera trencada",
            "description": None,
            "latitude": 41.62,
            "longitude": 0.63,
        },
    )
    assert r.status_code == 200, r.text
    body = r.json()
    assert body["title"] == "Paperera trencada" and body["description"] is None
    assert body["latitude"] == pytest.approx(41.62)
    assert body["category"] == "bins"  # untouched
    assert body["updated_at"] >= created["updated_at"]
    assert await events_for(db_session, created["id"]) == ["report_created"]  # no status change


async def test_author_changes_status_records_event(client, db_session, anna, as_user):
    report_id = (await create(client, as_user(anna))).json()["id"]
    r = await client.patch(
        f"/reports/{report_id}", headers=as_user(anna), json={"status": "resolved"}
    )
    assert r.json()["status"] == "resolved"
    assert await events_for(db_session, report_id) == ["report_created", "status_changed"]

    # Setting the same status again isn't a change.
    await client.patch(f"/reports/{report_id}", headers=as_user(anna), json={"status": "resolved"})
    assert len(await events_for(db_session, report_id)) == 2


async def test_moderator_can_change_only_status(client, db_session, anna, bernat, as_user):
    report_id = (await create(client, as_user(anna))).json()["id"]
    staff = as_user(bernat, MODERATOR)

    r = await client.patch(f"/reports/{report_id}", headers=staff, json={"status": "in_progress"})
    assert r.status_code == 200 and r.json()["status"] == "in_progress"

    r = await client.patch(f"/reports/{report_id}", headers=staff, json={"title": "Hacked title"})
    assert r.status_code == 403
    assert r.json()["detail"] == "moderators_can_only_change_status"


async def test_other_users_cannot_update(client, anna, bernat, as_user):
    report_id = (await create(client, as_user(anna))).json()["id"]
    for body in ({"title": "Mine now"}, {"status": "resolved"}):
        r = await client.patch(f"/reports/{report_id}", headers=as_user(bernat), json=body)
        assert r.status_code == 403 and r.json()["detail"] == "not_allowed"


@pytest.mark.parametrize(
    "body",
    [
        {"latitude": 41.62},  # longitude missing
        {"latitude": 41.3874, "longitude": 2.1686},  # Barcelona
        {"title": None},
        {"status": None},
        {"status": "closed"},
        {"like_count": 1000},
    ],
)
async def test_invalid_update_is_422(client, anna, as_user, body):
    report_id = (await create(client, as_user(anna))).json()["id"]
    r = await client.patch(f"/reports/{report_id}", headers=as_user(anna), json=body)
    assert r.status_code == 422


# --- Delete --------------------------------------------------------------------------------


async def test_author_deletes_report_and_photos(client, db_session, anna, as_user):
    report_id = (await create(client, as_user(anna))).json()["id"]
    photo = (
        await client.post(
            f"/reports/{report_id}/photos",
            headers=as_user(anna),
            files=[("files", ("a.jpg", image_bytes(), "image/jpeg"))],
        )
    ).json()[0]
    assert await media_paths(db_session, report_id) == [photo["url"].removeprefix("/media/")]

    r = await client.delete(f"/reports/{report_id}", headers=as_user(anna))
    assert r.status_code == 204
    assert (await client.get(f"/reports/{report_id}")).status_code == 404
    assert await media_paths(db_session, report_id) == []
    assert (await client.get(photo["url"])).status_code == 404
    # The history stays for statistics.
    assert await events_for(db_session, report_id) == ["report_created"]


async def test_moderator_can_delete(client, anna, bernat, as_user):
    report_id = (await create(client, as_user(anna))).json()["id"]
    r = await client.delete(f"/reports/{report_id}", headers=as_user(bernat, MODERATOR))
    assert r.status_code == 204


async def test_other_users_cannot_delete(client, anna, bernat, as_user):
    report_id = (await create(client, as_user(anna))).json()["id"]
    assert (
        await client.delete(f"/reports/{report_id}", headers=as_user(bernat))
    ).status_code == 403
    assert (await client.get(f"/reports/{report_id}")).status_code == 200


# --- Photos --------------------------------------------------------------------------------


async def test_upload_photos(client, anna, as_user):
    report_id = (await create(client, as_user(anna))).json()["id"]
    r = await client.post(
        f"/reports/{report_id}/photos",
        headers=as_user(anna),
        files=[
            ("files", ("1.jpg", image_bytes(exif_gps=True), "image/jpeg")),
            ("files", ("2.png", image_bytes(fmt="PNG"), "image/png")),
        ],
    )
    assert r.status_code == 201, r.text
    photos = r.json()
    assert [p["position"] for p in photos] == [0, 1]
    assert all(p["url"].startswith(f"/media/reports/{report_id}/") for p in photos)

    detail = (await client.get(f"/reports/{report_id}")).json()
    assert [p["id"] for p in detail["photos"]] == [p["id"] for p in photos]
    assert detail["cover_photo_url"] == photos[0]["url"]

    # A second upload continues the order.
    more = await client.post(
        f"/reports/{report_id}/photos",
        headers=as_user(anna),
        files=[("files", ("3.jpg", image_bytes(), "image/jpeg"))],
    )
    assert more.json()[0]["position"] == 2


async def test_uploaded_photo_is_served(client, anna, as_user):
    """The returned URL serves a clean JPEG from the database."""
    report_id = (await create(client, as_user(anna))).json()["id"]
    url = (
        await client.post(
            f"/reports/{report_id}/photos",
            headers=as_user(anna),
            files=[("files", ("1.jpg", image_bytes(exif_gps=True), "image/jpeg"))],
        )
    ).json()[0]["url"]
    import io

    from PIL import Image

    r = await client.get(url)
    assert r.status_code == 200 and r.headers["content-type"] == "image/jpeg"
    with Image.open(io.BytesIO(r.content)) as img:
        assert img.format == "JPEG" and dict(img.getexif()) == {}


async def test_upload_rejects_non_images_and_stores_nothing(client, db_session, anna, as_user):
    report_id = (await create(client, as_user(anna))).json()["id"]
    r = await client.post(
        f"/reports/{report_id}/photos",
        headers=as_user(anna),
        files=[
            ("files", ("ok.jpg", image_bytes(), "image/jpeg")),
            ("files", ("evil.jpg", b"<?php system($_GET['c']); ?>", "image/jpeg")),
        ],
    )
    assert r.status_code == 415 and r.json()["detail"] == "unsupported_image"
    assert await media_paths(db_session, report_id) == []
    assert (await client.get(f"/reports/{report_id}")).json()["photos"] == []


async def test_upload_too_large(client, anna, as_user, monkeypatch):
    from app.core.config import get_settings

    monkeypatch.setattr(get_settings(), "max_photo_bytes", 1000)
    report_id = (await create(client, as_user(anna))).json()["id"]
    r = await client.post(
        f"/reports/{report_id}/photos",
        headers=as_user(anna),
        files=[("files", ("big.png", image_bytes(fmt="PNG", size=(500, 500)), "image/png"))],
    )
    assert r.status_code == 413


async def test_upload_too_many(client, anna, as_user):
    report_id = (await create(client, as_user(anna))).json()["id"]
    files = [("files", (f"{i}.jpg", image_bytes(size=(50, 50)), "image/jpeg")) for i in range(7)]
    r = await client.post(f"/reports/{report_id}/photos", headers=as_user(anna), files=files)
    assert r.status_code == 422 and "too_many_photos" in r.json()["detail"]


async def test_only_author_uploads(client, anna, bernat, as_user):
    report_id = (await create(client, as_user(anna))).json()["id"]
    files = [("files", ("1.jpg", image_bytes(), "image/jpeg"))]
    for headers in (as_user(bernat), as_user(bernat, MODERATOR)):
        r = await client.post(f"/reports/{report_id}/photos", headers=headers, files=files)
        assert r.status_code == 403


async def test_delete_photo(client, db_session, anna, bernat, as_user):
    report_id = (await create(client, as_user(anna))).json()["id"]
    photos = (
        await client.post(
            f"/reports/{report_id}/photos",
            headers=as_user(anna),
            files=[("files", (f"{i}.jpg", image_bytes(), "image/jpeg")) for i in range(2)],
        )
    ).json()

    url = f"/reports/{report_id}/photos/{photos[0]['id']}"
    assert (await client.delete(url, headers=as_user(bernat))).status_code == 403
    assert (await client.delete(url, headers=as_user(anna))).status_code == 204
    assert await media_paths(db_session, report_id) == [photos[1]["url"].removeprefix("/media/")]
    assert (await client.get(photos[0]["url"])).status_code == 404
    assert (await client.delete(url, headers=as_user(anna))).status_code == 404

    detail = (await client.get(f"/reports/{report_id}")).json()
    assert [p["id"] for p in detail["photos"]] == [photos[1]["id"]]
    assert detail["cover_photo_url"] == photos[1]["url"]

    # Moderators can remove inappropriate photos.
    url = f"/reports/{report_id}/photos/{photos[1]['id']}"
    assert (await client.delete(url, headers=as_user(bernat, MODERATOR))).status_code == 204


async def test_photo_of_another_report_is_404(client, anna, as_user):
    a = (await create(client, as_user(anna))).json()["id"]
    b = (await create(client, as_user(anna))).json()["id"]
    photo = (
        await client.post(
            f"/reports/{a}/photos",
            headers=as_user(anna),
            files=[("files", ("1.jpg", image_bytes(), "image/jpeg"))],
        )
    ).json()[0]
    r = await client.delete(f"/reports/{b}/photos/{photo['id']}", headers=as_user(anna))
    assert r.status_code == 404


# --- List ----------------------------------------------------------------------------------


async def _ids(client, **params):
    r = await client.get("/reports", params=params)
    assert r.status_code == 200, r.text
    return [i["id"] for i in r.json()["items"]]


async def test_list_filters(client, db_session, anna):
    bins = await make_report(db_session, anna, minutes=1, category="bins")
    trees = await make_report(db_session, anna, minutes=2, category="trees")
    done = await make_report(db_session, anna, minutes=3, category="bins", status="resolved")

    # The shared database may hold other reports, so compare only ours.
    ours = {str(r.id) for r in (bins, trees, done)}

    def mine(ids):
        return [i for i in ids if i in ours]

    assert mine(await _ids(client, category="bins", limit=50)) == [str(done.id), str(bins.id)]
    assert mine(await _ids(client, category=["bins", "trees"], status="open", limit=50)) == [
        str(trees.id),
        str(bins.id),
    ]
    assert (await client.get("/reports", params={"category": "aliens"})).status_code == 422


async def test_list_popular_with_pagination(client, db_session, anna, bernat):
    carla = await make_user(db_session, "carla")
    quiet = await make_report(db_session, anna, minutes=1, title="Ningú")
    liked_once = await make_report(db_session, anna, minutes=2, title="Un like")
    liked_twice = await make_report(db_session, anna, minutes=0, title="Dos likes")
    tie = await make_report(db_session, anna, minutes=3, title="Un like, més nou")
    await make_like(db_session, bernat, liked_once)
    await make_like(db_session, bernat, liked_twice)
    await make_like(db_session, carla, liked_twice)
    await make_like(db_session, carla, tie)

    ours = {str(r.id) for r in (quiet, liked_once, liked_twice, tie)}
    seen, cursor = [], None
    while True:
        params = {"sort": "popular", "limit": 2, "category": "bins"}
        if cursor:
            params["cursor"] = cursor
        body = (await client.get("/reports", params=params)).json()
        seen += [i["id"] for i in body["items"] if i["id"] in ours]
        cursor = body["next_cursor"]
        if not cursor:
            break

    assert seen == [str(liked_twice.id), str(tie.id), str(liked_once.id), str(quiet.id)]


async def test_cursor_from_other_sort_is_rejected(client, db_session, anna):
    for m in range(3):
        await make_report(db_session, anna, minutes=m)
    recent_cursor = (await client.get("/reports", params={"limit": 1})).json()["next_cursor"]
    r = await client.get("/reports", params={"sort": "popular", "cursor": recent_cursor})
    assert r.status_code == 400
