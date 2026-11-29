"""Share posts and the app's mixed feed of reports and shares (`/posts`)."""

import json
import uuid
from datetime import datetime
from enum import StrEnum
from typing import Annotated, Any, Generic, Literal, TypeVar

from pydantic import BaseModel, ConfigDict, Field, StringConstraints, field_validator

from app.models.enums import ShareKind
from app.schemas.report import AuthorSummary, ReportSummary

MAX_PAYLOAD_BYTES = 10 * 1024

T = TypeVar("T")


class Items(BaseModel, Generic[T]):  # noqa: UP046 (pydantic generic models, like Page)
    """A short list that is never paginated."""

    items: list[T]


class ShareCreate(BaseModel):
    model_config = ConfigDict(extra="forbid")

    kind: ShareKind
    text: Annotated[str, StringConstraints(strip_whitespace=True, max_length=500)] | None = None
    payload: dict[str, Any] = Field(
        description="The card's JSON, as the app builds it: ActivityStats.toJson() for "
        "`stats`, the /me/wrap/monthly response for `wrap`. At most 10 KB"
    )

    @field_validator("payload")
    @classmethod
    def _small_enough(cls, value: dict[str, Any]) -> dict[str, Any]:
        size = len(json.dumps(value, separators=(",", ":"), ensure_ascii=False).encode())
        if size > MAX_PAYLOAD_BYTES:
            raise ValueError("payload_too_large")
        return value


class ShareOut(BaseModel):
    id: uuid.UUID
    kind: ShareKind
    text: str | None
    payload: dict[str, Any]
    author: AuthorSummary
    like_count: int
    liked_by_me: bool = Field(description="False when anonymous")
    created_at: datetime


class FeedScope(StrEnum):
    EXPLORE = "explore"
    FOLLOWING = "following"
    NEIGHBORHOOD = "neighborhood"


class ReportPost(BaseModel):
    type: Literal["report"]
    report: ReportSummary


class SharePost(BaseModel):
    type: Literal["share"]
    share: ShareOut


PostItem = Annotated[ReportPost | SharePost, Field(discriminator="type")]


class PostPage(BaseModel):
    """A page of /posts: the same shape as every paginated list."""

    items: list[PostItem]
    next_cursor: str | None = None
