"""Helpers to put test data in the database (inside the rolled-back test transaction)."""

import uuid
from datetime import UTC, datetime, timedelta

from geoalchemy2.elements import WKTElement
from sqlalchemy.ext.asyncio import AsyncSession

from app.models import Follow, Like, OfficialUpdate, Report, ReportPhoto, Share, User

# Fixed base time, so ordering in tests never depends on now(). It is far in the future
# on purpose: test reports are then always "newest", even with demo data in the database.
BASE_TIME = datetime(2099, 1, 1, 12, 0, tzinfo=UTC)

# Plaça de la Paeria, Lleida
PAERIA = (41.6146, 0.6237)


async def make_user(session: AsyncSession, username: str, **fields) -> User:
    user = User(auth0_sub=f"auth0|{username}-{uuid.uuid4().hex[:8]}", username=username, **fields)
    session.add(user)
    await session.flush()
    return user


async def make_report(
    session: AsyncSession,
    author: User,
    *,
    minutes: int = 0,
    lat: float = PAERIA[0],
    lng: float = PAERIA[1],
    title: str = "Paperera plena",
    category: str = "bins",
    photos: list[str] | None = None,
    **fields,
) -> Report:
    """`minutes`: created at BASE_TIME + minutes. Use it to control ordering."""
    report = Report(
        author_id=author.id,
        title=title,
        category=category,
        location=WKTElement(f"POINT({lng} {lat})", srid=4326),
        created_at=BASE_TIME + timedelta(minutes=minutes),
        **fields,
    )
    session.add(report)
    await session.flush()
    for position, url in enumerate(photos or []):
        session.add(ReportPhoto(report_id=report.id, url=url, position=position))
    await session.flush()
    return report


async def make_follow(session: AsyncSession, follower: User, followee: User, *, minutes: int = 0):
    session.add(
        Follow(
            follower_id=follower.id,
            followee_id=followee.id,
            created_at=BASE_TIME + timedelta(minutes=minutes),
        )
    )
    await session.flush()


async def make_like(session: AsyncSession, user: User, report: Report):
    session.add(Like(user_id=user.id, report_id=report.id))
    report.like_count += 1
    await session.flush()


STATS_PAYLOAD = {"bus_trips": 4, "recycled_kg": 3.6, "reports": 2, "resolved_reports": 1}


async def make_share(
    session: AsyncSession,
    author: User,
    *,
    minutes: int = 0,
    kind: str = "stats",
    text: str | None = None,
    payload: dict | None = None,
) -> Share:
    """`minutes`: created at BASE_TIME + minutes, like make_report, so the two interleave."""
    share = Share(
        author_id=author.id,
        kind=kind,
        text=text,
        payload=STATS_PAYLOAD if payload is None else payload,
        created_at=BASE_TIME + timedelta(minutes=minutes),
    )
    session.add(share)
    await session.flush()
    return share


async def make_update(
    session: AsyncSession,
    report: Report,
    author: User | None,
    *,
    stage: str = "in_progress",
    message: str = "Hi estem treballant.",
    minutes: int = 0,
) -> OfficialUpdate:
    """Only the row: use the API to also change the report's status."""
    update = OfficialUpdate(
        report_id=report.id,
        author_id=author.id if author else None,
        stage=stage,
        message=message,
        created_at=BASE_TIME + timedelta(minutes=minutes),
    )
    session.add(update)
    await session.flush()
    return update
