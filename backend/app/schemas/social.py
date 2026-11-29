import uuid
from datetime import datetime
from typing import Annotated

from pydantic import BaseModel, ConfigDict, Field, StringConstraints

from app.models.enums import Vote
from app.schemas.report import AuthorSummary


class FollowState(BaseModel):
    following: bool
    follower_count: int = Field(description="The other user's follower count, after the change")


class LikeState(BaseModel):
    liked: bool
    like_count: int


class VoteIn(BaseModel):
    model_config = ConfigDict(extra="forbid")

    vote: Vote | None = Field(description="support, no_support, or null to remove your vote")


class VoteState(BaseModel):
    my_vote: Vote | None
    like_count: int = Field(description="Support votes")
    no_support_count: int


CommentBody = Annotated[
    str, StringConstraints(strip_whitespace=True, min_length=1, max_length=2000)
]


class CommentCreate(BaseModel):
    model_config = ConfigDict(extra="forbid")

    body: CommentBody


class CommentUpdate(BaseModel):
    model_config = ConfigDict(extra="forbid")

    body: CommentBody


class CommentOut(BaseModel):
    id: uuid.UUID
    body: str
    created_at: datetime
    edited_at: datetime | None = Field(description="When the author last edited it, or null")
    is_official: bool = Field(description="Written by city hall staff: pin and highlight it")
    author: AuthorSummary
    can_edit: bool = Field(description="You wrote it")
    can_delete: bool = Field(description="You wrote it, it's on your report, or you moderate")
