"""Containers that citizens add to the map when OpenStreetMap lacks them (migration 0009)."""

import uuid
from datetime import datetime

from geoalchemy2 import Geography, WKBElement
from sqlalchemy import CheckConstraint, ForeignKey, Index, String, Text, Uuid
from sqlalchemy.dialects.postgresql import JSONB
from sqlalchemy.orm import Mapped, mapped_column

from app.db.base import Base
from app.models.enums import PoiLayer, sql_in_list
from app.models.mixins import created_at_column


class Poi(Base):
    """A point of the app's map (the app's `Poi`), with the id the app gave it."""

    __tablename__ = "pois"
    __table_args__ = (
        CheckConstraint(f"layer IN ({sql_in_list(PoiLayer)})", name="layer_valid"),
        CheckConstraint("jsonb_typeof(tags) = 'object'", name="tags_is_object"),
        Index("ix_pois_location", "location", postgresql_using="gist"),
        Index("ix_pois_author_id_created_at", "author_id", "created_at"),
    )

    # "user-<microseconds>", made by the app (so it can save it offline first).
    id: Mapped[str] = mapped_column(Text, primary_key=True)
    # Kept when the account is deleted: the container is still there.
    author_id: Mapped[uuid.UUID | None] = mapped_column(
        Uuid, ForeignKey("users.id", ondelete="SET NULL")
    )
    layer: Mapped[str] = mapped_column(String(20), nullable=False)
    location: Mapped[WKBElement] = mapped_column(
        Geography(geometry_type="POINT", srid=4326, spatial_index=False), nullable=False
    )
    name: Mapped[str | None] = mapped_column(String(120))
    # OSM-style tags, string → string (amenity=recycling, recycling:glass=yes, source=user…).
    tags: Mapped[dict[str, str]] = mapped_column(JSONB, nullable=False)
    created_at: Mapped[datetime] = created_at_column()
