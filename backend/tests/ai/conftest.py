from datetime import datetime

import pytest


@pytest.fixture
def clock_at(monkeypatch):
    """`clock_at(moment)` freezes app time there."""
    from app.core import clock

    def _set(moment: datetime) -> datetime:
        monkeypatch.setattr(clock, "utcnow", lambda: moment)
        return moment

    return _set
