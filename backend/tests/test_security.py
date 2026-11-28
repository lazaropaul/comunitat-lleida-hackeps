"""The token checks and auth dependencies. No database needed."""

from typing import Annotated

import jwt
import pytest
from fastapi import Depends, FastAPI
from httpx import ASGITransport, AsyncClient

from app.api.deps import get_claims, get_optional_claims, get_verifier, require_permission
from app.core.config import get_settings
from app.core.permissions import Permission
from app.core.security import (
    Auth0TokenVerifier,
    AuthUnavailableError,
    InvalidTokenError,
    TokenClaims,
)
from tests.conftest import TEST_KID, FakeJWKSClient, bearer

# --- Auth0TokenVerifier ------------------------------------------------------------------


async def test_valid_token(verifier, make_token):
    claims = await verifier.verify(
        make_token("google-oauth2|123", permissions=["reports:moderate"])
    )
    assert claims.sub == "google-oauth2|123"
    assert claims.permissions == {"reports:moderate"}


async def test_permissions_fall_back_to_scope(verifier, make_token):
    claims = await verifier.verify(make_token(scope="openid reports:moderate"))
    assert claims.has_permission("reports:moderate")


async def test_no_permissions_claim_means_none(verifier, make_token):
    assert (await verifier.verify(make_token())).permissions == frozenset()


@pytest.mark.parametrize(
    ("label", "overrides"),
    [
        ("expired", {"expires_in": -120}),
        ("wrong audience", {"aud": "https://some-other-api"}),
        ("wrong issuer", {"iss": "https://evil.example.com/"}),
        ("no subject", {"sub": None}),
        ("empty subject", {"sub": ""}),
        ("no expiry", {"exp": None}),
        ("unknown kid", {"kid": "rotated-away"}),
        ("no kid", {"kid": None}),
    ],
)
async def test_rejected_tokens(verifier, make_token, label, overrides):
    with pytest.raises(InvalidTokenError):
        await verifier.verify(make_token(**overrides))


async def test_rejects_token_signed_with_another_key(verifier, make_token, other_private_key):
    with pytest.raises(InvalidTokenError):
        await verifier.verify(make_token(key=other_private_key))


async def test_rejects_hs256_signed_with_public_key(verifier, make_token, jwks):
    """Algorithm confusion: an HS256 token "signed" with the public key must not pass."""
    secret = jwks["keys"][0]["n"].encode()
    with pytest.raises(InvalidTokenError):
        await verifier.verify(make_token(key=secret, algorithm="HS256"))


async def test_rejects_alg_none(verifier, make_token):
    """An unsigned token (alg "none") carrying valid-looking claims must not pass."""
    claims = jwt.decode(make_token(), options={"verify_signature": False})
    unsigned = jwt.encode(claims, None, algorithm="none", headers={"kid": TEST_KID})
    with pytest.raises(InvalidTokenError):
        await verifier.verify(unsigned)


@pytest.mark.parametrize("garbage", ["", "not-a-jwt", "a.b.c", "Bearer xyz"])
async def test_rejects_malformed(verifier, garbage):
    with pytest.raises(InvalidTokenError):
        await verifier.verify(garbage)


async def test_clock_leeway_accepts_just_expired(verifier, make_token):
    claims = await verifier.verify(make_token(expires_in=-10))
    assert claims.sub == "auth0|test-user"


async def test_auth0_unreachable_is_not_an_invalid_token(make_token):
    settings = get_settings()
    down = Auth0TokenVerifier(
        issuer=settings.auth0_issuer,
        audience=settings.auth0_audience,
        key_source=FakeJWKSClient(None, fail=True),
    )
    with pytest.raises(AuthUnavailableError):
        await down.verify(make_token())


def test_settings_accept_domain_with_scheme():
    from app.core.config import Settings

    s = Settings(
        database_url="postgresql+asyncpg://u:p@h/d",
        auth0_domain="https://t.eu.auth0.com/",
        auth0_audience="x",
    )
    assert s.auth0_domain == "t.eu.auth0.com"
    assert s.auth0_issuer == "https://t.eu.auth0.com/"
    assert s.auth0_jwks_url == "https://t.eu.auth0.com/.well-known/jwks.json"


# --- Dependencies, through a tiny app -----------------------------------------------------

probe = FastAPI()


@probe.get("/private")
async def private(claims: Annotated[TokenClaims, Depends(get_claims)]):
    return {"sub": claims.sub}


@probe.get("/public")
async def public(claims: Annotated[TokenClaims | None, Depends(get_optional_claims)]):
    return {"sub": claims.sub if claims else None}


@probe.get("/moderate", dependencies=[Depends(require_permission(Permission.REPORTS_MODERATE))])
async def moderate():
    return {"ok": True}


@pytest.fixture
async def probe_client(verifier):
    probe.dependency_overrides[get_verifier] = lambda: verifier
    async with AsyncClient(transport=ASGITransport(app=probe), base_url="http://test") as c:
        yield c
    probe.dependency_overrides.clear()


async def test_private_without_token_is_401_with_header(probe_client):
    r = await probe_client.get("/private")
    assert r.status_code == 401
    assert r.headers["www-authenticate"] == 'Bearer error="invalid_token"'


async def test_private_with_bad_token_is_401(probe_client, make_token):
    r = await probe_client.get("/private", headers=bearer(make_token(expires_in=-3600)))
    assert r.status_code == 401
    assert r.json()["detail"] == "invalid_token"


async def test_private_with_valid_token(probe_client, make_token):
    r = await probe_client.get("/private", headers=bearer(make_token("auth0|abc")))
    assert r.json() == {"sub": "auth0|abc"}


async def test_public_is_anonymous_without_token(probe_client):
    r = await probe_client.get("/public")
    assert r.status_code == 200 and r.json() == {"sub": None}


async def test_public_with_invalid_token_is_still_401(probe_client, make_token):
    r = await probe_client.get("/public", headers=bearer(make_token(aud="https://other")))
    assert r.status_code == 401


async def test_permission_missing_is_403(probe_client, make_token):
    r = await probe_client.get("/moderate", headers=bearer(make_token()))
    assert r.status_code == 403
    assert r.json()["detail"] == "missing_permission:reports:moderate"


async def test_permission_present(probe_client, make_token):
    token = make_token(permissions=["reports:moderate"])
    r = await probe_client.get("/moderate", headers=bearer(token))
    assert r.status_code == 200


async def test_auth0_down_is_503(make_token):
    settings = get_settings()
    down = Auth0TokenVerifier(
        issuer=settings.auth0_issuer,
        audience=settings.auth0_audience,
        key_source=FakeJWKSClient(None, fail=True),
    )
    probe.dependency_overrides[get_verifier] = lambda: down
    try:
        async with AsyncClient(transport=ASGITransport(app=probe), base_url="http://test") as c:
            r = await c.get("/private", headers=bearer(make_token()))
    finally:
        probe.dependency_overrides.clear()
    assert r.status_code == 503
