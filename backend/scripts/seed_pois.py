"""Demo containers added by citizens, for scripts/seed.py.

A few containers the demo users "added" in their neighbourhoods over the last weeks, with
the tags the app writes (map_screen.dart). Ids start with "user-seed-", so --clear removes
exactly these, even if the author's account is already gone. Fixed random seed (the days
are relative to now). Only touches demo users.
"""

import random
from datetime import UTC, timedelta

from sqlalchemy import delete, func, or_, select
from sqlalchemy.ext.asyncio import AsyncSession

from app.db.session import get_engine
from app.models import Poi, User
from app.services.reports import make_point

SEED_PREFIX = "seed|"
ID_PREFIX = "user-seed-"
rng = random.Random(2028)

# The OSM tag the app writes for each fraction (Poi.tagsForFractions).
FRACTION_TAG = {
    "vidre": "recycling:glass_bottles",
    "paper": "recycling:paper",
    "envasos": "recycling:plastic_packaging",
    "organica": "recycling:organic",
    "rebuig": "recycling:waste",
}

# (username, lat, lng, fractions, note): near the reports of their neighbourhood.
CONTAINERS = [
    ("marta.pardinyes", 41.6261, 0.6341, ["vidre"], "Al costat del parc"),
    ("marta.pardinyes", 41.6249, 0.6322, ["paper", "envasos"], None),
    ("jordi_cappont", 41.6081, 0.6279, ["organica"], "Davant de la facultat"),
    ("nuria.centre", 41.6153, 0.6249, ["vidre", "paper", "envasos", "rebuig"], None),
    ("pau.balafia", 41.6331, 0.6252, ["envasos"], "A la cantonada, darrere la parada"),
    ("laia_seca", 41.6266, 0.6424, ["rebuig"], None),
    ("aina.bordeta", 41.6014, 0.6187, ["paper"], "Nou, encara no surt al mapa"),
    ("clara_universitat", 41.6176, 0.6158, ["vidre"], None),
]


def _layer(fractions: list[str]) -> str:
    """The app's Poi.layerFromTags for a container."""
    return fractions[0] if len(fractions) == 1 else "illa"


async def seed() -> None:
    async with AsyncSession(get_engine(), expire_on_commit=False) as session:
        now = await session.scalar(select(func.now()))
        users = {
            u.username: u
            for u in await session.scalars(
                select(User).where(User.auth0_sub.like(f"{SEED_PREFIX}%"))
            )
        }
        if not users:
            print("No demo users: skipping containers.")
            return
        added = 0
        for n, (username, lat, lng, fractions, note) in enumerate(CONTAINERS, start=1):
            author = users.get(username)
            if author is None:
                continue
            created = now - timedelta(days=rng.uniform(1, 40), minutes=rng.randint(0, 600))
            tags = {
                "amenity": "recycling",
                "recycling_type": "container",
                "source": "user",
                "created_at": created.astimezone(UTC)
                .isoformat(timespec="milliseconds")
                .replace("+00:00", "Z"),
                **{FRACTION_TAG[f]: "yes" for f in fractions},
            }
            if note:
                tags["note"] = note
            session.add(
                Poi(
                    id=f"{ID_PREFIX}{n}",
                    author_id=author.id,
                    layer=_layer(fractions),
                    location=make_point(lat, lng),
                    tags=tags,
                    created_at=created,
                )
            )
            added += 1
        await session.commit()
    print(f"Added {added} demo containers added by citizens.")


async def clear() -> None:
    """Before seed.clear: deleting the demo users would only take the author away."""
    async with get_engine().begin() as conn:
        users = select(User.id).where(User.auth0_sub.like(f"{SEED_PREFIX}%"))
        removed = (
            await conn.execute(
                delete(Poi).where(or_(Poi.id.like(f"{ID_PREFIX}%"), Poi.author_id.in_(users)))
            )
        ).rowcount
    print(f"Removed {removed} demo containers.")
