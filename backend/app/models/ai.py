"""Texts written by Claude, cached (migration 0008).

A row is reused while `content_hash` (what the text was written from) matches. A `rules`
row records a failed attempt, so the API isn't called again on every request; it's retried
after a while (see app/services/ai.py).
"""

import uuid
from datetime import date, datetime

from sqlalchemy import CheckConstraint, Date, DateTime, ForeignKey, String, Text, Uuid
from sqlalchemy.dialects.postgresql import JSONB
from sqlalchemy.orm import Mapped, mapped_column

from app.db.base import Base
from app.models.enums import AISource, sql_in_list


class ReportPerspectives(Base):
    """How a report affects each kind of citizen: a list of {profile, score, comment}."""

    __tablename__ = "report_perspectives"
    __table_args__ = (CheckConstraint(f"source IN ({sql_in_list(AISource)})", name="source_valid"),)

    report_id: Mapped[uuid.UUID] = mapped_column(
        Uuid, ForeignKey("reports.id", ondelete="CASCADE"), primary_key=True
    )
    impacts: Mapped[list[dict]] = mapped_column(JSONB, nullable=False)
    source: Mapped[str] = mapped_column(String(10), nullable=False)
    model: Mapped[str | None] = mapped_column(String(60))
    # sha256 of the report fields sent to the model (type, title, description).
    content_hash: Mapped[str] = mapped_column(String(64), nullable=False)
    created_at: Mapped[datetime] = mapped_column(DateTime(timezone=True), nullable=False)


class WrapArchetype(Base):
    """A user's archetype for one month of the monthly wrap."""

    __tablename__ = "wrap_archetypes"
    __table_args__ = (CheckConstraint(f"source IN ({sql_in_list(AISource)})", name="source_valid"),)

    user_id: Mapped[uuid.UUID] = mapped_column(
        Uuid, ForeignKey("users.id", ondelete="CASCADE"), primary_key=True
    )
    # First day of the (Europe/Madrid) month.
    month: Mapped[date] = mapped_column(Date, primary_key=True)
    archetype: Mapped[str] = mapped_column(String(80), nullable=False)
    description: Mapped[str] = mapped_column(Text, nullable=False)
    source: Mapped[str] = mapped_column(String(10), nullable=False)
    model: Mapped[str | None] = mapped_column(String(60))
    # sha256 of the month's stats sent to the model.
    content_hash: Mapped[str] = mapped_column(String(64), nullable=False)
    created_at: Mapped[datetime] = mapped_column(DateTime(timezone=True), nullable=False)
