"""Photos stored in the database (media_files) and served at /media/..., plus the "local"
mode, the import script and the seed. Against the real database, rolled back."""

import io
import uuid

import pytest
from httpx import ASGITransport, AsyncClient
from PIL import Image
from pydantic import ValidationError
from sqlalchemy import delete, func, select

from app.core.config import Settings, get_settings
from app.models import MediaFile, Report, ReportPhoto, User
from app.services.storage import (
    DatabasePhotoStorage,
    LocalPhotoStorage,
    get_storage,
    is_valid_media_path,
    media_path,
)
from tests.factories import make_report, make_user
from tests.test_storage import image_bytes

JPEG = image_bytes(size=(40, 30))


async def stored(db_session, url: str) -> MediaFile | None:
    return await db_session.get(MediaFile, url.removeprefix("/media/"), populate_existing=True)


async def new_report(client, headers) -> str:
    body = {"title": "Fanal trencat", "category": "lighting", "latitude": 41.6146}
    r = await client.post("/reports", headers=headers, json=body | {"longitude": 0.6237})
    assert r.status_code == 201, r.text
    return r.json()["id"]


async def upload(client, headers, report_id, *images: bytes):
    files = [("files", (f"{i}.jpg", data, "image/jpeg")) for i, data in enumerate(images)]
    return await client.post(f"/reports/{report_id}/photos", headers=headers, files=files)


# --- Settings ------------------------------------------------------------------------------

URL = "postgresql+asyncpg://u:p@h/d"


def test_media_storage_defaults_to_database(monkeypatch):
    monkeypatch.delenv("MEDIA_STORAGE", raising=False)
    assert Settings(database_url=URL, _env_file=None).media_storage == "database"


@pytest.mark.parametrize(("value", "expected"), [("local", "local"), (" Database ", "database")])
def test_media_storage_accepts_both_modes(value, expected):
    assert Settings(database_url=URL, media_storage=value).media_storage == expected


@pytest.mark.parametrize("value", ["s3", "", "disk"])
def test_media_storage_rejects_other_values(value):
    with pytest.raises(ValidationError, match="media_storage"):
        Settings(database_url=URL, media_storage=value)


def test_get_storage_follows_the_setting(monkeypatch, tmp_path):
    session = object()
    assert isinstance(get_storage(session), DatabasePhotoStorage)
    assert get_storage(session).session is session
    monkeypatch.setattr(get_settings(), "media_storage", "local")
    monkeypatch.setattr(get_settings(), "media_dir", tmp_path)
    local = get_storage(session)
    assert isinstance(local, LocalPhotoStorage) and local.root == tmp_path.resolve()


# --- Paths ---------------------------------------------------------------------------------


@pytest.mark.parametrize(
    "path", ["reports/0193b2c4-aaaa-7bbb-8ccc-0123456789ab/0f1e2d3c4b5a.jpg", "a.jpg", "x/y_z-1"]
)
def test_valid_media_paths(path):
    assert is_valid_media_path(path)


@pytest.mark.parametrize(
    "path",
    [
        "",
        "../secret.txt",
        "reports/../../etc/passwd",
        "reports/./a.jpg",
        "/etc/passwd",
        "reports//a.jpg",
        "reports/",
        "reports/.hidden.jpg",
        "reports\\a.jpg",
        "reports/a b.jpg",
        "reports/a.jpg\x00",
        "reports/%2e%2e/a.jpg",
        "a" * 300,
    ],
)
def test_unsafe_media_paths(path):
    assert not is_valid_media_path(path)


def test_media_path_from_url():
    assert media_path("/media/reports/a/b.jpg") == "reports/a/b.jpg"
    assert media_path("/media/../x") is None
    assert media_path("https://cdn.example.com/media/a.jpg") is None
    assert media_path("reports/a/b.jpg") is None


# --- DatabasePhotoStorage ------------------------------------------------------------------


async def test_save_and_delete(db_session, storage):
    url = await storage.save(JPEG, folder="reports/abc")
    assert url.startswith("/media/reports/abc/") and url.endswith(".jpg")
    assert len(url.removeprefix("/media/reports/abc/").removesuffix(".jpg")) == 32

    row = await stored(db_session, url)
    assert (row.content, row.content_type, row.size) == (JPEG, "image/jpeg", len(JPEG))
    assert row.created_at is not None

    await storage.delete(url)
    assert await stored(db_session, url) is None
    await storage.delete(url)  # deleting twice is fine


async def test_every_save_gets_a_new_name(storage):
    urls = {await storage.save(JPEG, folder="reports/abc") for _ in range(3)}
    assert len(urls) == 3


@pytest.mark.parametrize(
    "url", ["/media/reports/none.jpg", "/media/../media_files", "/etc/passwd", "", "x.jpg"]
)
async def test_delete_ignores_unknown_urls(db_session, storage, url):
    kept = await storage.save(JPEG, folder="reports/keep")
    await storage.delete(url)
    assert await stored(db_session, kept) is not None


@pytest.mark.parametrize("folder", ["../outside", "reports/../..", "/abs", "a b", ""])
async def test_save_refuses_odd_folders(storage, local_storage, folder):
    for store in (storage, local_storage):
        with pytest.raises(ValueError, match="invalid media folder"):
            await store.save(JPEG, folder=folder)


async def test_save_is_undone_by_a_rollback(db_session, storage):
    """The file is part of the caller's transaction, like the photo row that points to it."""
    url = await storage.save(JPEG, folder="reports/abc")
    await db_session.rollback()
    assert await stored(db_session, url) is None


async def test_size_must_be_positive(db_session, storage):
    from sqlalchemy.exc import IntegrityError

    with pytest.raises(IntegrityError, match="ck_media_files_size_positive"):
        await storage.save(b"", folder="reports/abc")
    await db_session.rollback()


# --- The trigger: no orphan files ----------------------------------------------------------


async def report_with_stored_photos(db_session, storage, author, count=2):
    urls = [await storage.save(JPEG, folder=f"reports/{uuid.uuid4()}") for _ in range(count)]
    report = await make_report(db_session, author, photos=urls)
    return report, urls


async def test_deleting_a_photo_row_deletes_its_file(db_session, storage, anna):
    report, urls = await report_with_stored_photos(db_session, storage, anna)
    other = await storage.save(JPEG, folder="reports/unrelated")
    await db_session.execute(delete(ReportPhoto).where(ReportPhoto.url == urls[0]))
    assert await stored(db_session, urls[0]) is None
    assert await stored(db_session, urls[1]) is not None
    assert await stored(db_session, other) is not None


async def test_deleting_a_report_deletes_its_files(db_session, storage, anna):
    report, urls = await report_with_stored_photos(db_session, storage, anna)
    await db_session.execute(delete(Report).where(Report.id == report.id))
    for url in urls:
        assert await stored(db_session, url) is None


async def test_deleting_an_account_deletes_its_files(db_session, storage):
    author = await make_user(db_session, "photo_author")
    _, urls = await report_with_stored_photos(db_session, storage, author)
    await db_session.execute(delete(User).where(User.id == author.id))
    for url in urls:
        assert await stored(db_session, url) is None


async def test_photo_urls_outside_media_are_left_alone(db_session, storage, anna):
    """Old or external URLs in report_photos don't break deleting (the trigger skips them)."""
    report = await make_report(db_session, anna, photos=["https://cdn.example.com/a.jpg"])
    await db_session.execute(delete(Report).where(Report.id == report.id))


# --- Serving -------------------------------------------------------------------------------


async def test_serves_the_stored_bytes(client, storage):
    url = await storage.save(JPEG, folder="reports/abc")
    r = await client.get(url)
    assert r.status_code == 200
    assert r.content == JPEG
    assert r.headers["content-type"] == "image/jpeg"
    assert r.headers["content-length"] == str(len(JPEG))
    assert r.headers["cache-control"] == "public, max-age=31536000, immutable"
    assert r.headers["x-content-type-options"] == "nosniff"
    assert r.headers["etag"].startswith('"') and r.headers["etag"].endswith('"')


async def test_serves_the_stored_content_type(client, db_session):
    png = image_bytes(fmt="PNG", size=(8, 8))
    db_session.add(
        MediaFile(path="misc/logo.png", content=png, content_type="image/png", size=len(png))
    )
    await db_session.flush()
    r = await client.get("/media/misc/logo.png")
    assert r.status_code == 200 and r.headers["content-type"] == "image/png"
    assert r.content == png


async def test_etag_and_304(client, storage):
    url = await storage.save(JPEG, folder="reports/abc")
    etag = (await client.get(url)).headers["etag"]
    assert (await client.get(url)).headers["etag"] == etag  # stable

    for header in (etag, f"W/{etag}", f'"other", {etag}', "*"):
        r = await client.get(url, headers={"If-None-Match": header})
        assert r.status_code == 304, header
        assert r.content == b""
        assert r.headers["etag"] == etag
        assert r.headers["cache-control"] == "public, max-age=31536000, immutable"

    r = await client.get(url, headers={"If-None-Match": '"stale"'})
    assert r.status_code == 200 and r.content == JPEG


async def test_different_files_have_different_etags(client, storage):
    a = await storage.save(JPEG, folder="reports/abc")
    b = await storage.save(image_bytes(size=(90, 90)), folder="reports/abc")
    assert (await client.get(a)).headers["etag"] != (await client.get(b)).headers["etag"]


@pytest.mark.parametrize("url", ["/media/reports/abc/missing.jpg", "/media/nothing"])
async def test_missing_file_is_404(client, url):
    r = await client.get(url)
    assert r.status_code == 404 and r.json()["detail"] == "media_not_found"
    r = await client.get(url, headers={"If-None-Match": "*"})
    assert r.status_code == 404


@pytest.mark.parametrize(
    "url",
    [
        "/media/%2e%2e/%2e%2e/etc/passwd",
        "/media/reports/%2E%2E/%2E%2E/secret",
        "/media/..%2f..%2fetc%2fpasswd",
        "/media/reports/.env",
        "/media/reports%5c..%5csecret",
        "/media/%2fetc/passwd",
        "/media/reports//a.jpg",
        "/media/",
    ],
)
async def test_path_traversal_is_rejected(client, url):
    r = await client.get(url)
    assert r.status_code == 400 and r.json()["detail"] == "invalid_media_path"


async def test_cors_applies_to_media(client, storage):
    """The Flutter web app loads photos from another origin."""
    url = await storage.save(JPEG, folder="reports/abc")
    r = await client.get(url, headers={"Origin": "https://app.example.com"})
    assert r.status_code == 200
    assert r.headers["access-control-allow-origin"] in ("*", "https://app.example.com")


async def test_media_route_does_not_clash_with_the_api(client):
    paths = (await client.get("/openapi.json")).json()["paths"]
    # No API route lives under /media, and the media route stays out of the API schema.
    assert not any(p.startswith("/media") for p in paths)
    assert (await client.get("/health")).status_code == 200
    assert (await client.get("/reports")).status_code == 200
    assert (await client.get("/mediafoo")).status_code == 404  # only /media/... is ours


# --- Through the API -----------------------------------------------------------------------


async def test_upload_lands_in_the_database_and_is_served(client, db_session, anna, as_user):
    report_id = await new_report(client, as_user(anna))
    r = await upload(client, as_user(anna), report_id, image_bytes(exif_gps=True), JPEG)
    assert r.status_code == 201, r.text
    for photo in r.json():
        assert photo["url"].startswith(f"/media/reports/{report_id}/")
        row = await stored(db_session, photo["url"])
        assert row is not None and row.content_type == "image/jpeg" and row.size > 0
        served = await client.get(photo["url"])
        assert served.status_code == 200 and served.content == row.content
        with Image.open(io.BytesIO(served.content)) as img:
            assert img.format == "JPEG" and dict(img.getexif()) == {}


async def test_failed_upload_leaves_no_files(client, db_session, anna, as_user, monkeypatch):
    """A failure after some files were saved rolls them back with the photo rows."""
    report_id = await new_report(client, as_user(anna))
    real_save = DatabasePhotoStorage.save
    calls = []

    async def save_then_fail(self, data, *, folder):
        calls.append(folder)
        if len(calls) == 2:
            raise RuntimeError("disk full")
        return await real_save(self, data, folder=folder)

    monkeypatch.setattr(DatabasePhotoStorage, "save", save_then_fail)
    with pytest.raises(RuntimeError, match="disk full"):
        await upload(client, as_user(anna), report_id, JPEG, JPEG)
    assert len(calls) == 2

    files = await db_session.scalar(
        select(func.count()).where(MediaFile.path.startswith(f"reports/{report_id}/"))
    )
    assert files == 0
    photos = await db_session.scalar(
        select(func.count()).where(ReportPhoto.report_id == uuid.UUID(report_id))
    )
    assert photos == 0


async def test_deleting_photo_and_report_through_the_api(client, db_session, anna, as_user):
    report_id = await new_report(client, as_user(anna))
    photos = (await upload(client, as_user(anna), report_id, JPEG, JPEG, JPEG)).json()

    r = await client.delete(f"/reports/{report_id}/photos/{photos[0]['id']}", headers=as_user(anna))
    assert r.status_code == 204
    assert await stored(db_session, photos[0]["url"]) is None
    assert (await client.get(photos[0]["url"])).status_code == 404
    assert await stored(db_session, photos[1]["url"]) is not None

    assert (await client.delete(f"/reports/{report_id}", headers=as_user(anna))).status_code == 204
    for photo in photos:
        assert await stored(db_session, photo["url"]) is None
        assert (await client.get(photo["url"])).status_code == 404


# --- media_storage = "local" ---------------------------------------------------------------


@pytest.fixture
def local_mode(monkeypatch, local_storage):
    monkeypatch.setattr(get_settings(), "media_storage", "local")
    monkeypatch.setattr(get_settings(), "media_dir", local_storage.root)
    return local_storage


async def test_local_mode_serves_files_with_static_files(local_mode, db_session):
    from app.db.session import get_session
    from app.main import create_app

    local_app = create_app()
    local_app.dependency_overrides[get_session] = lambda: db_session
    assert local_mode.root.is_dir()
    url = await local_mode.save(JPEG, folder="reports/abc")
    # The database route isn't there: a row alone isn't served.
    db_session.add(
        MediaFile(
            path="reports/db-only.jpg", content=JPEG, content_type="image/jpeg", size=len(JPEG)
        )
    )
    await db_session.flush()
    async with AsyncClient(transport=ASGITransport(app=local_app), base_url="http://test") as c:
        r = await c.get(url)
        assert r.status_code == 200 and r.content == JPEG
        assert (await c.get("/media/reports/db-only.jpg")).status_code == 404


async def test_local_mode_upload_and_delete(client, local_mode, anna, as_user, db_session):
    report_id = await new_report(client, as_user(anna))
    photos = (await upload(client, as_user(anna), report_id, JPEG, JPEG)).json()
    files = [local_mode.root / p["url"].removeprefix("/media/") for p in photos]
    assert all(f.read_bytes() for f in files)
    for photo in photos:
        assert await stored(db_session, photo["url"]) is None

    r = await client.delete(f"/reports/{report_id}/photos/{photos[0]['id']}", headers=as_user(anna))
    assert r.status_code == 204 and not files[0].exists() and files[1].exists()
    assert (await client.delete(f"/reports/{report_id}", headers=as_user(anna))).status_code == 204
    assert not files[1].exists()


async def test_local_mode_failed_upload_removes_saved_files(
    client, local_mode, anna, as_user, monkeypatch
):
    report_id = await new_report(client, as_user(anna))
    real_save = LocalPhotoStorage.save
    calls = []

    async def save_then_fail(self, data, *, folder):
        calls.append(folder)
        if len(calls) == 2:
            raise RuntimeError("disk full")
        return await real_save(self, data, folder=folder)

    monkeypatch.setattr(LocalPhotoStorage, "save", save_then_fail)
    with pytest.raises(RuntimeError):
        await upload(client, as_user(anna), report_id, JPEG, JPEG)
    assert not any(local_mode.root.rglob("*.jpg"))


# --- scripts/import_media.py ---------------------------------------------------------------


async def test_import_media_copies_referenced_files_once(db_session, anna, client, tmp_path):
    from scripts.import_media import import_media

    root = tmp_path / "media"
    report_id = uuid.uuid4()
    folder = root / "reports" / str(report_id)
    folder.mkdir(parents=True)
    names = ["a1.jpg", "b2.jpg", "empty.jpg", "link.jpg", "never-on-disk.jpg"]
    await make_report(db_session, anna, photos=[f"/media/reports/{report_id}/{n}" for n in names])
    (folder / "a1.jpg").write_bytes(JPEG)
    (folder / "b2.jpg").write_bytes(b"second")
    (folder / "empty.jpg").write_bytes(b"")
    (folder / "orphan.jpg").write_bytes(b"left over from a deleted report")
    (root / ".gitkeep").write_bytes(b"x")
    (tmp_path / "secret.txt").write_text("outside")
    (folder / "link.jpg").symlink_to(tmp_path / "secret.txt")
    mine = select(func.count()).where(MediaFile.path.startswith(f"reports/{report_id}/"))

    # Other photos in the database (demo data) may be missing too: count from a baseline.
    baseline = (await import_media(db_session, tmp_path / "nothing", dry_run=True)).still_missing

    dry = await import_media(db_session, root, dry_run=True)
    # Skipped: the empty file, the hidden file and the link that leads outside the folder.
    assert (dry.imported, dry.already_there, dry.unreferenced, dry.skipped) == (2, 0, 1, 3)
    assert await db_session.scalar(mine) == 0

    first = await import_media(db_session, root)
    assert (first.imported, first.already_there, first.unreferenced, first.skipped) == (2, 0, 1, 3)
    assert first.still_missing == dry.still_missing == baseline - 2
    assert await db_session.scalar(mine) == 2

    row = await stored(db_session, f"/media/reports/{report_id}/a1.jpg")
    assert (row.content, row.content_type, row.size) == (JPEG, "image/jpeg", len(JPEG))
    r = await client.get(f"/media/reports/{report_id}/b2.jpg")
    assert r.status_code == 200 and r.content == b"second"

    again = await import_media(db_session, root)
    assert (again.imported, again.already_there, again.still_missing) == (0, 2, first.still_missing)
    assert await db_session.scalar(mine) == 2
    assert (folder / "a1.jpg").exists()  # nothing on disk is touched


async def test_import_media_of_a_missing_folder(db_session, tmp_path):
    from scripts.import_media import import_media

    result = await import_media(db_session, tmp_path / "does-not-exist")
    assert (result.imported, result.already_there, result.unreferenced, result.skipped) == (0,) * 4


# --- scripts/seed.py -----------------------------------------------------------------------


async def test_seed_writes_demo_photos_to_the_database_and_clear_removes_them(
    db_session, client, capsys
):
    """seed and clear run inside the test's transaction, so existing demo data survives."""
    from scripts import seed

    demo_photos = (
        select(ReportPhoto.url)
        .join(Report, Report.id == ReportPhoto.report_id)
        .join(User, User.id == Report.author_id)
        .where(User.auth0_sub.like(f"{seed.SEED_PREFIX}%"))
    )
    await seed.clear(db_session)
    await seed.seed(db_session, with_photos=True)
    urls = (await db_session.scalars(demo_photos)).all()
    assert urls
    paths = [url.removeprefix("/media/") for url in urls]
    in_database = select(func.count()).where(MediaFile.path.in_(paths))
    assert await db_session.scalar(in_database) == len(urls)
    r = await client.get(urls[0])
    assert r.status_code == 200 and r.headers["content-type"] == "image/jpeg"

    await seed.clear(db_session)
    assert (await db_session.scalars(demo_photos)).all() == []
    assert await db_session.scalar(in_database) == 0
    assert f"with their {len(urls)} photos" in capsys.readouterr().out
