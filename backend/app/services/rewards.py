"""Rewards and vouchers: spending points at local shops. Callers commit."""

import secrets
import uuid
from datetime import timedelta

from fastapi import HTTPException, status
from sqlalchemy import select
from sqlalchemy.dialects.postgresql import insert as pg_insert
from sqlalchemy.ext.asyncio import AsyncSession
from sqlalchemy.orm import selectinload

from app.core import clock
from app.models import Reward, Voucher
from app.services.points import balance, lock_user_points

VOUCHER_VALIDITY = timedelta(days=30)
# Capitals and digits that can't be misread: no I/1 or O/0.
CODE_ALPHABET = "ABCDEFGHJKLMNPQRSTUVWXYZ23456789"
# What the voucher's QR code holds, in front of the code (the app's Voucher.qrData).
QR_PREFIX = "lleida:val:"


def new_voucher_code() -> str:
    part = lambda: "".join(secrets.choice(CODE_ALPHABET) for _ in range(3))  # noqa: E731
    return f"LL-{part()}-{part()}"


def normalize_code(raw: str) -> str:
    """Accepts `LL-ABC-DEF`, lower case, or the whole QR text `lleida:val:LL-ABC-DEF`."""
    code = raw.strip()
    if code.lower().startswith(QR_PREFIX):
        code = code[len(QR_PREFIX) :]
    return code.upper()


async def get_voucher(session: AsyncSession, code: str, *, for_update: bool = False):
    query = select(Voucher).where(Voucher.code == code).options(selectinload(Voucher.reward))
    if for_update:
        # populate_existing: use the locked row, not a copy the session already holds.
        query = query.with_for_update().execution_options(populate_existing=True)
    return await session.scalar(query)


async def redeem(session: AsyncSession, user_id: uuid.UUID, reward_id: str) -> Voucher:
    """Check the balance and create the voucher, serialized with the user's other point
    changes (same lock as awards), so two quick taps can't spend the same points twice."""
    reward = await session.get(Reward, reward_id)
    if reward is None or not reward.active:
        raise HTTPException(status.HTTP_404_NOT_FOUND, detail="reward_not_found")

    await lock_user_points(session, user_id)
    if await balance(session, user_id) < reward.cost:
        raise HTTPException(status.HTTP_409_CONFLICT, detail="not_enough_points")

    now = clock.utcnow()
    # A clash is about one in a billion; try again with another code if it happens.
    for _ in range(5):
        code = await session.scalar(
            pg_insert(Voucher)
            .values(
                code=new_voucher_code(),
                user_id=user_id,
                reward_id=reward.id,
                cost=reward.cost,
                created_at=now,
                expires_at=now + VOUCHER_VALIDITY,
            )
            .on_conflict_do_nothing()
            .returning(Voucher.code)
        )
        if code:
            return await get_voucher(session, code)
    raise RuntimeError("could not generate a unique voucher code")


async def user_vouchers(session: AsyncSession, user_id: uuid.UUID) -> list[Voucher]:
    return list(
        (
            await session.scalars(
                select(Voucher)
                .where(Voucher.user_id == user_id)
                .options(selectinload(Voucher.reward))
                .order_by(Voucher.created_at.desc(), Voucher.code)
            )
        ).all()
    )


async def use_voucher(session: AsyncSession, raw_code: str) -> Voucher:
    """Mark a voucher as used. The row lock stops two tills accepting it at once."""
    voucher = await get_voucher(session, normalize_code(raw_code), for_update=True)
    if voucher is None:
        raise HTTPException(status.HTTP_404_NOT_FOUND, detail="voucher_not_found")
    if voucher.used_at is not None:
        raise HTTPException(status.HTTP_409_CONFLICT, detail="voucher_used")
    now = clock.utcnow()
    if voucher.expires_at <= now:
        raise HTTPException(status.HTTP_409_CONFLICT, detail="voucher_expired")
    voucher.used_at = now
    await session.flush()
    return voucher
