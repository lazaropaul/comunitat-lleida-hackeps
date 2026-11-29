"""Queries for public profiles and follower/following lists."""

import uuid
from datetime import timedelta

from fastapi import HTTPException, status
from sqlalchemy import Row, exists, false, func, select, tuple_
from sqlalchemy.ext.asyncio import AsyncSession
from sqlalchemy.orm import aliased

from app.api.pagination import Cursor, paginate
from app.core import clock
from app.models import ActivityEvent, Follow, Report, User
from app.schemas.user import ProfileResponse, UserProfile, UserSummary
from app.services.points import active_days, earned_points
from app.services.points_engine import level_for, madrid_day, streak_state
from app.services.wrap import weekly_stats


async def get_user_by_username_or_404(session: AsyncSession, username: str) -> User:
    # Usernames are stored lowercase, so /users/Anna finds "anna".
    user = await session.scalar(select(User).where(User.username == username.strip().lower()))
    if user is None:
        raise HTTPException(status.HTTP_404_NOT_FOUND, detail="user_not_found")
    return user


async def get_user_by_id_or_404(session: AsyncSession, user_id: uuid.UUID) -> User:
    user = await session.get(User, user_id)
    if user is None:
        raise HTTPException(status.HTTP_404_NOT_FOUND, detail="user_not_found")
    return user


def user_summary_columns(viewer: User | None) -> tuple:
    """The columns `to_user_summary` needs. Join or select from `User` yourself."""
    viewer_follow = aliased(Follow)
    is_following = (
        exists().where(viewer_follow.follower_id == viewer.id, viewer_follow.followee_id == User.id)
        if viewer
        else false()
    )
    return (
        User.id,
        User.username,
        User.display_name,
        User.avatar_url,
        User.neighborhood,
        is_following.label("is_following"),
    )


def to_user_summary(row: Row) -> UserSummary:
    return UserSummary(
        id=row.id,
        username=row.username,
        display_name=row.display_name,
        avatar_url=row.avatar_url,
        neighborhood=row.neighborhood,
        is_following=row.is_following,
    )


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
    # Three indexed queries on the ledger, as /me/points and /me/stats/weekly do.
    points = await earned_points(session, user.id)
    today = madrid_day(clock.utcnow())
    streak = streak_state(await active_days(session, user.id, today), today)

    return ProfileResponse(
        **UserProfile.model_validate(user).model_dump(),
        report_count=counts.report_count,
        follower_count=counts.follower_count,
        following_count=counts.following_count,
        is_me=viewer_id == user.id,
        is_following=counts.is_following,
        follows_you=counts.follows_you,
        points=points,
        level=level_for(points),
        streak_days=streak.days,
        week_stats=await weekly_stats(session, user.id),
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

    query = (
        select(*user_summary_columns(viewer), Follow.created_at.label("followed_at"))
        .join(Follow, other_col == User.id)
        .where(match_col == user.id)
        .order_by(Follow.created_at.desc(), other_col.desc())
        .limit(limit + 1)
    )
    if cursor:
        query = query.where(tuple_(Follow.created_at, other_col) < tuple_(*cursor))

    rows = (await session.execute(query)).all()
    page, next_cursor = paginate(rows, limit, lambda r: (r.followed_at, r.id))
    return [to_user_summary(r) for r in page], next_cursor


async def list_active_users(
    session: AsyncSession, viewer: User | None, *, hours: int, limit: int
) -> list[UserSummary]:
    """People who did anything (as the actor of an event) in the last `hours`, latest first.

    The time filter lets TimescaleDB skip old chunks. Events have no foreign keys, so the
    join also drops deleted accounts.
    """
    last_active = func.max(ActivityEvent.occurred_at)
    query = (
        select(*user_summary_columns(viewer))
        .join(ActivityEvent, ActivityEvent.actor_id == User.id)
        .where(ActivityEvent.occurred_at >= func.now() - timedelta(hours=hours))
        .group_by(User.id)
        .order_by(last_active.desc(), User.id)
        .limit(limit)
    )
    if viewer:
        query = query.where(User.id != viewer.id)
    return [to_user_summary(r) for r in (await session.execute(query)).all()]
