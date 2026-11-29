import uuid
from datetime import datetime
from typing import Annotated

from pydantic import BaseModel, ConfigDict, Field, StringConstraints, model_validator

from app.core.config import get_settings
from app.models.enums import (
    CATEGORY_OF_TYPE,
    TYPE_LABEL,
    IncidentType,
    ReportCategory,
    ReportStatus,
    Vote,
    default_type_for,
)


class AuthorSummary(BaseModel):
    id: uuid.UUID
    username: str
    display_name: str | None
    avatar_url: str | None
    neighborhood: str | None = Field(description="Where the person lives")


class OfficialUpdateOut(BaseModel):
    """A message from city hall on a report. `stage` is the status it moved the report to."""

    id: uuid.UUID
    stage: ReportStatus
    message: str
    created_at: datetime
    author: AuthorSummary | None = Field(description="Null if the staff account was deleted")


class ReportSummary(BaseModel):
    """A report as shown in lists: profiles, feed, explore."""

    id: uuid.UUID
    title: str
    incident_type: IncidentType = Field(description="The app's incident type")
    category: ReportCategory = Field(description="Statistics category, derived from the type")
    status: ReportStatus
    latitude: float
    longitude: float
    poi_id: str | None = Field(description="Container or bus stop id; null = on the street")
    address: str | None
    neighborhood: str | None
    cover_photo_url: str | None
    like_count: int = Field(description='Support votes ("I\'ve seen it too")')
    no_support_count: int = Field(description="No-support votes")
    comment_count: int
    liked_by_me: bool = Field(description="Same as my_vote == support")
    my_vote: Vote | None = Field(description="Your vote, or null (also when anonymous)")
    created_at: datetime
    author: AuthorSummary
    updates: list[OfficialUpdateOut] = Field(
        description="City hall's official updates, oldest first"
    )


# --- Requests ------------------------------------------------------------------------------

Title = Annotated[str, StringConstraints(strip_whitespace=True, min_length=3, max_length=120)]
Description = Annotated[str, StringConstraints(strip_whitespace=True, max_length=2000)]
Address = Annotated[str, StringConstraints(strip_whitespace=True, max_length=255)]
Neighborhood = Annotated[str, StringConstraints(strip_whitespace=True, max_length=80)]
PoiId = Annotated[
    str,
    StringConstraints(strip_whitespace=True, min_length=1, max_length=100),
    Field(description="Id of the container or bus stop (as the app's Poi.id)"),
]
Latitude = Annotated[float, Field(ge=-90, le=90, examples=[41.6146])]
Longitude = Annotated[float, Field(ge=-180, le=180, examples=[0.6237])]


def _check_inside_city(lat: float | None, lng: float | None) -> None:
    if (lat is None) != (lng is None):
        raise ValueError("latitude and longitude must be sent together")
    if lat is not None and not get_settings().is_inside_city(lat, lng):
        raise ValueError("location_outside_lleida")


class ReportCreate(BaseModel):
    """Send `incident_type` (the app does) or `category` (older clients); at least one.

    With `incident_type`, the category is derived from it. Without `title`, the type's
    label is used.
    """

    model_config = ConfigDict(extra="forbid")

    incident_type: IncidentType | None = None
    category: ReportCategory | None = None
    title: Title | None = None
    description: Description | None = None
    latitude: Latitude
    longitude: Longitude
    poi_id: PoiId | None = None
    address: Address | None = None
    neighborhood: Neighborhood | None = None

    @model_validator(mode="after")
    def _derive(self) -> "ReportCreate":
        _check_inside_city(self.latitude, self.longitude)
        if self.incident_type is not None:
            derived = CATEGORY_OF_TYPE[self.incident_type]
            if self.category is not None and self.category != derived:
                raise ValueError("category_conflicts_with_incident_type")
            self.category = derived
        elif self.category is not None:
            self.incident_type = default_type_for(self.category)
        else:
            raise ValueError("incident_type_required")
        if self.title is None:
            self.title = TYPE_LABEL[self.incident_type]
        return self


Message = Annotated[str, StringConstraints(strip_whitespace=True, min_length=1, max_length=2000)]


class OfficialUpdateCreate(BaseModel):
    model_config = ConfigDict(extra="forbid")

    stage: ReportStatus = Field(description="The report's status after this update")
    message: Message


class ReportUpdate(BaseModel):
    """PATCH body: only the fields you send change. Send `null` to clear an optional field.

    The author can change everything. Moderators (`reports:moderate`) can change `status`.
    """

    model_config = ConfigDict(extra="forbid")

    title: Title | None = None
    description: Description | None = None
    incident_type: IncidentType | None = None
    category: ReportCategory | None = None
    status: ReportStatus | None = None
    latitude: Latitude | None = None
    longitude: Longitude | None = None
    poi_id: PoiId | None = None
    address: Address | None = None
    neighborhood: Neighborhood | None = None

    @model_validator(mode="after")
    def _check(self) -> "ReportUpdate":
        required = ("title", "incident_type", "category", "status", "latitude", "longitude")
        for name in required:
            if name in self.model_fields_set and getattr(self, name) is None:
                raise ValueError(f"{name} cannot be null")
        _check_inside_city(self.latitude, self.longitude)
        # Keep type and category consistent, whichever one is sent.
        if self.incident_type is not None:
            derived = CATEGORY_OF_TYPE[self.incident_type]
            if "category" in self.model_fields_set and self.category != derived:
                raise ValueError("category_conflicts_with_incident_type")
            self.category = derived
        elif self.category is not None:
            self.incident_type = default_type_for(self.category)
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


class MapPin(ReportSummary):
    """Everything the app's map needs for a marker and its card, in one request."""

    description: str | None


class MapResponse(BaseModel):
    pins: list[MapPin]
    truncated: bool = Field(description="More reports match: zoom in to see them all")
