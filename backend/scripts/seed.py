"""Fill the database with demo data: users, follows, ~120 reports, likes, comments,
status changes and placeholder photos, spread over the last 60 days. The social part
(neighbourhoods, official updates, share posts) is in seed_social.py, points in
seed_points.py and containers added by citizens in seed_pois.py.

    uv run python scripts/seed.py            # add demo data (fails if it already exists)
    uv run python scripts/seed.py --reset    # remove demo data, then add it again
    uv run python scripts/seed.py --clear    # only remove demo data
    uv run python scripts/seed.py --refresh-photos   # only redraw the demo photos

Every demo user's auth0_sub starts with "seed|", so --clear removes exactly the demo
data, along with its reports, photos and activity events, and nothing else. The data is
reproducible (fixed random seed). Photos go where MEDIA_STORAGE says: the database by
default.

Neighbourhood locations and street names are approximate: good enough for a demo map,
not real reports. Demo usernames never clash with the names the tests use.
"""

import argparse
import asyncio
import io
import random
import shutil
import sys
import uuid
from datetime import datetime, timedelta
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parents[1]))

from PIL import Image, ImageDraw, ImageFont  # noqa: E402
from sqlalchemy import delete, func, or_, select, text  # noqa: E402
from sqlalchemy.ext.asyncio import AsyncSession  # noqa: E402

from app.db.session import dispose_engine, get_engine  # noqa: E402
from app.models import (  # noqa: E402
    ActivityEvent,
    Comment,
    Follow,
    Like,
    Rejection,
    Report,
    ReportPhoto,
    User,
)
from app.services.reports import make_point  # noqa: E402
from app.services.storage import LocalPhotoStorage, get_storage  # noqa: E402
from scripts import seed_points, seed_pois  # noqa: E402
from scripts.seed_social import clear_social, seed_social  # noqa: E402

SEED_PREFIX = "seed|"
DAYS = 60
REPORT_COUNT = 120
rng = random.Random(2026)

USERS = [
    ("marta.pardinyes", "Marta Puig", "Pardinyes de tota la vida. Bici i gos."),
    ("jordi_cappont", "Jordi Vidal", "Estudiant a la UdL. Camino molt per Cappont."),
    ("nuria.centre", "Núria Solé", "Visc al Centre Històric. M'agraden els carrers nets."),
    ("pau.balafia", "Pau Roca", "Pare de dos nens, sempre al parc."),
    ("laia_seca", "Laia Ferrer", "Corredora. Conec cada vorera del Secà."),
    ("oriol.mariola", "Oriol Mas", "Veí de la Mariola."),
    ("aina.bordeta", "Aina Serra", "Mestra a la Bordeta."),
    ("xavi_rambla", "Xavi Camps", "Treballo a la Rambla Ferran."),
    ("montse.ciutatjardi", "Montse Pons", "Jubilada i activa al barri."),
    ("quim.raimat", "Quim Valls", "Des de Raimat, entre vinyes."),
    ("elena.magraners", "Elena Riu", "Infermera, sempre a peu."),
    ("toni.escorxador", "Toni Gil", "Fotògraf aficionat de la ciutat."),
    ("clara_universitat", "Clara Bosch", "Arquitecta. Em fixo en el mobiliari urbà."),
    ("equip.manteniment", "Equip de manteniment (demo)", "Compte de demostració."),
]

# (name, approximate centre lat, lng, weight, streets)
NEIGHBORHOODS = [
    ("Centre Històric", 41.6150, 0.6255, 14, ["Carrer Major", "Carrer de Cavallers"]),
    (
        "Rambla Ferran - Estació",
        41.6200,
        0.6320,
        8,
        ["Rambla de Ferran", "Carrer de Lluís Companys"],
    ),
    ("Pardinyes", 41.6255, 0.6335, 10, ["Carrer de Pardinyes", "Avinguda de Pius XII"]),
    ("Cappont", 41.6075, 0.6285, 10, ["Carrer de Jaume II", "Avinguda de l'Estudi General"]),
    ("Balàfia", 41.6335, 0.6245, 7, ["Avinguda de Balàfia", "Carrer de l'Alcalde Pujol"]),
    ("Secà de Sant Pere", 41.6260, 0.6430, 8, ["Avinguda del Segre", "Carrer de la Mitjana"]),
    ("Mariola", 41.6210, 0.6060, 7, ["Carrer de Sant Pere Claver", "Avinguda de Rovira Roure"]),
    ("La Bordeta", 41.6010, 0.6180, 7, ["Carrer de la Bordeta", "Avinguda de Joan Carles I"]),
    ("Universitat", 41.6180, 0.6150, 8, ["Rambla d'Aragó", "Carrer de Pi i Margall"]),
    ("Ciutat Jardí", 41.6030, 0.6090, 5, ["Carrer de Ciutat Jardí", "Avinguda de Madrid"]),
    ("Magraners", 41.5950, 0.6210, 4, ["Carrer dels Magraners", "Camí de la Bordeta"]),
    ("Escorxador", 41.6110, 0.6200, 6, ["Carrer del Doctor Fleming", "Avinguda de Blondel"]),
    (
        "Camp d'Esports",
        41.6140,
        0.6090,
        5,
        ["Avinguda del Doctor Fleming", "Carrer de Corregidor Escofet"],
    ),
    ("Raimat", 41.6634, 0.5050, 2, ["Plaça Major de Raimat", "Carrer del Castell"]),
]

# category: (weight, resolution hours (min, max), titles, descriptions)
CATEGORIES = {
    "bins": (
        20,
        (12, 72),
        [
            "Contenidors plens",
            "Paperera desbordada",
            "Contenidor trencat",
            "Bosses d'escombraries al carrer",
        ],
        [
            "Fa dies que no es buida.",
            "Hi ha brossa per terra al voltant.",
            "La tapa no tanca i fa pudor.",
        ],
    ),
    "sidewalk": (
        15,
        (120, 720),
        ["Vorera aixecada", "Rajoles trencades", "Forat a la vorera", "Rampa d'accés en mal estat"],
        [
            "Perillós per a gent gran i cotxets.",
            "Algú ja hi ha ensopegat.",
            "Les arrels l'han aixecat.",
        ],
    ),
    "lighting": (
        12,
        (48, 240),
        ["Fanal apagat", "Carrer a les fosques", "Llum que parpelleja"],
        [
            "De nit no s'hi veu res.",
            "Fa una setmana que no funciona.",
            "Fa sensació d'inseguretat.",
        ],
    ),
    "furniture": (
        10,
        (72, 480),
        ["Banc trencat", "Gronxador espatllat", "Font que no raja", "Senyal caiguda"],
        ["Està així des de fa temps.", "Els nens no hi poden jugar.", "Algú es podria fer mal."],
    ),
    "graffiti": (
        10,
        (48, 336),
        ["Pintades a la façana", "Grafit a la marquesina", "Pintades al mur de l'escola"],
        ["Han tornat a pintar-ho.", "Embruta molt el carrer."],
    ),
    "potholes": (
        10,
        (72, 600),
        ["Sot a la calçada", "Clot perillós", "Asfalt enfonsat"],
        ["Les motos l'han d'esquivar.", "S'omple d'aigua quan plou.", "Cada cop és més gran."],
    ),
    "trees": (
        8,
        (96, 600),
        ["Branca a punt de caure", "Arbre sense escocell", "Arrels que trenquen el paviment"],
        ["Després del vent ha quedat penjant.", "Caldria podar-lo."],
    ),
    "noise": (
        8,
        (24, 240),
        ["Soroll d'obres de nit", "Alarma sonant fa hores", "Soroll constant de maquinària"],
        ["No deixa dormir els veïns.", "Passa cada nit."],
    ),
    "other": (
        7,
        (48, 480),
        ["Excrements de gos a la plaça", "Cotxe abandonat", "Embornal embussat"],
        ["Fa setmanes que hi és.", "Quan plou s'inunda."],
    ),
}

# The app's incident types that fit each demo category (see app/models/enums.py).
APP_TYPES = {
    "bins": ["contenidorPle", "contenidorPle", "contenidorTrencat", "residusFora"],
    "lighting": ["enllumenat"],
    "potholes": ["calcada"],
    "sidewalk": ["calcada"],
    "furniture": ["paradaMalmesa", "altres"],
    "other": ["abocament", "altres"],
    "graffiti": ["altres"],
    "trees": ["altres"],
    "noise": ["altres"],
}

# A few photos are enough to show how they look (they're stored in the database).
DEMO_PHOTOS = 10

CATEGORY_COLORS = {
    "bins": (46, 125, 50),
    "sidewalk": (121, 85, 72),
    "lighting": (249, 168, 37),
    "furniture": (2, 119, 189),
    "graffiti": (142, 36, 170),
    "potholes": (69, 90, 100),
    "trees": (56, 142, 60),
    "noise": (216, 67, 21),
    "other": (96, 125, 139),
}

COMMENTS = [
    "Jo també ho he vist!",
    "Passo per aquí cada dia, és un perill.",
    "Ho he trucat a l'Ajuntament.",
    "Gràcies per avisar!",
    "Encara està igual.",
    "Ja era hora que algú ho digués.",
    "Avui ho han començat a arreglar.",
    "Amb nens és molt perillós.",
    "Bona foto, es veu clar el problema.",
]


def placeholder_photo(category: str, title: str) -> bytes:
    """A soft gradient card in the category's colour: clearly a demo image, not a photo.

    No title on it (the app already shows it next to the photo), and only a small ASCII
    label: Pillow's built-in font has no accented letters, so "demostració" came out
    with a box instead of the "ó".
    """
    w, h = 1200, 900
    base = CATEGORY_COLORS[category]
    # Varied per report but reproducible, so --reset and --refresh-photos match.
    seed = sum(map(ord, title))
    light = tuple(min(255, c + 70) for c in base)
    img = Image.new("RGB", (w, h), base)
    draw = ImageDraw.Draw(img)
    for y in range(h):  # diagonal-ish gradient: light at the top, the colour below
        t = y / h
        draw.line(
            [(0, y), (w, y)],
            fill=tuple(int(lc + (bc - lc) * t) for lc, bc in zip(light, base, strict=True)),
        )
    # A few large soft circles, like out-of-focus shapes in a photo.
    overlay = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    od = ImageDraw.Draw(overlay)
    for i in range(5):
        r = 120 + (seed * (i + 3)) % 220
        cx = (seed * (i + 7) * 37) % w
        cy = (seed * (i + 11) * 53) % h
        od.ellipse([cx - r, cy - r, cx + r, cy + r], fill=(255, 255, 255, 28 + 8 * (i % 3)))
    img = Image.alpha_composite(img.convert("RGBA"), overlay).convert("RGB")
    draw = ImageDraw.Draw(img)
    label = "Imatge d'exemple"
    font = ImageFont.load_default(size=30)
    box = draw.textbbox((0, 0), label, font=font)
    pad, x, y = 14, 36, h - 36 - (box[3] - box[1]) - 28
    draw.rounded_rectangle(
        [x, y, x + box[2] - box[0] + 2 * pad, y + box[3] - box[1] + 2 * pad],
        radius=18,
        fill=(0, 0, 0),
    )
    draw.text((x + pad - box[0], y + pad - box[1]), label, fill="white", font=font)
    out = io.BytesIO()
    img.save(out, format="JPEG", quality=85)
    return out.getvalue()


async def refresh_photos(session: AsyncSession) -> int:
    """Redraw the demo reports' placeholder photos in place (same URLs, new bytes).

    Keeps every other piece of demo data, and what real users did with it.
    """
    rows = (
        await session.execute(
            select(ReportPhoto.url, Report.category, Report.title)
            .join(Report, Report.id == ReportPhoto.report_id)
            .join(User, User.id == Report.author_id)
            .where(User.auth0_sub.like("seed|%"))
        )
    ).all()
    updated = 0
    for url, category, title in rows:
        # A new file name too: photos are served as "immutable", so browsers that
        # already have the old image would never ask for it again under the same URL.
        folder = url.removeprefix("/media/").rsplit("/", 1)[0]
        new_path = f"{folder}/{uuid.uuid4().hex}.jpg"
        data = placeholder_photo(category, title)
        result = await session.execute(
            text(
                "UPDATE media_files SET path = :p, content = :c, size = :n "
                "WHERE '/media/' || path = :u"
            ),
            {"p": new_path, "c": data, "n": len(data), "u": url},
        )
        if result.rowcount:
            await session.execute(
                text("UPDATE report_photos SET url = :new WHERE url = :old"),
                {"new": f"/media/{new_path}", "old": url},
            )
            updated += 1
    await session.commit()
    return updated


def weighted(options, weights):
    return rng.choices(options, weights=weights, k=1)[0]


def at(moment: datetime, now: datetime) -> datetime:
    return min(moment, now - timedelta(minutes=5))


async def seed_users_exist(session) -> bool:
    return bool(
        await session.scalar(select(func.count()).where(User.auth0_sub.like(f"{SEED_PREFIX}%")))
    )


async def refresh_aggregate() -> None:
    """Materialize complete days up to the start of today.

    Today stays real-time. Refreshing up to NULL would push the watermark into the future
    and hide new activity; the Tiger docs warn about this.
    """
    engine = get_engine()
    async with engine.connect() as conn:
        conn = await conn.execution_options(isolation_level="AUTOCOMMIT")
        await conn.execute(
            text(
                "CALL refresh_continuous_aggregate("
                "'activity_daily', NULL, date_trunc('day', now()))"
            )
        )


async def clear(session: AsyncSession) -> None:
    """Remove the demo data, and commit."""
    storage = get_storage(session)
    conn = await session.connection()
    users = select(User.id).where(User.auth0_sub.like(f"{SEED_PREFIX}%"))
    reports = select(Report.id).where(Report.author_id.in_(users))
    report_ids = (await conn.execute(reports)).scalars().all()
    photo_count = await conn.scalar(
        select(func.count()).select_from(ReportPhoto).where(ReportPhoto.report_id.in_(reports))
    )
    await clear_social(conn, users)
    await conn.execute(
        delete(ActivityEvent).where(
            or_(
                ActivityEvent.actor_id.in_(users),
                ActivityEvent.report_id.in_(reports),
                ActivityEvent.target_user_id.in_(users),
            )
        )
    )
    # Reports and photos go with their authors (cascade). Photos stored in the database
    # go with their rows (trigger, migration 0010).
    deleted = (await conn.execute(delete(User).where(User.id.in_(users)))).rowcount
    await session.commit()
    if isinstance(storage, LocalPhotoStorage):
        for report_id in report_ids:
            shutil.rmtree(storage.root / "reports" / str(report_id), ignore_errors=True)
    print(
        f"Removed {deleted} demo users and {len(report_ids)} reports "
        f"(with their {photo_count} photos and activity)."
    )


async def seed(session: AsyncSession, with_photos: bool) -> None:
    """Add the demo data, and commit. Photos go to the configured storage (`get_storage`)."""
    storage = get_storage(session)
    if await seed_users_exist(session):
        sys.exit("Demo data already exists. Use --reset to recreate it, or --clear.")
    now = await session.scalar(select(func.now()))
    start = now - timedelta(days=DAYS)
    events: list[ActivityEvent] = []

    # Users
    users = []
    for username, name, bio in USERS:
        user = User(
            auth0_sub=f"{SEED_PREFIX}{username}",
            username=username,
            display_name=name,
            bio=bio,
            created_at=start - timedelta(days=rng.randint(1, 30)),
        )
        session.add(user)
        users.append(user)
    await session.flush()

    # Follows
    follow_count = 0
    for user in users:
        for other in rng.sample([u for u in users if u is not user], rng.randint(3, 7)):
            when = at(start + timedelta(hours=rng.uniform(0, DAYS * 24)), now)
            session.add(Follow(follower_id=user.id, followee_id=other.id, created_at=when))
            events.append(
                ActivityEvent(
                    event_type="followed",
                    actor_id=user.id,
                    target_user_id=other.id,
                    occurred_at=when,
                )
            )
            follow_count += 1

    # Reports
    hood_weights = [n[3] for n in NEIGHBORHOODS]
    cat_names = list(CATEGORIES)
    cat_weights = [CATEGORIES[c][0] for c in cat_names]
    reporters = [u for u in users if u.username != "equip.manteniment"]
    staff = next(u for u in users if u.username == "equip.manteniment")
    totals = {"likes": 0, "rejections": 0, "comments": 0, "photos": 0, "resolved": 0}

    for _ in range(REPORT_COUNT):
        hood, lat, lng, _, streets = weighted(NEIGHBORHOODS, hood_weights)
        category = weighted(cat_names, cat_weights)
        _, (min_h, max_h), titles, descriptions = CATEGORIES[category]
        # More reports recently: the app is growing.
        age_days = DAYS * (rng.random() ** 1.4)
        created = now - timedelta(days=age_days, minutes=rng.randint(0, 600))
        author = rng.choice(reporters)
        title = rng.choice(titles)
        report = Report(
            author_id=author.id,
            title=title,
            description=rng.choice(descriptions),
            category=category,
            incident_type=rng.choice(APP_TYPES[category]),
            location=make_point(lat + rng.gauss(0, 0.0018), lng + rng.gauss(0, 0.0022)),
            address=f"{rng.choice(streets)}, {rng.randint(1, 80)}",
            neighborhood=hood,
            created_at=created,
            updated_at=created,
        )
        session.add(report)
        await session.flush()
        events.append(
            ActivityEvent(
                event_type="report_created",
                actor_id=author.id,
                report_id=report.id,
                category=category,
                neighborhood=hood,
                status="open",
                occurred_at=created,
            )
        )

        # Status: older reports are more likely to be fixed.
        delay = timedelta(hours=rng.uniform(min_h, max_h))
        if created + delay < now and rng.random() < 0.75:
            if rng.random() < 0.5:
                t = created + delay * 0.4
                events.append(
                    ActivityEvent(
                        event_type="status_changed",
                        actor_id=staff.id,
                        report_id=report.id,
                        category=category,
                        neighborhood=hood,
                        status="in_progress",
                        occurred_at=t,
                    )
                )
            report.status = "resolved"
            report.updated_at = created + delay
            events.append(
                ActivityEvent(
                    event_type="status_changed",
                    actor_id=staff.id,
                    report_id=report.id,
                    category=category,
                    neighborhood=hood,
                    status="resolved",
                    occurred_at=created + delay,
                )
            )
            totals["resolved"] += 1
        elif created + delay * 0.4 < now and rng.random() < 0.4:
            report.status = "in_progress"
            report.updated_at = created + delay * 0.4
            events.append(
                ActivityEvent(
                    event_type="status_changed",
                    actor_id=staff.id,
                    report_id=report.id,
                    category=category,
                    neighborhood=hood,
                    status="in_progress",
                    occurred_at=created + delay * 0.4,
                )
            )

        # Likes ("I've seen it too") and comments, in the days after the report.
        others = [u for u in reporters if u is not author]
        likers = rng.sample(others, min(len(others), int(rng.expovariate(0.35))))
        for liker in likers:
            when = at(created + timedelta(hours=rng.uniform(0.2, 96)), now)
            session.add(Like(user_id=liker.id, report_id=report.id, created_at=when))
            events.append(
                ActivityEvent(
                    event_type="liked",
                    actor_id=liker.id,
                    report_id=report.id,
                    category=category,
                    neighborhood=hood,
                    status=report.status,
                    occurred_at=when,
                )
            )
        report.like_count = len(likers)
        totals["likes"] += len(likers)

        # A few "I don't support this" votes, from people who didn't support it.
        doubters = [u for u in others if u not in likers]
        for doubter in rng.sample(doubters, min(len(doubters), int(rng.expovariate(1.5)))):
            when = at(created + timedelta(hours=rng.uniform(0.5, 72)), now)
            session.add(Rejection(user_id=doubter.id, report_id=report.id, created_at=when))
            events.append(
                ActivityEvent(
                    event_type="rejected",
                    actor_id=doubter.id,
                    report_id=report.id,
                    category=category,
                    neighborhood=hood,
                    status=report.status,
                    occurred_at=when,
                )
            )
            report.no_support_count += 1
            totals["rejections"] += 1

        for _ in range(int(rng.expovariate(0.8))):
            commenter = rng.choice(others)
            when = at(created + timedelta(hours=rng.uniform(0.5, 120)), now)
            session.add(
                Comment(
                    report_id=report.id,
                    author_id=commenter.id,
                    body=rng.choice(COMMENTS),
                    created_at=when,
                )
            )
            events.append(
                ActivityEvent(
                    event_type="commented",
                    actor_id=commenter.id,
                    report_id=report.id,
                    category=category,
                    neighborhood=hood,
                    status=report.status,
                    occurred_at=when,
                )
            )
            report.comment_count += 1
            totals["comments"] += 1

        # The random draw comes first so the rest of the demo data stays the same.
        if rng.random() < 0.6 and with_photos and totals["photos"] < DEMO_PHOTOS:
            url = await storage.save(
                placeholder_photo(category, title), folder=f"reports/{report.id}"
            )
            session.add(ReportPhoto(report_id=report.id, url=url, position=0, created_at=created))
            totals["photos"] += 1

    await seed_social(
        session,
        users=users,
        staff=staff,
        events=events,
        neighborhoods=[n[0] for n in NEIGHBORHOODS],
        now=now,
        rng=rng,
    )
    session.add_all(events)
    await session.commit()

    print(
        f"Added {len(users)} users, {follow_count} follows, {REPORT_COUNT} reports "
        f"({totals['resolved']} resolved), {totals['likes']} support votes, "
        f"{totals['rejections']} no-support votes, "
        f"{totals['comments']} comments, {totals['photos']} photos, {len(events)} events."
    )


async def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__.split("\n\n")[0])
    group = parser.add_mutually_exclusive_group()
    group.add_argument("--reset", action="store_true", help="remove demo data, then add it")
    group.add_argument("--clear", action="store_true", help="only remove demo data")
    group.add_argument(
        "--refresh-photos",
        action="store_true",
        help="only redraw the demo photos stored in the database",
    )
    parser.add_argument("--no-photos", action="store_true", help="skip placeholder photos")
    args = parser.parse_args()

    try:
        if args.refresh_photos:
            async with AsyncSession(get_engine(), expire_on_commit=False) as session:
                print(f"Redrew {await refresh_photos(session)} demo photos.")
            return
        if args.clear or args.reset:
            await seed_points.clear()
            await seed_pois.clear()
            async with AsyncSession(get_engine(), expire_on_commit=False) as session:
                await clear(session)
        if not args.clear:
            async with AsyncSession(get_engine(), expire_on_commit=False) as session:
                await seed(session, with_photos=not args.no_photos)
            await seed_points.seed()
            await seed_pois.seed()
        await refresh_aggregate()
        print("Statistics refreshed.")
    finally:
        await dispose_engine()


if __name__ == "__main__":
    asyncio.run(main())
