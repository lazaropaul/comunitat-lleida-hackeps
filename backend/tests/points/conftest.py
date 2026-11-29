"""Fixtures for the points tests: a repeatable engine, a frozen clock, and ledger helpers.

The clock is frozen far in the future (like tests/factories.BASE_TIME), so demo data in
the database never shows up in a window, and everything written is newer than any
points_daily refresh: rankings then read it through real-time aggregation, which also
sees this test's uncommitted rows.
"""

import uuid
from datetime import date, datetime, timedelta

import pytest

from app.core import clock
from app.models import CivicAction
from app.models.enums import CivicActionType as A
from app.services import points
from app.services.points_engine import (
    BASE_POINTS,
    CHALLENGES,
    PointsEngine,
    challenge_for,
    madrid_midnight,
)
from app.services.qr import make_code

FIRST_DAY = date(2099, 1, 1)


class FixedRandom:
    """Returns the given numbers in order, then `then` forever."""

    def __init__(self, *values: float, then: float = 0.99):
        self.values = list(values)
        self.then = then

    def random(self) -> float:
        return self.values.pop(0) if self.values else self.then


def a_day_with(action: A, after: date = FIRST_DAY) -> date:
    """The first day from `after` whose daily challenge is this action."""
    day = after
    while challenge_for(day).action != action:
        day += timedelta(days=1)
    return day


def at_noon(day: date) -> datetime:
    return madrid_midnight(day) + timedelta(hours=12)


# Most tests run on a day whose challenge is share_stats, so no other action gets a
# challenge bonus by surprise.
QUIET_DAY = a_day_with(A.SHARE_STATS)


@pytest.fixture(autouse=True)
def no_surprise(monkeypatch):
    """No random bonus unless a test asks for one with `surprise(...)`."""
    monkeypatch.setattr(points, "engine", PointsEngine(FixedRandom()))


@pytest.fixture
def surprise(monkeypatch):
    def _set(*values: float):
        monkeypatch.setattr(points, "engine", PointsEngine(FixedRandom(*values)))

    return _set


@pytest.fixture
def clock_at(monkeypatch):
    """`clock_at(moment)` freezes app time there. Returns the moment."""

    def _set(moment: datetime) -> datetime:
        monkeypatch.setattr(clock, "utcnow", lambda: moment)
        return moment

    return _set


@pytest.fixture
def now(clock_at) -> datetime:
    return clock_at(at_noon(QUIET_DAY))


@pytest.fixture
def add_action(db_session):
    """Put an award straight into the ledger (no rules applied)."""

    async def _add(user, when: datetime, action: A = A.RECYCLE, *, total=None, **fields):
        base = BASE_POINTS[action]
        row = CivicAction(
            id=uuid.uuid4(),
            user_id=user.id,
            action=action.value,
            occurred_at=when,
            base_points=base if total is None else total,
            total=base if total is None else total,
            **fields,
        )
        db_session.add(row)
        await db_session.flush()
        return row

    return _add


BUS = make_code("bus", "L3-12")
OTHER_BUS = make_code("bus", "L1-05")
SHOP = make_code("comerc", "fleca-cappont")

assert {c.action for c in CHALLENGES} >= {A.SHARE_STATS, A.RECYCLE}
