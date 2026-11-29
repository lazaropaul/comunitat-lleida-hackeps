"""The points ledger (civic_actions): awarding points and reading a user's totals.

Every award runs under a per-user advisory lock, so streaks, daily limits, the daily
challenge and the balance check of a redeem never see a half-finished award from a
second request. Callers commit.

Tests make the surprise bonus repeatable by replacing `engine` (see PointsEngine), and
move time with `app.core.clock.utcnow`.
"""

import uuid
from datetime import date, datetime, timedelta

from fastapi import HTTPException, status
from sqlalchemy import exists, func, select
from sqlalchemy.ext.asyncio import AsyncSession
from sqlalchemy.orm import selectinload

from app.core import clock
from app.models import CivicAction, Place, Report, Voucher
from app.models.enums import CivicActionType as A
from app.models.enums import PlaceKind
from app.schemas.points import ActionResult, PlaceActivity, PlaceOut, PointsOut
from app.services.points_engine import (
    MADRID,
    WELCOME_POINTS,
    PointsEngine,
    challenge_bonus,
    challenge_for,
    level_for,
    madrid_day,
    madrid_midnight,
    next_level_points,
    streak_state,
)
from app.services.qr import parse_code

engine = PointsEngine()

# Streaks look this far back. A longer streak shows as at most this long.
STREAK_HISTORY_DAYS = 400

# Awarded by the server when something happens, never through POST /actions.
AUTOMATIC = {A.REPORT, A.CONFIRM_REPORT, A.REPORT_RESOLVED}
# The QR kind that verifies each action.
QR_KIND = {A.PUBLIC_TRANSPORT: PlaceKind.BUS, A.LOCAL_SHOP: PlaceKind.COMERC}
# Per Madrid day, for actions without a QR code.
DAILY_LIMITS = {A.RECYCLE: 3, A.PUBLIC_TRANSPORT: 3, A.WALK: 10, A.SHARE_STATS: 1}
# The same place can't be scanned again so soon.
BUS_STOP_COOLDOWN = timedelta(hours=1)


async def lock_user_points(session: AsyncSession, user_id: uuid.UUID) -> None:
    """Released at commit. Taking it twice in one transaction is fine."""
    await session.execute(
        select(func.pg_advisory_xact_lock(func.hashtextextended(f"points:{user_id}", 0)))
    )


# --- Reading -------------------------------------------------------------------------------


async def active_days(session: AsyncSession, user_id: uuid.UUID, until: date) -> list[date]:
    """The Madrid days with at least one action, up to and including `until`."""
    local_day = func.date(func.timezone(MADRID.key, CivicAction.occurred_at))
    rows = await session.scalars(
        select(local_day)
        .where(
            CivicAction.user_id == user_id,
            CivicAction.occurred_at >= madrid_midnight(until - timedelta(STREAK_HISTORY_DAYS)),
            CivicAction.occurred_at < madrid_midnight(until + timedelta(days=1)),
        )
        .distinct()
    )
    return list(rows.all())


async def count_actions(
    session: AsyncSession,
    user_id: uuid.UUID,
    *,
    since: datetime,
    action: A | None = None,
    verified: bool | None = None,
    place_id: str | None = None,
) -> int:
    query = select(func.count()).where(
        CivicAction.user_id == user_id, CivicAction.occurred_at >= since
    )
    if action is not None:
        query = query.where(CivicAction.action == action.value)
    if verified is not None:
        query = query.where(CivicAction.verified.is_(verified))
    if place_id is not None:
        query = query.where(CivicAction.place_id == place_id)
    return await session.scalar(query)


async def earned_points(session: AsyncSession, user_id: uuid.UUID) -> int:
    total = await session.scalar(
        select(func.coalesce(func.sum(CivicAction.total), 0)).where(CivicAction.user_id == user_id)
    )
    return WELCOME_POINTS + int(total)


async def spent_points(session: AsyncSession, user_id: uuid.UUID) -> int:
    total = await session.scalar(
        select(func.coalesce(func.sum(Voucher.cost), 0)).where(Voucher.user_id == user_id)
    )
    return int(total)


async def balance(session: AsyncSession, user_id: uuid.UUID) -> int:
    return await earned_points(session, user_id) - await spent_points(session, user_id)


async def points_summary(session: AsyncSession, user_id: uuid.UUID) -> PointsOut:
    now = clock.utcnow()
    today = madrid_day(now)
    points = await earned_points(session, user_id)
    streak = streak_state(await active_days(session, user_id, today), today)
    return PointsOut(
        points=points,
        balance=points - await spent_points(session, user_id),
        level=level_for(points),
        next_level_points=next_level_points(points),
        streak_days=streak.days,
        streak_freezes=streak.freezes,
        actions_today=await count_actions(session, user_id, since=madrid_midnight(today)),
    )


def _result(row: CivicAction, place: Place | None, *, points: int, spent: int, streak: int):
    return ActionResult(
        action=row.action,
        base_points=row.base_points,
        streak_bonus=row.streak_bonus,
        surprise_bonus=row.surprise_bonus,
        verified_bonus=row.verified_bonus,
        challenge_bonus=row.challenge_bonus,
        total=row.total,
        verified=row.verified,
        place=PlaceOut.model_validate(place) if place else None,
        occurred_at=row.occurred_at,
        points=points,
        balance=points - spent,
        level=level_for(points),
        streak_days=streak,
    )


async def latest_actions(
    session: AsyncSession, user_id: uuid.UUID, limit: int
) -> list[ActionResult]:
    """Newest first, each with the totals as they were right after it."""
    rows = (
        await session.scalars(
            select(CivicAction)
            .where(CivicAction.user_id == user_id)
            .options(selectinload(CivicAction.place))
            .order_by(CivicAction.occurred_at.desc(), CivicAction.id.desc())
            .limit(limit)
        )
    ).all()
    if not rows:
        return []
    today = madrid_day(clock.utcnow())
    by_day = streak_state(await active_days(session, user_id, today), today).by_day
    vouchers = (
        await session.execute(
            select(Voucher.created_at, Voucher.cost).where(Voucher.user_id == user_id)
        )
    ).all()

    # Walk back from today's total, taking away each newer award.
    points = await earned_points(session, user_id)
    results = []
    for row in rows:
        spent = sum(cost for created_at, cost in vouchers if created_at <= row.occurred_at)
        streak = by_day.get(madrid_day(row.occurred_at), 0)
        results.append(_result(row, row.place, points=points, spent=spent, streak=streak))
        points -= row.total
    return results


# --- Awarding ------------------------------------------------------------------------------


async def award(
    session: AsyncSession,
    user_id: uuid.UUID,
    action: A,
    *,
    report_id: uuid.UUID | None = None,
    place: Place | None = None,
) -> CivicAction:
    """Write one award to the ledger, with every bonus. A place makes it verified."""
    await lock_user_points(session, user_id)
    now = clock.utcnow()
    today = madrid_day(now)

    # The streak before this action, as the app did: today's first action uses
    # yesterday's streak.
    streak = streak_state(await active_days(session, user_id, today), today).days
    reward = engine.reward(action, streak_days=streak, verified=place is not None)

    challenge = challenge_for(today)
    bonus = 0
    if challenge.action == action:
        done = await count_actions(
            session, user_id, since=madrid_midnight(today), action=challenge.action
        )
        bonus = challenge_bonus(challenge, action, done)

    row = CivicAction(
        occurred_at=now,
        user_id=user_id,
        action=action.value,
        base_points=reward.base_points,
        streak_bonus=reward.streak_bonus,
        surprise_bonus=reward.surprise_bonus,
        verified_bonus=reward.verified_bonus,
        challenge_bonus=bonus,
        total=reward.base_points
        + reward.streak_bonus
        + reward.surprise_bonus
        + reward.verified_bonus
        + bonus,
        verified=place is not None,
        report_id=report_id,
        place_id=place.id if place else None,
    )
    session.add(row)
    await session.flush()
    return row


async def _award_once(session: AsyncSession, user_id: uuid.UUID, action: A, report: Report):
    """At most one award of this action per user and report."""
    await lock_user_points(session, user_id)
    already = await session.scalar(
        select(
            exists().where(
                CivicAction.report_id == report.id,
                CivicAction.user_id == user_id,
                CivicAction.action == action.value,
            )
        )
    )
    if not already:
        await award(session, user_id, action, report_id=report.id)


async def award_report_created(session: AsyncSession, report: Report) -> None:
    await award(session, report.author_id, A.REPORT, report_id=report.id)


async def award_first_support(session: AsyncSession, report: Report, user_id: uuid.UUID) -> None:
    """Support, remove it and support again: points only the first time."""
    await _award_once(session, user_id, A.CONFIRM_REPORT, report)


async def award_report_resolved(session: AsyncSession, report: Report) -> None:
    """Resolved, reopened and resolved again: points only the first time."""
    await _award_once(session, report.author_id, A.REPORT_RESOLVED, report)


# --- POST /actions -------------------------------------------------------------------------


def _unprocessable(detail: str) -> HTTPException:
    return HTTPException(status.HTTP_422_UNPROCESSABLE_CONTENT, detail=detail)


def _too_many(detail: str) -> HTTPException:
    return HTTPException(status.HTTP_429_TOO_MANY_REQUESTS, detail=detail)


async def _place_from_code(session: AsyncSession, action: A, qr_code: str) -> Place:
    code = parse_code(qr_code)
    if code is None or QR_KIND.get(action) != code.kind:
        raise _unprocessable("invalid_qr")
    place = await session.get(Place, code.place_id)
    if place is None or not place.active or place.kind != code.kind.value:
        raise _unprocessable("invalid_qr")
    return place


async def record_action(
    session: AsyncSession, user_id: uuid.UUID, action: A, qr_code: str | None
) -> ActionResult:
    """An action the user registers in the app: checks, limits, then the award."""
    if action in AUTOMATIC:
        raise _unprocessable("action_is_automatic")
    place = await _place_from_code(session, action, qr_code) if qr_code else None
    if action == A.LOCAL_SHOP and place is None:
        raise _unprocessable("qr_required")

    await lock_user_points(session, user_id)
    now = clock.utcnow()
    start_of_today = madrid_midnight(madrid_day(now))
    if place is not None:
        since = now - BUS_STOP_COOLDOWN if place.kind == PlaceKind.BUS else start_of_today
        if await count_actions(session, user_id, since=since, place_id=place.id):
            raise _too_many("place_used_recently")
    elif action in DAILY_LIMITS:
        done = await count_actions(
            session, user_id, since=start_of_today, action=action, verified=False
        )
        if done >= DAILY_LIMITS[action]:
            raise _too_many("daily_limit_reached")

    row = await award(session, user_id, action, place=place)
    totals = await points_summary(session, user_id)
    return _result(
        row,
        place,
        points=totals.points,
        spent=totals.points - totals.balance,
        streak=totals.streak_days,
    )


async def shop_activity(session: AsyncSession, days: int, limit: int = 500) -> list[PlaceActivity]:
    """`local_shop` actions per QR place in the last `days`, most active first.

    The app ranks its neighbourhood's real shops with this: a shop's QR place id is its
    map id (osm-node-…), so its scans count for it. Only counts: no one is identified.
    """
    since = clock.utcnow() - timedelta(days=days)
    actions = func.count(CivicAction.id)
    rows = await session.execute(
        select(CivicAction.place_id, actions, func.count(func.distinct(CivicAction.user_id)))
        .where(
            CivicAction.action == A.LOCAL_SHOP,
            CivicAction.place_id.is_not(None),
            CivicAction.occurred_at >= since,
        )
        .group_by(CivicAction.place_id)
        .order_by(actions.desc(), CivicAction.place_id)
        .limit(limit)
    )
    return [PlaceActivity(place_id=p, actions=n, people=u) for p, n, u in rows.all()]
