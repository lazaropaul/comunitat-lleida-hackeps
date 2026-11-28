"""GET/PUT /me against the real database (each test rolled back)."""

from fastapi import FastAPI
from httpx import ASGITransport, AsyncClient

from app.api.deps import CurrentUserDep, get_verifier
from app.api.routes import me
from app.db.session import get_session
from tests.conftest import bearer


async def test_new_user_needs_onboarding(client, make_token, new_sub):
    r = await client.get("/me", headers=bearer(make_token(new_sub)))
    assert r.status_code == 200
    assert r.json() == {"needs_onboarding": True, "user": None, "permissions": []}


async def test_me_requires_token(client):
    assert (await client.get("/me")).status_code == 401


async def test_onboarding_creates_profile(client, make_token, new_sub):
    token = make_token(new_sub, permissions=["reports:moderate"])
    r = await client.put(
        "/me", headers=bearer(token), json={"username": "  Anna.Lleida ", "display_name": "Anna"}
    )
    assert r.status_code == 200, r.text
    body = r.json()
    assert body["needs_onboarding"] is False
    assert body["user"]["username"] == "anna.lleida"  # trimmed and lowercased
    assert body["user"]["display_name"] == "Anna"
    assert body["permissions"] == ["reports:moderate"]

    again = await client.get("/me", headers=bearer(token))
    assert again.json()["user"]["id"] == body["user"]["id"]


async def test_onboarding_requires_username(client, make_token, new_sub):
    r = await client.put("/me", headers=bearer(make_token(new_sub)), json={"bio": "hola"})
    assert r.status_code == 422
    assert r.json()["detail"] == "username_required"


async def test_update_changes_only_sent_fields(client, make_token, new_sub):
    token = make_token(new_sub)
    await client.put("/me", headers=bearer(token), json={"username": "bernat", "bio": "Lleida!"})

    r = await client.put("/me", headers=bearer(token), json={"display_name": "Bernat"})
    user = r.json()["user"]
    assert user["username"] == "bernat" and user["bio"] == "Lleida!"
    assert user["display_name"] == "Bernat"

    r = await client.put("/me", headers=bearer(token), json={"bio": None})
    assert r.json()["user"]["bio"] is None


async def test_username_cannot_be_cleared(client, make_token, new_sub):
    token = make_token(new_sub)
    await client.put("/me", headers=bearer(token), json={"username": "carla"})
    r = await client.put("/me", headers=bearer(token), json={"username": None})
    assert r.status_code == 422


async def test_username_taken_is_409(client, make_token, new_sub):
    await client.put("/me", headers=bearer(make_token(new_sub)), json={"username": "dolors"})
    r = await client.put(
        "/me", headers=bearer(make_token(new_sub + "-other")), json={"username": "Dolors"}
    )
    assert r.status_code == 409
    assert r.json()["detail"] == "username_taken"


async def test_user_can_keep_own_username(client, make_token, new_sub):
    token = make_token(new_sub)
    await client.put("/me", headers=bearer(token), json={"username": "eloi"})
    r = await client.put("/me", headers=bearer(token), json={"username": "eloi", "bio": "x"})
    assert r.status_code == 200


async def test_invalid_fields_are_422(client, make_token, new_sub):
    token = make_token(new_sub)
    for body in (
        {"username": "ab"},  # too short
        {"username": "no spaces"},
        {"username": "x" * 31},
        {"username": "emoji😀"},
        {"username": "ferran", "avatar_url": "not a url"},
        {"username": "ferran", "bio": "x" * 501},
        {"username": "ferran", "is_admin": True},  # unknown fields are rejected
    ):
        r = await client.put("/me", headers=bearer(token), json=body)
        assert r.status_code == 422, body


async def test_current_user_dependency_requires_profile(db_session, verifier, make_token, new_sub):
    """Routes using get_current_user give 403 onboarding_required until PUT /me is done."""
    probe = FastAPI()
    probe.include_router(me.router)

    @probe.get("/needs-profile")
    async def needs_profile(user: CurrentUserDep):
        return {"username": user.username}

    probe.dependency_overrides[get_session] = lambda: db_session
    probe.dependency_overrides[get_verifier] = lambda: verifier
    token = make_token(new_sub)

    async with AsyncClient(transport=ASGITransport(app=probe), base_url="http://test") as c:
        r = await c.get("/needs-profile", headers=bearer(token))
        assert r.status_code == 403 and r.json()["detail"] == "onboarding_required"

        await c.put("/me", headers=bearer(token), json={"username": "gemma"})
        r = await c.get("/needs-profile", headers=bearer(token))
        assert r.status_code == 200 and r.json() == {"username": "gemma"}
