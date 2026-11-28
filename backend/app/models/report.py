import uuid
from datetime import datetime

from geoalchemy2 import Geography, WKBElement
from sqlalchemy import (
    CheckConstraint,
    ForeignKey,
    Index,
    Integer,
    SmallInteger,
    String,
    Text,
    UniqueConstraint,
    Uuid,
)
from sqlalchemy.orm import Mapped, mapped_column, relationship

from app.db.base import Base
from app.models.enums import (
    IncidentType,
    ReportCategory,
    ReportStatus,
    default_type_for,
    sql_in_list,
)
from app.models.mixins import created_at_column, updated_at_column, uuid_pk
from app.models.user import User


def _default_incident_type(context) -> str:
    category = context.get_current_parameters()["category"]
    return default_type_for(ReportCategory(category)).value


class Report(Base):
    __tablename__ = "reports"
    __table_args__ = (
        CheckConstraint(f"category IN ({sql_in_list(ReportCategory)})", name="category_valid"),
        CheckConstraint(
            f"incident_type IN ({sql_in_list(IncidentType)})", name="incident_type_valid"
        ),
        CheckConstraint(f"status IN ({sql_in_list(ReportStatus)})", name="status_valid"),
        CheckConstraint("like_count >= 0", name="like_count_non_negative"),
        CheckConstraint("comment_count >= 0", name="comment_count_non_negative"),
        CheckConstraint("no_support_count >= 0", name="no_support_count_non_negative"),
        Index("ix_reports_created_at_id", "created_at", "id"),
        Index("ix_reports_author_id_created_at", "author_id", "created_at"),
        Index("ix_reports_category_created_at", "category", "created_at"),
        Index("ix_reports_location", "location", postgresql_using="gist"),
        Index("ix_reports_poi_id", "poi_id"),
    )

    id: Mapped[uuid.UUID] = uuid_pk()
    author_id: Mapped[uuid.UUID] = mapped_column(
        Uuid, ForeignKey("users.id", ondelete="CASCADE"), nullable=False
    )
    title: Mapped[str] = mapped_column(String(120), nullable=False)
    description: Mapped[str | None] = mapped_column(Text)
    # Statistics category. Derived from incident_type when the app creates a report.
    category: Mapped[str] = mapped_column(String(20), nullable=False)
    # The Flutter app's type (IncidentType). If not set, a default for the category.
    incident_type: Mapped[str] = mapped_column(
        String(30), nullable=False, default=_default_incident_type, server_default="altres"
    )
    # The container or bus stop the report is about (an OSM or user POI id). None = street.
    poi_id: Mapped[str | None] = mapped_column(String(100))
    status: Mapped[str] = mapped_column(
        String(20), nullable=False, server_default=ReportStatus.OPEN.value
    )
    # Longitude/latitude (SRID 4326). `geography` makes distance functions work in meters.
    location: Mapped[WKBElement] = mapped_column(
        Geography(geometry_type="POINT", srid=4326, spatial_index=False), nullable=False
    )
    address: Mapped[str | None] = mapped_column(String(255))
    neighborhood: Mapped[str | None] = mapped_column(String(80))
    # Stored totals, kept in sync by the vote/comment code in the same transaction.
    # like_count = support votes ("I've seen it too").
    like_count: Mapped[int] = mapped_column(Integer, nullable=False, server_default="0")
    no_support_count: Mapped[int] = mapped_column(Integer, nullable=False, server_default="0")
    comment_count: Mapped[int] = mapped_column(Integer, nullable=False, server_default="0")
    created_at: Mapped[datetime] = created_at_column()
    updated_at: Mapped[datetime] = updated_at_column()

    # lazy="raise": in async code a forgotten eager load should fail loudly,
    # not trigger a hidden query.
    author: Mapped[User] = relationship(lazy="raise")
    photos: Mapped[list["ReportPhoto"]] = relationship(
        back_populates="report",
        order_by="ReportPhoto.position",
        cascade="all, delete-orphan",
        passive_deletes=True,
        lazy="raise",
    )


class ReportPhoto(Base):
    __tablename__ = "report_photos"
    __table_args__ = (
        UniqueConstraint("report_id", "position", name="uq_report_photos_report_id_position"),
        CheckConstraint("position >= 0", name="position_non_negative"),
    )

    id: Mapped[uuid.UUID] = uuid_pk()
    report_id: Mapped[uuid.UUID] = mapped_column(
        Uuid, ForeignKey("reports.id", ondelete="CASCADE"), nullable=False
    )
    url: Mapped[str] = mapped_column(Text, nullable=False)
    position: Mapped[int] = mapped_column(SmallInteger, nullable=False, server_default="0")
    created_at: Mapped[datetime] = created_at_column()

    report: Mapped[Report] = relationship(back_populates="photos", lazy="raise")
