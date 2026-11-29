"""Points, rewards and QR places (migration 0007)."""

import uuid
from datetime import datetime

from sqlalchemy import (
    Boolean,
    CheckConstraint,
    DateTime,
    ForeignKey,
    Index,
    Integer,
    String,
    Uuid,
    func,
    true,
)
from sqlalchemy.orm import Mapped, mapped_column, relationship

from app.db.base import Base
from app.models.enums import CivicActionType, PlaceKind, RewardKind, sql_in_list
from app.models.mixins import UUID_V7, created_at_column


class Place(Base):
    """A bus stop or a shop with a printed QR code. The id is in the code."""

    __tablename__ = "places"
    __table_args__ = (CheckConstraint(f"kind IN ({sql_in_list(PlaceKind)})", name="kind_valid"),)

    id: Mapped[str] = mapped_column(String(60), primary_key=True)
    kind: Mapped[str] = mapped_column(String(10), nullable=False)
    name: Mapped[str] = mapped_column(String(120), nullable=False)
    active: Mapped[bool] = mapped_column(Boolean, nullable=False, server_default=true())


class CivicAction(Base):
    """The points ledger: one row per award. A TimescaleDB hypertable on `occurred_at`.

    Points are never edited: what a user has is the sum of `total`. The primary key
    includes `occurred_at` because a hypertable's unique constraints must contain it, so
    "only once per report" is enforced by the code, under an advisory lock.
    """

    __tablename__ = "civic_actions"
    __table_args__ = (
        CheckConstraint(f"action IN ({sql_in_list(CivicActionType)})", name="action_valid"),
        CheckConstraint(
            "total = base_points + streak_bonus + surprise_bonus + verified_bonus"
            " + challenge_bonus",
            name="total_is_sum",
        ),
        Index("ix_civic_actions_user_id_occurred_at", "user_id", "occurred_at"),
        Index("ix_civic_actions_report_id_occurred_at", "report_id", "occurred_at"),
    )

    id: Mapped[uuid.UUID] = mapped_column(Uuid, primary_key=True, server_default=UUID_V7)
    occurred_at: Mapped[datetime] = mapped_column(
        DateTime(timezone=True), primary_key=True, server_default=func.now()
    )
    user_id: Mapped[uuid.UUID] = mapped_column(
        Uuid, ForeignKey("users.id", ondelete="CASCADE"), nullable=False
    )
    action: Mapped[str] = mapped_column(String(30), nullable=False)
    base_points: Mapped[int] = mapped_column(Integer, nullable=False)
    streak_bonus: Mapped[int] = mapped_column(Integer, nullable=False, server_default="0")
    surprise_bonus: Mapped[int] = mapped_column(Integer, nullable=False, server_default="0")
    verified_bonus: Mapped[int] = mapped_column(Integer, nullable=False, server_default="0")
    challenge_bonus: Mapped[int] = mapped_column(Integer, nullable=False, server_default="0")
    total: Mapped[int] = mapped_column(Integer, nullable=False)
    verified: Mapped[bool] = mapped_column(Boolean, nullable=False, server_default="false")
    # Points stay when the report is deleted: they were earned.
    report_id: Mapped[uuid.UUID | None] = mapped_column(
        Uuid, ForeignKey("reports.id", ondelete="SET NULL")
    )
    place_id: Mapped[str | None] = mapped_column(String(60), ForeignKey("places.id"))

    place: Mapped[Place | None] = relationship(lazy="raise")


class Reward(Base):
    """Something a local shop gives in exchange for points."""

    __tablename__ = "rewards"
    __table_args__ = (
        CheckConstraint(f"kind IN ({sql_in_list(RewardKind)})", name="kind_valid"),
        CheckConstraint("cost > 0", name="cost_positive"),
    )

    id: Mapped[str] = mapped_column(String(40), primary_key=True)
    shop: Mapped[str] = mapped_column(String(120), nullable=False)
    title: Mapped[str] = mapped_column(String(200), nullable=False)
    cost: Mapped[int] = mapped_column(Integer, nullable=False)
    neighborhood: Mapped[str] = mapped_column(String(80), nullable=False)
    kind: Mapped[str] = mapped_column(String(20), nullable=False)
    active: Mapped[bool] = mapped_column(Boolean, nullable=False, server_default=true())


class Voucher(Base):
    """A redeemed reward. Its cost is copied, so a later price change never moves a balance."""

    __tablename__ = "vouchers"
    __table_args__ = (
        CheckConstraint("code ~ '^LL-[A-Z0-9]{3}-[A-Z0-9]{3}$'", name="code_format"),
        CheckConstraint("cost > 0", name="cost_positive"),
        Index("ix_vouchers_user_id_created_at", "user_id", "created_at"),
    )

    code: Mapped[str] = mapped_column(String(10), primary_key=True)
    user_id: Mapped[uuid.UUID] = mapped_column(
        Uuid, ForeignKey("users.id", ondelete="CASCADE"), nullable=False
    )
    reward_id: Mapped[str] = mapped_column(String(40), ForeignKey("rewards.id"), nullable=False)
    cost: Mapped[int] = mapped_column(Integer, nullable=False)
    created_at: Mapped[datetime] = created_at_column()
    expires_at: Mapped[datetime] = mapped_column(DateTime(timezone=True), nullable=False)
    used_at: Mapped[datetime | None] = mapped_column(DateTime(timezone=True))

    reward: Mapped[Reward] = relationship(lazy="raise")
