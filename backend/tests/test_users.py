"""Public profiles and follower/following lists, against the real database."""

import pytest

from tests.conftest import bearer
from tests.factories import make_follow, make_like, make_report, make_user


async def _all_pages(client, url, *, limit, headers=None) -> list[dict]:
    """Follow next_cursor until the end, and return every item."""
    items, cursor = [], None
    for _ in range(50):
        params = {"limit": limit} | ({"cursor": cursor} if cursor else {})
        r = await client.get(url, params=params, headers=headers)
        assert r.status_code == 200, r.text
        body = r.json()
        assert len(body["items"]) <= limit
        items += body["items"]
        cursor = body["next_cursor"]
        if cursor is None:
            return items
    pytest.fail("pagination never ended")


# --- GET /users/{username} -----------------------------------------------------------------


async def test_unknown_user_is_404(client):
    r = await client.get("/users/nobody_here")
    assert r.status_code == 404 and r.json()["detail"] == "user_not_found"


async def test_profile_anonymous(client, db_session):
    anna = await make_user(db_session, "anna", display_name="Anna", bio="Lleida!")
    bernat = await make_user(db_session, "bernat")
    await make_report(db_session, anna)
    await make_report(db_session, anna, minutes=1)
    await make_follow(db_session, bernat, anna)

    r = await client.get("/users/anna")
    assert r.status_code == 200
    body = r.json()
    assert body["username"] == "anna" and body["display_name"] == "Anna"
    assert (body["report_count"], body["follower_count"], body["following_count"]) == (2, 1, 0)
    assert body["is_me"] is False and body["is_following"] is False
    assert body["follows_you"] is False
    assert "auth0_sub" not in body  # never leak the Auth0 id


async def test_username_lookup_ignores_case(client, db_session):
    await make_user(db_session, "carla")
    assert (await client.get("/users/Carla")).status_code == 200


async def test_profile_relationship_flags(client, db_session, make_token):
    anna = await make_user(db_session, "anna")
    bernat = await make_user(db_session, "bernat")
    await make_follow(db_session, bernat, anna)  # bernat → anna only

    as_bernat = bearer(make_token(bernat.auth0_sub))
    body = (await client.get("/users/anna", headers=as_bernat)).json()
    assert body["is_following"] is True and body["follows_you"] is False

    as_anna = bearer(make_token(anna.auth0_sub))
    body = (await client.get("/users/bernat", headers=as_anna)).json()
    assert body["is_following"] is False and body["follows_you"] is True

    body = (await client.get("/users/anna", headers=as_anna)).json()
    assert body["is_me"] is True


async def test_logged_in_without_profile_acts_anonymous(client, db_session, make_token, new_sub):
    await make_user(db_session, "anna")
    r = await client.get("/users/anna", headers=bearer(make_token(new_sub)))
    assert r.status_code == 200 and r.json()["is_following"] is False


async def test_invalid_token_on_public_route_is_401(client, db_session, make_token):
    await make_user(db_session, "anna")
    r = await client.get("/users/anna", headers=bearer(make_token(expires_in=-3600)))
    assert r.status_code == 401


# --- GET /users/{username}/reports ----------------------------------------------------------


async def test_reports_newest_first_with_summary_fields(client, db_session, make_token):
    anna = await make_user(db_session, "anna", display_name="Anna")
    other = await make_user(db_session, "bernat")
    old = await make_report(db_session, anna, minutes=0, title="Vell")
    new = await make_report(
        db_session,
        anna,
        minutes=5,
        title="Nou",
        category="potholes",
        lat=41.6189,
        lng=0.6262,
        photos=["https://img/1.jpg", "https://img/2.jpg"],
    )
    await make_report(db_session, other, minutes=10)  # not anna's
    await make_like(db_session, other, new)

    r = await client.get("/users/anna/reports", headers=bearer(make_token(other.auth0_sub)))
    assert r.status_code == 200
    items = r.json()["items"]
    assert [i["id"] for i in items] == [str(new.id), str(old.id)]

    first = items[0]
    assert first["title"] == "Nou" and first["category"] == "potholes"
    assert first["status"] == "open"
    assert first["latitude"] == pytest.approx(41.6189) and first["longitude"] == pytest.approx(
        0.6262
    )
    assert first["cover_photo_url"] == "https://img/1.jpg"  # lowest position
    assert first["like_count"] == 1 and first["liked_by_me"] is True
    assert first["author"] == {
        "id": str(anna.id),
        "username": "anna",
        "display_name": "Anna",
        "avatar_url": None,
        "neighborhood": None,
    }
    assert first["updates"] == []
    assert items[1]["cover_photo_url"] is None and items[1]["liked_by_me"] is False


async def test_reports_liked_by_me_false_when_anonymous(client, db_session):
    anna = await make_user(db_session, "anna")
    bernat = await make_user(db_session, "bernat")
    report = await make_report(db_session, anna)
    await make_like(db_session, bernat, report)

    items = (await client.get("/users/anna/reports")).json()["items"]
    assert items[0]["liked_by_me"] is False and items[0]["like_count"] == 1


async def test_reports_pagination_covers_everything_once(client, db_session):
    anna = await make_user(db_session, "anna")
    created = [await make_report(db_session, anna, minutes=m) for m in range(7)]
    # Two reports with the same timestamp: the id breaks the tie, so neither is lost.
    created.append(await make_report(db_session, anna, minutes=3))

    items = await _all_pages(client, "/users/anna/reports", limit=3)
    assert len(items) == 8
    assert {i["id"] for i in items} == {str(r.id) for r in created}
    timestamps = [i["created_at"] for i in items]
    assert timestamps == sorted(timestamps, reverse=True)


async def test_reports_empty(client, db_session):
    await make_user(db_session, "anna")
    assert (await client.get("/users/anna/reports")).json() == {"items": [], "next_cursor": None}


@pytest.mark.parametrize("cursor", ["garbage", "e30", "WyJub3QtYS1kYXRlIiwgIngiXQ"])
async def test_invalid_cursor_is_400(client, db_session, cursor):
    await make_user(db_session, "anna")
    r = await client.get("/users/anna/reports", params={"cursor": cursor})
    assert r.status_code == 400 and r.json()["detail"] == "invalid_cursor"


@pytest.mark.parametrize("limit", [0, 51, -1])
async def test_limit_out_of_range_is_422(client, db_session, limit):
    await make_user(db_session, "anna")
    r = await client.get("/users/anna/reports", params={"limit": limit})
    assert r.status_code == 422


# --- GET /users/{username}/followers and /following -----------------------------------------


async def test_followers_and_following(client, db_session, make_token):
    anna = await make_user(db_session, "anna")
    bernat = await make_user(db_session, "bernat")
    carla = await make_user(db_session, "carla")
    await make_follow(db_session, bernat, anna, minutes=1)
    await make_follow(db_session, carla, anna, minutes=2)
    await make_follow(db_session, anna, carla, minutes=3)
    await make_follow(db_session, bernat, carla, minutes=4)  # viewer bernat follows carla

    as_bernat = bearer(make_token(bernat.auth0_sub))

    followers = (await client.get("/users/anna/followers", headers=as_bernat)).json()["items"]
    assert [u["username"] for u in followers] == ["carla", "bernat"]  # newest first
    assert {u["username"]: u["is_following"] for u in followers} == {
        "carla": True,  # bernat follows carla
        "bernat": False,  # himself
    }

    following = (await client.get("/users/anna/following")).json()["items"]
    assert [u["username"] for u in following] == ["carla"]
    assert following[0]["is_following"] is False  # anonymous


async def test_followers_pagination(client, db_session):
    anna = await make_user(db_session, "anna")
    fans = [await make_user(db_session, f"fan{i}") for i in range(5)]
    for i, fan in enumerate(fans):
        await make_follow(db_session, fan, anna, minutes=i)

    items = await _all_pages(client, "/users/anna/followers", limit=2)
    assert [u["username"] for u in items] == ["fan4", "fan3", "fan2", "fan1", "fan0"]


async def test_followers_of_unknown_user_is_404(client):
    assert (await client.get("/users/nobody_here/followers")).status_code == 404
