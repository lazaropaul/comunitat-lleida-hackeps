"""City statistics, mostly from the `activity_daily` continuous aggregate (migration 0003).

`activity_daily` holds pre-computed daily counts per event type, category, neighbourhood
and status. TimescaleDB keeps it up to date in the background, and real-time aggregation
adds anything newer than the last refresh. These queries read a few hundred
pre-aggregated rows instead of scanning every event.

Resolution times need individual events, so they read the hypertable directly, with a
time filter so only recent chunks are scanned.
"""

from datetime import datetime, timedelta

from sqlalchemy import text
from sqlalchemy.ext.asyncio import AsyncSession

from app.models.enums import ReportCategory
from app.schemas.stats import (
    AreaStats,
    Bucket,
    CategoryStats,
    NeighborhoodStats,
    ResolutionStats,
    Summary,
    Timeline,
    TimelinePoint,
)

# How each kind of activity is counted in activity_daily.
CREATED = "event_type = 'report_created'"
RESOLVED = "event_type = 'status_changed' AND status = 'resolved'"
LIKED = "event_type = 'liked'"
COMMENTED = "event_type = 'commented'"

BUCKET_WIDTH = {Bucket.DAY: "1 day", Bucket.WEEK: "1 week"}


async def _db_now(session: AsyncSession) -> datetime:
    """The database's now(), so every number in a response uses the same clock."""
    return await session.scalar(text("SELECT now()"))


def _start_of_day(moment: datetime) -> datetime:
    return moment.replace(hour=0, minute=0, second=0, microsecond=0)


async def summary(session: AsyncSession) -> Summary:
    today = _start_of_day(await _db_now(session))
    week_start = today - timedelta(days=6)  # the last 7 daily buckets, including today
    prev_start = week_start - timedelta(days=7)
    row = (
        await session.execute(
            text(f"""
                SELECT
                  (SELECT count(*) FROM reports) AS reports_total,
                  (SELECT count(*) FROM reports WHERE status = 'open') AS open,
                  (SELECT count(*) FROM reports WHERE status = 'in_progress') AS in_progress,
                  (SELECT count(*) FROM reports WHERE status = 'resolved') AS resolved,
                  (SELECT count(*) FROM users) AS users_total,
                  coalesce(sum(events) FILTER (WHERE {CREATED} AND day >= :week), 0)
                    AS created_last_7d,
                  coalesce(sum(events) FILTER (WHERE {CREATED} AND day < :week), 0)
                    AS created_prev_7d,
                  coalesce(sum(events) FILTER (WHERE {RESOLVED} AND day >= :week), 0)
                    AS resolved_last_7d,
                  coalesce(sum(events) FILTER (WHERE {LIKED} AND day >= :week), 0)
                    AS likes_last_7d
                FROM activity_daily
                WHERE day >= :prev
            """),
            {"week": week_start, "prev": prev_start},
        )
    ).one()
    total = row.reports_total
    return Summary(
        **row._asdict(),
        resolved_pct=round(100 * row.resolved / total, 1) if total else 0.0,
    )


async def timeline(
    session: AsyncSession,
    *,
    days: int,
    bucket: Bucket,
    category: ReportCategory | None,
    neighborhood: str | None,
) -> Timeline:
    """Activity over time, with empty buckets filled with zeros (time_bucket_gapfill)."""
    today = _start_of_day(await _db_now(session))
    start, finish = today - timedelta(days=days - 1), today + timedelta(days=1)

    filters, params = [], {"start": start, "finish": finish}
    if category:
        filters.append("AND category = :category")
        params["category"] = category.value
    if neighborhood:
        filters.append("AND neighborhood = :neighborhood")
        params["neighborhood"] = neighborhood

    # The width comes from a fixed mapping, never from user input, so inlining it is safe.
    # time_bucket_gapfill needs it as a constant, and explicit casts for start/finish
    # because it accepts several types.
    width = BUCKET_WIDTH[bucket]
    rows = (
        await session.execute(
            text(f"""
                SELECT time_bucket_gapfill(
                           INTERVAL '{width}', day,
                           CAST(:start AS timestamptz), CAST(:finish AS timestamptz)
                       ) AS start,
                       sum(events) FILTER (WHERE {CREATED}) AS reports_created,
                       sum(events) FILTER (WHERE {RESOLVED}) AS reports_resolved,
                       sum(events) FILTER (WHERE {LIKED}) AS likes,
                       sum(events) FILTER (WHERE {COMMENTED}) AS comments
                FROM activity_daily
                WHERE day >= :start AND day < :finish {" ".join(filters)}
                GROUP BY 1
                ORDER BY 1
            """),
            params,
        )
    ).all()
    # Gap-filled rows have NULL aggregates: turn them into zeros.
    return Timeline(
        bucket=bucket,
        points=[
            TimelinePoint(
                start=r.start,
                reports_created=r.reports_created or 0,
                reports_resolved=r.reports_resolved or 0,
                likes=r.likes or 0,
                comments=r.comments or 0,
            )
            for r in rows
        ],
    )


async def _area_stats(session: AsyncSession, column: str, days: int) -> dict[str, AreaStats]:
    """Shared by categories and neighbourhoods. `column` is a fixed name, never user input."""
    assert column in ("category", "neighborhood")
    since = _start_of_day(await _db_now(session)) - timedelta(days=days - 1)
    window = (
        await session.execute(
            text(f"""
                SELECT {column} AS key,
                       coalesce(sum(events) FILTER (WHERE {CREATED}), 0) AS reports_created,
                       coalesce(sum(events) FILTER (WHERE {RESOLVED}), 0) AS reports_resolved,
                       coalesce(sum(events) FILTER (WHERE {LIKED}), 0) AS likes
                FROM activity_daily
                WHERE day >= :since AND {column} IS NOT NULL
                GROUP BY {column}
            """),
            {"since": since},
        )
    ).all()
    open_now = (
        await session.execute(
            text(f"""
                SELECT {column} AS key, count(*) AS open_now
                FROM reports
                WHERE status <> 'resolved' AND {column} IS NOT NULL
                GROUP BY {column}
            """)
        )
    ).all()

    result: dict[str, AreaStats] = {}
    for r in window:
        result[r.key] = AreaStats(
            open_now=0,
            reports_created=r.reports_created,
            reports_resolved=r.reports_resolved,
            likes=r.likes,
        )
    for r in open_now:
        result.setdefault(
            r.key, AreaStats(open_now=0, reports_created=0, reports_resolved=0, likes=0)
        ).open_now = r.open_now
    return result


async def by_category(session: AsyncSession, *, days: int) -> list[CategoryStats]:
    stats = await _area_stats(session, "category", days)
    empty = AreaStats(open_now=0, reports_created=0, reports_resolved=0, likes=0)
    rows = [
        CategoryStats(category=c, **stats.get(c.value, empty).model_dump()) for c in ReportCategory
    ]
    return sorted(rows, key=lambda r: (-r.open_now, -r.reports_created, r.category.value))


async def by_neighborhood(session: AsyncSession, *, days: int) -> list[NeighborhoodStats]:
    stats = await _area_stats(session, "neighborhood", days)
    rows = [NeighborhoodStats(neighborhood=k, **v.model_dump()) for k, v in stats.items()]
    return sorted(rows, key=lambda r: (-r.open_now, -r.reports_created, r.neighborhood))


async def resolution_times(
    session: AsyncSession, *, days: int, neighborhood: str | None
) -> list[ResolutionStats]:
    """How long reports took to get resolved, per category, for those resolved recently."""
    neighborhood_filter = "WHERE c.neighborhood = :neighborhood" if neighborhood else ""
    rows = (
        await session.execute(
            text(f"""
                WITH resolved AS (
                    SELECT report_id, min(occurred_at) AS resolved_at
                    FROM activity_events
                    WHERE event_type = 'status_changed' AND status = 'resolved'
                      AND occurred_at >= now() - make_interval(days => :days)
                    GROUP BY report_id
                ),
                created AS (
                    SELECT DISTINCT ON (e.report_id)
                           e.report_id, e.occurred_at AS created_at, e.category, e.neighborhood
                    FROM activity_events e
                    JOIN resolved r ON r.report_id = e.report_id
                    WHERE e.event_type = 'report_created'
                    ORDER BY e.report_id, e.occurred_at
                )
                SELECT c.category,
                       count(*) AS resolved_count,
                       percentile_cont(0.5) WITHIN GROUP (
                           ORDER BY extract(epoch FROM r.resolved_at - c.created_at)
                       ) / 3600 AS median_hours,
                       avg(extract(epoch FROM r.resolved_at - c.created_at)) / 3600 AS avg_hours
                FROM resolved r
                JOIN created c USING (report_id)
                {neighborhood_filter}
                GROUP BY c.category
                ORDER BY median_hours, c.category
            """),
            {"days": days} | ({"neighborhood": neighborhood} if neighborhood else {}),
        )
    ).all()
    return [
        ResolutionStats(
            category=r.category,
            resolved_count=r.resolved_count,
            median_hours=round(float(r.median_hours), 1),
            avg_hours=round(float(r.avg_hours), 1),
        )
        for r in rows
    ]
