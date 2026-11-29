"""A user's weekly stats and monthly wrap ("Wrapped"), from the points ledger."""

import math
import uuid
from datetime import date, datetime, timedelta

from sqlalchemy import func, select, text
from sqlalchemy.ext.asyncio import AsyncSession

from app.core import clock
from app.models import CivicAction, Like, Place, Report, User
from app.models.enums import CivicActionType as A
from app.models.enums import IncidentType, PlaceKind
from app.schemas.points import ActivityStats, MonthlyWrap
from app.services.points import active_days
from app.services.points_engine import (
    longest_streak,
    madrid_day,
    madrid_midnight,
    streak_state,
    window_start,
)

KG_PER_RECYCLE = 1.2
# The wrap's place when the user hasn't said where they live.
CITY = "Lleida"


async def activity_stats(
    session: AsyncSession, user_id: uuid.UUID, start: datetime, end: datetime
) -> ActivityStats:
    """Counted from awards: a report counts when it's created, a resolution the first time
    the report is resolved, both in the window."""

    def count(action: A):
        return func.count().filter(CivicAction.action == action.value)

    row = (
        await session.execute(
            select(
                count(A.PUBLIC_TRANSPORT),
                count(A.RECYCLE),
                count(A.REPORT),
                count(A.REPORT_RESOLVED),
            ).where(
                CivicAction.user_id == user_id,
                CivicAction.occurred_at >= start,
                CivicAction.occurred_at < end,
            )
        )
    ).one()
    bus, recycled, reports, resolved = row
    return ActivityStats(
        bus_trips=bus,
        recycled_kg=round(recycled * KG_PER_RECYCLE, 1),
        reports=reports,
        resolved_reports=resolved,
    )


async def weekly_stats(session: AsyncSession, user_id: uuid.UUID) -> ActivityStats:
    """The last 7 Madrid days, including today."""
    today = madrid_day(clock.utcnow())
    end = madrid_midnight(today + timedelta(days=1))
    return await activity_stats(session, user_id, window_start(today, 7), end)


def archetype_for(stats: ActivityStats, *, points: int, kudos: int, neighborhood: str):
    """(archetype, description) from simple rules on the month.

    A placeholder: an AI agent will write these later, so keep it to this one function.
    Names are gender-neutral on purpose.
    """
    if stats.reports >= 3 and stats.resolved_reports >= 1:
        return (
            f"Sentinella de {neighborhood}",
            "Detectes els problemes abans que ningú i no pares fins que es resolen. "
            f"Aquest mes, {stats.resolved_reports} de les teves incidències ja estan arreglades.",
        )
    if stats.bus_trips >= 5:
        return (
            "Ruta verda",
            f"Has agafat el bus {stats.bus_trips} vegades aquest mes: "
            "menys cotxes i menys fum als carrers de Lleida.",
        )
    if stats.recycled_kg >= 6:
        recycled = f"{stats.recycled_kg:.1f}".replace(".", ",")
        return (
            "Cor reciclador",
            f"Has reciclat uns {recycled} kg aquest mes. Els contenidors del barri t'ho agraeixen.",
        )
    if kudos >= 10:
        return (
            "Veu del barri",
            f"Els teus avisos han rebut {kudos} suports aquest mes: quan parles, el barri escolta.",
        )
    if points > 0:
        return (
            "Llavor cívica",
            f"Cada gest compta: aquest mes has sumat {points} punts per a {neighborhood}.",
        )
    return (
        "Pausa merescuda",
        "Aquest mes no has registrat cap acció. El mes que ve, Lleida t'espera!",
    )


async def _top_percent(session: AsyncSession, points: int, start: datetime, end: datetime) -> int:
    """Your place among everyone with points that month, as a percentage (1 = the top)."""
    if points <= 0:
        return 100
    row = (
        await session.execute(
            text("""
                WITH totals AS (
                    SELECT user_id, sum(points) AS points
                    FROM points_daily
                    WHERE day >= :start AND day < :end
                    GROUP BY user_id
                )
                SELECT count(*) FILTER (WHERE points > :points) AS above, count(*) AS total
                FROM totals
            """),
            {"start": start, "end": end, "points": points},
        )
    ).one()
    total = max(row.total, row.above + 1)
    return max(1, min(100, math.ceil(100 * (row.above + 1) / total)))


async def monthly_wrap(session: AsyncSession, user: User, month: date) -> MonthlyWrap:
    """`month` is its first day. Months are Europe/Madrid months."""
    next_month = (month + timedelta(days=32)).replace(day=1)
    start, end = madrid_midnight(month), madrid_midnight(next_month)
    in_month = (CivicAction.occurred_at >= start, CivicAction.occurred_at < end)

    stats = await activity_stats(session, user.id, start, end)
    points = int(
        await session.scalar(
            select(func.coalesce(func.sum(CivicAction.total), 0)).where(
                CivicAction.user_id == user.id, *in_month
            )
        )
    )
    kudos = await session.scalar(
        select(func.count())
        .select_from(Like)
        .join(Report, Report.id == Like.report_id)
        .where(Report.author_id == user.id, Like.created_at >= start, Like.created_at < end)
    )

    today = madrid_day(clock.utcnow())
    last_day = min(today, next_month - timedelta(days=1))
    by_day = streak_state(await active_days(session, user.id, last_day), last_day).by_day

    top_type = await session.scalar(
        select(Report.incident_type)
        .where(Report.author_id == user.id, Report.created_at >= start, Report.created_at < end)
        .group_by(Report.incident_type)
        .order_by(func.count().desc(), Report.incident_type)
        .limit(1)
    )
    favourite_stop = await session.scalar(
        select(Place.name)
        .join(CivicAction, CivicAction.place_id == Place.id)
        .where(CivicAction.user_id == user.id, Place.kind == PlaceKind.BUS.value, *in_month)
        .group_by(Place.name)
        .order_by(func.count().desc(), Place.name)
        .limit(1)
    )

    neighborhood = user.neighborhood or CITY
    archetype, description = archetype_for(
        stats, points=points, kudos=kudos, neighborhood=neighborhood
    )
    return MonthlyWrap(
        month=month,
        stats=stats,
        points=points,
        kudos_received=kudos,
        longest_streak=longest_streak(by_day, month, next_month),
        top_category=top_type or IncidentType.ALTRES,
        favourite_stop=favourite_stop or "",
        neighborhood=neighborhood,
        top_percent=await _top_percent(session, points, start, end),
        archetype=archetype,
        archetype_description=description,
    )
