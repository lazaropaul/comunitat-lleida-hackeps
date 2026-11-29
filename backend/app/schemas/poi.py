"""Containers added by citizens. Field names are the app's Poi.toJson / Poi.fromJson keys."""

from datetime import datetime
from typing import Annotated

from pydantic import BaseModel, ConfigDict, Field, StringConstraints, model_validator

from app.models.enums import PoiLayer
from app.schemas.report import AuthorSummary, Latitude, Longitude, check_inside_city

POI_ID_PATTERN = r"^user-[0-9A-Za-z_-]{1,60}$"
MAX_TAGS = 30

PoiId = Annotated[
    str,
    StringConstraints(pattern=POI_ID_PATTERN),
    Field(description="Made by the app: `user-<microseconds>`", examples=["user-1764420000000000"]),
]
TagKey = Annotated[str, StringConstraints(min_length=1, max_length=64)]
TagValue = Annotated[str, StringConstraints(max_length=200)]
PoiName = Annotated[str, StringConstraints(strip_whitespace=True, max_length=120)]


class PoiIn(BaseModel):
    """Body of POST /pois: what the app's Poi.toJson sends."""

    model_config = ConfigDict(extra="forbid")

    id: PoiId
    layer: PoiLayer
    lat: Latitude
    lon: Longitude
    name: PoiName | None = None
    tags: dict[TagKey, TagValue] = Field(
        description=f"OSM-style tags, string → string, at most {MAX_TAGS} (counting `source`). "
        'The server always sets `source` to "user".',
        examples=[
            {
                "amenity": "recycling",
                "recycling_type": "container",
                "recycling:glass": "yes",
                "note": "Al costat de la farmàcia",
            }
        ],
    )

    @model_validator(mode="after")
    def _check(self) -> "PoiIn":
        check_inside_city(self.lat, self.lon)
        self.tags = {**self.tags, "source": "user"}
        if len(self.tags) > MAX_TAGS:
            raise ValueError("too_many_tags")
        if self.name == "":
            self.name = None
        return self


class PoiOut(BaseModel):
    id: str
    layer: PoiLayer
    lat: float
    lon: float
    name: str | None
    tags: dict[str, str]
    author: AuthorSummary | None = Field(description="Null if the account was deleted")
    created_at: datetime


class PoiMapResponse(BaseModel):
    items: list[PoiOut]
    truncated: bool = Field(description="There are more in the area than `limit`: zoom in")
