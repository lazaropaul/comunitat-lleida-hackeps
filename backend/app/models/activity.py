import uuid
from datetime import datetime

from sqlalchemy import CheckConstraint, DateTime, Index, String, Uuid, func
from sqlalchemy.orm import Mapped, mapped_column

from app.db.base import Base
from app.models.enums import EventType, ReportStatus, sql_in_list
from app.models.mixins import UUID_V7


class ActivityEvent(Base):
    """Append-only log of everything that happens. A TimescaleDB hypertable on `occurred_at`.

    There are no foreign keys on purpose: deleting a user or a report must not erase
    the city's history from the statistics. `category` and `neighborhood` are copied
    from the report when the event is written, so analytics never need a join.

    The primary key includes `occurred_at` because a hypertable's unique constraints
    must contain its time column.
    """

    __tablename__ = "activity_events"
    __table_args__ = (
        CheckConstraint(f"event_type IN ({sql_in_list(EventType)})", name="event_type_valid"),
        CheckConstraint(
            f"status IS NULL OR status IN ({sql_in_list(ReportStatus)})", name="status_valid"
        ),
        Index("ix_activity_events_event_type_occurred_at", "event_type", "occurred_at"),
        Index("ix_activity_events_report_id_occurred_at", "report_id", "occurred_at"),
    )

    id: Mapped[uuid.UUID] = mapped_column(Uuid, primary_key=True, server_default=UUID_V7)
    occurred_at: Mapped[datetime] = mapped_column(
        DateTime(timezone=True), primary_key=True, server_default=func.now()
    )
    event_type: Mapped[str] = mapped_column(String(30), nullable=False)
    actor_id: Mapped[uuid.UUID | None] = mapped_column(Uuid)
    report_id: Mapped[uuid.UUID | None] = mapped_column(Uuid)
    # For `followed` events: the user who was followed.
    target_user_id: Mapped[uuid.UUID | None] = mapped_column(Uuid)
    category: Mapped[str | None] = mapped_column(String(20))
    neighborhood: Mapped[str | None] = mapped_column(String(80))
    # The report's status after the event. For `status_changed`, the new status.
    status: Mapped[str | None] = mapped_column(String(20))
