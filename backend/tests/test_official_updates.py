"""City hall's official updates, and `updates` on every report in every list."""

import contextlib
import uuid

import pytest
from sqlalchemy import delete, event, select

from app.models import ActivityEvent, OfficialUpdate, Report, User
from tests.conftest import MODERATOR
from tests.factories import make_report, make_update, make_user

# Near Sucs, where demo data never goes (see test_feed_geo.py).
SPOT = (41.7012, 0.4321)
BBOX = f"{SPOT[1] - 0.001},{SPOT[0] - 0.001},{SPOT[1] + 0.001},{SPOT[0] + 0.001}"


@pytest.fixture
async def staff(db_session):
    return await make_user(
        db_session, "ajuntament", display_name="Ajuntament", neighborhood="Centre Històric"
    )


async def status_events(db_session, report) -> list[str | None]:
    rows = await db_session.scalars(
        select(ActivityEvent.status)
        .where(ActivityEvent.report_id == report.id, ActivityEvent.event_type == "status_changed")
        .order_by(ActivityEvent.id)
    )
    return list(rows.all())


def post_update(client, report, headers, stage="in_progress", message="Hi anem demà."):
    return client.post(
        f"/reports/{report.id}/updates", headers=headers, json={"stage": stage, "message": message}
    )


# --- Posting -------------------------------------------------------------------------------


async def test_staff_update_changes_status_and_records_the_event(
    client, db_session, anna, staff, as_user
):
    report = await make_report(db_session, anna)
    r = await post_update(client, report, as_user(staff, MODERATOR), message="  Hi anem demà.  ")
    assert r.status_code == 201, r.text
    body = r.json()
    assert body["stage"] == "in_progress" and body["message"] == "Hi anem demà."
    assert body["author"] == {
        "id": str(staff.id),
        "username": "ajuntament",
        "display_name": "Ajuntament",
        "avatar_url": None,
        "neighborhood": "Centre Històric",
    }
    assert set(body) == {"id", "stage", "message", "created_at", "author"}

    await db_session.refresh(report)
    assert report.status == "in_progress"
    assert await status_events(db_session, report) == ["in_progress"]

    r = await post_update(client, report, as_user(staff, MODERATOR), "resolved", "Arreglat!")
    assert r.status_code == 201
    await db_session.refresh(report)
    assert report.status == "resolved"
    assert await status_events(db_session, report) == ["in_progress", "resolved"]


async def test_same_stage_adds_a_message_without_a_status_change(
    client, db_session, anna, staff, as_user
):
    report = await make_report(db_session, anna)
    for message in ("Primer avís", "Segon avís"):
        r = await post_update(client, report, as_user(staff, MODERATOR), message=message)
        assert r.status_code == 201
    assert await status_events(db_session, report) == ["in_progress"]  # only once
    r = await client.get(f"/reports/{report.id}/updates")
    assert [u["message"] for u in r.json()["items"]] == ["Primer avís", "Segon avís"]


async def test_an_open_update_reopens_the_report(client, db_session, anna, staff, as_user):
    report = await make_report(db_session, anna, status="resolved")
    r = await post_update(client, report, as_user(staff, MODERATOR), "open", "Ha tornat a passar")
    assert r.status_code == 201
    await db_session.refresh(report)
    assert report.status == "open"


async def test_only_staff_can_post_updates(client, db_session, anna, bernat, as_user):
    report = await make_report(db_session, anna)
    for user in (anna, bernat):  # not even the report's author
        r = await post_update(client, report, as_user(user))
        assert r.status_code == 403 and r.json()["detail"] == "not_allowed"
    await db_session.refresh(report)
    assert report.status == "open"
    assert (await client.get(f"/reports/{report.id}/updates")).json()["items"] == []


async def test_update_needs_a_token_and_a_profile(client, db_session, anna, make_token, new_sub):
    report = await make_report(db_session, anna)
    r = await post_update(client, report, {})
    assert r.status_code == 401
    token = make_token(new_sub, permissions=MODERATOR)
    r = await post_update(client, report, {"Authorization": f"Bearer {token}"})
    assert r.status_code == 403 and r.json()["detail"] == "onboarding_required"


async def test_update_unknown_report(client, staff, as_user):
    r = await client.post(
        f"/reports/{uuid.uuid4()}/updates",
        headers=as_user(staff, MODERATOR),
        json={"stage": "resolved", "message": "Fet"},
    )
    assert r.status_code == 404 and r.json()["detail"] == "report_not_found"


@pytest.mark.parametrize(
    "body",
    [
        {"stage": "fixed", "message": "Fet"},
        {"stage": "resolved", "message": "   "},
        {"stage": "resolved", "message": "x" * 2001},
        {"stage": "resolved"},
        {"message": "Fet"},
        {"stage": "resolved", "message": "Fet", "extra": 1},
    ],
)
async def test_update_validation(client, db_session, anna, staff, as_user, body):
    report = await make_report(db_session, anna)
    r = await client.post(
        f"/reports/{report.id}/updates", headers=as_user(staff, MODERATOR), json=body
    )
    assert r.status_code == 422


# --- Reading -------------------------------------------------------------------------------


async def test_list_updates_oldest_first_and_public(client, db_session, anna, staff):
    report = await make_report(db_session, anna)
    await make_update(db_session, report, staff, stage="resolved", message="B", minutes=20)
    await make_update(db_session, report, staff, stage="in_progress", message="A", minutes=10)
    other = await make_report(db_session, anna)
    await make_update(db_session, other, staff, message="Altre")

    r = await client.get(f"/reports/{report.id}/updates")
    assert r.status_code == 200
    items = r.json()["items"]
    assert [(u["stage"], u["message"]) for u in items] == [("in_progress", "A"), ("resolved", "B")]
    assert items[0]["author"]["username"] == "ajuntament"


async def test_list_updates_unknown_report(client):
    r = await client.get(f"/reports/{uuid.uuid4()}/updates")
    assert r.status_code == 404 and r.json()["detail"] == "report_not_found"


async def test_update_stays_when_the_staff_account_is_deleted(client, db_session, anna, staff):
    report = await make_report(db_session, anna)
    await make_update(db_session, report, staff, message="Avís")
    await db_session.execute(delete(User).where(User.id == staff.id))

    items = (await client.get(f"/reports/{report.id}/updates")).json()["items"]
    assert [u["message"] for u in items] == ["Avís"] and items[0]["author"] is None
    detail = (await client.get(f"/reports/{report.id}")).json()
    assert detail["updates"][0]["author"] is None


async def test_updates_go_with_the_report(client, db_session, anna, staff, as_user):
    report = await make_report(db_session, anna)
    await make_update(db_session, report, staff)
    assert (await client.delete(f"/reports/{report.id}", headers=as_user(anna))).status_code == 204
    count = await db_session.scalar(
        select(OfficialUpdate.id).where(OfficialUpdate.report_id == report.id)
    )
    assert count is None


# --- `updates` on every report ---------------------------------------------------------------


@contextlib.contextmanager
def count_queries(db_session):
    """Count the SQL statements sent on the test's connection."""
    statements: list[str] = []
    sync_conn = db_session.bind.sync_connection

    def before(conn, cursor, statement, *args):
        statements.append(statement)

    event.listen(sync_conn, "before_cursor_execute", before)
    try:
        yield statements
    finally:
        event.remove(sync_conn, "before_cursor_execute", before)


async def reports_with_updates(db_session, author, staff, n: int, start: int) -> list[Report]:
    reports = []
    for i in range(n):
        report = await make_report(
            db_session, author, minutes=start + i, lat=SPOT[0], lng=SPOT[1], neighborhood="Sucs"
        )
        await make_update(db_session, report, staff, message=f"{i}-a", minutes=start + i)
        await make_update(
            db_session, report, staff, stage="resolved", message=f"{i}-b", minutes=start + i + 1
        )
        reports.append(report)
    return reports


def list_urls(username: str) -> list[str]:
    return [
        "/reports?limit=50",
        f"/reports/map?bbox={BBOX}",
        f"/reports/nearby?lat={SPOT[0]}&lng={SPOT[1]}&radius_m=50&limit=50",
        f"/users/{username}/reports?limit=50",
        "/feed?limit=50",
        "/posts?limit=50",
        "/posts?scope=following&limit=50",
        "/posts?scope=neighborhood&neighborhood=Sucs&limit=50",
        f"/users/{username}/posts?limit=50",
    ]


def reports_in(url: str, body: dict) -> list[dict]:
    if url.startswith("/reports/map"):
        return body["pins"]
    if url.startswith("/reports/nearby"):
        return body
    if "posts" in url:
        return [i["report"] for i in body["items"] if i["type"] == "report"]
    return body["items"]


async def test_every_list_has_the_updates(client, db_session, staff, as_user):
    author = await make_user(db_session, "autora")
    reports = await reports_with_updates(db_session, author, staff, 3, start=0)
    mine = {str(r.id) for r in reports}

    for url in list_urls("autora"):
        r = await client.get(url, headers=as_user(author))
        assert r.status_code == 200, (url, r.text)
        found = [rep for rep in reports_in(url, r.json()) if rep["id"] in mine]
        assert len(found) == 3, url
        for rep in found:
            i = next(n for n, x in enumerate(reports) if str(x.id) == rep["id"])
            assert [u["message"] for u in rep["updates"]] == [f"{i}-a", f"{i}-b"], url
            assert rep["updates"][0]["author"]["username"] == "ajuntament"

    detail = (await client.get(f"/reports/{reports[0].id}")).json()
    assert [u["stage"] for u in detail["updates"]] == ["in_progress", "resolved"]


async def test_explore_has_the_updates(client, db_session, anna, bernat, staff, as_user):
    report = await make_report(db_session, anna, lat=SPOT[0], lng=SPOT[1])
    await make_update(db_session, report, staff, message="En marxa")
    await client.post(f"/reports/{report.id}/like", headers=as_user(bernat))
    items = (await client.get("/explore?window=24h&limit=50")).json()
    found = next(i for i in items if i["id"] == str(report.id))
    assert [u["message"] for u in found["updates"]] == ["En marxa"]


async def test_lists_load_updates_without_a_query_per_report(client, db_session, staff, as_user):
    """The same number of queries for 2 reports as for 6: no N+1."""
    author = await make_user(db_session, "autora")

    async def queries_per_url() -> dict[str, int]:
        counts = {}
        for url in list_urls("autora"):
            with count_queries(db_session) as statements:
                r = await client.get(url, headers=as_user(author))
            assert r.status_code == 200
            counts[url] = len(statements)
        return counts

    await reports_with_updates(db_session, author, staff, 2, start=0)
    few = await queries_per_url()
    await reports_with_updates(db_session, author, staff, 4, start=100)
    many = await queries_per_url()
    assert many == few
