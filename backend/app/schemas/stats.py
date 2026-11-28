from datetime import datetime
from enum import StrEnum

from pydantic import BaseModel, Field

from app.models.enums import ReportCategory


class Summary(BaseModel):
    reports_total: int
    open: int
    in_progress: int
    resolved: int
    resolved_pct: float = Field(description="Share of all reports that are resolved, 0-100")
    users_total: int
    created_last_7d: int
    created_prev_7d: int = Field(description="The 7 days before that, to show a trend")
    resolved_last_7d: int
    likes_last_7d: int


class Bucket(StrEnum):
    DAY = "day"
    WEEK = "week"


class TimelinePoint(BaseModel):
    start: datetime = Field(description="Start of the day or week (UTC)")
    reports_created: int
    reports_resolved: int
    likes: int
    comments: int


class Timeline(BaseModel):
    bucket: Bucket
    points: list[TimelinePoint] = Field(description="One per bucket, oldest first, gaps are 0")


class AreaStats(BaseModel):
    """Numbers for one category or one neighbourhood."""

    open_now: int = Field(description="Reports not resolved right now")
    reports_created: int = Field(description="In the time window")
    reports_resolved: int = Field(description="In the time window")
    likes: int = Field(description="In the time window")


class CategoryStats(AreaStats):
    category: ReportCategory


class NeighborhoodStats(AreaStats):
    neighborhood: str


class ResolutionStats(BaseModel):
    category: ReportCategory
    resolved_count: int
    median_hours: float
    avg_hours: float
