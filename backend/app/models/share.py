import uuid
from datetime import datetime
from typing import Any

from sqlalchemy import CheckConstraint, ForeignKey, Index, Integer, String, Uuid
from sqlalchemy.dialects.postgresql import JSONB
from sqlalchemy.orm import Mapped, mapped_column

from app.db.base import Base
from app.models.enums import ShareKind, sql_in_list
from app.models.mixins import created_at_column, uuid_pk


class Share(Base):
    """A post where someone shares their stats, monthly wrap or an achievement.

    `payload` is the app's own JSON for that card (e.g. ActivityStats.toJson()); the
    server stores it as it comes and only checks its size (in the schema).
    """

    __tablename__ = "shares"
    __table_args__ = (
        CheckConstraint(f"kind IN ({sql_in_list(ShareKind)})", name="kind_valid"),
        CheckConstraint("char_length(text) <= 500", name="text_length"),
        CheckConstraint("jsonb_typeof(payload) = 'object'", name="payload_is_object"),
        CheckConstraint("like_count >= 0", name="like_count_non_negative"),
        Index("ix_shares_created_at_id", "created_at", "id"),
        Index("ix_shares_author_id_created_at", "author_id", "created_at"),
    )

    id: Mapped[uuid.UUID] = uuid_pk()
    author_id: Mapped[uuid.UUID] = mapped_column(
        Uuid, ForeignKey("users.id", ondelete="CASCADE"), nullable=False
    )
    kind: Mapped[str] = mapped_column(String(20), nullable=False)
    text: Mapped[str | None] = mapped_column(String(500))
    payload: Mapped[dict[str, Any]] = mapped_column(JSONB, nullable=False)
    # Stored total, kept in sync with share_likes in the same transaction.
    like_count: Mapped[int] = mapped_column(Integer, nullable=False, server_default="0")
    created_at: Mapped[datetime] = created_at_column()


class ShareLike(Base):
    __tablename__ = "share_likes"
    __table_args__ = (Index("ix_share_likes_share_id", "share_id"),)

    user_id: Mapped[uuid.UUID] = mapped_column(
        Uuid, ForeignKey("users.id", ondelete="CASCADE"), primary_key=True
    )
    share_id: Mapped[uuid.UUID] = mapped_column(
        Uuid, ForeignKey("shares.id", ondelete="CASCADE"), primary_key=True
    )
    created_at: Mapped[datetime] = created_at_column()
