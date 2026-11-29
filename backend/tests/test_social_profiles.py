"""Neighbourhoods on profiles, /users/by-id, /users/active, and edited or official comments."""

import uuid
from datetime import timedelta

import pytest
from sqlalchemy import func, select

from app.models import ActivityEvent
from tests.conftest import MODERATOR, bearer
from tests.factories import make_follow, make_report, make_user

# --- Neighbourhood -------------------------------------------------------------------------


async def test_put_me_sets_and_clears_the_neighborhood(client, anna, as_user):
    r = await client.put("/me", headers=as_user(anna), json={"neighborhood": "  Pardinyes "})
    assert r.status_code == 200, r.text
    assert r.json()["user"]["neighborhood"] == "Pardinyes"
    assert (await client.get("/me", headers=as_user(anna))).json()["user"]["neighborhood"] == (
        "Pardinyes"
    )

    r = await client.put("/me", headers=as_user(anna), json={"display_name": "Anna P."})
    assert r.json()["user"]["neighborhood"] == "Pardinyes"  # not sent, not changed

    r = await client.put("/me", headers=as_user(anna), json={"neighborhood": None})
    assert r.json()["user"]["neighborhood"] is None


async def test_neighborhood_at_onboarding(client, make_token, new_sub):
    r = await client.put(
        "/me",
        headers=bearer(make_token(new_sub)),
        json={"username": "nova_veina", "neighborhood": "Cappont"},
    )
    assert r.status_code == 200 and r.json()["user"]["neighborhood"] == "Cappont"


async def test_neighborhood_too_long(client, anna, as_user):
    r = await client.put("/me", headers=as_user(anna), json={"neighborhood": "x" * 81})
    assert r.status_code == 422


async def test_neighborhood_everywhere_a_person_appears(client, db_session, as_user):
    anna = await make_user(db_session, "anna", neighborhood="Pardinyes")
    bernat = await make_user(db_session, "bernat", neighborhood="Cappont")
    report = await make_report(db_session, anna)
    await make_follow(db_session, bernat, anna)
    await client.post(f"/reports/{report.id}/like", headers=as_user(bernat))
    await client.post(
        f"/reports/{report.id}/comments", headers=as_user(bernat), json={"body": "Sí"}
    )

    profile = (await client.get("/users/anna")).json()
    assert profile["neighborhood"] == "Pardinyes"
    detail = (await client.get(f"/reports/{report.id}")).json()
    assert detail["author"]["neighborhood"] == "Pardinyes"
    listed = (await client.get("/users/anna/reports")).json()["items"][0]
    assert listed["author"]["neighborhood"] == "Pardinyes"
    followers = (await client.get("/users/anna/followers")).json()["items"]
    assert followers[0]["neighborhood"] == "Cappont"
    likers = (await client.get(f"/reports/{report.id}/likes")).json()["items"]
    assert likers[0]["neighborhood"] == "Cappont"
    comments = (await client.get(f"/reports/{report.id}/comments")).json()["items"]
    assert comments[0]["author"]["neighborhood"] == "Cappont"


# --- /users/by-id ---------------------------------------------------------------------------


async def test_profile_by_id_is_the_same_as_by_username(client, db_session, anna, bernat, as_user):
    await make_follow(db_session, bernat, anna)
    by_name = await client.get("/users/anna", headers=as_user(bernat))
    by_id = await client.get(f"/users/by-id/{anna.id}", headers=as_user(bernat))
    assert by_id.status_code == 200
    assert by_id.json() == by_name.json()
    assert by_id.json()["is_following"] is True

    anonymous = (await client.get(f"/users/by-id/{anna.id}")).json()
    assert anonymous["username"] == "anna" and anonymous["is_following"] is False


async def test_profile_by_id_errors(client):
    r = await client.get(f"/users/by-id/{uuid.uuid4()}")
    assert r.status_code == 404 and r.json()["detail"] == "user_not_found"
    assert (await client.get("/users/by-id/not-a-uuid")).status_code == 422


# --- /users/active --------------------------------------------------------------------------


async def act(db_session, user, *, minutes_ago: float, event_type="commented"):
    now = await db_session.scalar(select(func.now()))
    db_session.add(
        ActivityEvent(
            event_type=event_type,
            actor_id=user.id,
            occurred_at=now - timedelta(minutes=minutes_ago),
        )
    )
    await db_session.flush()


async def test_active_users_most_recent_first_without_you(
    client, db_session, anna, bernat, as_user
):
    carla = await make_user(db_session, "carla", neighborhood="Balàfia")
    dani = await make_user(db_session, "dani")
    await make_user(db_session, "eva")  # never did anything
    await act(db_session, bernat, minutes_ago=60)
    await act(db_session, carla, minutes_ago=5)
    await act(db_session, carla, minutes_ago=600)  # counted once, by the latest
    await act(db_session, dani, minutes_ago=30 * 60)  # 30 hours ago
    await act(db_session, anna, minutes_ago=1)
    await make_follow(db_session, anna, carla)

    mine = {"anna", "bernat", "carla", "dani", "eva"}
    r = await client.get("/users/active?limit=50", headers=as_user(anna))
    assert r.status_code == 200
    assert set(r.json()) == {"items"}
    items = [u for u in r.json()["items"] if u["username"] in mine]
    assert [u["username"] for u in items] == ["carla", "bernat"]
    assert items[0]["is_following"] is True and items[0]["neighborhood"] == "Balàfia"
    assert items[1]["is_following"] is False

    r = await client.get("/users/active?hours=48&limit=50")  # anonymous: anna is included
    names = [u["username"] for u in r.json()["items"] if u["username"] in mine]
    assert names == ["anna", "carla", "bernat", "dani"]


async def test_active_users_limit(client, db_session):
    for i in range(3):
        await act(db_session, await make_user(db_session, f"actiu{i}"), minutes_ago=i)
    r = await client.get("/users/active?limit=2")
    assert len(r.json()["items"]) == 2


@pytest.mark.parametrize("query", ["hours=0", "hours=169", "limit=0", "limit=51"])
async def test_active_users_validation(client, query):
    assert (await client.get(f"/users/active?{query}")).status_code == 422


async def test_active_is_not_taken_for_a_username(client, db_session):
    """/users/active must not be caught by /users/{username}."""
    r = await client.get("/users/active")
    assert r.status_code == 200 and "items" in r.json()


# --- Comments: official and edited ---------------------------------------------------------


async def comment(client, report, headers, body="Ho he vist"):
    r = await client.post(f"/reports/{report.id}/comments", headers=headers, json={"body": body})
    assert r.status_code == 201, r.text
    return r.json()


async def test_new_comment_fields(client, db_session, anna, bernat, as_user):
    report = await make_report(db_session, anna)
    c = await comment(client, report, as_user(bernat))
    assert c["edited_at"] is None and c["is_official"] is False
    assert c["can_edit"] is True and c["can_delete"] is True


async def test_staff_comments_are_official(client, db_session, anna, bernat, as_user):
    report = await make_report(db_session, anna)
    official = await comment(client, report, as_user(bernat, MODERATOR), "Ho revisem")
    assert official["is_official"] is True
    items = (await client.get(f"/reports/{report.id}/comments")).json()["items"]
    assert [c["is_official"] for c in items] == [True]


async def test_can_edit_only_for_the_author(client, db_session, anna, bernat, as_user):
    report = await make_report(db_session, anna)
    await comment(client, report, as_user(bernat))
    url = f"/reports/{report.id}/comments"

    def flags(r):
        c = r.json()["items"][0]
        return c["can_edit"], c["can_delete"]

    assert flags(await client.get(url, headers=as_user(bernat))) == (True, True)
    # The report's author and moderators can delete it, but never edit it.
    assert flags(await client.get(url, headers=as_user(anna))) == (False, True)
    carla = await make_user(db_session, "carla")
    assert flags(await client.get(url, headers=as_user(carla, MODERATOR))) == (False, True)
    assert flags(await client.get(url, headers=as_user(carla))) == (False, False)
    assert flags(await client.get(url)) == (False, False)


async def test_edit_comment(client, db_session, anna, bernat, as_user):
    report = await make_report(db_session, anna)
    c = await comment(client, report, as_user(bernat), "Ho he vist ahi")
    url = f"/reports/{report.id}/comments/{c['id']}"

    r = await client.patch(url, headers=as_user(bernat), json={"body": "  Ho he vist ahir  "})
    assert r.status_code == 200, r.text
    edited = r.json()
    assert edited["body"] == "Ho he vist ahir"
    assert edited["edited_at"] is not None
    assert edited["id"] == c["id"] and edited["created_at"] == c["created_at"]
    assert edited["can_edit"] is True and edited["author"]["username"] == "bernat"

    listed = (await client.get(f"/reports/{report.id}/comments")).json()["items"][0]
    assert listed["body"] == "Ho he vist ahir" and listed["edited_at"] is not None


async def test_editing_keeps_official(client, db_session, anna, bernat, as_user):
    report = await make_report(db_session, anna)
    c = await comment(client, report, as_user(bernat, MODERATOR), "Ho mirem")
    r = await client.patch(
        f"/reports/{report.id}/comments/{c['id']}",
        headers=as_user(bernat, MODERATOR),
        json={"body": "Ho mirem demà"},
    )
    assert r.status_code == 200 and r.json()["is_official"] is True


async def test_only_the_author_can_edit(client, db_session, anna, bernat, as_user):
    report = await make_report(db_session, anna)
    c = await comment(client, report, as_user(bernat))
    url = f"/reports/{report.id}/comments/{c['id']}"
    for headers in (as_user(anna), as_user(anna, MODERATOR)):  # report author, moderator
        r = await client.patch(url, headers=headers, json={"body": "Canviat"})
        assert r.status_code == 403 and r.json()["detail"] == "not_allowed"
    assert (await client.patch(url, json={"body": "Canviat"})).status_code == 401
    listed = (await client.get(f"/reports/{report.id}/comments")).json()["items"][0]
    assert listed["body"] == "Ho he vist" and listed["edited_at"] is None


async def test_edit_comment_not_found(client, db_session, anna, bernat, as_user):
    report = await make_report(db_session, anna)
    other = await make_report(db_session, anna)
    c = await comment(client, other, as_user(bernat))
    body = {"body": "Canviat"}

    r = await client.patch(
        f"/reports/{report.id}/comments/{uuid.uuid4()}", headers=as_user(bernat), json=body
    )
    assert r.status_code == 404 and r.json()["detail"] == "comment_not_found"
    # A real comment, but on another report.
    r = await client.patch(
        f"/reports/{report.id}/comments/{c['id']}", headers=as_user(bernat), json=body
    )
    assert r.status_code == 404 and r.json()["detail"] == "comment_not_found"
    r = await client.patch(
        f"/reports/{uuid.uuid4()}/comments/{c['id']}", headers=as_user(bernat), json=body
    )
    assert r.status_code == 404 and r.json()["detail"] == "report_not_found"


@pytest.mark.parametrize("body", [{"body": "   "}, {"body": "x" * 2001}, {}, {"text": "hola"}])
async def test_edit_comment_validation(client, db_session, anna, bernat, as_user, body):
    report = await make_report(db_session, anna)
    c = await comment(client, report, as_user(bernat))
    r = await client.patch(
        f"/reports/{report.id}/comments/{c['id']}", headers=as_user(bernat), json=body
    )
    assert r.status_code == 422
