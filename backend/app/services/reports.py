"""Queries that return reports in the shape the app shows them."""

import uuid
from collections.abc import Sequence

from fastapi import HTTPException, status
from geoalchemy2 import Geography, Geometry
from geoalchemy2.elements import WKTElement
from sqlalchemy import Row, Select, case, cast, exists, false, func, literal, null, select
from sqlalchemy.ext.asyncio import AsyncSession

from app.models import Like, Rejection, Report, ReportPhoto, User
from app.models.enums import Vote
from app.schemas.report import PhotoOut, ReportDetail, ReportSummary
from app.services.authors import author_columns, to_author
from app.services.official_updates import attach_updates


def make_point(lat: float, lng: float) -> WKTElement:
    # WKT is "longitude latitude" order, the opposite of how people usually say it.
    return WKTElement(f"POINT({lng} {lat})", srid=4326)


def report_summary_select(viewer_id: uuid.UUID | None) -> Select:
    """One row per report with everything a list item needs, in one query.

    Add your own WHERE / ORDER BY / LIMIT. `viewer_id` fills in `liked_by_me` and `my_vote`.
    The official updates are not in the row: fill them with `attach_updates` per page.
    """
    cover_photo = (
        select(ReportPhoto.url)
        .where(ReportPhoto.report_id == Report.id)
        .order_by(ReportPhoto.position)
        .limit(1)
        .scalar_subquery()
    )
    if viewer_id is not None:
        liked_by_me = exists().where(Like.report_id == Report.id, Like.user_id == viewer_id)
        rejected_by_me = exists().where(
            Rejection.report_id == Report.id, Rejection.user_id == viewer_id
        )
        my_vote = case(
            (liked_by_me, literal(Vote.SUPPORT.value)),
            (rejected_by_me, literal(Vote.NO_SUPPORT.value)),
            else_=null(),
        )
    else:
        liked_by_me, my_vote = false(), null()
    point = cast(Report.location, Geometry)

    return select(
        Report.id,
        Report.title,
        Report.incident_type,
        Report.category,
        Report.status,
        func.ST_Y(point).label("latitude"),
        func.ST_X(point).label("longitude"),
        Report.poi_id,
        Report.address,
        Report.neighborhood,
        cover_photo.label("cover_photo_url"),
        Report.like_count,
        Report.no_support_count,
        Report.comment_count,
        liked_by_me.label("liked_by_me"),
        my_vote.label("my_vote"),
        Report.created_at,
        *author_columns(),
    ).join(User, User.id == Report.author_id)


def to_report_summary(row: Row) -> ReportSummary:
    return ReportSummary(
        id=row.id,
        title=row.title,
        incident_type=row.incident_type,
        category=row.category,
        status=row.status,
        latitude=row.latitude,
        longitude=row.longitude,
        poi_id=row.poi_id,
        address=row.address,
        neighborhood=row.neighborhood,
        cover_photo_url=row.cover_photo_url,
        like_count=row.like_count,
        no_support_count=row.no_support_count,
        comment_count=row.comment_count,
        liked_by_me=row.liked_by_me,
        my_vote=row.my_vote,
        created_at=row.created_at,
        author=to_author(row),
        updates=[],  # filled per page by attach_updates
    )


async def report_summaries(session: AsyncSession, rows: Sequence[Row]) -> list[ReportSummary]:
    """A page of `report_summary_select` rows as summaries, with their official updates."""
    return await attach_updates(session, [to_report_summary(r) for r in rows])


# --- Single reports ------------------------------------------------------------------------


async def get_report_or_404(session: AsyncSession, report_id: uuid.UUID) -> Report:
    report = await session.get(Report, report_id)
    if report is None:
        raise HTTPException(status.HTTP_404_NOT_FOUND, detail="report_not_found")
    return report


async def get_report_detail(
    session: AsyncSession,
    report_id: uuid.UUID,
    *,
    viewer_id: uuid.UUID | None,
    is_moderator: bool,
) -> ReportDetail:
    query = (
        report_summary_select(viewer_id)
        .add_columns(Report.description, Report.updated_at)
        .where(Report.id == report_id)
    )
    row = (await session.execute(query)).one_or_none()
    if row is None:
        raise HTTPException(status.HTTP_404_NOT_FOUND, detail="report_not_found")

    photos = (
        await session.scalars(
            select(ReportPhoto)
            .where(ReportPhoto.report_id == report_id)
            .order_by(ReportPhoto.position)
        )
    ).all()

    is_mine = viewer_id is not None and row.author_id == viewer_id
    detail = ReportDetail(
        **to_report_summary(row).model_dump(),
        description=row.description,
        photos=[PhotoOut.model_validate(p) for p in photos],
        updated_at=row.updated_at,
        is_mine=is_mine,
        can_edit=is_mine,
        can_change_status=is_mine or is_moderator,
        can_delete=is_mine or is_moderator,
    )
    await attach_updates(session, [detail])
    return detail


def geog_point(lat: float, lng: float):
    """A point as a SQL `geography` expression, for distance queries."""
    return cast(func.ST_SetSRID(func.ST_MakePoint(lng, lat), 4326), Geography)
