"""Containers added by citizens: map queries, creating with a daily limit, deleting.

`created_at` comes from `app.core.clock`, so tests can move time across a Madrid midnight.
"""

import uuid

from fastapi import HTTPException, status
from geoalchemy2 import Geography, Geometry
from sqlalchemy import Row, Select, cast, func, select
from sqlalchemy.dialects.postgresql import insert as pg_insert
from sqlalchemy.ext.asyncio import AsyncSession

from app.core import clock
from app.models import Poi, User
from app.schemas.poi import PoiIn, PoiOut
from app.services.authors import author_columns, to_author
from app.services.points_engine import madrid_day, madrid_midnight
from app.services.reports import make_point

# Per user and Europe/Madrid day.
DAILY_LIMIT = 20


def poi_select() -> Select:
    """One row per POI with its author. Add your own WHERE / ORDER BY / LIMIT."""
    point = cast(Poi.location, Geometry)
    return select(
        Poi.id,
        Poi.layer,
        func.ST_Y(point).label("lat"),
        func.ST_X(point).label("lon"),
        Poi.name,
        Poi.tags,
        Poi.created_at,
        *author_columns(),
    ).outerjoin(User, User.id == Poi.author_id)


def to_poi_out(row: Row) -> PoiOut:
    return PoiOut(
        id=row.id,
        layer=row.layer,
        lat=row.lat,
        lon=row.lon,
        name=row.name,
        tags=row.tags,
        author=to_author(row),
        created_at=row.created_at,
    )


async def pois_in_bbox(
    session: AsyncSession, bbox: tuple[float, float, float, float], limit: int
) -> tuple[list[PoiOut], bool]:
    """Newest first. Returns (items, truncated). Uses the GIST index."""
    envelope = cast(func.ST_MakeEnvelope(*bbox, 4326), Geography)
    rows = (
        await session.execute(
            poi_select()
            .where(func.ST_Intersects(Poi.location, envelope))
            .order_by(Poi.created_at.desc(), Poi.id.desc())
            .limit(limit + 1)
        )
    ).all()
    return [to_poi_out(r) for r in rows[:limit]], len(rows) > limit


async def get_poi(session: AsyncSession, poi_id: str) -> PoiOut | None:
    row = (await session.execute(poi_select().where(Poi.id == poi_id))).one_or_none()
    return to_poi_out(row) if row else None


def _conflict() -> HTTPException:
    return HTTPException(status.HTTP_409_CONFLICT, detail="poi_exists")


async def create_poi(session: AsyncSession, user_id: uuid.UUID, body: PoiIn) -> PoiOut:
    """Checks the id and the daily limit, then inserts. Callers commit."""
    # One request at a time per user, so two uploads can't both pass the limit.
    await session.execute(
        select(func.pg_advisory_xact_lock(func.hashtextextended(f"pois:{user_id}", 0)))
    )
    if await session.get(Poi, body.id) is not None:
        raise _conflict()

    now = clock.utcnow()
    today = await session.scalar(
        select(func.count()).where(
            Poi.author_id == user_id, Poi.created_at >= madrid_midnight(madrid_day(now))
        )
    )
    if today >= DAILY_LIMIT:
        raise HTTPException(status.HTTP_429_TOO_MANY_REQUESTS, detail="daily_limit_reached")

    # ON CONFLICT: someone else may have used the same id since the check above.
    inserted = await session.scalar(
        pg_insert(Poi)
        .values(
            id=body.id,
            author_id=user_id,
            layer=body.layer.value,
            location=make_point(body.lat, body.lon),
            name=body.name,
            tags=body.tags,
            created_at=now,
        )
        .on_conflict_do_nothing(index_elements=[Poi.id])
        .returning(Poi.id)
    )
    if inserted is None:
        raise _conflict()
    return await get_poi(session, body.id)


async def delete_poi(
    session: AsyncSession, poi_id: str, user_id: uuid.UUID, *, is_moderator: bool
) -> None:
    """The author or a moderator. Callers commit."""
    poi = await session.get(Poi, poi_id)
    if poi is None:
        raise HTTPException(status.HTTP_404_NOT_FOUND, detail="poi_not_found")
    if poi.author_id != user_id and not is_moderator:
        raise HTTPException(status.HTTP_403_FORBIDDEN, detail="not_allowed")
    await session.delete(poi)
