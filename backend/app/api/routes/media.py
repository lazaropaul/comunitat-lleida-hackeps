"""GET /media/<path>: uploaded photos stored in the database (media_storage = "database").

With media_storage = "local", app/main.py mounts StaticFiles at /media instead.
"""

from datetime import datetime

from fastapi import APIRouter, HTTPException, Request, Response, status
from sqlalchemy import select

from app.api.deps import SessionDep
from app.models.media import MediaFile
from app.services.storage import is_valid_media_path

router = APIRouter(tags=["media"])

# Names are random and never reused, so a file at a path never changes.
CACHE_FOREVER = "public, max-age=31536000, immutable"


def _etag(file_size: int, created_at: datetime) -> str:
    return f'"{file_size:x}-{int(created_at.timestamp() * 1_000_000):x}"'


def _matches(if_none_match: str, etag: str) -> bool:
    tags = {tag.strip().removeprefix("W/") for tag in if_none_match.split(",")}
    return "*" in tags or etag in tags


@router.get(
    "/media/{path:path}",
    include_in_schema=False,
    responses={
        400: {"description": "`invalid_media_path`"},
        404: {"description": "`media_not_found`"},
    },
)
async def get_media(path: str, request: Request, session: SessionDep) -> Response:
    if not is_valid_media_path(path):
        # "..", absolute paths, odd characters: never a name we stored.
        raise HTTPException(status.HTTP_400_BAD_REQUEST, detail="invalid_media_path")

    if_none_match = request.headers.get("if-none-match")
    # A revalidation needs no bytes: check the metadata first.
    columns = [MediaFile.content_type, MediaFile.size, MediaFile.created_at]
    if if_none_match is None:
        columns.append(MediaFile.content)
    row = (await session.execute(select(*columns).where(MediaFile.path == path))).first()
    if row is None:
        raise HTTPException(status.HTTP_404_NOT_FOUND, detail="media_not_found")

    etag = _etag(row.size, row.created_at)
    headers = {
        "ETag": etag,
        "Cache-Control": CACHE_FOREVER,
        "X-Content-Type-Options": "nosniff",
    }
    if if_none_match is not None:
        if _matches(if_none_match, etag):
            return Response(status_code=status.HTTP_304_NOT_MODIFIED, headers=headers)
        content = await session.scalar(select(MediaFile.content).where(MediaFile.path == path))
        if content is None:  # deleted in between
            raise HTTPException(status.HTTP_404_NOT_FOUND, detail="media_not_found")
    else:
        content = row.content
    return Response(content=content, media_type=row.content_type, headers=headers)
