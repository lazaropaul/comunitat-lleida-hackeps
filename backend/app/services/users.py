"""Queries for public profiles and follower/following lists."""

from fastapi import HTTPException, status
from sqlalchemy import exists, false, func, select, tuple_
from sqlalchemy.ext.asyncio import AsyncSession
from sqlalchemy.orm import aliased

from app.api.pagination import Cursor, paginate
from app.models import Follow, Report, User
from app.schemas.user import ProfileResponse, UserProfile, UserSummary


async def get_user_by_username_or_404(session: AsyncSession, username: str) -> User:
    # Usernames are stored lowercase, so /users/Anna finds "anna".
    user = await session.scalar(select(User).where(User.username == username.strip().lower()))
    if user is None:
        raise HTTPException(status.HTTP_404_NOT_FOUND, detail="user_not_found")
    return user


def _follows(follower_id, followee_id):
    """EXISTS: does follower_id follow followee_id?"""
    return exists().where(Follow.follower_id == follower_id, Follow.followee_id == followee_id)


async def get_profile(session: AsyncSession, user: User, viewer: User | None) -> ProfileResponse:
    viewer_id = viewer.id if viewer else None
    counts = (
        await session.execute(
            select(
                select(func.count())
                .select_from(Report)
                .where(Report.author_id == user.id)
                .scalar_subquery()
                .label("report_count"),
                select(func.count())
                .select_from(Follow)
                .where(Follow.followee_id == user.id)
                .scalar_subquery()
                .label("follower_count"),
                select(func.count())
                .select_from(Follow)
                .where(Follow.follower_id == user.id)
                .scalar_subquery()
                .label("following_count"),
                (_follows(viewer_id, user.id) if viewer_id else false()).label("is_following"),
                (_follows(user.id, viewer_id) if viewer_id else false()).label("follows_you"),
            )
        )
    ).one()

    return ProfileResponse(
        **UserProfile.model_validate(user).model_dump(),
        report_count=counts.report_count,
        follower_count=counts.follower_count,
        following_count=counts.following_count,
        is_me=viewer_id == user.id,
        is_following=counts.is_following,
        follows_you=counts.follows_you,
    )


async def list_follow_connections(
    session: AsyncSession,
    user: User,
    viewer: User | None,
    *,
    direction: str,
    cursor: Cursor | None,
    limit: int,
) -> tuple[list[UserSummary], str | None]:
    """direction="followers": who follows `user`. direction="following": who `user` follows.

    Newest connections first.
    """
    if direction == "followers":
        match_col, other_col = Follow.followee_id, Follow.follower_id
    elif direction == "following":
        match_col, other_col = Follow.follower_id, Follow.followee_id
    else:  # pragma: no cover
        raise ValueError(direction)

    viewer_follow = aliased(Follow)
    is_following = (
        exists().where(viewer_follow.follower_id == viewer.id, viewer_follow.followee_id == User.id)
        if viewer
        else false()
    )

    query = (
        select(
            User.id,
            User.username,
            User.display_name,
            User.avatar_url,
            is_following.label("is_following"),
            Follow.created_at.label("followed_at"),
        )
        .join(Follow, other_col == User.id)
        .where(match_col == user.id)
        .order_by(Follow.created_at.desc(), other_col.desc())
        .limit(limit + 1)
    )
    if cursor:
        query = query.where(tuple_(Follow.created_at, other_col) < tuple_(*cursor))

    rows = (await session.execute(query)).all()
    page, next_cursor = paginate(rows, limit, lambda r: (r.followed_at, r.id))
    items = [
        UserSummary(
            id=r.id,
            username=r.username,
            display_name=r.display_name,
            avatar_url=r.avatar_url,
            is_following=r.is_following,
        )
        for r in page
    ]
    return items, next_cursor
