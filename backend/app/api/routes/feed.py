"""Step 7: the home feed and explore (trending)."""

from typing import Annotated

from fastapi import APIRouter, Query
from sqlalchemy import or_, select, tuple_

from app.api.deps import CurrentUserDep, OptionalUserDep, SessionDep
from app.api.pagination import (
    DEFAULT_LIMIT,
    MAX_LIMIT,
    CursorQuery,
    LimitQuery,
    Page,
    decode_cursor,
    paginate,
)
from app.models import Follow, Report
from app.models.enums import ReportCategory, ReportStatus
from app.schemas.report import ReportSummary, TrendingReport
from app.services.official_updates import attach_updates
from app.services.reports import report_summaries, report_summary_select, to_report_summary
from app.services.trending import TrendingWindow, trending_select

router = APIRouter(tags=["feed"])

BAD_CURSOR = {400: {"description": "`invalid_cursor`"}}


@router.get("/feed", response_model=Page[ReportSummary], responses=BAD_CURSOR)
async def get_feed(
    user: CurrentUserDep,
    session: SessionDep,
    cursor: CursorQuery = None,
    limit: LimitQuery = DEFAULT_LIMIT,
) -> Page[ReportSummary]:
    """Reports from people you follow, plus your own, newest first.

    Empty when you follow nobody yet: show /explore instead.
    """
    after = decode_cursor(cursor)
    followed = select(Follow.followee_id).where(Follow.follower_id == user.id)
    query = (
        report_summary_select(user.id)
        .where(or_(Report.author_id.in_(followed), Report.author_id == user.id))
        .order_by(Report.created_at.desc(), Report.id.desc())
        .limit(limit + 1)
    )
    if after:
        query = query.where(tuple_(Report.created_at, Report.id) < tuple_(*after))

    rows = (await session.execute(query)).all()
    page, next_cursor = paginate(rows, limit, lambda r: (r.created_at, r.id))
    return Page(items=await report_summaries(session, page), next_cursor=next_cursor)


def to_trending(row) -> TrendingReport:
    return TrendingReport(
        **to_report_summary(row).model_dump(),
        trending_score=row.trending_score,
        recent_likes=row.recent_likes,
        recent_comments=row.recent_comments,
    )


@router.get("/explore", response_model=list[TrendingReport])
async def explore(
    session: SessionDep,
    viewer: OptionalUserDep,
    window: TrendingWindow = TrendingWindow.WEEK,
    category: Annotated[list[ReportCategory] | None, Query()] = None,
    status_: Annotated[list[ReportStatus] | None, Query(alias="status")] = None,
    limit: Annotated[int, Query(ge=1, le=MAX_LIMIT)] = DEFAULT_LIMIT,
) -> list[TrendingReport]:
    """Trending: the reports with the most new likes and comments in the window.

    Each person counts once per report, and undone likes don't count.
    """
    query = trending_select(window, viewer.id if viewer else None).limit(limit)
    if category:
        query = query.where(Report.category.in_([c.value for c in category]))
    if status_:
        query = query.where(Report.status.in_([s.value for s in status_]))
    rows = (await session.execute(query)).all()
    return await attach_updates(session, [to_trending(r) for r in rows])
