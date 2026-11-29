"""The app's feed (`/posts`: reports and share posts mixed) and share posts.

Share likes are idempotent like report likes, so retries from a flaky network are safe.
"""

import uuid
from typing import Annotated

from fastapi import APIRouter, HTTPException, Query, Response, status
from sqlalchemy import or_, select

from app.api.deps import (
    ClaimsDep,
    CurrentUserDep,
    OptionalClaimsDep,
    OptionalUserDep,
    SessionDep,
    get_claims,
    get_current_user,
)
from app.api.pagination import DEFAULT_LIMIT, CursorQuery, LimitQuery, decode_cursor
from app.core.permissions import Permission
from app.models import Follow, Report, Share, User
from app.schemas.posts import FeedScope, PostPage, ShareCreate, ShareOut
from app.schemas.social import LikeState
from app.services.posts import list_posts
from app.services.shares import get_share_or_404, get_share_out, set_share_like
from app.services.users import get_user_by_username_or_404

router = APIRouter(tags=["posts"])

BAD_CURSOR = {400: {"description": "`invalid_cursor`"}}
SHARE_404 = {404: {"description": "`share_not_found`"}}


# --- The feed ------------------------------------------------------------------------------


@router.get(
    "/posts",
    response_model=PostPage,
    responses=BAD_CURSOR
    | {
        401: {"description": "`not_authenticated` (scope=following)"},
        403: {"description": "`onboarding_required` (scope=following)"},
        422: {"description": "`neighborhood_required` (scope=neighborhood)"},
    },
)
async def get_posts(
    session: SessionDep,
    viewer: OptionalUserDep,
    claims: OptionalClaimsDep,
    scope: FeedScope = FeedScope.EXPLORE,
    neighborhood: Annotated[
        str | None, Query(max_length=80, description="scope=neighborhood; defaults to yours")
    ] = None,
    cursor: CursorQuery = None,
    limit: LimitQuery = DEFAULT_LIMIT,
) -> PostPage:
    """Reports and share posts, newest first. Each item is `{"type": "report", "report": …}`
    or `{"type": "share", "share": …}`.

    - `explore`: everything.
    - `following`: people you follow, plus yourself. Needs a profile.
    - `neighborhood`: reports in the neighbourhood, and shares by people who live there.
    """
    after = decode_cursor(cursor)
    reports_where, shares_where = [], []

    if scope is FeedScope.FOLLOWING:
        # The same 401 / 403 as any route that needs a profile.
        user = viewer or await get_current_user(await get_claims(claims), session)
        followed = select(Follow.followee_id).where(Follow.follower_id == user.id)
        reports_where.append(or_(Report.author_id.in_(followed), Report.author_id == user.id))
        shares_where.append(or_(Share.author_id.in_(followed), Share.author_id == user.id))
    elif scope is FeedScope.NEIGHBORHOOD:
        hood = (neighborhood or "").strip() or (viewer.neighborhood if viewer else None)
        if not hood:
            raise HTTPException(
                status.HTTP_422_UNPROCESSABLE_CONTENT, detail="neighborhood_required"
            )
        neighbours = select(User.id).where(User.neighborhood == hood)
        reports_where.append(Report.neighborhood == hood)
        shares_where.append(Share.author_id.in_(neighbours))

    items, next_cursor = await list_posts(
        session,
        viewer_id=viewer.id if viewer else None,
        reports_where=reports_where,
        shares_where=shares_where,
        cursor=after,
        limit=limit,
    )
    return PostPage(items=items, next_cursor=next_cursor)


@router.get(
    "/users/{username}/posts",
    response_model=PostPage,
    responses=BAD_CURSOR | {404: {"description": "`user_not_found`"}},
)
async def get_user_posts(
    username: str,
    session: SessionDep,
    viewer: OptionalUserDep,
    cursor: CursorQuery = None,
    limit: LimitQuery = DEFAULT_LIMIT,
) -> PostPage:
    """One person's reports and share posts, newest first: their profile's feed."""
    after = decode_cursor(cursor)
    user = await get_user_by_username_or_404(session, username)
    items, next_cursor = await list_posts(
        session,
        viewer_id=viewer.id if viewer else None,
        reports_where=[Report.author_id == user.id],
        shares_where=[Share.author_id == user.id],
        cursor=after,
        limit=limit,
    )
    return PostPage(items=items, next_cursor=next_cursor)


# --- Share posts ---------------------------------------------------------------------------


@router.post(
    "/shares",
    response_model=ShareOut,
    status_code=status.HTTP_201_CREATED,
    responses={422: {"description": "Invalid fields, or `payload_too_large` (over 10 KB)"}},
)
async def create_share(body: ShareCreate, user: CurrentUserDep, session: SessionDep) -> ShareOut:
    """Share your stats, monthly wrap or an achievement. `payload` is stored as sent."""
    share = Share(author_id=user.id, kind=body.kind.value, text=body.text, payload=body.payload)
    session.add(share)
    await session.commit()
    return await get_share_out(session, share.id, user.id)


@router.delete(
    "/shares/{share_id}",
    status_code=status.HTTP_204_NO_CONTENT,
    responses=SHARE_404 | {403: {"description": "`not_allowed`"}},
)
async def delete_share(
    share_id: uuid.UUID, user: CurrentUserDep, claims: ClaimsDep, session: SessionDep
) -> Response:
    """The author or staff (`reports:moderate`) can delete. Its likes go with it."""
    share = await get_share_or_404(session, share_id)
    if share.author_id != user.id and not claims.has_permission(Permission.REPORTS_MODERATE):
        raise HTTPException(status.HTTP_403_FORBIDDEN, detail="not_allowed")
    await session.delete(share)
    await session.commit()
    return Response(status_code=status.HTTP_204_NO_CONTENT)


async def _like(session, share_id: uuid.UUID, user: User, liked: bool) -> LikeState:
    share = await get_share_or_404(session, share_id)
    await set_share_like(session, share, user.id, liked)
    await session.commit()
    await session.refresh(share)
    return LikeState(liked=liked, like_count=share.like_count)


@router.post("/shares/{share_id}/like", response_model=LikeState, responses=SHARE_404)
async def like_share(share_id: uuid.UUID, user: CurrentUserDep, session: SessionDep) -> LikeState:
    """Safe to repeat. Your own posts can be liked too (unlike reports, it's not a vote)."""
    return await _like(session, share_id, user, True)


@router.delete("/shares/{share_id}/like", response_model=LikeState, responses=SHARE_404)
async def unlike_share(share_id: uuid.UUID, user: CurrentUserDep, session: SessionDep) -> LikeState:
    """Safe to repeat."""
    return await _like(session, share_id, user, False)
