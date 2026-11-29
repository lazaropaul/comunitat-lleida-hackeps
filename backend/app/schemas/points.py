"""Points, rankings, rewards and QR places. Field names follow docs/integration-contract.md."""

from datetime import date, datetime
from typing import Annotated, Generic, TypeVar

from pydantic import BaseModel, ConfigDict, Field, StringConstraints

from app.models.enums import CivicActionType, IncidentType, PlaceKind, RewardKind
from app.schemas.report import AuthorSummary

T = TypeVar("T")


class Items(BaseModel, Generic[T]):  # noqa: UP046 (pydantic generic models)
    """A list that isn't paginated."""

    items: list[T]


# --- Actions and points ----------------------------------------------------------------------


class ActionIn(BaseModel):
    model_config = ConfigDict(extra="forbid")

    action: CivicActionType
    qr_code: (
        Annotated[
            str,
            StringConstraints(strip_whitespace=True, max_length=200),
            Field(description="The scanned code, `lleida:<kind>:<place_id>:<sig>`"),
        ]
        | None
    ) = None


class PlaceActivity(BaseModel):
    """How much the community buys in one shop, from `local_shop` actions."""

    place_id: str = Field(description="The QR place id; for a map shop, its map id (osm-node-…)")
    actions: int = Field(description="`local_shop` actions in the period")
    people: int = Field(description="Different people behind those actions")


class PlaceOut(BaseModel):
    model_config = ConfigDict(from_attributes=True)

    id: str
    kind: PlaceKind
    name: str


class ActionResult(BaseModel):
    action: CivicActionType
    base_points: int
    streak_bonus: int
    surprise_bonus: int
    verified_bonus: int
    challenge_bonus: int
    total: int
    verified: bool
    place: PlaceOut | None
    occurred_at: datetime
    points: int = Field(description="Everything earned, after this action")
    balance: int = Field(description="Points minus vouchers, after this action")
    level: int = Field(description="1 to 5, after this action")
    streak_days: int = Field(description="The streak after this action")


class PointsOut(BaseModel):
    points: int = Field(description="Everything earned, including the welcome points")
    balance: int = Field(description="Points minus what vouchers cost")
    level: int = Field(description="1 to 5")
    next_level_points: int | None = Field(description="Where the next level starts; null at 5")
    streak_days: int
    streak_freezes: int
    actions_today: int


class ChallengeOut(BaseModel):
    action: CivicActionType
    goal: int
    progress: int = Field(description="0 to goal; 0 when anonymous")
    reward_points: int
    completed: bool


class ActivityStats(BaseModel):
    bus_trips: int
    recycled_kg: float
    reports: int
    resolved_reports: int


class MonthlyWrap(BaseModel):
    """The exact keys of the app's MonthlyWrap.fromJson."""

    month: date = Field(description="First day of the month")
    stats: ActivityStats
    points: int
    kudos_received: int
    longest_streak: int
    top_category: IncidentType
    favourite_stop: str
    neighborhood: str
    top_percent: int = Field(ge=1, le=100)
    archetype: str
    archetype_description: str


# --- Rankings --------------------------------------------------------------------------------


class NeighborhoodScore(BaseModel):
    neighborhood: str
    points: int
    active_neighbours: int


class UserScore(BaseModel):
    position: int
    user: AuthorSummary
    points: int


class UserRanking(BaseModel):
    items: list[UserScore]
    me: UserScore | None = Field(description="You, even outside the list; null if anonymous")


# --- Rewards, vouchers and places ------------------------------------------------------------


class RewardOut(BaseModel):
    model_config = ConfigDict(from_attributes=True)

    id: str
    shop: str
    title: str
    cost: int
    neighborhood: str
    kind: RewardKind
    active: bool


class VoucherOut(BaseModel):
    model_config = ConfigDict(from_attributes=True)

    code: str = Field(examples=["LL-7KQ-M3X"])
    reward: RewardOut
    created_at: datetime
    expires_at: datetime
    used_at: datetime | None


class PlaceQr(BaseModel):
    place_id: str
    kind: PlaceKind
    name: str
    code: str = Field(description="The text to put in the printed QR code")
