import uuid
from datetime import datetime

from sqlalchemy import CheckConstraint, String, Text
from sqlalchemy.orm import Mapped, mapped_column

from app.db.base import Base
from app.models.mixins import created_at_column, updated_at_column, uuid_pk

USERNAME_PATTERN = r"^[a-z0-9_.]{3,30}$"


class User(Base):
    __tablename__ = "users"
    __table_args__ = (CheckConstraint(f"username ~ '{USERNAME_PATTERN}'", name="username_format"),)

    id: Mapped[uuid.UUID] = uuid_pk()
    # Auth0 user id from the token's `sub` claim, e.g. "auth0|abc123" or "google-oauth2|123".
    auth0_sub: Mapped[str] = mapped_column(String(255), unique=True, nullable=False)
    username: Mapped[str] = mapped_column(String(30), unique=True, nullable=False)
    display_name: Mapped[str | None] = mapped_column(String(80))
    bio: Mapped[str | None] = mapped_column(Text)
    avatar_url: Mapped[str | None] = mapped_column(Text)
    # The user's neighbourhood in Lleida (free text, like reports.neighborhood).
    neighborhood: Mapped[str | None] = mapped_column(String(80))
    created_at: Mapped[datetime] = created_at_column()
    updated_at: Mapped[datetime] = updated_at_column()
