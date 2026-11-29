"""Rankings of neighbourhoods and people, by points earned in the last days."""

from enum import StrEnum
from typing import Annotated

from fastapi import APIRouter, HTTPException, Query, status

from app.api.deps import OptionalUserDep, SessionDep
from app.schemas.points import Items, NeighborhoodScore, UserRanking
from app.services import rankings

router = APIRouter(prefix="/rankings", tags=["rankings"])

Days = Annotated[int, Query(ge=1, le=365, description="Window in days, including today")]


class RankingScope(StrEnum):
    CITY = "city"
    NEIGHBORHOOD = "neighborhood"


@router.get("/neighborhoods", response_model=Items[NeighborhoodScore])
async def neighborhood_ranking(session: SessionDep, days: Days = 30) -> Items[NeighborhoodScore]:
    """Points of the people who live in each neighbourhood, highest first."""
    return Items(items=await rankings.neighborhood_ranking(session, days))


@router.get(
    "/users",
    response_model=UserRanking,
    responses={422: {"description": "`neighborhood_required`"}},
)
async def user_ranking(
    session: SessionDep,
    viewer: OptionalUserDep,
    scope: RankingScope = RankingScope.CITY,
    neighborhood: Annotated[str | None, Query(max_length=80)] = None,
    days: Days = 30,
    limit: Annotated[int, Query(ge=1, le=100)] = 50,
) -> UserRanking:
    """People by points. `neighborhood` (for `scope=neighborhood`) defaults to yours.

    `me` is your own line, even when you're not in `items`: null if anonymous or not
    from that neighbourhood.
    """
    hood = None
    if scope is RankingScope.NEIGHBORHOOD:
        hood = rankings.default_neighborhood(viewer, neighborhood)
        if hood is None:
            raise HTTPException(
                status.HTTP_422_UNPROCESSABLE_CONTENT, detail="neighborhood_required"
            )
    return await rankings.user_ranking(
        session, days=days, neighborhood=hood, limit=limit, viewer=viewer
    )
