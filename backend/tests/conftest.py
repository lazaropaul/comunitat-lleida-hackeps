import os
import time
import uuid
from pathlib import Path

# --- Environment, set before the app is imported ----------------------------------------
# Fixed fake Auth0 values, so tests never depend on (or call) a real tenant.
os.environ["AUTH0_DOMAIN"] = "test-tenant.eu.auth0.com"
os.environ["AUTH0_AUDIENCE"] = "https://api.test.comunitat-lleida"
# The database tests use DATABASE_URL from backend/.env (Tiger) when it exists.
# Without one, they are skipped and only the tests that need no database run.
if "DATABASE_URL" not in os.environ and not (Path(__file__).parents[1] / ".env").exists():
    os.environ["DATABASE_URL"] = "postgresql+asyncpg://test:test@127.0.0.1:1/none"

import jwt  # noqa: E402
import pytest  # noqa: E402
from cryptography.hazmat.primitives.asymmetric import rsa  # noqa: E402
from httpx import ASGITransport, AsyncClient  # noqa: E402
from jwt import PyJWKClient, PyJWKClientConnectionError  # noqa: E402
from sqlalchemy.ext.asyncio import AsyncSession, create_async_engine  # noqa: E402
from sqlalchemy.pool import NullPool  # noqa: E402

from app.api.deps import get_verifier  # noqa: E402
from app.core.config import get_settings  # noqa: E402
from app.core.security import Auth0TokenVerifier  # noqa: E402
from app.db.session import get_session  # noqa: E402
from app.main import app  # noqa: E402

TEST_KID = "test-key-1"


# --- A fake Auth0: our own RSA key and JWKS ----------------------------------------------
@pytest.fixture(scope="session")
def rsa_private_key():
    return rsa.generate_private_key(public_exponent=65537, key_size=2048)


@pytest.fixture(scope="session")
def other_private_key():
    """A key Auth0 doesn't publish, standing in for a forged token."""
    return rsa.generate_private_key(public_exponent=65537, key_size=2048)


@pytest.fixture(scope="session")
def jwks(rsa_private_key):
    jwk = jwt.algorithms.RSAAlgorithm.to_jwk(rsa_private_key.public_key(), as_dict=True)
    return {"keys": [{**jwk, "kid": TEST_KID, "use": "sig", "alg": "RS256"}]}


class FakeJWKSClient(PyJWKClient):
    """The real PyJWKClient (kid lookup, key parsing) with the HTTP download replaced."""

    def __init__(self, jwks: dict | None, *, fail: bool = False):
        super().__init__("https://test-tenant.eu.auth0.com/.well-known/jwks.json")
        self._jwks = jwks
        self._fail = fail

    def fetch_data(self):
        if self._fail:
            raise PyJWKClientConnectionError("network down")
        return self._jwks


@pytest.fixture
def verifier(jwks) -> Auth0TokenVerifier:
    settings = get_settings()
    return Auth0TokenVerifier(
        issuer=settings.auth0_issuer,
        audience=settings.auth0_audience,
        key_source=FakeJWKSClient(jwks),
    )


@pytest.fixture
def make_token(rsa_private_key):
    """Build a signed access token. Override any claim, or pass None to drop it."""
    settings = get_settings()

    def _make(
        sub: str | None = "auth0|test-user",
        *,
        permissions: list[str] | None = None,
        expires_in: int = 3600,
        key=None,
        kid: str | None = TEST_KID,
        algorithm: str = "RS256",
        **claims,
    ) -> str:
        now = int(time.time())
        payload = {
            "iss": settings.auth0_issuer,
            "aud": settings.auth0_audience,
            "sub": sub,
            "iat": now,
            "exp": now + expires_in,
            **claims,
        }
        if permissions is not None:
            payload["permissions"] = permissions
        payload = {k: v for k, v in payload.items() if v is not None}
        headers = {"kid": kid} if kid else {}
        return jwt.encode(
            payload, key or rsa_private_key, algorithm=algorithm, headers=headers or None
        )

    return _make


@pytest.fixture
def new_sub() -> str:
    return f"auth0|test-{uuid.uuid4().hex}"


# --- Database: real Tiger connection, every test rolled back -----------------------------
@pytest.fixture
async def db_session():
    engine = create_async_engine(get_settings().database_url, poolclass=NullPool)
    try:
        conn = await engine.connect()
    except Exception as exc:  # noqa: BLE001
        await engine.dispose()
        pytest.skip(f"database not reachable: {exc.__class__.__name__}")
    trans = await conn.begin()
    # The route's commit() releases a SAVEPOINT; the outer transaction is rolled back below.
    session = AsyncSession(
        bind=conn, join_transaction_mode="create_savepoint", expire_on_commit=False
    )
    try:
        yield session
    finally:
        await session.close()
        await trans.rollback()
        await conn.close()
        await engine.dispose()


@pytest.fixture
async def client(db_session, verifier):
    app.dependency_overrides[get_session] = lambda: db_session
    app.dependency_overrides[get_verifier] = lambda: verifier
    try:
        async with AsyncClient(transport=ASGITransport(app=app), base_url="http://test") as c:
            yield c
    finally:
        app.dependency_overrides.clear()


def bearer(token: str) -> dict[str, str]:
    return {"Authorization": f"Bearer {token}"}
