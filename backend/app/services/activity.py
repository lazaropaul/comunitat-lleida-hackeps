"""Writing to the activity_events hypertable.

Call these in the same transaction as the action itself, so an event exists only if the
action really happened.
"""

import uuid

from sqlalchemy.ext.asyncio import AsyncSession

from app.models import ActivityEvent, Report
from app.models.enums import EventType


def record_report_event(
    session: AsyncSession,
    event_type: EventType,
    *,
    actor_id: uuid.UUID | None,
    report: Report,
) -> None:
    # Copy category and neighborhood now, so analytics never need a join and survive
    # the report being edited or deleted later.
    session.add(
        ActivityEvent(
            event_type=event_type.value,
            actor_id=actor_id,
            report_id=report.id,
            category=report.category,
            neighborhood=report.neighborhood,
            status=report.status,
        )
    )


def record_follow_event(
    session: AsyncSession, *, actor_id: uuid.UUID, target_user_id: uuid.UUID
) -> None:
    session.add(
        ActivityEvent(
            event_type=EventType.FOLLOWED.value, actor_id=actor_id, target_user_id=target_user_id
        )
    )
