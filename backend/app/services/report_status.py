"""Changing a report's status: the one place every status change goes through.

Used by `PATCH /reports/{id}` and by the city hall's official updates. Anything that
must happen on a status change (the activity event, points for a resolved report)
belongs here, so no caller can forget it. Callers commit.
"""

import uuid

from sqlalchemy.ext.asyncio import AsyncSession

from app.models import Report
from app.models.enums import EventType, ReportStatus
from app.services.activity import record_report_event
from app.services.points import award_report_resolved


async def change_report_status(
    session: AsyncSession, report: Report, new_status: ReportStatus | str, *, actor_id: uuid.UUID
) -> bool:
    """Set the report's status. Returns False (and does nothing) if it's unchanged."""
    new_status = ReportStatus(new_status)
    if report.status == new_status.value:
        return False
    report.status = new_status.value
    record_report_event(session, EventType.STATUS_CHANGED, actor_id=actor_id, report=report)
    # Points only when someone else (city hall) resolves it: authors can change their
    # own report's status, and would otherwise earn them by closing it themselves.
    if new_status is ReportStatus.RESOLVED and actor_id != report.author_id:
        await award_report_resolved(session, report)
    return True
