"""Share posts, their likes, and the app's mixed feed (/posts, /users/{username}/posts)."""

import uuid

import pytest
from sqlalchemy import select

from app.models import Share, ShareLike
from tests.conftest import MODERATOR, bearer
from tests.factories import STATS_PAYLOAD, make_follow, make_report, make_share, make_user

WRAP_PAYLOAD = {
    "month": "2026-11-01",
    "stats": STATS_PAYLOAD,
    "points": 420,
    "kudos_received": 7,
    "longest_streak": 5,
    "top_category": "contenidorPle",
    "favourite_stop": "Rambla Ferran",
    "neighborhood": "Pardinyes",
    "top_percent": 12,
    "archetype": "Guardiana del barri",
    "archetype_description": "Sempre atenta als contenidors.",
}

# A neighbourhood name demo data never uses.
HOOD = "Barri de Proves"


def keys(body) -> list[tuple[str, str]]:
    """(type, id) of each item, to compare orderings."""
    return [(i["type"], i[i["type"]]["id"]) for i in body["items"]]


def key(obj) -> tuple[str, str]:
    return ("share" if isinstance(obj, Share) else "report", str(obj.id))


# --- Creating and deleting shares --------------------------------------------------------------


async def test_create_share(client, db_session, as_user):
    anna = await make_user(db_session, "anna", display_name="Anna", neighborhood="Pardinyes")
    r = await client.post(
        "/shares",
        headers=as_user(anna),
        json={"kind": "wrap", "text": "  El meu novembre!  ", "payload": WRAP_PAYLOAD},
    )
    assert r.status_code == 201, r.text
    share = r.json()
    assert set(share) == {
        "id",
        "kind",
        "text",
        "payload",
        "author",
        "like_count",
        "liked_by_me",
        "created_at",
    }
    assert share["kind"] == "wrap" and share["text"] == "El meu novembre!"
    assert share["payload"] == WRAP_PAYLOAD  # stored exactly as sent
    assert share["author"] == {
        "id": str(anna.id),
        "username": "anna",
        "display_name": "Anna",
        "avatar_url": None,
        "neighborhood": "Pardinyes",
    }
    assert share["like_count"] == 0 and share["liked_by_me"] is False


async def test_share_text_is_optional(client, anna, as_user):
    r = await client.post("/shares", headers=as_user(anna), json={"kind": "stats", "payload": {}})
    assert r.status_code == 201 and r.json()["text"] is None


@pytest.mark.parametrize(
    "body",
    [
        {"kind": "selfie", "payload": {}},
        {"kind": "stats"},
        {"kind": "stats", "payload": [1, 2]},
        {"kind": "stats", "payload": "text"},
        {"kind": "stats", "payload": {}, "text": "x" * 501},
        {"kind": "stats", "payload": {}, "extra": True},
    ],
)
async def test_share_validation(client, anna, as_user, body):
    assert (await client.post("/shares", headers=as_user(anna), json=body)).status_code == 422


async def test_share_payload_limit(client, anna, as_user):
    def body(size):
        return {"kind": "achievement", "payload": {"x": "a" * size}}

    # {"x":"…"} is 8 bytes plus the string.
    ok = await client.post("/shares", headers=as_user(anna), json=body(10 * 1024 - 8))
    assert ok.status_code == 201
    r = await client.post("/shares", headers=as_user(anna), json=body(10 * 1024 - 7))
    assert r.status_code == 422 and "payload_too_large" in r.text


async def test_create_share_needs_a_profile(client, make_token, new_sub):
    body = {"kind": "stats", "payload": {}}
    assert (await client.post("/shares", json=body)).status_code == 401
    r = await client.post("/shares", headers=bearer(make_token(new_sub)), json=body)
    assert r.status_code == 403 and r.json()["detail"] == "onboarding_required"


async def test_delete_share(client, db_session, anna, bernat, as_user):
    share = await make_share(db_session, anna)
    await client.post(f"/shares/{share.id}/like", headers=as_user(bernat))

    r = await client.delete(f"/shares/{share.id}", headers=as_user(bernat))
    assert r.status_code == 403 and r.json()["detail"] == "not_allowed"

    assert (await client.delete(f"/shares/{share.id}", headers=as_user(anna))).status_code == 204
    assert await db_session.scalar(select(Share.id).where(Share.id == share.id)) is None
    assert (
        await db_session.scalar(select(ShareLike.user_id).where(ShareLike.share_id == share.id))
        is None
    )

    r = await client.delete(f"/shares/{share.id}", headers=as_user(anna))
    assert r.status_code == 404 and r.json()["detail"] == "share_not_found"


async def test_staff_can_delete_any_share(client, db_session, anna, bernat, as_user):
    share = await make_share(db_session, anna)
    r = await client.delete(f"/shares/{share.id}", headers=as_user(bernat, MODERATOR))
    assert r.status_code == 204


async def test_delete_share_needs_a_token(client, db_session, anna):
    share = await make_share(db_session, anna)
    assert (await client.delete(f"/shares/{share.id}")).status_code == 401


# --- Likes on shares -------------------------------------------------------------------------


async def test_share_likes_are_idempotent(client, db_session, anna, bernat, as_user):
    share = await make_share(db_session, anna)
    url = f"/shares/{share.id}/like"
    for _ in range(3):
        r = await client.post(url, headers=as_user(bernat))
        assert r.status_code == 200 and r.json() == {"liked": True, "like_count": 1}
    for _ in range(2):
        r = await client.delete(url, headers=as_user(bernat))
        assert r.status_code == 200 and r.json() == {"liked": False, "like_count": 0}


async def test_share_likes_are_counted_and_shown(client, db_session, anna, bernat, as_user):
    share = await make_share(db_session, anna)
    await client.post(f"/shares/{share.id}/like", headers=as_user(bernat))
    r = await client.post(f"/shares/{share.id}/like", headers=as_user(anna))  # own post: fine
    assert r.json() == {"liked": True, "like_count": 2}

    async def as_seen_by(headers):
        body = (await client.get("/users/anna/posts", headers=headers)).json()
        return body["items"][0]["share"]

    seen = await as_seen_by(as_user(bernat))
    assert seen["like_count"] == 2 and seen["liked_by_me"] is True
    carla = await make_user(db_session, "carla")
    assert (await as_seen_by(as_user(carla)))["liked_by_me"] is False
    assert (await as_seen_by({}))["liked_by_me"] is False


async def test_share_like_errors(client, db_session, anna, as_user):
    r = await client.post(f"/shares/{uuid.uuid4()}/like", headers=as_user(anna))
    assert r.status_code == 404 and r.json()["detail"] == "share_not_found"
    r = await client.delete(f"/shares/{uuid.uuid4()}/like", headers=as_user(anna))
    assert r.status_code == 404
    share = await make_share(db_session, anna)
    assert (await client.post(f"/shares/{share.id}/like")).status_code == 401


# --- /posts ----------------------------------------------------------------------------------


async def test_explore_mixes_reports_and_shares_newest_first(client, db_session, anna, bernat):
    r1 = await make_report(db_session, anna, minutes=10)
    s1 = await make_share(db_session, bernat, minutes=20, kind="wrap", payload=WRAP_PAYLOAD)
    r2 = await make_report(db_session, bernat, minutes=30)
    s2 = await make_share(db_session, anna, minutes=40, text="Mira!")

    r = await client.get("/posts")  # explore is the default, and public
    assert r.status_code == 200
    body = r.json()
    assert keys(body)[:4] == [key(s2), key(r2), key(s1), key(r1)]
    share = body["items"][0]
    assert share["share"]["text"] == "Mira!" and share["share"]["payload"] == STATS_PAYLOAD
    report = body["items"][1]
    assert report["report"]["author"]["username"] == "bernat"
    assert report["report"]["updates"] == []
    assert set(share) == {"type", "share"} and set(report) == {"type", "report"}

    assert keys((await client.get("/posts?scope=explore")).json())[:4] == keys(body)[:4]


async def test_posts_cursor_pagination(client, db_session, anna):
    """Pages follow on exactly, across both kinds, including equal timestamps."""
    made = []
    for i in range(7):
        made.append(await make_report(db_session, anna, minutes=i))
        made.append(await make_share(db_session, anna, minutes=i))  # same time as the report
    expected = sorted(made, key=lambda o: (o.created_at, o.id), reverse=True)

    seen, cursor, pages = [], None, 0
    while True:
        url = "/users/anna/posts?limit=3" + (f"&cursor={cursor}" if cursor else "")
        body = (await client.get(url)).json()
        assert len(body["items"]) <= 3
        seen += keys(body)
        pages += 1
        cursor = body["next_cursor"]
        if cursor is None:
            break
    assert seen == [key(o) for o in expected]
    assert pages == 5  # 14 items, 3 per page


async def test_posts_invalid_cursor_and_scope(client, anna):
    r = await client.get("/posts?cursor=nonsense")
    assert r.status_code == 400 and r.json()["detail"] == "invalid_cursor"
    assert (await client.get("/posts?scope=everyone")).status_code == 422
    assert (await client.get("/posts?limit=51")).status_code == 422


async def test_following_scope(client, db_session, anna, bernat, as_user):
    carla = await make_user(db_session, "carla")
    await make_follow(db_session, anna, bernat)
    mine = await make_share(db_session, anna, minutes=1)
    followed_report = await make_report(db_session, bernat, minutes=2)
    followed_share = await make_share(db_session, bernat, minutes=3)
    await make_report(db_session, carla, minutes=4)  # not followed
    await make_share(db_session, carla, minutes=5)

    r = await client.get("/posts?scope=following", headers=as_user(anna))
    assert r.status_code == 200
    assert keys(r.json()) == [key(followed_share), key(followed_report), key(mine)]


async def test_following_scope_needs_a_profile(client, make_token, new_sub):
    r = await client.get("/posts?scope=following")
    assert r.status_code == 401 and r.json()["detail"] == "not_authenticated"
    r = await client.get("/posts?scope=following", headers=bearer(make_token(new_sub)))
    assert r.status_code == 403 and r.json()["detail"] == "onboarding_required"


async def test_neighborhood_scope(client, db_session, as_user):
    local = await make_user(db_session, "veina", neighborhood=HOOD)
    outsider = await make_user(db_session, "foraster", neighborhood="Cappont")
    # Reports count by where they are; shares by where their author lives.
    here_by_outsider = await make_report(db_session, outsider, minutes=1, neighborhood=HOOD)
    await make_report(db_session, local, minutes=2, neighborhood="Cappont")
    local_share = await make_share(db_session, local, minutes=3)
    await make_share(db_session, outsider, minutes=4)
    expected = [key(local_share), key(here_by_outsider)]

    r = await client.get(f"/posts?scope=neighborhood&neighborhood={HOOD}")
    assert r.status_code == 200 and keys(r.json()) == expected
    # Defaults to yours.
    r = await client.get("/posts?scope=neighborhood", headers=as_user(local))
    assert keys(r.json()) == expected
    # An explicit one wins over yours.
    r = await client.get("/posts?scope=neighborhood&neighborhood=Cappont", headers=as_user(local))
    assert key(here_by_outsider) not in keys(r.json())


async def test_neighborhood_scope_needs_a_neighborhood(client, anna, as_user):
    for headers in ({}, as_user(anna)):  # anonymous, and a user without one
        r = await client.get("/posts?scope=neighborhood", headers=headers)
        assert r.status_code == 422 and r.json()["detail"] == "neighborhood_required"
    r = await client.get("/posts?scope=neighborhood&neighborhood=%20%20")
    assert r.status_code == 422 and r.json()["detail"] == "neighborhood_required"


async def test_posts_show_my_vote_and_like(client, db_session, anna, bernat, as_user):
    report = await make_report(db_session, anna, minutes=2)
    share = await make_share(db_session, anna, minutes=1)
    await client.put(
        f"/reports/{report.id}/vote", headers=as_user(bernat), json={"vote": "support"}
    )
    await client.post(f"/shares/{share.id}/like", headers=as_user(bernat))

    items = (await client.get("/users/anna/posts", headers=as_user(bernat))).json()["items"]
    assert items[0]["report"]["my_vote"] == "support" and items[0]["report"]["liked_by_me"]
    assert items[1]["share"]["liked_by_me"] is True and items[1]["share"]["like_count"] == 1


# --- /users/{username}/posts -----------------------------------------------------------------


async def test_user_posts_only_theirs(client, db_session, anna, bernat):
    report = await make_report(db_session, anna, minutes=1)
    share = await make_share(db_session, anna, minutes=2)
    await make_report(db_session, bernat, minutes=3)
    await make_share(db_session, bernat, minutes=4)

    r = await client.get("/users/Anna/posts")
    assert r.status_code == 200 and keys(r.json()) == [key(share), key(report)]
    assert r.json()["next_cursor"] is None


async def test_user_posts_unknown_user(client):
    r = await client.get("/users/nobody_here/posts")
    assert r.status_code == 404 and r.json()["detail"] == "user_not_found"
