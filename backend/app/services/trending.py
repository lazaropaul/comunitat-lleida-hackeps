"""Trending reports, computed from the activity_events hypertable."""

import uuid
from datetime import timedelta
from enum import StrEnum

from sqlalchemy import Integer, Select, and_, cast, exists, func, select
from sqlalchemy.orm import aliased

from app.models import ActivityEvent, Like, Report
from app.models.enums import EventType
from app.services.reports import report_summary_select


class TrendingWindow(StrEnum):
    DAY = "24h"
    WEEK = "7d"
    MONTH = "30d"


WINDOWS = {
    TrendingWindow.DAY: timedelta(hours=24),
    TrendingWindow.WEEK: timedelta(days=7),
    TrendingWindow.MONTH: timedelta(days=30),
}


def trending_select(window: TrendingWindow, viewer_id: uuid.UUID | None) -> Select:
    """Reports ranked by recent activity: score = 2 × likers + commenters.

    - The time filter on `occurred_at` lets TimescaleDB skip old chunks entirely.
    - Each person counts once per report (COUNT DISTINCT actor).
    - A like counts only while it still exists, so like/unlike spam doesn't help.

    Add filters and LIMIT on top. Rows have the report summary columns plus
    `trending_score`, `recent_likes` and `recent_comments`.
    """
    event = aliased(ActivityEvent)
    still_liked = exists().where(Like.user_id == event.actor_id, Like.report_id == event.report_id)
    activity = (
        select(
            event.report_id.label("report_id"),
            func.count(func.distinct(event.actor_id))
            .filter(and_(event.event_type == EventType.LIKED.value, still_liked))
            .label("recent_likes"),
            func.count(func.distinct(event.actor_id))
            .filter(event.event_type == EventType.COMMENTED.value)
            .label("recent_comments"),
        )
        .where(
            event.occurred_at >= func.now() - WINDOWS[window],
            event.event_type.in_([EventType.LIKED.value, EventType.COMMENTED.value]),
            event.report_id.is_not(None),
        )
        .group_by(event.report_id)
        .subquery()
    )
    score = cast(activity.c.recent_likes * 2 + activity.c.recent_comments, Integer)

    return (
        report_summary_select(viewer_id)
        .add_columns(
            score.label("trending_score"),
            activity.c.recent_likes,
            activity.c.recent_comments,
        )
        .join(activity, activity.c.report_id == Report.id)
        .where(score > 0)
        .order_by(score.desc(), Report.created_at.desc(), Report.id.desc())
    )
