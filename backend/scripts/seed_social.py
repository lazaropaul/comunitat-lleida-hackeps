"""Demo data for the social part (migration 0006), called from seed.py.

- every demo resident gets a neighbourhood,
- each demo status change gets city hall's official update (in Catalan),
- some reports get an official comment from the staff account,
- some people share their weekly stats or monthly wrap, and others like it.

It uses seed.py's random generator, so the data stays reproducible. --clear removes all
of it with the demo users (see `clear_social`).
"""

import random
from collections import Counter
from datetime import datetime, timedelta

from sqlalchemy import delete, select
from sqlalchemy.ext.asyncio import AsyncConnection, AsyncSession

from app.models import ActivityEvent, Comment, OfficialUpdate, Report, Share, ShareLike, User

# Usernames from seed.USERS → names from seed.NEIGHBORHOODS. The staff account lives nowhere.
NEIGHBORHOOD_OF = {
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

UPDATE_MESSAGES = {
    "in_progress": [
        "Hem rebut l'avís. L'equip de manteniment ja hi està treballant.",
        "Avís derivat a la brigada municipal. Hi passaran aquesta setmana.",
        "Estem revisant la incidència amb el servei corresponent.",
        "Gràcies per avisar! Ja hem programat la reparació.",
    ],
    "resolved": [
        "Incidència resolta. Gràcies per la vostra col·laboració!",
        "La brigada ho ha arreglat aquest matí.",
        "Ja està solucionat. Si torna a passar, avisa'ns de nou.",
        "Reparació feta. Moltes gràcies per informar-ne!",
    ],
}

OFFICIAL_COMMENTS = [
    "Gràcies per l'avís. Ho hem passat al servei responsable.",
    "Ho tenim en compte: és a la llista de feina d'aquesta setmana.",
    "Si podeu, afegiu-hi una foto: ens ajuda a portar el material adequat.",
    "Hem vist que hi ha més avisos a prop. Els revisarem tots junts.",
]

SHARE_TEXTS = {
    "stats": [
        "La meva setmana a Lleida!",
        "Una setmana més cuidant el barri!",
        "Bus, reciclatge i avisos: no està malament, oi?",
        None,
    ],
    "wrap": [
        "El meu resum del mes!",
        "Mireu el meu mes a Comunitat Lleida",
        "No sabia que havia agafat tant el bus!",
        None,
    ],
}

BUS_STOPS = ["Rambla Ferran", "Plaça Cervantes", "Estació", "Arnau de Vilanova", "Prat de la Riba"]
APP_TYPES = ["contenidorPle", "calcada", "enllumenat", "residusFora", "paradaMalmesa"]
ARCHETYPES = [
    ("Guardiana del barri", "Sempre atenta al que passa al teu carrer."),
    ("Viatger sostenible", "El bus és casa teva: menys cotxes, més ciutat."),
    ("Heroïna del reciclatge", "Cada ampolla al seu contenidor."),
    ("Ull de lince", "Detectes els problemes abans que ningú."),
]


def _before(moment: datetime, now: datetime) -> datetime:
    return min(moment, now - timedelta(minutes=5))


async def seed_social(
    session: AsyncSession,
    *,
    users: list[User],
    staff: User,
    events: list[ActivityEvent],
    neighborhoods: list[str],
    now: datetime,
    rng: random.Random,
) -> None:
    """Add the social demo data. Appends its activity events to `events`; seed.py commits."""
    assert set(NEIGHBORHOOD_OF.values()) <= set(neighborhoods), "unknown neighbourhood name"
    residents = [u for u in users if u is not staff]
    for user in residents:
        user.neighborhood = NEIGHBORHOOD_OF.get(user.username)

    # One official update per demo status change, at the same moment.
    status_changes = [
        e for e in events if e.event_type == "status_changed" and e.report_id is not None
    ]
    for change in status_changes:
        session.add(
            OfficialUpdate(
                report_id=change.report_id,
                author_id=staff.id,
                stage=change.status,
                message=rng.choice(UPDATE_MESSAGES[change.status]),
                created_at=change.occurred_at,
            )
        )

    # Official comments on about a quarter of the reports city hall has handled.
    handled_ids = sorted({e.report_id for e in status_changes})
    handled = (await session.scalars(select(Report).where(Report.id.in_(handled_ids)))).all()
    official_comments = 0
    for report in sorted(handled, key=lambda r: r.created_at):
        if rng.random() >= 0.25:
            continue
        when = _before(report.created_at + timedelta(hours=rng.uniform(1, 24)), now)
        session.add(
            Comment(
                report_id=report.id,
                author_id=staff.id,
                body=rng.choice(OFFICIAL_COMMENTS),
                is_official=True,
                created_at=when,
            )
        )
        events.append(
            ActivityEvent(
                event_type="commented",
                actor_id=staff.id,
                report_id=report.id,
                category=report.category,
                neighborhood=report.neighborhood,
                status=report.status,
                occurred_at=when,
            )
        )
        report.comment_count += 1
        official_comments += 1

    # Share posts from the last three weeks, with likes from other residents.
    reports_by = Counter(e.actor_id for e in events if e.event_type == "report_created")
    shares, likes = 0, 0
    for user in rng.sample(residents, 8):
        for _ in range(rng.randint(1, 2)):
            kind = rng.choice(["stats", "stats", "wrap"])
            created = _before(now - timedelta(days=rng.uniform(0, 21)), now)
            stats = {
                "bus_trips": rng.randint(0, 12),
                "recycled_kg": round(1.2 * rng.randint(0, 8), 1),
                "reports": min(reports_by[user.id], rng.randint(0, 4)),
                "resolved_reports": rng.randint(0, 2),
            }
            if kind == "wrap":
                archetype, description = rng.choice(ARCHETYPES)
                payload = {
                    "month": created.date().replace(day=1).isoformat(),
                    "stats": stats,
                    "points": rng.randint(150, 900),
                    "kudos_received": rng.randint(0, 25),
                    "longest_streak": rng.randint(2, 14),
                    "top_category": rng.choice(APP_TYPES),
                    "favourite_stop": rng.choice(BUS_STOPS),
                    "neighborhood": user.neighborhood or "Lleida",
                    "top_percent": rng.randint(3, 60),
                    "archetype": archetype,
                    "archetype_description": description,
                }
            else:
                payload = stats
            share = Share(
                author_id=user.id,
                kind=kind,
                text=rng.choice(SHARE_TEXTS[kind]),
                payload=payload,
                created_at=created,
            )
            session.add(share)
            await session.flush()

            fans = rng.sample([u for u in residents if u is not user], rng.randint(0, 6))
            for fan in fans:
                when = _before(created + timedelta(hours=rng.uniform(0.2, 48)), now)
                session.add(ShareLike(user_id=fan.id, share_id=share.id, created_at=when))
            share.like_count = len(fans)
            shares += 1
            likes += len(fans)

    print(
        f"Social: {len(residents)} neighbourhoods set, {len(status_changes)} official updates, "
        f"{official_comments} official comments, {shares} share posts with {likes} likes."
    )


async def clear_social(conn: AsyncConnection, seed_users) -> None:
    """Remove what deleting the demo users wouldn't, in seed.clear's transaction.

    Shares, their likes and comments go with their authors (cascade). Official updates
    only lose their author, so the demo staff account's are deleted here.
    """
    await conn.execute(delete(OfficialUpdate).where(OfficialUpdate.author_id.in_(seed_users)))
    await conn.execute(delete(Share).where(Share.author_id.in_(seed_users)))
