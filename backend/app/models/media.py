"""Uploaded files kept in the database (migration 0010), served at /media/<path>."""

from datetime import datetime

from sqlalchemy import CheckConstraint, Integer, LargeBinary, Text
from sqlalchemy.orm import Mapped, mapped_column

from app.db.base import Base
from app.models.mixins import created_at_column


class MediaFile(Base):
    """The bytes behind a `/media/...` URL, such as a report photo.

    Files never change: every upload gets a new random name. A trigger on report_photos
    deletes a photo's row when the photo, its report or its author's account is deleted.
    """

    __tablename__ = "media_files"
    __table_args__ = (CheckConstraint("size > 0", name="size_positive"),)

    # The URL without "/media/", e.g. "reports/<report_id>/<hex>.jpg".
    path: Mapped[str] = mapped_column(Text, primary_key=True)
    content: Mapped[bytes] = mapped_column(LargeBinary, nullable=False)
    content_type: Mapped[str] = mapped_column(Text, nullable=False)
    size: Mapped[int] = mapped_column(Integer, nullable=False)
    created_at: Mapped[datetime] = created_at_column()
