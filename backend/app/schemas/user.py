import uuid
from datetime import datetime
from typing import Annotated

from pydantic import (
    BaseModel,
    BeforeValidator,
    ConfigDict,
    Field,
    HttpUrl,
    StringConstraints,
)

from app.schemas.points import ActivityStats

# Same rule as the database CHECK on users.username (lowercase, 3-30 chars).
USERNAME_PATTERN = r"^[a-z0-9_.]{3,30}$"


def _normalize_username(value: object) -> object:
    # "  Paul " → "paul": friendlier than rejecting capitals typed on a phone keyboard.
    return value.strip().lower() if isinstance(value, str) else value


Username = Annotated[
    str,
    BeforeValidator(_normalize_username),
    StringConstraints(pattern=USERNAME_PATTERN),
    Field(
        description="3-30 characters: lowercase letters, numbers, '_' or '.'",
        examples=["paul.lleida"],
    ),
]


class ProfileUpdate(BaseModel):
    """Body of PUT /me. Only the fields you send are changed.

    On the first call (onboarding) `username` is required. Send `null` to clear an
    optional field.
    """

    model_config = ConfigDict(extra="forbid")

    username: Username | None = None
    display_name: Annotated[str, StringConstraints(strip_whitespace=True, max_length=80)] | None = (
        None
    )
    bio: Annotated[str, StringConstraints(strip_whitespace=True, max_length=500)] | None = None
    avatar_url: HttpUrl | None = None
    neighborhood: (
        Annotated[
            str,
            StringConstraints(strip_whitespace=True, max_length=80),
            Field(description="Your neighbourhood in Lleida", examples=["Pardinyes"]),
        ]
        | None
    ) = None


class UserProfile(BaseModel):
    model_config = ConfigDict(from_attributes=True)

    id: uuid.UUID
    username: str
    display_name: str | None
    bio: str | None
    avatar_url: str | None
    neighborhood: str | None
    created_at: datetime


class MeResponse(BaseModel):
    needs_onboarding: bool
    user: UserProfile | None = None
    permissions: list[str] = Field(
        default_factory=list, description="Auth0 permissions in your token"
    )


class UserSummary(BaseModel):
    """A user as shown in follower/following lists."""

    id: uuid.UUID
    username: str
    display_name: str | None
    avatar_url: str | None
    neighborhood: str | None
    is_following: bool = Field(description="Whether you follow this user (false if anonymous)")


class ProfileResponse(UserProfile):
    """A public profile, as seen by the caller."""

    report_count: int
    follower_count: int
    following_count: int
    is_me: bool
    is_following: bool = Field(description="You follow them")
    follows_you: bool = Field(description="They follow you")
    # The same numbers GET /me/points and GET /me/stats/weekly give this user.
    points: int = Field(description="Everything earned, including the welcome points")
    level: int = Field(description="1 to 5")
    streak_days: int
    week_stats: ActivityStats = Field(description="The last 7 days, including today")
