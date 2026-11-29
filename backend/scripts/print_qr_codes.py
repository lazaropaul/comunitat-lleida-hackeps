"""Print the signed QR code text of every bus stop and shop, ready to turn into QR images.

    uv run python scripts/print_qr_codes.py              # a readable table
    uv run python scripts/print_qr_codes.py --csv        # place_id,kind,name,code
    uv run python scripts/print_qr_codes.py --kind bus   # only bus stops

Codes are signed with QR_SECRET, so run it with the same QR_SECRET as the server that
will check them (production's, for codes you print and stick on a stop). Any QR
generator can turn the `code` column into an image. Inactive places are skipped.
"""

import argparse
import asyncio
import csv
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parents[1]))

from sqlalchemy import select  # noqa: E402
from sqlalchemy.ext.asyncio import AsyncSession  # noqa: E402

from app.db.session import dispose_engine, get_engine  # noqa: E402
from app.models import Place  # noqa: E402
from app.models.enums import PlaceKind  # noqa: E402
from app.services.qr import make_code  # noqa: E402


async def load(kind: str | None) -> list[tuple[str, str, str, str]]:
    query = select(Place).where(Place.active).order_by(Place.kind, Place.id)
    if kind:
        query = query.where(Place.kind == kind)
    async with AsyncSession(get_engine()) as session:
        places = (await session.scalars(query)).all()
    return [(p.id, p.kind, p.name, make_code(p.kind, p.id)) for p in places]


async def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__.split("\n\n")[0])
    parser.add_argument("--csv", action="store_true", help="CSV with a header row")
    parser.add_argument("--kind", choices=[k.value for k in PlaceKind])
    args = parser.parse_args()
    try:
        rows = await load(args.kind)
    finally:
        await dispose_engine()

    if args.csv:
        writer = csv.writer(sys.stdout)
        writer.writerow(["place_id", "kind", "name", "code"])
        writer.writerows(rows)
        return
    width = max((len(r[2]) for r in rows), default=4)
    for _, kind, name, code in rows:
        print(f"{kind:<7}{name:<{width + 2}}{code}")
    print(f"\n{len(rows)} places.")


if __name__ == "__main__":
    asyncio.run(main())
