from httpx import ASGITransport, AsyncClient

from app.db.session import get_session
from app.main import app


class _Result:
    def __init__(self, names):
        self._names = names

    def scalars(self):
        return self

    def all(self):
        return self._names


class FakeSession:
    def __init__(self, names=None, fail=False):
        self.names = names or []
        self.fail = fail

    async def execute(self, *args, **kwargs):
        if self.fail:
            raise ConnectionError("database down")
        return _Result(self.names)


async def _call_health(session: FakeSession):
    app.dependency_overrides[get_session] = lambda: session
    try:
        async with AsyncClient(transport=ASGITransport(app=app), base_url="http://test") as client:
            return await client.get("/health")
    finally:
        app.dependency_overrides.clear()


async def test_health_ok_reports_extensions():
    response = await _call_health(FakeSession(names=["timescaledb"]))
    assert response.status_code == 200
    assert response.json() == {
        "status": "ok",
        "database": "ok",
        "extensions": {"postgis": False, "timescaledb": True},
    }


async def test_health_returns_503_when_database_is_down():
    response = await _call_health(FakeSession(fail=True))
    assert response.status_code == 503
    assert response.json()["database"] == "unreachable"
