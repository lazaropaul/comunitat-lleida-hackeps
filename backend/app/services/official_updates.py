"""City hall's official updates on reports.

Every ReportSummary carries its updates. `attach_updates` loads them for a whole page of
reports in one query, so a list never costs a query per report.
"""

import uuid
from collections import defaultdict
from collections.abc import Sequence

from sqlalchemy import Row, Select, select
from sqlalchemy.ext.asyncio import AsyncSession

from app.models import OfficialUpdate, User
from app.schemas.report import OfficialUpdateOut, ReportSummary
from app.services.authors import author_columns, to_author


def _updates_select() -> Select:
    return (
        select(
            OfficialUpdate.id,
            OfficialUpdate.report_id,
            OfficialUpdate.stage,
            OfficialUpdate.message,
            OfficialUpdate.created_at,
            *author_columns(),
        )
        # Outer join: the author is null once the staff account is deleted.
        .outerjoin(User, User.id == OfficialUpdate.author_id)
        .order_by(OfficialUpdate.created_at, OfficialUpdate.id)
    )


def to_official_update(row: Row) -> OfficialUpdateOut:
    return OfficialUpdateOut(
        id=row.id,
        stage=row.stage,
        message=row.message,
        created_at=row.created_at,
        author=to_author(row),
    )


async def list_updates(session: AsyncSession, report_id: uuid.UUID) -> list[OfficialUpdateOut]:
    """One report's updates, oldest first."""
    rows = await session.execute(_updates_select().where(OfficialUpdate.report_id == report_id))
    return [to_official_update(r) for r in rows.all()]


async def attach_updates[S: ReportSummary](session: AsyncSession, reports: Sequence[S]) -> list[S]:
    """Fill `updates` on each report (summaries, pins, details) with one query."""
    reports = list(reports)
    if not reports:
        return reports
    rows = await session.execute(
        _updates_select().where(OfficialUpdate.report_id.in_({r.id for r in reports}))
    )
    by_report: dict[uuid.UUID, list[OfficialUpdateOut]] = defaultdict(list)
    for row in rows.all():
        by_report[row.report_id].append(to_official_update(row))
    for report in reports:
        report.updates = by_report.get(report.id, [])
    return reports
