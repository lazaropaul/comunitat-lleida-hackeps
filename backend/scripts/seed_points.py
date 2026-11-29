"""Demo points for scripts/seed.py: civic actions for the demo users over the last 60 days,
and a few redeemed vouchers.

The awards follow the server's own rules (app/services/points_engine.py), replayed in
time order, so streaks, bonuses, the daily challenge and the daily limits look like real
use. The demo reports, support votes and resolutions that seed.py creates get their
points too. Fixed random seed (the days are relative to now). Only touches demo users.
"""

import random
import uuid
import zlib
from collections import defaultdict
from datetime import datetime, timedelta

from sqlalchemy import delete, func, select, text
from sqlalchemy.ext.asyncio import AsyncSession

from app.db.session import get_engine
from app.models import ActivityEvent, CivicAction, Like, Place, Report, Reward, User, Voucher
from app.models.enums import CivicActionType as A
from app.services.points import DAILY_LIMITS
from app.services.points_engine import (
    WELCOME_POINTS,
    PointsEngine,
    challenge_bonus,
    challenge_for,
    madrid_day,
    madrid_midnight,
    streak_state,
)
from app.services.rewards import VOUCHER_VALIDITY, new_voucher_code

SEED_PREFIX = "seed|"
DAYS = 60

# Real shops of the map with a QR place, for development only: the place id is the shop's
# map id (OpenStreetMap), so its scans count for it in GET /places/activity. Not in a
# migration on purpose: a real shop goes to production only once it has agreed to it.
DEV_SHOP_PLACES = [
    ("osm-node-2918649166", "Forn Inalba Cappont"),
]
rng = random.Random(2027)

# Where each demo user lives, set only if they have no neighbourhood yet.
NEIGHBORHOODS = {
    "marta.pardinyes": "Pardinyes",
    "jordi_cappont": "Cappont",
    "nuria.centre": "Centre Històric",
    "pau.balafia": "Balàfia",
    "laia_seca": "Secà de Sant Pere",
    "oriol.mariola": "Mariola",
    "aina.bordeta": "La Bordeta",
    "xavi_rambla": "Rambla Ferran - Estació",
    "montse.ciutatjardi": "Ciutat Jardí",
    "quim.raimat": "Raimat",
    "elena.magraners": "Magraners",
    "toni.escorxador": "Escorxador",
    "clara_universitat": "Universitat",
}

# How likely each demo user is to do something on a given day: a few very active ones,
# so the rankings and streaks have leaders.
ACTIVITY = {"marta.pardinyes": 0.95, "jordi_cappont": 0.9, "nuria.centre": 0.75}

# Everyday actions and how often each is picked.
EVERYDAY = [
    (A.RECYCLE, 30),
    (A.PUBLIC_TRANSPORT, 30),
    (A.WALK, 25),
    (A.LOCAL_SHOP, 10),
    (A.SHARE_STATS, 5),
]


async def _seed_users(session: AsyncSession) -> list[User]:
    users = await session.scalars(
        select(User).where(User.auth0_sub.like(f"{SEED_PREFIX}%")).order_by(User.username)
    )
    return [u for u in users if u.username in NEIGHBORHOODS]


async def _events_from_reports(session: AsyncSession, user_ids: set[uuid.UUID]):
    """(user_id, when, action, report_id) for what seed.py created."""
    events = []
    reports = (
        await session.execute(
            select(Report.id, Report.author_id, Report.created_at).where(
                Report.author_id.in_(user_ids)
            )
        )
    ).all()
    events += [(a, t, A.REPORT, r) for r, a, t in reports]

    likes = (
        await session.execute(
            select(Like.user_id, Like.created_at, Like.report_id).where(Like.user_id.in_(user_ids))
        )
    ).all()
    events += [(u, t, A.CONFIRM_REPORT, r) for u, t, r in likes]

    resolved = (
        await session.execute(
            select(Report.author_id, func.min(ActivityEvent.occurred_at), Report.id)
            .join(Report, Report.id == ActivityEvent.report_id)
            .where(
                Report.author_id.in_(user_ids),
                ActivityEvent.event_type == "status_changed",
                ActivityEvent.status == "resolved",
            )
            .group_by(Report.author_id, Report.id)
        )
    ).all()
    events += [(a, t, A.REPORT_RESOLVED, r) for a, t, r in resolved]
    return events


def _everyday_events(users: list[User], now: datetime):
    events = []
    today = madrid_day(now)
    actions, weights = zip(*EVERYDAY, strict=True)
    for user in users:
        chance = ACTIVITY.get(user.username, rng.uniform(0.1, 0.45))
        for offset in range(DAYS, -1, -1):
            day = today - timedelta(days=offset)
            if rng.random() > chance:
                continue
            for _ in range(rng.randint(1, 2)):
                when = madrid_midnight(day) + timedelta(hours=rng.uniform(7, 22))
                if when < now - timedelta(minutes=5):
                    events.append((user.id, when, rng.choices(actions, weights)[0], None))
    return events


def _replay(events, places: dict[str, list[str]], names: dict[uuid.UUID, str]):
    """Apply the rules in time order: limits, streaks, the challenge, bonuses."""
    engine = PointsEngine(rng)
    rows: list[CivicAction] = []
    days: dict[uuid.UUID, set] = defaultdict(set)
    done = defaultdict(int)  # (user, day, action, verified) → count
    place_used: dict[tuple, datetime] = {}

    for user_id, when, action, report_id in sorted(events, key=lambda e: e[1]):
        day = madrid_day(when)
        place_id = None
        if action == A.LOCAL_SHOP or (action == A.PUBLIC_TRANSPORT and rng.random() < 0.6):
            kind = "comerc" if action == A.LOCAL_SHOP else "bus"
            # Regulars: each person has a favourite stop or shop.
            options = places[kind]
            favourite = options[zlib.crc32(names[user_id].encode()) % len(options)]
            place_id = favourite if rng.random() < 0.6 else rng.choice(options)
            last = place_used.get((user_id, place_id))
            cooldown = timedelta(hours=1) if kind == "bus" else None
            if last and (madrid_day(last) == day if cooldown is None else when - last < cooldown):
                continue
            place_used[(user_id, place_id)] = when
        verified = place_id is not None
        if not verified and action in DAILY_LIMITS:
            if done[(user_id, day, action, False)] >= DAILY_LIMITS[action]:
                continue

        streak = streak_state(days[user_id], day).days
        reward = engine.reward(action, streak_days=streak, verified=verified)
        challenge = challenge_for(day)
        done_today = sum(done[(user_id, day, challenge.action, v)] for v in (False, True))
        bonus = challenge_bonus(challenge, action, done_today)
        total = (
            reward.base_points
            + reward.streak_bonus
            + reward.surprise_bonus
            + reward.verified_bonus
            + bonus
        )
        rows.append(
            CivicAction(
                occurred_at=when,
                user_id=user_id,
                action=action.value,
                base_points=reward.base_points,
                streak_bonus=reward.streak_bonus,
                surprise_bonus=reward.surprise_bonus,
                verified_bonus=reward.verified_bonus,
                challenge_bonus=bonus,
                total=total,
                verified=verified,
                report_id=report_id,
                place_id=place_id,
            )
        )
        days[user_id].add(day)
        done[(user_id, day, action, verified)] += 1
    return rows


def _vouchers(users: list[User], rows: list[CivicAction], rewards: list[Reward], now):
    """Some demo users spend points: never more than they had at that moment."""
    vouchers = []
    for user in users:
        if rng.random() < 0.4:
            continue
        mine = sorted((r for r in rows if r.user_id == user.id), key=lambda r: r.occurred_at)
        spent = 0
        for _ in range(rng.randint(1, 3)):
            when = now - timedelta(days=rng.uniform(0.5, 40), minutes=rng.randint(0, 600))
            earned = WELCOME_POINTS + sum(r.total for r in mine if r.occurred_at < when)
            affordable = [r for r in rewards if r.cost <= earned - spent]
            if not affordable:
                continue
            reward = rng.choice(affordable)
            spent += reward.cost
            expires = when + VOUCHER_VALIDITY
            used = None
            if rng.random() < 0.5:
                used = min(when + timedelta(days=rng.uniform(0.1, 6)), now - timedelta(hours=1))
            vouchers.append(
                Voucher(
                    code=new_voucher_code(),
                    user_id=user.id,
                    reward_id=reward.id,
                    cost=reward.cost,
                    created_at=when,
                    expires_at=expires,
                    used_at=used if used and used < expires else None,
                )
            )
    return vouchers


async def seed() -> None:
    async with AsyncSession(get_engine(), expire_on_commit=False) as session:
        now = await session.scalar(select(func.now()))
        users = await _seed_users(session)
        if not users:
            print("No demo users: skipping points.")
            return
        for user in users:
            if user.neighborhood is None:
                user.neighborhood = NEIGHBORHOODS[user.username]

        await _ensure_dev_shop_places(session)
        places: dict[str, list[str]] = defaultdict(list)
        for place in await session.scalars(select(Place).where(Place.active).order_by(Place.id)):
            places[place.kind].append(place.id)
        events = await _events_from_reports(session, {u.id for u in users})
        events += _everyday_events(users, now)
        rows = _replay(events, places, {u.id: u.username for u in users})
        rewards = list(await session.scalars(select(Reward).where(Reward.active)))
        vouchers = _vouchers(users, rows, rewards, now)

        session.add_all(rows)
        session.add_all(vouchers)
        await session.commit()
    print(
        f"Added {len(rows)} civic actions ({sum(r.total for r in rows)} points) and "
        f"{len(vouchers)} vouchers for {len(users)} demo users."
    )
    await refresh_aggregate()


async def _ensure_dev_shop_places(session: AsyncSession) -> None:
    """Add the DEV_SHOP_PLACES that aren't there yet (kept by clear(): they're not points)."""
    for place_id, name in DEV_SHOP_PLACES:
        if await session.get(Place, place_id) is None:
            session.add(Place(id=place_id, kind="comerc", name=name))
    await session.flush()


async def clear() -> None:
    """Remove demo points. Deleting the demo users would also do it (cascade)."""
    engine = get_engine()
    async with engine.begin() as conn:
        users = select(User.id).where(User.auth0_sub.like(f"{SEED_PREFIX}%"))
        actions = (
            await conn.execute(delete(CivicAction).where(CivicAction.user_id.in_(users)))
        ).rowcount
        vouchers = (await conn.execute(delete(Voucher).where(Voucher.user_id.in_(users)))).rowcount
    print(f"Removed {actions} demo civic actions and {vouchers} vouchers.")
    await refresh_aggregate()


async def refresh_aggregate() -> None:
    """Materialize complete days of points_daily up to the start of today.

    Same as seed.refresh_aggregate: refreshing up to NULL would hide newer points.
    """
    async with get_engine().connect() as conn:
        conn = await conn.execution_options(isolation_level="AUTOCOMMIT")
        await conn.execute(
            text(
                "CALL refresh_continuous_aggregate('points_daily', NULL, "
                "date_trunc('day', now(), 'Europe/Madrid'))"
            )
        )
