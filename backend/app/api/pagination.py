"""Cursor ("keyset") pagination, used by every list endpoint.

The client gets `next_cursor` with each page and sends it back as `?cursor=` for the
next one. A cursor holds the (timestamp, id) of the last item, so pages stay correct
when new items are added while scrolling, unlike `?page=2` offsets.
"""

import base64
import json
import uuid
from collections.abc import Callable, Sequence
from datetime import datetime
from typing import Annotated, Generic, TypeVar

from fastapi import HTTPException, Query, status
from pydantic import BaseModel

T = TypeVar("T")

DEFAULT_LIMIT = 20
MAX_LIMIT = 50

LimitQuery = Annotated[int, Query(ge=1, le=MAX_LIMIT, description="Items per page")]
CursorQuery = Annotated[
    str | None, Query(description="`next_cursor` from the previous page; omit for the first")
]


class Page(BaseModel, Generic[T]):  # noqa: UP046 (pydantic generic models)
    items: list[T]
    next_cursor: str | None = None


Cursor = tuple[datetime, uuid.UUID]


def encode_cursor(timestamp: datetime, item_id: uuid.UUID) -> str:
    raw = json.dumps([timestamp.isoformat(), str(item_id)]).encode()
    return base64.urlsafe_b64encode(raw).decode().rstrip("=")


def decode_cursor(cursor: str | None) -> Cursor | None:
    if cursor is None:
        return None
    try:
        padded = cursor + "=" * (-len(cursor) % 4)
        timestamp, item_id = json.loads(base64.urlsafe_b64decode(padded))
        parsed = datetime.fromisoformat(timestamp)
        if parsed.tzinfo is None:
            raise ValueError("naive timestamp")
        return parsed, uuid.UUID(item_id)
    except (ValueError, TypeError):  # includes JSONDecodeError and bad base64
        raise HTTPException(status.HTTP_400_BAD_REQUEST, detail="invalid_cursor") from None


def paginate[R](
    rows: Sequence[R],
    limit: int,
    cursor_of: Callable[[R], Cursor],
) -> tuple[Sequence[R], str | None]:
    """`rows` must hold up to limit + 1 items. The extra one only tells us there's a next page."""
    if len(rows) <= limit:
        return rows, None
    page = rows[:limit]
    return page, encode_cursor(*cursor_of(page[-1]))
