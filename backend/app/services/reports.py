"""Queries that return reports in the shape the app shows them."""

import uuid

from geoalchemy2 import Geometry
from sqlalchemy import Row, Select, cast, exists, false, func, select

from app.models import Like, Report, ReportPhoto, User
from app.schemas.report import AuthorSummary, ReportSummary


def report_summary_select(viewer_id: uuid.UUID | None) -> Select:
    """One row per report with everything a list item needs, in one query.

    Add your own WHERE / ORDER BY / LIMIT. `viewer_id` fills in `liked_by_me`.
    """
    cover_photo = (
        select(ReportPhoto.url)
        .where(ReportPhoto.report_id == Report.id)
        .order_by(ReportPhoto.position)
        .limit(1)
        .scalar_subquery()
    )
    liked_by_me = (
        exists().where(Like.report_id == Report.id, Like.user_id == viewer_id)
        if viewer_id is not None
        else false()
    )
    point = cast(Report.location, Geometry)

    return select(
        Report.id,
        Report.title,
        Report.category,
        Report.status,
        func.ST_Y(point).label("latitude"),
        func.ST_X(point).label("longitude"),
        Report.address,
        Report.neighborhood,
        cover_photo.label("cover_photo_url"),
        Report.like_count,
        Report.comment_count,
        liked_by_me.label("liked_by_me"),
        Report.created_at,
        User.id.label("author_id"),
        User.username.label("author_username"),
        User.display_name.label("author_display_name"),
        User.avatar_url.label("author_avatar_url"),
    ).join(User, User.id == Report.author_id)


def to_report_summary(row: Row) -> ReportSummary:
    return ReportSummary(
        id=row.id,
        title=row.title,
        category=row.category,
        status=row.status,
        latitude=row.latitude,
        longitude=row.longitude,
        address=row.address,
        neighborhood=row.neighborhood,
        cover_photo_url=row.cover_photo_url,
        like_count=row.like_count,
        comment_count=row.comment_count,
        liked_by_me=row.liked_by_me,
        created_at=row.created_at,
        author=AuthorSummary(
            id=row.author_id,
            username=row.author_username,
            display_name=row.author_display_name,
            avatar_url=row.author_avatar_url,
        ),
    )
