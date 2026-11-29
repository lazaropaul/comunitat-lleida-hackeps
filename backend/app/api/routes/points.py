"""Points: registering actions, your totals, the daily challenge and your stats.

Points are calculated only here; the app shows what these endpoints answer. The rules
are in app/services/points_engine.py and docs/api-points.md.
"""

from datetime import date
from typing import Annotated

from fastapi import APIRouter, Query, status

from app.api.deps import CurrentUserDep, OptionalUserDep, SessionDep
from app.core import clock
from app.schemas.points import (
    ActionIn,
    ActionResult,
    ActivityStats,
    ChallengeOut,
    Items,
    MonthlyWrap,
    PlaceActivity,
    PointsOut,
)
from app.services import points, wrap
from app.services.ai import AIClientDep
from app.services.points_engine import challenge_for, madrid_day, madrid_midnight

router = APIRouter(tags=["points"])

PROFILE = {403: {"description": "`onboarding_required`"}}


@router.post(
    "/actions",
    response_model=ActionResult,
    status_code=status.HTTP_201_CREATED,
    responses=PROFILE
    | {
        422: {"description": "`action_is_automatic`, `invalid_qr` or `qr_required`"},
        429: {"description": "`daily_limit_reached` or `place_used_recently`"},
    },
)
async def post_action(body: ActionIn, user: CurrentUserDep, session: SessionDep) -> ActionResult:
    """Register `recycle`, `public_transport`, `walk`, `local_shop` or `share_stats`.

    A scanned `qr_code` of the right kind makes it verified (base points twice).
    `local_shop` needs one. The others are awarded automatically.
    """
    result = await points.record_action(session, user.id, body.action, body.qr_code or None)
    await session.commit()
    return result


@router.get("/me/actions", response_model=Items[ActionResult], responses=PROFILE)
async def my_actions(
    user: CurrentUserDep,
    session: SessionDep,
    limit: Annotated[int, Query(ge=1, le=50)] = 20,
) -> Items[ActionResult]:
    """Your latest awards, newest first, each with your totals right after it."""
    return Items(items=await points.latest_actions(session, user.id, limit))


@router.get("/me/points", response_model=PointsOut, responses=PROFILE)
async def my_points(user: CurrentUserDep, session: SessionDep) -> PointsOut:
    return await points.points_summary(session, user.id)


@router.get("/challenges/today", response_model=ChallengeOut)
async def todays_challenge(session: SessionDep, viewer: OptionalUserDep) -> ChallengeOut:
    """The same for everyone today (Europe/Madrid). The action that completes it gets
    `reward_points` as its `challenge_bonus`."""
    today = madrid_day(clock.utcnow())
    challenge = challenge_for(today)
    done = 0
    if viewer is not None:
        done = await points.count_actions(
            session, viewer.id, since=madrid_midnight(today), action=challenge.action
        )
    return ChallengeOut(
        action=challenge.action,
        goal=challenge.goal,
        progress=min(done, challenge.goal),
        reward_points=challenge.reward_points,
        completed=done >= challenge.goal,
    )


@router.get("/me/stats/weekly", response_model=ActivityStats, responses=PROFILE)
async def my_weekly_stats(user: CurrentUserDep, session: SessionDep) -> ActivityStats:
    """The last 7 days, including today."""
    return await wrap.weekly_stats(session, user.id)


@router.get("/me/wrap/monthly", response_model=MonthlyWrap, responses=PROFILE)
async def my_monthly_wrap(
    user: CurrentUserDep,
    session: SessionDep,
    ai_client: AIClientDep,
    month: Annotated[
        str | None,
        Query(pattern=r"^\d{4}-(0[1-9]|1[0-2])$", description="YYYY-MM; default this month"),
    ] = None,
) -> MonthlyWrap:
    """`archetype` and `archetype_description` are written by Claude when an API key is
    configured (cached per month until the numbers change), by simple rules otherwise.
    See docs/api-ai.md."""
    if month is None:
        first = madrid_day(clock.utcnow()).replace(day=1)
    else:
        first = date(int(month[:4]), int(month[5:]), 1)
    result = await wrap.monthly_wrap(session, user, first, ai_client)
    await session.commit()  # the archetype's cache
    return result


@router.get("/places/activity", response_model=Items[PlaceActivity])
async def shops_activity(
    session: SessionDep,
    days: Annotated[int, Query(ge=1, le=90, description="Period, in days")] = 30,
) -> Items[PlaceActivity]:
    """Community activity per local shop: `local_shop` actions (QR scans) in the last
    `days`, most active first. Public, only counts. The app uses it for the
    neighbourhood's shop ranking."""
    return Items(items=await points.shop_activity(session, days))
