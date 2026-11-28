import uuid
from datetime import datetime

from pydantic import BaseModel

from app.models.enums import ReportCategory, ReportStatus


class AuthorSummary(BaseModel):
    id: uuid.UUID
    username: str
    display_name: str | None
    avatar_url: str | None


class ReportSummary(BaseModel):
    """A report as shown in lists: profiles, feed, explore."""

    id: uuid.UUID
    title: str
    category: ReportCategory
    status: ReportStatus
    latitude: float
    longitude: float
    address: str | None
    neighborhood: str | None
    cover_photo_url: str | None
    like_count: int
    comment_count: int
    liked_by_me: bool
    created_at: datetime
    author: AuthorSummary
