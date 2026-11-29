"""The points rules on their own: no database, a fixed random number generator."""

from datetime import UTC, date, datetime, timedelta

import pytest

from app.models.enums import CivicActionType as A
from app.services.points_engine import (
    BASE_POINTS,
    CHALLENGES,
    WELCOME_POINTS,
    Challenge,
    PointsEngine,
    challenge_bonus,
    challenge_for,
    level_for,
    longest_streak,
    madrid_day,
    madrid_midnight,
    next_level_points,
    streak_state,
)
from tests.points.conftest import FixedRandom

TODAY = date(2026, 11, 29)


def engine(*values: float) -> PointsEngine:
    return PointsEngine(FixedRandom(*values))


def days_ago(*offsets: int) -> list[date]:
    return [TODAY - timedelta(days=n) for n in offsets]


# --- Points --------------------------------------------------------------------------------


def test_base_points_are_the_apps():
    assert BASE_POINTS == {
        A.REPORT: 20,
        A.CONFIRM_REPORT: 5,
        A.REPORT_RESOLVED: 30,
        A.RECYCLE: 10,
        A.PUBLIC_TRANSPORT: 8,
        A.WALK: 5,
        A.LOCAL_SHOP: 12,
        A.SHARE_STATS: 5,
    }
    assert set(BASE_POINTS) == set(A)
    assert WELCOME_POINTS == 25


@pytest.mark.parametrize("action", list(A))
def test_plain_reward_is_the_base(action):
    reward = engine().reward(action, streak_days=0)
    assert (reward.base_points, reward.streak_bonus, reward.surprise_bonus) == (
        BASE_POINTS[action],
        0,
        0,
    )
    assert reward.verified_bonus == 0


@pytest.mark.parametrize(
    ("action", "streak", "bonus"),
    [
        (A.REPORT, 1, 2),
        (A.REPORT, 3, 6),
        (A.REPORT, 10, 20),
        (A.REPORT, 25, 20),  # capped at 10 days: +100%
        (A.WALK, 1, 1),  # 0.5 rounds up, like Dart's round()
        (A.WALK, 3, 2),  # 1.5
        (A.WALK, 5, 3),  # 2.5 (Python's round() would give 2)
        (A.PUBLIC_TRANSPORT, 4, 3),  # 3.2
        (A.LOCAL_SHOP, 7, 8),  # 8.4
        (A.RECYCLE, -1, 0),
    ],
)
def test_streak_bonus(action, streak, bonus):
    assert engine().reward(action, streak_days=streak).streak_bonus == bonus


@pytest.mark.parametrize(
    ("rolls", "multiplier"),
    [
        ((0.0, 0.0), 2),
        ((0.19, 0.69), 2),
        ((0.1, 0.7), 3),
        ((0.1, 0.94), 3),
        ((0.1, 0.95), 5),
        ((0.1, 0.999), 5),
    ],
)
def test_surprise_multiplies_the_base(rolls, multiplier):
    reward = engine(*rolls).reward(A.RECYCLE, streak_days=0)
    assert reward.surprise_bonus == 10 * (multiplier - 1)


def test_no_surprise_at_or_above_20_percent():
    assert engine(0.2).reward(A.RECYCLE, streak_days=0).surprise_bonus == 0
    assert engine(0.5).reward(A.RECYCLE, streak_days=0).surprise_bonus == 0


def test_surprise_happens_about_one_in_five():
    import random

    hits = sum(
        PointsEngine(random.Random(seed)).reward(A.WALK, streak_days=0).surprise_bonus > 0
        for seed in range(2000)
    )
    assert 300 < hits < 500


def test_verified_adds_the_base_again():
    reward = engine().reward(A.PUBLIC_TRANSPORT, streak_days=2, verified=True)
    assert (reward.base_points, reward.streak_bonus, reward.verified_bonus) == (8, 2, 8)


def test_all_bonuses_together():
    reward = engine(0.1, 0.8).reward(A.LOCAL_SHOP, streak_days=10, verified=True)
    # base 12, streak +12, surprise ×3 → +24, verified +12
    assert (reward.streak_bonus, reward.surprise_bonus, reward.verified_bonus) == (12, 24, 12)


# --- Levels --------------------------------------------------------------------------------


@pytest.mark.parametrize(
    ("points", "level", "next_at"),
    [
        (0, 1, 100),
        (25, 1, 100),
        (99, 1, 100),
        (100, 2, 300),
        (299, 2, 300),
        (300, 3, 700),
        (700, 4, 1500),
        (1499, 4, 1500),
        (1500, 5, None),
        (99999, 5, None),
    ],
)
def test_levels(points, level, next_at):
    assert level_for(points) == level
    assert next_level_points(points) == next_at


# --- Madrid days ---------------------------------------------------------------------------


@pytest.mark.parametrize(
    ("utc", "day"),
    [
        # Winter: UTC+1.
        (datetime(2026, 11, 28, 22, 59, tzinfo=UTC), date(2026, 11, 28)),
        (datetime(2026, 11, 28, 23, 0, tzinfo=UTC), date(2026, 11, 29)),
        # Summer: UTC+2.
        (datetime(2026, 7, 1, 21, 59, tzinfo=UTC), date(2026, 7, 1)),
        (datetime(2026, 7, 1, 22, 0, tzinfo=UTC), date(2026, 7, 2)),
    ],
)
def test_madrid_day(utc, day):
    assert madrid_day(utc) == day


def test_madrid_midnight():
    assert madrid_midnight(date(2026, 11, 29)) == datetime(2026, 11, 28, 23, tzinfo=UTC)
    assert madrid_midnight(date(2026, 7, 2)) == datetime(2026, 7, 1, 22, tzinfo=UTC)
    # The day clocks go forward (29 March 2026) still starts at midnight, UTC+1.
    assert madrid_midnight(date(2026, 3, 29)) == datetime(2026, 3, 28, 23, tzinfo=UTC)


# --- Streaks and freezes -------------------------------------------------------------------


@pytest.mark.parametrize(
    ("active", "streak", "freezes"),
    [
        ([], 0, 0),
        (days_ago(0), 1, 0),
        (days_ago(1), 1, 0),  # yesterday: still alive, there's time today
        (days_ago(2), 0, 0),  # a missed day and no freeze: lost
        (days_ago(2, 1, 0), 3, 0),
        (days_ago(3, 2, 1), 3, 0),  # ends yesterday
        (days_ago(6, 5, 3, 2, 1, 0), 4, 0),  # the gap at 4 restarts it
        (days_ago(0, 0, 0), 1, 0),  # several actions in a day count once
    ],
)
def test_streak(active, streak, freezes):
    state = streak_state(active, TODAY)
    assert (state.days, state.freezes) == (streak, freezes)


def test_a_freeze_per_7_days():
    assert streak_state(days_ago(*range(6, -1, -1)), TODAY).freezes == 1  # 7 days
    assert streak_state(days_ago(*range(13, -1, -1)), TODAY).freezes == 2  # 14 days
    assert streak_state(days_ago(*range(27, -1, -1)), TODAY).freezes == 2  # 2 at most


def test_a_freeze_covers_one_missed_day():
    seven_days_then_a_gap = days_ago(*range(8, 1, -1))  # 8..2 days ago; yesterday missed
    state = streak_state(seven_days_then_a_gap, TODAY)
    assert (state.days, state.freezes) == (7, 0)  # kept, but the freeze is used

    state = streak_state([*seven_days_then_a_gap, TODAY], TODAY)
    assert (state.days, state.freezes) == (8, 0)  # the covered day doesn't count


def test_one_freeze_doesnt_cover_two_days():
    state = streak_state([*days_ago(*range(9, 2, -1)), TODAY], TODAY)  # 2 and 1 missed
    assert (state.days, state.freezes) == (1, 0)
    assert streak_state(days_ago(*range(9, 2, -1)), TODAY).days == 0


def test_two_freezes_cover_two_days():
    fourteen = days_ago(*range(16, 2, -1))  # 16..3 days ago, then 2 and 1 missed
    state = streak_state([*fourteen, TODAY], TODAY)
    assert (state.days, state.freezes) == (15, 0)


def test_freezes_are_lost_with_the_streak():
    active = [*days_ago(*range(20, 13, -1)), *days_ago(5, 4, 3, 2, 1)]  # 7 days, long gap
    state = streak_state(active, TODAY)
    assert (state.days, state.freezes) == (5, 0)


def test_future_days_are_ignored():
    assert streak_state([TODAY + timedelta(days=1)], TODAY).days == 0


def test_streak_by_day_and_longest():
    active = days_ago(10, 9, 8, 5, 4)
    state = streak_state(active, TODAY)
    assert state.by_day == dict(zip(active, [1, 2, 3, 1, 2], strict=True))
    assert longest_streak(state.by_day, TODAY - timedelta(days=10), TODAY) == 3
    assert longest_streak(state.by_day, TODAY - timedelta(days=6), TODAY) == 2
    assert longest_streak(state.by_day, TODAY, TODAY + timedelta(days=1)) == 0


# --- Daily challenge -----------------------------------------------------------------------


def test_challenge_is_the_same_for_a_date():
    assert challenge_for(TODAY) == challenge_for(date(2026, 11, 29))
    assert challenge_for(TODAY) in CHALLENGES


def test_challenges_vary():
    picked = {challenge_for(TODAY + timedelta(days=n)) for n in range(60)}
    assert len(picked) >= 4


def test_challenge_bonus_only_for_the_action_that_completes_it():
    challenge = Challenge(A.CONFIRM_REPORT, 2, 25)
    assert challenge_bonus(challenge, A.CONFIRM_REPORT, done_before=0) == 0
    assert challenge_bonus(challenge, A.CONFIRM_REPORT, done_before=1) == 25
    assert challenge_bonus(challenge, A.CONFIRM_REPORT, done_before=2) == 0
    assert challenge_bonus(challenge, A.RECYCLE, done_before=1) == 0
