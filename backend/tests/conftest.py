import os
import time
import uuid
from pathlib import Path

# --- Environment, set before the app is imported ----------------------------------------
# Fixed fake Auth0 values, so tests never depend on (or call) a real tenant.
os.environ["AUTH0_DOMAIN"] = "test-tenant.eu.auth0.com"
os.environ["AUTH0_AUDIENCE"] = "https://api.test.comunitat-lleida"
# Photos in the database (the default), whatever backend/.env says: the app below is
# built with the /media route that reads them. tests/test_media.py also covers "local".
os.environ["MEDIA_STORAGE"] = "database"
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

from app.api.deps import get_verifier  # noqa: E402
from app.core.config import get_settings  # noqa: E402
from app.core.security import Auth0TokenVerifier  # noqa: E402
from app.db.session import get_session  # noqa: E402
from app.main import app  # noqa: E402
from app.services.ai import get_ai_client  # noqa: E402
from app.services.storage import DatabasePhotoStorage, LocalPhotoStorage  # noqa: E402
from app.services.transcription import get_transcriber  # noqa: E402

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
@pytest.fixture(scope="session")
async def db_engine():
    """One pool for the whole run: opening a TLS connection to the cloud is the slow part."""
    engine = create_async_engine(get_settings().database_url, pool_size=2, max_overflow=2)
    yield engine
    await engine.dispose()


@pytest.fixture
async def db_session(db_engine):
    try:
        conn = await db_engine.connect()
    except Exception as exc:  # noqa: BLE001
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


@pytest.fixture
def storage(db_session) -> DatabasePhotoStorage:
    """The photo storage the routes use: media_files, in the test's rolled-back session."""
    return DatabasePhotoStorage(db_session)


@pytest.fixture
def local_storage(tmp_path) -> LocalPhotoStorage:
    """Photo storage in a temporary folder, deleted after the test."""
    return LocalPhotoStorage(tmp_path / "media")


@pytest.fixture
async def client(db_session, verifier):
    # The real get_storage runs, so with MEDIA_STORAGE=database it writes in db_session.
    app.dependency_overrides[get_session] = lambda: db_session
    app.dependency_overrides[get_verifier] = lambda: verifier
    # Never the real Claude API, even with ANTHROPIC_API_KEY set: no key unless a test
    # installs a fake (tests/ai/conftest.py).
    app.dependency_overrides[get_ai_client] = lambda: None
    # Never the real Gemini either: tests that need it install a fake transcriber.
    app.dependency_overrides[get_transcriber] = lambda: None
    try:
        async with AsyncClient(transport=ASGITransport(app=app), base_url="http://test") as c:
            yield c
    finally:
        app.dependency_overrides.clear()


@pytest.fixture
def claude(client):
    """A fake Claude API as the app's client (tests/fake_claude.py). Never the real one."""
    from tests.fake_claude import FakeClaude, restore_key

    fake = FakeClaude()
    restore_key(fake)
    return fake


def bearer(token: str) -> dict[str, str]:
    return {"Authorization": f"Bearer {token}"}


# --- Common test users ---------------------------------------------------------------------
MODERATOR = ["reports:moderate"]


@pytest.fixture
async def anna(db_session):
    from tests.factories import make_user

    return await make_user(db_session, "anna", display_name="Anna")


@pytest.fixture
async def bernat(db_session):
    from tests.factories import make_user

    return await make_user(db_session, "bernat")


@pytest.fixture
def as_user(make_token):
    """Auth headers for a user: `as_user(anna)` or `as_user(anna, MODERATOR)`."""

    def _headers(user, permissions=None):
        return bearer(make_token(user.auth0_sub, permissions=permissions))

    return _headers
