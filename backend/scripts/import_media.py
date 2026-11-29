"""Copy the photo files on disk into the database (media_files), once after upgrading.

    uv run python scripts/import_media.py              # copy the files in MEDIA_DIR
    uv run python scripts/import_media.py --dry-run    # only count what would be copied
    uv run python scripts/import_media.py --root /opt/lleida/media

Before migration 0010, photos were files under MEDIA_DIR (backend/media by default). The
URLs in report_photos stay the same: `/media/reports/<id>/<file>.jpg` is now served from
the row whose path is `reports/<id>/<file>.jpg`.

- Only files that a photo points to (report_photos.url) are copied. Other files are
  leftovers, such as photos of deleted reports, and are only counted.
- Files already in the database are left alone (ON CONFLICT DO NOTHING), so running it
  again, or after an interruption, is safe.
- Nothing on disk is changed or deleted. Remove the folder yourself once the photos show
  in the app.
"""

import argparse
import asyncio
import mimetypes
import sys
from dataclasses import dataclass
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parents[1]))

from sqlalchemy import select  # noqa: E402
from sqlalchemy.dialects.postgresql import insert  # noqa: E402
from sqlalchemy.ext.asyncio import AsyncSession  # noqa: E402

from app.core.config import get_settings  # noqa: E402
from app.db.session import dispose_engine, get_engine  # noqa: E402
from app.models import MediaFile, ReportPhoto  # noqa: E402
from app.services.storage import MEDIA_URL_PREFIX, is_valid_media_path, media_path  # noqa: E402

# Commit every so many files, so a big import isn't one huge transaction.
BATCH = 50


@dataclass
class ImportResult:
    imported: int = 0  # copied now (or that would be, with --dry-run)
    already_there: int = 0  # already in media_files
    unreferenced: int = 0  # no photo points to them: not copied
    skipped: int = 0  # empty files, hidden files, names that aren't media paths, symlinks out
    still_missing: int = 0  # photos whose file is neither on disk nor in the database


def _files(root: Path) -> list[tuple[str, Path | None]]:
    """(media path, file) for every file under root, in a stable order.

    The file is None for a link that leads outside root: never read those.
    """
    if not root.is_dir():
        return []
    return [
        (file.relative_to(root).as_posix(), file if file.resolve().is_relative_to(root) else None)
        for file in sorted(root.rglob("*"))
        if file.is_file()
    ]


async def import_media(session: AsyncSession, root: Path, *, dry_run: bool = False) -> ImportResult:
    """Copy the referenced files under `root` into media_files, committing as it goes."""
    root = await asyncio.to_thread(root.resolve)
    result = ImportResult()
    referenced = {
        path
        for url in await session.scalars(select(ReportPhoto.url))
        if (path := media_path(url)) is not None
    }
    in_database = set(await session.scalars(select(MediaFile.path)))
    pending = 0

    for path, file in await asyncio.to_thread(_files, root):
        if file is None or not is_valid_media_path(path):
            result.skipped += 1
            continue
        if path not in referenced:
            result.unreferenced += 1
            continue
        if path in in_database:
            result.already_there += 1
            continue
        data = await asyncio.to_thread(file.read_bytes)
        if not data:
            result.skipped += 1
            continue
        in_database.add(path)
        if dry_run:
            result.imported += 1
            continue
        content_type = mimetypes.guess_type(path)[0] or "application/octet-stream"
        inserted = await session.execute(
            insert(MediaFile)
            .values(path=path, content=data, content_type=content_type, size=len(data))
            .on_conflict_do_nothing(index_elements=[MediaFile.path])
        )
        if inserted.rowcount:
            result.imported += 1
        else:  # another import got there first
            result.already_there += 1
        pending += 1
        if pending >= BATCH:
            await session.commit()
            pending = 0

    if not dry_run:
        await session.commit()
    result.still_missing = len(referenced - in_database)
    return result


async def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__.split("\n\n")[0])
    parser.add_argument(
        "--root", type=Path, default=None, help="media folder (default: MEDIA_DIR setting)"
    )
    parser.add_argument("--dry-run", action="store_true", help="count only, change nothing")
    args = parser.parse_args()
    root = args.root or get_settings().media_dir

    try:
        async with AsyncSession(get_engine(), expire_on_commit=False) as session:
            result = await import_media(session, root, dry_run=args.dry_run)
    finally:
        await dispose_engine()

    verb = "Would copy" if args.dry_run else "Copied"
    print(f"{verb} {result.imported} files from {root} into the database.")
    print(f"Already in the database: {result.already_there}.")
    print(f"Not used by any photo (left on disk): {result.unreferenced}.")
    print(f"Skipped (empty, hidden or unexpected names): {result.skipped}.")
    if result.still_missing:
        print(
            f"Warning: {result.still_missing} photos have no file on disk or in the database "
            f"(their {MEDIA_URL_PREFIX}... URL will return 404)."
        )
    else:
        print(
            "Every photo has its file in the database"
            + (" after the import." if args.dry_run else ".")
        )


if __name__ == "__main__":
    asyncio.run(main())
