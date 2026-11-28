"""Step 9: public city statistics, powered by TimescaleDB. See app/services/stats.py."""

from typing import Annotated

from fastapi import APIRouter, Query

from app.api.deps import SessionDep
from app.models.enums import ReportCategory
from app.schemas.stats import (
    Bucket,
    CategoryStats,
    NeighborhoodStats,
    ResolutionStats,
    Summary,
    Timeline,
)
from app.services import stats

router = APIRouter(prefix="/stats", tags=["stats"])

Days = Annotated[int, Query(ge=1, le=365, description="Time window in days, including today")]


@router.get("/summary", response_model=Summary)
async def get_summary(session: SessionDep) -> Summary:
    """Headline numbers for a "city health" screen."""
    return await stats.summary(session)


@router.get("/timeline", response_model=Timeline)
async def get_timeline(
    session: SessionDep,
    days: Days = 30,
    bucket: Bucket = Bucket.DAY,
    category: ReportCategory | None = None,
    neighborhood: Annotated[str | None, Query(max_length=80)] = None,
) -> Timeline:
    """Reports created and resolved, likes and comments per day or week. Gaps are 0."""
    return await stats.timeline(
        session, days=days, bucket=bucket, category=category, neighborhood=neighborhood
    )


@router.get("/categories", response_model=list[CategoryStats])
async def get_categories(session: SessionDep, days: Days = 30) -> list[CategoryStats]:
    """Every category, with open reports now and activity in the window."""
    return await stats.by_category(session, days=days)


@router.get("/neighborhoods", response_model=list[NeighborhoodStats])
async def get_neighborhoods(session: SessionDep, days: Days = 30) -> list[NeighborhoodStats]:
    """Neighbourhoods ranked by open reports: where the city needs attention."""
    return await stats.by_neighborhood(session, days=days)


@router.get("/resolution", response_model=list[ResolutionStats])
async def get_resolution(
    session: SessionDep,
    days: Days = 90,
    neighborhood: Annotated[str | None, Query(max_length=80)] = None,
) -> list[ResolutionStats]:
    """Median and average time to resolve, per category, fastest first."""
    return await stats.resolution_times(session, days=days, neighborhood=neighborhood)
