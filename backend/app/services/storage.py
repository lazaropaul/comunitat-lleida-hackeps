"""Photo processing and storage.

Every upload is decoded and re-encoded as JPEG. That:
- proves it really is an image (the client's Content-Type is never trusted),
- strips EXIF metadata, which can hold the phone's GPS position and model,
- shrinks huge phone photos to `photo_max_side_px`.

Storage is local disk for now, served by the app at /media. To move to S3/R2 later, write
another class with the same two methods and return it from `get_storage`.
"""

import asyncio
import io
import uuid
from functools import lru_cache
from pathlib import Path
from typing import Protocol

from PIL import Image, ImageOps, UnidentifiedImageError

from app.core.config import get_settings

MEDIA_URL_PREFIX = "/media/"
ALLOWED_FORMATS = {"JPEG", "PNG", "WEBP"}
JPEG_QUALITY = 85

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


class PhotoStorage(Protocol):
    async def save(self, data: bytes, *, folder: str) -> str:
        """Store a processed JPEG and return its URL (or path) for `report_photos.url`."""
        ...

    async def delete(self, url: str) -> None:
        """Remove a stored file. Missing files are ignored."""
        ...


class LocalPhotoStorage:
    """Files under `root`, returned as paths like `/media/reports/<id>/<uuid>.jpg`.

    The paths are relative on purpose: the app adds its own API base URL. That way they
    work the same from an Android emulator (10.0.2.2), a phone on the Wi-Fi, or a
    deployed server.
    """

    def __init__(self, root: Path) -> None:
        self.root = root.resolve()

    def _path_for(self, url: str) -> Path | None:
        if not url.startswith(MEDIA_URL_PREFIX):
            return None
        path = (self.root / url.removeprefix(MEDIA_URL_PREFIX)).resolve()
        # Never touch anything outside the media folder.
        return path if path.is_relative_to(self.root) else None

    async def save(self, data: bytes, *, folder: str) -> str:
        relative = f"{folder}/{uuid.uuid4().hex}.jpg"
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


@lru_cache
def get_storage() -> PhotoStorage:
    """FastAPI dependency. Tests override it with a temporary folder."""
    return LocalPhotoStorage(get_settings().media_dir)
