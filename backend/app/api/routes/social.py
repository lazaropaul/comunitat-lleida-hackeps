"""Step 6: follows, likes and comments.

Follow and like are idempotent: liking twice is the same as liking once, and so is
unliking something you never liked. That makes retries from a flaky phone network safe.
Counters change in the same transaction as the row, with `count = count + 1` in SQL, so
simultaneous likes are never lost.
"""

import uuid

from fastapi import APIRouter, HTTPException, Response, status
from sqlalchemy import delete, exists, func, select, tuple_, update
from sqlalchemy.dialects.postgresql import insert as pg_insert

from app.api.deps import ClaimsDep, CurrentUserDep, OptionalClaimsDep, OptionalUserDep, SessionDep
from app.api.pagination import (
    DEFAULT_LIMIT,
    CursorQuery,
    LimitQuery,
    Page,
    decode_cursor,
    paginate,
)
from app.core.permissions import Permission
from app.core.security import TokenClaims
from app.models import Comment, Follow, Like, Report, User
from app.models.enums import EventType, Vote
from app.schemas.report import AuthorSummary
from app.schemas.social import (
    CommentCreate,
    CommentOut,
    CommentUpdate,
    FollowState,
    LikeState,
    VoteIn,
    VoteState,
)
from app.schemas.user import UserSummary
from app.services.activity import record_follow_event, record_report_event
from app.services.authors import author_columns, to_author
from app.services.reports import get_report_or_404
from app.services.users import get_user_by_username_or_404, to_user_summary, user_summary_columns
from app.services.votes import current_vote, set_vote

router = APIRouter(tags=["social"])

USER_404 = {404: {"description": "`user_not_found`"}}
REPORT_404 = {404: {"description": "`report_not_found`"}}


def _is_moderator(claims: TokenClaims | None) -> bool:
    return claims is not None and claims.has_permission(Permission.REPORTS_MODERATE)


# --- Follows -------------------------------------------------------------------------------


async def _follow_state(session, follower: User, followee: User) -> FollowState:
    row = (
        await session.execute(
            select(
                exists()
                .where(Follow.follower_id == follower.id, Follow.followee_id == followee.id)
                .label("following"),
                select(func.count())
                .select_from(Follow)
                .where(Follow.followee_id == followee.id)
                .scalar_subquery()
                .label("follower_count"),
            )
        )
    ).one()
    return FollowState(following=row.following, follower_count=row.follower_count)


@router.post(
    "/users/{username}/follow",
    response_model=FollowState,
    responses=USER_404 | {422: {"description": "`cannot_follow_yourself`"}},
)
async def follow_user(username: str, user: CurrentUserDep, session: SessionDep) -> FollowState:
    target = await get_user_by_username_or_404(session, username)
    if target.id == user.id:
        raise HTTPException(status.HTTP_422_UNPROCESSABLE_CONTENT, detail="cannot_follow_yourself")

    created = await session.scalar(
        pg_insert(Follow)
        .values(follower_id=user.id, followee_id=target.id)
        .on_conflict_do_nothing()
        .returning(Follow.follower_id)
    )
    if created:
        record_follow_event(session, actor_id=user.id, target_user_id=target.id)
    await session.commit()
    return await _follow_state(session, user, target)


@router.delete("/users/{username}/follow", response_model=FollowState, responses=USER_404)
async def unfollow_user(username: str, user: CurrentUserDep, session: SessionDep) -> FollowState:
    target = await get_user_by_username_or_404(session, username)
    await session.execute(
        delete(Follow).where(Follow.follower_id == user.id, Follow.followee_id == target.id)
    )
    await session.commit()
    return await _follow_state(session, user, target)


# --- Votes and likes ------------------------------------------------------------------------


async def _vote_state(session, report: Report, user: User) -> VoteState:
    await session.refresh(report)
    return VoteState(
        my_vote=await current_vote(session, report.id, user.id),
        like_count=report.like_count,
        no_support_count=report.no_support_count,
    )


@router.put(
    "/reports/{report_id}/vote",
    response_model=VoteState,
    responses=REPORT_404 | {422: {"description": "`cannot_vote_own_report`"}},
)
async def vote_report(
    report_id: uuid.UUID, body: VoteIn, user: CurrentUserDep, session: SessionDep
) -> VoteState:
    """Your one vote on someone else's report: `support`, `no_support`, or `null` to remove it.

    A new vote replaces the previous one. Safe to repeat.
    """
    report = await get_report_or_404(session, report_id)
    if body.vote is not None and report.author_id == user.id:
        raise HTTPException(status.HTTP_422_UNPROCESSABLE_CONTENT, detail="cannot_vote_own_report")
    await set_vote(session, report, user.id, body.vote)
    await session.commit()
    return await _vote_state(session, report, user)


@router.post(
    "/reports/{report_id}/like",
    response_model=LikeState,
    responses=REPORT_404 | {422: {"description": "`cannot_like_own_report`"}},
)
async def like_report(report_id: uuid.UUID, user: CurrentUserDep, session: SessionDep) -> LikeState:
    """Same as voting `support` ("I've seen this too"). Replaces a no-support vote."""
    report = await get_report_or_404(session, report_id)
    if report.author_id == user.id:
        # Keeps "popular" honest: support is someone else confirming the problem.
        raise HTTPException(status.HTTP_422_UNPROCESSABLE_CONTENT, detail="cannot_like_own_report")
    await set_vote(session, report, user.id, Vote.SUPPORT)
    await session.commit()
    await session.refresh(report)
    return LikeState(liked=True, like_count=report.like_count)


@router.delete("/reports/{report_id}/like", response_model=LikeState, responses=REPORT_404)
async def unlike_report(
    report_id: uuid.UUID, user: CurrentUserDep, session: SessionDep
) -> LikeState:
    """Removes your support vote. A no-support vote is left as it is."""
    report = await get_report_or_404(session, report_id)
    if await current_vote(session, report.id, user.id) == Vote.SUPPORT:
        await set_vote(session, report, user.id, None)
    await session.commit()
    await session.refresh(report)
    return LikeState(liked=False, like_count=report.like_count)


@router.get(
    "/reports/{report_id}/likes",
    response_model=Page[UserSummary],
    responses=REPORT_404 | {400: {"description": "`invalid_cursor`"}},
)
async def list_likes(
    report_id: uuid.UUID,
    session: SessionDep,
    viewer: OptionalUserDep,
    cursor: CursorQuery = None,
    limit: LimitQuery = DEFAULT_LIMIT,
) -> Page[UserSummary]:
    """Who liked this report, most recent first."""
    after = decode_cursor(cursor)
    report = await get_report_or_404(session, report_id)

    query = (
        select(*user_summary_columns(viewer), Like.created_at.label("liked_at"))
        .join(Like, Like.user_id == User.id)
        .where(Like.report_id == report.id)
        .order_by(Like.created_at.desc(), Like.user_id.desc())
        .limit(limit + 1)
    )
    if after:
        query = query.where(tuple_(Like.created_at, Like.user_id) < tuple_(*after))

    rows = (await session.execute(query)).all()
    page, next_cursor = paginate(rows, limit, lambda r: (r.liked_at, r.id))
    return Page(items=[to_user_summary(r) for r in page], next_cursor=next_cursor)


# --- Comments ------------------------------------------------------------------------------


def _can_delete_comment(
    comment_author_id, report_author_id, viewer: User | None, claims: TokenClaims | None
) -> bool:
    if viewer is None:
        return False
    return viewer.id in (comment_author_id, report_author_id) or _is_moderator(claims)


@router.get(
    "/reports/{report_id}/comments",
    response_model=Page[CommentOut],
    responses=REPORT_404 | {400: {"description": "`invalid_cursor`"}},
)
async def list_comments(
    report_id: uuid.UUID,
    session: SessionDep,
    viewer: OptionalUserDep,
    claims: OptionalClaimsDep,
    cursor: CursorQuery = None,
    limit: LimitQuery = DEFAULT_LIMIT,
) -> Page[CommentOut]:
    """Comments in conversation order: oldest first."""
    after = decode_cursor(cursor)
    report = await get_report_or_404(session, report_id)
    query = (
        select(
            Comment.id,
            Comment.body,
            Comment.created_at,
            Comment.edited_at,
            Comment.is_official,
            *author_columns(),
        )
        .join(User, User.id == Comment.author_id)
        .where(Comment.report_id == report.id)
        .order_by(Comment.created_at, Comment.id)
        .limit(limit + 1)
    )
    if after:
        query = query.where(tuple_(Comment.created_at, Comment.id) > tuple_(*after))

    rows = (await session.execute(query)).all()
    page, next_cursor = paginate(rows, limit, lambda r: (r.created_at, r.id))
    return Page(
        items=[
            CommentOut(
                id=r.id,
                body=r.body,
                created_at=r.created_at,
                edited_at=r.edited_at,
                is_official=r.is_official,
                author=to_author(r),
                can_edit=viewer is not None and r.author_id == viewer.id,
                can_delete=_can_delete_comment(r.author_id, report.author_id, viewer, claims),
            )
            for r in page
        ],
        next_cursor=next_cursor,
    )


def _own_comment_out(comment: Comment, user: User) -> CommentOut:
    """A comment as its author sees it (they can edit and delete it)."""
    return CommentOut(
        id=comment.id,
        body=comment.body,
        created_at=comment.created_at,
        edited_at=comment.edited_at,
        is_official=comment.is_official,
        author=AuthorSummary.model_validate(user, from_attributes=True),
        can_edit=True,
        can_delete=True,
    )


@router.post(
    "/reports/{report_id}/comments",
    response_model=CommentOut,
    status_code=status.HTTP_201_CREATED,
    responses=REPORT_404,
)
async def create_comment(
    report_id: uuid.UUID,
    body: CommentCreate,
    user: CurrentUserDep,
    claims: ClaimsDep,
    session: SessionDep,
) -> CommentOut:
    """Staff comments (`reports:moderate`) are marked `is_official`: the app pins them."""
    report = await get_report_or_404(session, report_id)
    comment = Comment(
        report_id=report.id,
        author_id=user.id,
        body=body.body,
        is_official=_is_moderator(claims),
    )
    session.add(comment)
    await session.execute(
        update(Report)
        .where(Report.id == report.id)
        .values(comment_count=Report.comment_count + 1)
        .execution_options(synchronize_session=False)
    )
    record_report_event(session, EventType.COMMENTED, actor_id=user.id, report=report)
    await session.commit()
    await session.refresh(comment)
    return _own_comment_out(comment, user)


COMMENT_404 = {404: {"description": "`comment_not_found` or `report_not_found`"}}


async def _get_comment_or_404(session, report: Report, comment_id: uuid.UUID) -> Comment:
    comment = await session.get(Comment, comment_id)
    if comment is None or comment.report_id != report.id:
        raise HTTPException(status.HTTP_404_NOT_FOUND, detail="comment_not_found")
    return comment


@router.patch(
    "/reports/{report_id}/comments/{comment_id}",
    response_model=CommentOut,
    responses=COMMENT_404 | {403: {"description": "`not_allowed`"}},
)
async def edit_comment(
    report_id: uuid.UUID,
    comment_id: uuid.UUID,
    body: CommentUpdate,
    user: CurrentUserDep,
    session: SessionDep,
) -> CommentOut:
    """Only the author can edit, not moderators: words must stay the author's own."""
    report = await get_report_or_404(session, report_id)
    comment = await _get_comment_or_404(session, report, comment_id)
    if comment.author_id != user.id:
        raise HTTPException(status.HTTP_403_FORBIDDEN, detail="not_allowed")

    comment.body = body.body
    comment.edited_at = func.now()
    await session.commit()
    await session.refresh(comment)
    return _own_comment_out(comment, user)


@router.delete(
    "/reports/{report_id}/comments/{comment_id}",
    status_code=status.HTTP_204_NO_CONTENT,
    responses=COMMENT_404 | {403: {"description": "`not_allowed`"}},
)
async def delete_comment(
    report_id: uuid.UUID,
    comment_id: uuid.UUID,
    user: CurrentUserDep,
    claims: ClaimsDep,
    session: SessionDep,
) -> Response:
    """The comment's author, the report's author, or a moderator can delete it."""
    report = await get_report_or_404(session, report_id)
    comment = await _get_comment_or_404(session, report, comment_id)
    if not _can_delete_comment(comment.author_id, report.author_id, user, claims):
        raise HTTPException(status.HTTP_403_FORBIDDEN, detail="not_allowed")

    await session.delete(comment)
    await session.execute(
        update(Report)
        .where(Report.id == report.id)
        .values(comment_count=func.greatest(Report.comment_count - 1, 0))
        .execution_options(synchronize_session=False)
    )
    await session.commit()
    return Response(status_code=status.HTTP_204_NO_CONTENT)
