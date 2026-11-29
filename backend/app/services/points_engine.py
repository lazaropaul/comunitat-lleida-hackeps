"""The points rules, moved from the app's PointsEngine (points_engine.dart). No database here.

Why each mechanism exists: docs/feed/psicologia-engagement.md. Keep the numbers in sync
with docs/integration-contract.md (section 2) and docs/api-points.md.
"""

import hashlib
import random
from collections.abc import Iterable
from dataclasses import dataclass
from datetime import date, datetime, timedelta
from zoneinfo import ZoneInfo

from app.models.enums import CivicActionType as A

MADRID = ZoneInfo("Europe/Madrid")

BASE_POINTS: dict[A, int] = {
    A.REPORT: 20,
    A.CONFIRM_REPORT: 5,
    A.REPORT_RESOLVED: 30,
    A.RECYCLE: 10,
    A.PUBLIC_TRANSPORT: 8,
    A.WALK: 5,  # every 2,000 steps (the app's StepTracker)
    A.LOCAL_SHOP: 12,
    A.SHARE_STATS: 5,
}

# The level bar never starts empty.
WELCOME_POINTS = 25

SURPRISE_CHANCE = 0.2
# +10% of the base per day of streak, up to +100%.
MAX_STREAK_DAYS_FOR_BONUS = 10

# Level n starts at LEVELS[n - 1] points. Short first steps, so the first level-up is soon.
LEVELS = (0, 100, 300, 700, 1500)

# A freeze per 7 days of streak, 2 at most. Each one covers one missed day.
FREEZE_EVERY_DAYS = 7
MAX_FREEZES = 2


@dataclass(frozen=True)
class Reward:
    base_points: int
    streak_bonus: int
    surprise_bonus: int
    verified_bonus: int


class PointsEngine:
    """Pass a seeded `random.Random` (or anything with `.random()`) for repeatable results."""

    def __init__(self, rng: random.Random | None = None) -> None:
        self.rng = rng or random.SystemRandom()

    def reward(self, action: A, *, streak_days: int, verified: bool = False) -> Reward:
        base = BASE_POINTS[action]
        streak = max(0, min(streak_days, MAX_STREAK_DAYS_FOR_BONUS))
        # base × streak × 10%, rounded half up like Dart's round(), in integers so no
        # float error moves a point.
        streak_bonus = (base * streak + 5) // 10

        surprise = 0
        if self.rng.random() < SURPRISE_CHANCE:
            # Mostly ×2, sometimes ×3, rarely ×5.
            roll = self.rng.random()
            multiplier = 2 if roll < 0.7 else (3 if roll < 0.95 else 5)
            surprise = base * (multiplier - 1)

        # Verifying with a QR code doubles the base: it's more effort and more reliable.
        return Reward(base, streak_bonus, surprise, base if verified else 0)


# --- Levels ---------------------------------------------------------------------------------


def level_for(points: int) -> int:
    """1 to 5."""
    return sum(1 for start in LEVELS if points >= start)


def next_level_points(points: int) -> int | None:
    """Where the next level starts, or None at the top level."""
    return next((start for start in LEVELS if start > points), None)


# --- Days, streaks and freezes ----------------------------------------------------------------


def madrid_day(moment: datetime) -> date:
    return moment.astimezone(MADRID).date()


def madrid_midnight(day: date) -> datetime:
    """The moment a Madrid day starts (an aware datetime; 23:00 or 22:00 UTC the day before)."""
    return datetime(day.year, day.month, day.day, tzinfo=MADRID)


@dataclass(frozen=True)
class StreakState:
    days: int  # consecutive active days, ending today or yesterday (after freezes)
    freezes: int  # available now
    by_day: dict[date, int]  # the streak at the end of each active day


def streak_state(active_days: Iterable[date], today: date) -> StreakState:
    """Replay the active days in order.

    A gap of missed days is covered if there are enough freezes (each covers one day,
    and is used up); covered days keep the streak but don't add to it. A freeze is
    earned each time the streak reaches a multiple of 7.
    """
    streak = freezes = 0
    previous: date | None = None
    by_day: dict[date, int] = {}
    for day in sorted(set(d for d in active_days if d <= today)):
        missed = (day - previous).days - 1 if previous else None
        if missed is None:
            streak = 1
        elif missed <= freezes:
            freezes -= missed
            streak += 1
        else:
            streak, freezes = 1, 0
        if streak % FREEZE_EVERY_DAYS == 0:
            freezes = min(freezes + 1, MAX_FREEZES)
        by_day[day] = streak
        previous = day

    if previous is not None:
        # Days missed since the last active one, not counting today (still time to act).
        missed = (today - previous).days - 1
        if missed > freezes:
            streak, freezes = 0, 0
        elif missed > 0:
            freezes -= missed
    return StreakState(days=streak, freezes=freezes, by_day=by_day)


def longest_streak(by_day: dict[date, int], start: date, end: date) -> int:
    """The longest streak reached on an active day in [start, end)."""
    return max((s for d, s in by_day.items() if start <= d < end), default=0)


# --- Daily challenge -------------------------------------------------------------------------


@dataclass(frozen=True)
class Challenge:
    action: A
    goal: int
    reward_points: int


CHALLENGES = (
    Challenge(A.CONFIRM_REPORT, 2, 25),
    Challenge(A.RECYCLE, 2, 20),
    Challenge(A.PUBLIC_TRANSPORT, 2, 20),
    Challenge(A.WALK, 3, 15),
    Challenge(A.REPORT, 1, 25),
    Challenge(A.LOCAL_SHOP, 1, 30),
    Challenge(A.SHARE_STATS, 1, 15),
)


def challenge_for(day: date) -> Challenge:
    """The same for everyone on a given (Madrid) day: picked by a hash of the date, so it
    doesn't repeat in an obvious cycle."""
    digest = hashlib.sha256(day.isoformat().encode()).digest()
    return CHALLENGES[int.from_bytes(digest[:4]) % len(CHALLENGES)]


def challenge_bonus(challenge: Challenge, action: A, done_before: int) -> int:
    """The bonus for this action: only the one that reaches the goal gets it."""
    if action == challenge.action and done_before + 1 == challenge.goal:
        return challenge.reward_points
    return 0


def window_start(today: date, days: int) -> datetime:
    """Start of a window of `days` Madrid days that includes today."""
    return madrid_midnight(today - timedelta(days=days - 1))
