"""Rankings, from the `points_daily` continuous aggregate (migration 0007).

points_daily holds each user's points per Europe/Madrid day. TimescaleDB refreshes it in
the background and real-time aggregation adds anything newer, so a ranking reads a few
rows per user instead of every award. Welcome points aren't awards, so they don't count.
"""

from sqlalchemy import Integer, column, func, select, table
from sqlalchemy.ext.asyncio import AsyncSession

from app.core import clock
from app.models import User
from app.schemas.points import NeighborhoodScore, UserRanking, UserScore
from app.schemas.report import AuthorSummary
from app.services.points_engine import madrid_day, window_start

points_daily = table(
    "points_daily",
    column("day"),
    column("user_id"),
    column("points", Integer),
    column("actions", Integer),
)


def _since(days: int):
    return window_start(madrid_day(clock.utcnow()), days)


def _author(user: User) -> AuthorSummary:
    # from_attributes, so fields added to AuthorSummary later are filled from the user.
    return AuthorSummary.model_validate(user, from_attributes=True)


async def neighborhood_ranking(session: AsyncSession, days: int) -> list[NeighborhoodScore]:
    """By where users live (users.neighborhood). Users without one aren't counted."""
    points = func.sum(points_daily.c.points)
    rows = (
        await session.execute(
            select(
                User.neighborhood,
                points.label("points"),
                func.count(func.distinct(points_daily.c.user_id)).label("active_neighbours"),
            )
            .join(User, User.id == points_daily.c.user_id)
            .where(points_daily.c.day >= _since(days), User.neighborhood.is_not(None))
            .group_by(User.neighborhood)
            .order_by(points.desc(), User.neighborhood)
        )
    ).all()
    return [NeighborhoodScore(**r._asdict()) for r in rows]


async def user_ranking(
    session: AsyncSession,
    *,
    days: int,
    neighborhood: str | None,
    limit: int,
    viewer: User | None,
) -> UserRanking:
    """Highest first. Ties share a position (1, 2, 2, 4). `neighborhood=None`: the city."""
    totals = (
        select(points_daily.c.user_id, func.sum(points_daily.c.points).label("points"))
        .where(points_daily.c.day >= _since(days))
        .group_by(points_daily.c.user_id)
        .subquery()
    )
    ranked = select(
        totals.c.user_id,
        totals.c.points,
        func.rank().over(order_by=totals.c.points.desc()).label("position"),
    ).join(User, User.id == totals.c.user_id)
    ranked = ranked.where(totals.c.points > 0)
    if neighborhood is not None:
        ranked = ranked.where(User.neighborhood == neighborhood)
    ranked = ranked.subquery()

    rows = (
        await session.execute(
            select(User, ranked.c.points, ranked.c.position)
            .join(ranked, ranked.c.user_id == User.id)
            .order_by(ranked.c.position, User.username)
            .limit(limit)
        )
    ).all()
    items = [UserScore(position=r.position, user=_author(r.User), points=r.points) for r in rows]
    return UserRanking(items=items, me=await _me(session, ranked, viewer, neighborhood))


async def _me(session, ranked, viewer: User | None, neighborhood: str | None) -> UserScore | None:
    """The viewer's own line. Without points yet, they come after everyone who has some."""
    if viewer is None or (neighborhood is not None and viewer.neighborhood != neighborhood):
        return None
    row = (
        await session.execute(
            select(ranked.c.points, ranked.c.position).where(ranked.c.user_id == viewer.id)
        )
    ).one_or_none()
    if row is None:
        position = await session.scalar(select(func.count()).select_from(ranked)) + 1
        return UserScore(position=position, user=_author(viewer), points=0)
    return UserScore(position=row.position, user=_author(viewer), points=row.points)


def default_neighborhood(viewer: User | None, neighborhood: str | None) -> str | None:
    return neighborhood or (viewer.neighborhood if viewer else None)
