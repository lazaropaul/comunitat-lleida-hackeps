"""Photo processing and storage.

Every upload is decoded and re-encoded as JPEG. That:
- proves it really is an image (the client's Content-Type is never trusted),
- strips EXIF metadata, which can hold the phone's GPS position and model,
- shrinks huge phone photos to `photo_max_side_px`.

Where the bytes go depends on the `media_storage` setting:
- "database" (default): DatabasePhotoStorage, the media_files table, served by
  app/api/routes/media.py. Saving is part of the request's transaction.
- "local": LocalPhotoStorage, files under `media_dir`, served by a StaticFiles mount.

Either way the URL is the same relative path, `/media/reports/<id>/<random>.jpg`, so
switching doesn't change any stored URL. The app adds its own API base URL in front, which
works the same from an Android emulator (10.0.2.2), a phone on the Wi-Fi, or a deployed
server.
"""

import asyncio
import io
import re
import uuid
from pathlib import Path
from typing import Annotated, ClassVar, Protocol

from fastapi import Depends
from PIL import Image, ImageOps, UnidentifiedImageError
from sqlalchemy import delete, insert
from sqlalchemy.ext.asyncio import AsyncSession

from app.core.config import get_settings
from app.db.session import get_session
from app.models.media import MediaFile

MEDIA_URL_PREFIX = "/media/"
PHOTO_CONTENT_TYPE = "image/jpeg"
ALLOWED_FORMATS = {"JPEG", "PNG", "WEBP"}
JPEG_QUALITY = 85

# A stored file's path (the URL without "/media/"): folders and a name made of letters,
# digits, "_", "-" and ".", where no part starts with "." (so never "." or "..").
_MEDIA_PATH = re.compile(r"[A-Za-z0-9_-][A-Za-z0-9_.-]*(/[A-Za-z0-9_-][A-Za-z0-9_.-]*)*")
MAX_MEDIA_PATH_LENGTH = 255

# Refuse "decompression bombs": tiny files that expand to gigantic images.
Image.MAX_IMAGE_PIXELS = 50_000_000


class InvalidImageError(Exception):
    pass


def process_photo(data: bytes, max_side: int) -> bytes:
    """Validate, fix rotation, resize and re-encode as JPEG without metadata."""
    try:
        with Image.open(io.BytesIO(data)) as img:
            if img.format not in ALLOWED_FORMATS:
                raise InvalidImageError(f"unsupported format {img.format}")
            img.load()
            # Phones store rotation in EXIF; apply it before EXIF is thrown away.
            img = ImageOps.exif_transpose(img)
            img.thumbnail((max_side, max_side))
            if img.mode != "RGB":
                # Flatten transparency onto white (JPEG has no alpha channel).
                background = Image.new("RGB", img.size, (255, 255, 255))
                rgba = img.convert("RGBA")
                background.paste(rgba, mask=rgba.getchannel("A"))
                img = background
            out = io.BytesIO()
            # No exif= argument, so none is written.
            img.save(out, format="JPEG", quality=JPEG_QUALITY, optimize=True)
            return out.getvalue()
    except (UnidentifiedImageError, Image.DecompressionBombError, OSError, ValueError) as exc:
        raise InvalidImageError(str(exc)) from exc


def is_valid_media_path(path: str) -> bool:
    """A safe relative path such as `reports/<id>/<hex>.jpg`: no "..", no absolute paths."""
    return len(path) <= MAX_MEDIA_PATH_LENGTH and _MEDIA_PATH.fullmatch(path) is not None


def media_path(url: str) -> str | None:
    """`/media/reports/a/b.jpg` → `reports/a/b.jpg`. None for any other or unsafe URL."""
    if not url.startswith(MEDIA_URL_PREFIX):
        return None
    path = url.removeprefix(MEDIA_URL_PREFIX)
    return path if is_valid_media_path(path) else None


def _new_photo_path(folder: str) -> str:
    path = f"{folder}/{uuid.uuid4().hex}.jpg"
    if not is_valid_media_path(path):
        raise ValueError(f"invalid media folder {folder!r}")
    return path


class PhotoStorage(Protocol):
    # True: save() and delete() are part of the caller's database transaction. They take
    # effect when it commits and are undone by a rollback. False: they act at once (files),
    # so the caller cleans up saved files after a rollback, and deletes files only after
    # committing.
    transactional: ClassVar[bool]

    async def save(self, data: bytes, *, folder: str) -> str:
        """Store a processed JPEG and return its URL for `report_photos.url`."""
        ...

    async def delete(self, url: str) -> None:
        """Remove a stored file. Unknown URLs are ignored."""
        ...


class DatabasePhotoStorage:
    """Rows of media_files, written in the request's session.

    Deleting a report_photos row removes its file by itself (trigger, migration 0010), so
    deleting a photo, a report or an account never leaves orphan bytes behind.
    """

    transactional: ClassVar[bool] = True

    def __init__(self, session: AsyncSession) -> None:
        self.session = session

    async def save(self, data: bytes, *, folder: str) -> str:
        path = _new_photo_path(folder)
        # A Core insert: the bytes aren't kept in the session's identity map.
        await self.session.execute(
            insert(MediaFile).values(
                path=path, content=data, content_type=PHOTO_CONTENT_TYPE, size=len(data)
            )
        )
        return MEDIA_URL_PREFIX + path

    async def delete(self, url: str) -> None:
        path = media_path(url)
        if path is not None:
            await self.session.execute(delete(MediaFile).where(MediaFile.path == path))


class LocalPhotoStorage:
    """Files under `root`, served by the StaticFiles mount at /media (see app/main.py)."""

    transactional: ClassVar[bool] = False

    def __init__(self, root: Path) -> None:
        self.root = root.resolve()

    def _path_for(self, url: str) -> Path | None:
        relative = media_path(url)
        if relative is None:
            return None
        path = (self.root / relative).resolve()
        # Never touch anything outside the media folder.
        return path if path.is_relative_to(self.root) else None

    async def save(self, data: bytes, *, folder: str) -> str:
        relative = _new_photo_path(folder)
        path = self.root / relative

        def _write() -> None:
            path.parent.mkdir(parents=True, exist_ok=True)
            path.write_bytes(data)

        await asyncio.to_thread(_write)
        return MEDIA_URL_PREFIX + relative

    async def delete(self, url: str) -> None:
        path = self._path_for(url)
        if path is not None:
            await asyncio.to_thread(path.unlink, missing_ok=True)


def get_storage(session: Annotated[AsyncSession, Depends(get_session)]) -> PhotoStorage:
    """The storage chosen by `media_storage`. A FastAPI dependency; scripts call it directly.

    The database storage writes in `session`, so its changes are committed (or rolled back)
    together with the caller's.
    """
    settings = get_settings()
    if settings.media_storage == "local":
        return LocalPhotoStorage(settings.media_dir)
    return DatabasePhotoStorage(session)
