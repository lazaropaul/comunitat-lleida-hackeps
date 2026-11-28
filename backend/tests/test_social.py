"""Step 6: follows, likes and comments. Against the real database."""

import uuid

import pytest
from sqlalchemy import select

from app.models import ActivityEvent, Report
from tests.conftest import MODERATOR
from tests.factories import make_report, make_user


async def event_types(db_session, **where) -> list[str]:
    query = select(ActivityEvent.event_type).order_by(ActivityEvent.id)
    for column, value in where.items():
        query = query.where(getattr(ActivityEvent, column) == value)
    return list((await db_session.scalars(query)).all())


async def stored_counts(db_session, report) -> tuple[int, int]:
    row = (
        await db_session.execute(
            select(Report.like_count, Report.comment_count).where(Report.id == report.id)
        )
    ).one()
    return row.like_count, row.comment_count


# --- Follows -------------------------------------------------------------------------------


async def test_follow_and_unfollow(client, db_session, anna, bernat, as_user):
    r = await client.post("/users/bernat/follow", headers=as_user(anna))
    assert r.status_code == 200 and r.json() == {"following": True, "follower_count": 1}

    profile = (await client.get("/users/bernat", headers=as_user(anna))).json()
    assert profile["is_following"] is True and profile["follower_count"] == 1
    assert await event_types(db_session, actor_id=anna.id) == ["followed"]

    r = await client.delete("/users/bernat/follow", headers=as_user(anna))
    assert r.json() == {"following": False, "follower_count": 0}


async def test_follow_is_idempotent(client, db_session, anna, bernat, as_user):
    for _ in range(3):
        r = await client.post("/users/bernat/follow", headers=as_user(anna))
        assert r.json() == {"following": True, "follower_count": 1}
    assert await event_types(db_session, actor_id=anna.id) == ["followed"]  # only once

    for _ in range(2):
        r = await client.delete("/users/bernat/follow", headers=as_user(anna))
        assert r.status_code == 200 and r.json()["following"] is False


async def test_cannot_follow_yourself(client, anna, as_user):
    r = await client.post("/users/anna/follow", headers=as_user(anna))
    assert r.status_code == 422 and r.json()["detail"] == "cannot_follow_yourself"


async def test_follow_errors(client, anna, as_user):
    assert (
        await client.post("/users/nobody_here/follow", headers=as_user(anna))
    ).status_code == 404
    assert (await client.post("/users/anna/follow")).status_code == 401


# --- Likes ---------------------------------------------------------------------------------


async def test_like_and_unlike(client, db_session, anna, bernat, as_user):
    report = await make_report(db_session, anna)
    url = f"/reports/{report.id}/like"

    r = await client.post(url, headers=as_user(bernat))
    assert r.status_code == 200 and r.json() == {"liked": True, "like_count": 1}
    detail = (await client.get(f"/reports/{report.id}", headers=as_user(bernat))).json()
    assert detail["liked_by_me"] is True and detail["like_count"] == 1
    assert await event_types(db_session, report_id=report.id) == ["liked"]

    r = await client.delete(url, headers=as_user(bernat))
    assert r.json() == {"liked": False, "like_count": 0}
    assert await stored_counts(db_session, report) == (0, 0)


async def test_like_is_idempotent(client, db_session, anna, bernat, as_user):
    report = await make_report(db_session, anna)
    for _ in range(3):
        r = await client.post(f"/reports/{report.id}/like", headers=as_user(bernat))
        assert r.json() == {"liked": True, "like_count": 1}
    for _ in range(2):
        r = await client.delete(f"/reports/{report.id}/like", headers=as_user(bernat))
        assert r.json() == {"liked": False, "like_count": 0}  # never negative
    assert await event_types(db_session, report_id=report.id) == ["liked"]


async def test_cannot_like_own_report(client, db_session, anna, as_user):
    report = await make_report(db_session, anna)
    r = await client.post(f"/reports/{report.id}/like", headers=as_user(anna))
    assert r.status_code == 422 and r.json()["detail"] == "cannot_like_own_report"


async def test_like_unknown_report(client, anna, as_user):
    r = await client.post(f"/reports/{uuid.uuid4()}/like", headers=as_user(anna))
    assert r.status_code == 404


async def test_many_likes_are_all_counted(client, db_session, anna, as_user):
    """The counter is updated in SQL (`like_count + 1`), so no like is lost."""
    report = await make_report(db_session, anna)
    fans = [await make_user(db_session, f"fan{i}") for i in range(5)]
    for fan in fans:
        await client.post(f"/reports/{report.id}/like", headers=as_user(fan))
    assert await stored_counts(db_session, report) == (5, 0)


async def test_list_likes(client, db_session, anna, bernat, as_user):
    report = await make_report(db_session, anna)
    carla = await make_user(db_session, "carla")
    await client.post(f"/reports/{report.id}/like", headers=as_user(bernat))
    await client.post(f"/reports/{report.id}/like", headers=as_user(carla))
    await client.post("/users/carla/follow", headers=as_user(anna))

    r = await client.get(f"/reports/{report.id}/likes", headers=as_user(anna))
    items = r.json()["items"]
    assert {u["username"] for u in items} == {"bernat", "carla"}
    assert {u["username"]: u["is_following"] for u in items} == {"bernat": False, "carla": True}


# --- Comments ------------------------------------------------------------------------------


async def test_comment_flow(client, db_session, anna, bernat, as_user):
    report = await make_report(db_session, anna)
    url = f"/reports/{report.id}/comments"

    r = await client.post(url, headers=as_user(bernat), json={"body": "  Ho he vist avui!  "})
    assert r.status_code == 201, r.text
    comment = r.json()
    assert comment["body"] == "Ho he vist avui!"
    assert comment["author"]["username"] == "bernat" and comment["can_delete"] is True
    await client.post(url, headers=as_user(anna), json={"body": "Gràcies!"})

    listing = (await client.get(url)).json()["items"]
    assert [c["body"] for c in listing] == ["Ho he vist avui!", "Gràcies!"]  # oldest first
    assert all(c["can_delete"] is False for c in listing)  # anonymous
    assert await stored_counts(db_session, report) == (0, 2)
    assert await event_types(db_session, report_id=report.id) == ["commented", "commented"]


async def test_comment_pagination(client, db_session, anna, bernat, as_user):
    report = await make_report(db_session, anna)
    url = f"/reports/{report.id}/comments"
    for i in range(5):
        await client.post(url, headers=as_user(bernat), json={"body": f"comentari {i}"})

    bodies, cursor = [], None
    while True:
        params = {"limit": 2} | ({"cursor": cursor} if cursor else {})
        page = (await client.get(url, params=params)).json()
        bodies += [c["body"] for c in page["items"]]
        cursor = page["next_cursor"]
        if not cursor:
            break
    assert bodies == [f"comentari {i}" for i in range(5)]


@pytest.mark.parametrize("body", ["", "   ", "x" * 2001])
async def test_invalid_comment(client, db_session, anna, as_user, body):
    report = await make_report(db_session, anna)
    r = await client.post(
        f"/reports/{report.id}/comments", headers=as_user(anna), json={"body": body}
    )
    assert r.status_code == 422


async def test_who_can_delete_comments(client, db_session, anna, bernat, as_user):
    report = await make_report(db_session, anna)  # anna owns the report
    carla = await make_user(db_session, "carla")
    url = f"/reports/{report.id}/comments"

    async def comment_by(user):
        return (await client.post(url, headers=as_user(user), json={"body": "hola"})).json()["id"]

    by_bernat = await comment_by(bernat)
    # Another user can't delete it...
    assert (await client.delete(f"{url}/{by_bernat}", headers=as_user(carla))).status_code == 403
    # ...the report's author can.
    assert (await client.delete(f"{url}/{by_bernat}", headers=as_user(anna))).status_code == 204

    by_carla = await comment_by(carla)
    assert (await client.delete(f"{url}/{by_carla}", headers=as_user(carla))).status_code == 204

    by_bernat = await comment_by(bernat)
    staff = as_user(carla, MODERATOR)
    assert (await client.delete(f"{url}/{by_bernat}", headers=staff)).status_code == 204

    assert await stored_counts(db_session, report) == (0, 0)
    assert (await client.delete(f"{url}/{by_bernat}", headers=as_user(anna))).status_code == 404


async def test_comment_on_other_report_is_404(client, db_session, anna, bernat, as_user):
    a = await make_report(db_session, anna)
    b = await make_report(db_session, anna)
    comment_id = (
        await client.post(f"/reports/{a.id}/comments", headers=as_user(bernat), json={"body": "x"})
    ).json()["id"]
    r = await client.delete(f"/reports/{b.id}/comments/{comment_id}", headers=as_user(bernat))
    assert r.status_code == 404


async def test_deleting_report_removes_its_social_data(client, db_session, anna, bernat, as_user):
    report = await make_report(db_session, anna)
    await client.post(f"/reports/{report.id}/like", headers=as_user(bernat))
    await client.post(f"/reports/{report.id}/comments", headers=as_user(bernat), json={"body": "x"})
    assert (await client.delete(f"/reports/{report.id}", headers=as_user(anna))).status_code == 204
    assert (await client.get(f"/reports/{report.id}/comments")).status_code == 404
    assert (await client.get(f"/reports/{report.id}/likes")).status_code == 404
