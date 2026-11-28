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
CursorValue = datetime | uuid.UUID | int
TIME_ID: tuple[type, ...] = (datetime, uuid.UUID)


def encode_cursor(*values: CursorValue) -> str:
    raw = json.dumps([v if isinstance(v, int) else str(v) for v in values]).encode()
    return base64.urlsafe_b64encode(raw).decode().rstrip("=")


def _parse(value: object, kind: type) -> CursorValue:
    if kind is int:
        if type(value) is not int:
            raise TypeError("expected int")
        return value
    if not isinstance(value, str):
        raise TypeError("expected string")
    if kind is uuid.UUID:
        return uuid.UUID(value)
    parsed = datetime.fromisoformat(value)
    if parsed.tzinfo is None:
        raise ValueError("naive timestamp")
    return parsed


def decode_cursor(cursor: str | None, kinds: tuple[type, ...] = TIME_ID) -> tuple | None:
    """Decode a cursor holding values of the given types, e.g. (int, datetime, uuid.UUID)."""
    if cursor is None:
        return None
    try:
        padded = cursor + "=" * (-len(cursor) % 4)
        values = json.loads(base64.urlsafe_b64decode(padded))
        if not isinstance(values, list) or len(values) != len(kinds):
            raise ValueError("wrong shape")
        return tuple(_parse(v, k) for v, k in zip(values, kinds, strict=True))
    except (ValueError, TypeError):  # includes JSONDecodeError and bad base64
        raise HTTPException(status.HTTP_400_BAD_REQUEST, detail="invalid_cursor") from None


def paginate[R](
    rows: Sequence[R],
    limit: int,
    cursor_of: Callable[[R], tuple[CursorValue, ...]],
) -> tuple[Sequence[R], str | None]:
    """`rows` must hold up to limit + 1 items. The extra one only tells us there's a next page."""
    if len(rows) <= limit:
        return rows, None
    page = rows[:limit]
    return page, encode_cursor(*cursor_of(page[-1]))
