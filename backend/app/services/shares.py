"""Share posts and their likes.

Likes work like report likes: idempotent, and the stored `like_count` changes in SQL in
the same transaction as the row, so simultaneous likes are never lost. Callers commit.
"""

import uuid

from fastapi import HTTPException, status
from sqlalchemy import Row, Select, delete, exists, false, func, select, update
from sqlalchemy.dialects.postgresql import insert as pg_insert
from sqlalchemy.ext.asyncio import AsyncSession

from app.models import Share, ShareLike, User
from app.schemas.posts import ShareOut
from app.services.authors import author_columns, to_author


def share_select(viewer_id: uuid.UUID | None) -> Select:
    """One row per share with everything ShareOut needs. Add your own WHERE / ORDER BY."""
    liked_by_me = (
        exists().where(ShareLike.share_id == Share.id, ShareLike.user_id == viewer_id)
        if viewer_id is not None
        else false()
    )
    return select(
        Share.id,
        Share.kind,
        Share.text,
        Share.payload,
        Share.like_count,
        Share.created_at,
        liked_by_me.label("liked_by_me"),
        *author_columns(),
    ).join(User, User.id == Share.author_id)


def to_share_out(row: Row) -> ShareOut:
    return ShareOut(
        id=row.id,
        kind=row.kind,
        text=row.text,
        payload=row.payload,
        author=to_author(row),
        like_count=row.like_count,
        liked_by_me=row.liked_by_me,
        created_at=row.created_at,
    )


async def get_share_out(
    session: AsyncSession, share_id: uuid.UUID, viewer_id: uuid.UUID | None
) -> ShareOut:
    row = (await session.execute(share_select(viewer_id).where(Share.id == share_id))).one()
    return to_share_out(row)


async def get_share_or_404(session: AsyncSession, share_id: uuid.UUID) -> Share:
    share = await session.get(Share, share_id)
    if share is None:
        raise HTTPException(status.HTTP_404_NOT_FOUND, detail="share_not_found")
    return share


async def set_share_like(
    session: AsyncSession, share: Share, user_id: uuid.UUID, liked: bool
) -> None:
    """Like or unlike. Repeating it changes nothing."""
    if liked:
        changed = await session.scalar(
            pg_insert(ShareLike)
            .values(user_id=user_id, share_id=share.id)
            .on_conflict_do_nothing()
            .returning(ShareLike.user_id)
        )
        delta = 1
    else:
        changed = await session.scalar(
            delete(ShareLike)
            .where(ShareLike.user_id == user_id, ShareLike.share_id == share.id)
            .returning(ShareLike.user_id)
        )
        delta = -1
    if changed:
        await session.execute(
            update(Share)
            .where(Share.id == share.id)
            .values(like_count=func.greatest(Share.like_count + delta, 0))
            .execution_options(synchronize_session=False)
        )
