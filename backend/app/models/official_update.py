import uuid
from datetime import datetime

from sqlalchemy import CheckConstraint, ForeignKey, Index, String, Text, Uuid
from sqlalchemy.orm import Mapped, mapped_column

from app.db.base import Base
from app.models.enums import ReportStatus, sql_in_list
from app.models.mixins import created_at_column, uuid_pk


class OfficialUpdate(Base):
    """A message from city hall on a report: "we're on it", "fixed".

    Posting one also moves the report to `stage` (see services/report_status.py). The
    row stays if the staff member's account is deleted: it's the city's record.
    """

    __tablename__ = "official_updates"
    __table_args__ = (
        CheckConstraint(f"stage IN ({sql_in_list(ReportStatus)})", name="stage_valid"),
        CheckConstraint("char_length(message) BETWEEN 1 AND 2000", name="message_length"),
        # Lists load the updates of a whole page with `report_id IN (...)`, oldest first.
        Index("ix_official_updates_report_id_created_at", "report_id", "created_at"),
    )

    id: Mapped[uuid.UUID] = uuid_pk()
    report_id: Mapped[uuid.UUID] = mapped_column(
        Uuid, ForeignKey("reports.id", ondelete="CASCADE"), nullable=False
    )
    author_id: Mapped[uuid.UUID | None] = mapped_column(
        Uuid, ForeignKey("users.id", ondelete="SET NULL")
    )
    stage: Mapped[str] = mapped_column(String(20), nullable=False)
    message: Mapped[str] = mapped_column(Text, nullable=False)
    created_at: Mapped[datetime] = created_at_column()
