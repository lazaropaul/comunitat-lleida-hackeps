"""Helpers to put test data in the database (inside the rolled-back test transaction)."""

import uuid
from datetime import UTC, datetime, timedelta

from geoalchemy2.elements import WKTElement
from sqlalchemy.ext.asyncio import AsyncSession

from app.models import Follow, Like, Report, ReportPhoto, User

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
