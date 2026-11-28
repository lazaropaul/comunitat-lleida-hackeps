import uuid
from datetime import datetime
from typing import Annotated

from pydantic import BaseModel, ConfigDict, Field, StringConstraints, model_validator

from app.core.config import get_settings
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


# --- Requests ------------------------------------------------------------------------------

Title = Annotated[str, StringConstraints(strip_whitespace=True, min_length=3, max_length=120)]
Description = Annotated[str, StringConstraints(strip_whitespace=True, max_length=2000)]
Address = Annotated[str, StringConstraints(strip_whitespace=True, max_length=255)]
Neighborhood = Annotated[str, StringConstraints(strip_whitespace=True, max_length=80)]
Latitude = Annotated[float, Field(ge=-90, le=90, examples=[41.6146])]
Longitude = Annotated[float, Field(ge=-180, le=180, examples=[0.6237])]


def _check_inside_city(lat: float | None, lng: float | None) -> None:
    if (lat is None) != (lng is None):
        raise ValueError("latitude and longitude must be sent together")
    if lat is not None and not get_settings().is_inside_city(lat, lng):
        raise ValueError("location_outside_lleida")


class ReportCreate(BaseModel):
    model_config = ConfigDict(extra="forbid")

    title: Title
    description: Description | None = None
    category: ReportCategory
    latitude: Latitude
    longitude: Longitude
    address: Address | None = None
    neighborhood: Neighborhood | None = None

    @model_validator(mode="after")
    def _inside_city(self) -> "ReportCreate":
        _check_inside_city(self.latitude, self.longitude)
        return self


class ReportUpdate(BaseModel):
    """PATCH body: only the fields you send change. Send `null` to clear an optional field.

    The author can change everything. Moderators (`reports:moderate`) can change `status`.
    """

    model_config = ConfigDict(extra="forbid")

    title: Title | None = None
    description: Description | None = None
    category: ReportCategory | None = None
    status: ReportStatus | None = None
    latitude: Latitude | None = None
    longitude: Longitude | None = None
    address: Address | None = None
    neighborhood: Neighborhood | None = None

    @model_validator(mode="after")
    def _check(self) -> "ReportUpdate":
        for required in ("title", "category", "status", "latitude", "longitude"):
            if required in self.model_fields_set and getattr(self, required) is None:
                raise ValueError(f"{required} cannot be null")
        _check_inside_city(self.latitude, self.longitude)
        return self


# --- Responses -----------------------------------------------------------------------------


class PhotoOut(BaseModel):
    model_config = ConfigDict(from_attributes=True)

    id: uuid.UUID
    url: str = Field(description="Relative paths (/media/...) are served by this API")
    position: int


class ReportDetail(ReportSummary):
    description: str | None
    photos: list[PhotoOut]
    updated_at: datetime
    is_mine: bool
    can_edit: bool = Field(description="You can edit all fields (you are the author)")
    can_change_status: bool = Field(description="Author or moderator")
    can_delete: bool = Field(description="Author or moderator")


class TrendingReport(ReportSummary):
    trending_score: int = Field(description="2 × recent likers + recent commenters")
    recent_likes: int
    recent_comments: int


class NearbyReport(ReportSummary):
    distance_m: float


class MapPin(BaseModel):
    """Just enough to draw a marker. Tap it, then load GET /reports/{id}."""

    id: uuid.UUID
    title: str
    category: ReportCategory
    status: ReportStatus
    latitude: float
    longitude: float
    like_count: int


class MapResponse(BaseModel):
    pins: list[MapPin]
    truncated: bool = Field(description="More reports match: zoom in to see them all")
