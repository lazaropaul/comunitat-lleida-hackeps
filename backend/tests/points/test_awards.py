"""Points awarded automatically, in the same transaction as what earns them."""

import uuid

from sqlalchemy import select

from app.models import CivicAction
from app.models.enums import ReportStatus
from app.services.report_status import change_report_status
from tests.conftest import MODERATOR
from tests.factories import make_report
from tests.test_app_incidents import APP_INCIDENT


async def awards(db_session, user, action: str | None = None) -> list[CivicAction]:
    query = select(CivicAction).where(CivicAction.user_id == user.id)
    if action:
        query = query.where(CivicAction.action == action)
    # populate_existing: the database may have changed rows the session holds (SET NULL).
    query = query.order_by(CivicAction.occurred_at).execution_options(populate_existing=True)
    return list((await db_session.scalars(query)).all())


async def vote(client, headers, report_id, value):
    r = await client.put(f"/reports/{report_id}/vote", headers=headers, json={"vote": value})
    assert r.status_code == 200, r.text


async def set_status(client, headers, report_id, value):
    r = await client.patch(f"/reports/{report_id}", headers=headers, json={"status": value})
    assert r.status_code == 200, r.text


async def test_creating_a_report_earns_points(client, db_session, anna, as_user, now):
    r = await client.post("/reports", headers=as_user(anna), json=APP_INCIDENT)
    assert r.status_code == 201
    [row] = await awards(db_session, anna)
    assert (row.action, row.total, row.report_id) == ("report", 20, uuid.UUID(r.json()["id"]))

    latest = (await client.get("/me/actions", headers=as_user(anna))).json()["items"][0]
    assert (latest["action"], latest["total"], latest["points"]) == ("report", 20, 45)


async def test_a_failed_report_earns_nothing(client, db_session, anna, as_user, now):
    r = await client.post("/reports", headers=as_user(anna), json=APP_INCIDENT | {"latitude": 0})
    assert r.status_code == 422
    assert await awards(db_session, anna) == []


async def test_only_the_first_support_earns_points(client, db_session, anna, bernat, as_user, now):
    report = await make_report(db_session, anna)
    me = as_user(bernat)
    await vote(client, me, report.id, "support")
    await vote(client, me, report.id, "support")  # repeated
    await vote(client, me, report.id, "no_support")
    await vote(client, me, report.id, None)
    await vote(client, me, report.id, "support")  # again, after changing their mind
    r = await client.post(f"/reports/{report.id}/like", headers=me)  # the older endpoint
    assert r.status_code == 200

    [row] = await awards(db_session, bernat)
    assert (row.action, row.total, row.report_id) == ("confirm_report", 5, report.id)
    assert await awards(db_session, anna) == []  # being supported isn't an award


async def test_support_through_like_endpoint(client, db_session, anna, bernat, as_user, now):
    report = await make_report(db_session, anna)
    await client.post(f"/reports/{report.id}/like", headers=as_user(bernat))
    await client.delete(f"/reports/{report.id}/like", headers=as_user(bernat))
    await client.post(f"/reports/{report.id}/like", headers=as_user(bernat))
    assert len(await awards(db_session, bernat, "confirm_report")) == 1


async def test_no_support_earns_nothing(client, db_session, anna, bernat, as_user, now):
    report = await make_report(db_session, anna)
    await vote(client, as_user(bernat), report.id, "no_support")
    assert await awards(db_session, bernat) == []


async def test_each_report_can_be_supported_once(client, db_session, anna, bernat, as_user, now):
    first, second = [await make_report(db_session, anna, minutes=i) for i in range(2)]
    await vote(client, as_user(bernat), first.id, "support")
    await vote(client, as_user(bernat), second.id, "support")
    assert len(await awards(db_session, bernat, "confirm_report")) == 2


async def test_resolved_once(client, db_session, anna, bernat, as_user, now):
    report = await make_report(db_session, anna)
    staff = as_user(bernat, MODERATOR)
    await set_status(client, staff, report.id, "in_progress")
    assert await awards(db_session, anna) == []

    await set_status(client, staff, report.id, "resolved")
    await set_status(client, staff, report.id, "resolved")  # unchanged: nothing happens
    await set_status(client, staff, report.id, "open")  # reopened
    await set_status(client, staff, report.id, "resolved")

    [row] = await awards(db_session, anna)
    assert (row.action, row.total, row.report_id) == ("report_resolved", 30, report.id)
    assert await awards(db_session, bernat) == []  # the staff member earns nothing


async def test_resolved_through_change_report_status(db_session, anna, bernat, now):
    """The city hall's official updates call the helper directly."""
    report = await make_report(db_session, anna)
    assert await change_report_status(db_session, report, ReportStatus.RESOLVED, actor_id=bernat.id)
    assert not await change_report_status(db_session, report, "resolved", actor_id=bernat.id)
    assert [r.action for r in await awards(db_session, anna)] == ["report_resolved"]


async def test_no_points_for_resolving_your_own_report(client, db_session, anna, as_user, now):
    """Authors can change their report's status, but closing it themselves earns nothing."""
    report = await make_report(db_session, anna)
    await set_status(client, as_user(anna), report.id, "resolved")
    assert [r.action for r in await awards(db_session, anna)] == []


async def test_points_stay_when_the_report_is_deleted(client, db_session, anna, as_user, now):
    r = await client.post("/reports", headers=as_user(anna), json=APP_INCIDENT)
    assert (await client.delete(f"/reports/{r.json()['id']}", headers=as_user(anna))).status_code
    [row] = await awards(db_session, anna)
    assert (row.action, row.report_id) == ("report", None)
    assert (await client.get("/me/points", headers=as_user(anna))).json()["points"] == 45
