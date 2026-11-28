import uuid
from datetime import datetime
from typing import Annotated

from pydantic import BaseModel, ConfigDict, Field, StringConstraints

from app.schemas.report import AuthorSummary


class FollowState(BaseModel):
    following: bool
    follower_count: int = Field(description="The other user's follower count, after the change")


class LikeState(BaseModel):
    liked: bool
    like_count: int


CommentBody = Annotated[
    str, StringConstraints(strip_whitespace=True, min_length=1, max_length=2000)
]


class CommentCreate(BaseModel):
    model_config = ConfigDict(extra="forbid")

    body: CommentBody


class CommentOut(BaseModel):
    id: uuid.UUID
    body: str
    created_at: datetime
    author: AuthorSummary
    can_delete: bool = Field(description="You wrote it, it's on your report, or you moderate")
