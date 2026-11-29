import uuid
from typing import Annotated

from fastapi import APIRouter, Query
from sqlalchemy import tuple_

from app.api.deps import OptionalUserDep, SessionDep
from app.api.pagination import (
    DEFAULT_LIMIT,
    MAX_LIMIT,
    CursorQuery,
    LimitQuery,
    Page,
    decode_cursor,
    paginate,
)
from app.models import Report
from app.schemas.posts import Items
from app.schemas.report import ReportSummary
from app.schemas.user import ProfileResponse, UserSummary
from app.services.reports import report_summaries, report_summary_select
from app.services.users import (
    get_profile,
    get_user_by_id_or_404,
    get_user_by_username_or_404,
    list_active_users,
    list_follow_connections,
)

router = APIRouter(prefix="/users", tags=["users"])

NOT_FOUND = {404: {"description": "`user_not_found`"}}
BAD_CURSOR = {400: {"description": "`invalid_cursor`"}}


# These two come before /{username}, which would otherwise catch "active" and "by-id".


@router.get("/active", response_model=Items[UserSummary])
async def get_active_users(
    session: SessionDep,
    viewer: OptionalUserDep,
    hours: Annotated[int, Query(ge=1, le=168, description="How far back to look")] = 24,
    limit: Annotated[int, Query(ge=1, le=MAX_LIMIT)] = 20,
) -> Items[UserSummary]:
    """People with any activity in the last `hours`, most recent first, without you.

    Not paginated.
    """
    return Items(items=await list_active_users(session, viewer, hours=hours, limit=limit))


@router.get("/by-id/{user_id}", response_model=ProfileResponse, responses=NOT_FOUND)
async def get_user_profile_by_id(
    user_id: uuid.UUID, session: SessionDep, viewer: OptionalUserDep
) -> ProfileResponse:
    """The same as /users/{username}, for when you only have the id (e.g. a report's author)."""
    user = await get_user_by_id_or_404(session, user_id)
    return await get_profile(session, user, viewer)


@router.get("/{username}", response_model=ProfileResponse, responses=NOT_FOUND)
async def get_user_profile(
    username: str, session: SessionDep, viewer: OptionalUserDep
) -> ProfileResponse:
    """A public profile with counts. Logged in, it also says whether you follow each other."""
    user = await get_user_by_username_or_404(session, username)
    return await get_profile(session, user, viewer)


@router.get(
    "/{username}/reports",
    response_model=Page[ReportSummary],
    responses=NOT_FOUND | BAD_CURSOR,
)
async def get_user_reports(
    username: str,
    session: SessionDep,
    viewer: OptionalUserDep,
    cursor: CursorQuery = None,
    limit: LimitQuery = DEFAULT_LIMIT,
) -> Page[ReportSummary]:
    """The user's reports, newest first."""
    after = decode_cursor(cursor)
    user = await get_user_by_username_or_404(session, username)

    query = (
        report_summary_select(viewer.id if viewer else None)
        .where(Report.author_id == user.id)
        .order_by(Report.created_at.desc(), Report.id.desc())
        .limit(limit + 1)
    )
    if after:
        query = query.where(tuple_(Report.created_at, Report.id) < tuple_(*after))

    rows = (await session.execute(query)).all()
    page, next_cursor = paginate(rows, limit, lambda r: (r.created_at, r.id))
    return Page(items=await report_summaries(session, page), next_cursor=next_cursor)


async def _connections(username, session, viewer, cursor, limit, direction) -> Page[UserSummary]:
    after = decode_cursor(cursor)
    user = await get_user_by_username_or_404(session, username)
    items, next_cursor = await list_follow_connections(
        session, user, viewer, direction=direction, cursor=after, limit=limit
    )
    return Page(items=items, next_cursor=next_cursor)


@router.get(
    "/{username}/followers",
    response_model=Page[UserSummary],
    responses=NOT_FOUND | BAD_CURSOR,
)
async def get_followers(
    username: str,
    session: SessionDep,
    viewer: OptionalUserDep,
    cursor: CursorQuery = None,
    limit: LimitQuery = DEFAULT_LIMIT,
) -> Page[UserSummary]:
    """Who follows this user, most recent first."""
    return await _connections(username, session, viewer, cursor, limit, "followers")


@router.get(
    "/{username}/following",
    response_model=Page[UserSummary],
    responses=NOT_FOUND | BAD_CURSOR,
)
async def get_following(
    username: str,
    session: SessionDep,
    viewer: OptionalUserDep,
    cursor: CursorQuery = None,
    limit: LimitQuery = DEFAULT_LIMIT,
) -> Page[UserSummary]:
    """Who this user follows, most recent first."""
    return await _connections(username, session, viewer, cursor, limit, "following")
