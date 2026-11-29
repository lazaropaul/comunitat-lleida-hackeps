"""Votes on reports: support ("I've seen it too") or no support.

A user has at most one vote per report. Support votes live in `likes` (the original
table) and no-support votes in `rejections`. Each has its stored counter on the report.
Callers commit.
"""

import uuid

from sqlalchemy import delete, func, select, update
from sqlalchemy.dialects.postgresql import insert as pg_insert
from sqlalchemy.ext.asyncio import AsyncSession

from app.models import Like, Rejection, Report
from app.models.enums import EventType, Vote
from app.services.activity import record_report_event
from app.services.points import award_first_support

# vote → (table, counter column on reports, event recorded when it's cast)
_KINDS = {
    Vote.SUPPORT: (Like, "like_count", EventType.LIKED),
    Vote.NO_SUPPORT: (Rejection, "no_support_count", EventType.REJECTED),
}


async def current_vote(session: AsyncSession, report_id: uuid.UUID, user_id: uuid.UUID):
    for vote, (table, _, _) in _KINDS.items():
        found = await session.scalar(
            select(table.user_id).where(table.user_id == user_id, table.report_id == report_id)
        )
        if found:
            return vote
    return None


async def _bump(session: AsyncSession, report_id: uuid.UUID, counter: str, delta: int) -> None:
    column = getattr(Report, counter)
    await session.execute(
        update(Report)
        .where(Report.id == report_id)
        .values({counter: func.greatest(column + delta, 0)})
        .execution_options(synchronize_session=False)
    )


async def set_vote(
    session: AsyncSession, report: Report, user_id: uuid.UUID, vote: Vote | None
) -> None:
    """Make `vote` the user's only vote on the report (None removes it).

    Idempotent: voting the same twice changes nothing and records no second event.
    """
    # Serialize this user's votes on this report, so two quick taps (support, then
    # no support) can't both be kept. Released at commit.
    await session.execute(
        select(func.pg_advisory_xact_lock(func.hashtextextended(f"vote:{user_id}:{report.id}", 0)))
    )
    for kind, (table, counter, _) in _KINDS.items():
        if kind == vote:
            continue
        removed = await session.scalar(
            delete(table)
            .where(table.user_id == user_id, table.report_id == report.id)
            .returning(table.user_id)
        )
        if removed:
            await _bump(session, report.id, counter, -1)

    if vote is not None:
        table, counter, event = _KINDS[vote]
        created = await session.scalar(
            pg_insert(table)
            .values(user_id=user_id, report_id=report.id)
            .on_conflict_do_nothing()
            .returning(table.user_id)
        )
        if created:
            await _bump(session, report.id, counter, +1)
            record_report_event(session, event, actor_id=user_id, report=report)
            if vote is Vote.SUPPORT:
                await award_first_support(session, report, user_id)
