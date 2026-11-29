"""Rewards from local shops, vouchers, and the printable QR codes of places."""

from fastapi import APIRouter, Depends, HTTPException, status
from sqlalchemy import select

from app.api.deps import CurrentUserDep, SessionDep, require_permission
from app.core.permissions import Permission
from app.models import Place, Reward
from app.schemas.points import Items, PlaceQr, RewardOut, VoucherOut
from app.services import rewards
from app.services.qr import make_code

router = APIRouter(tags=["rewards"])

PROFILE = {403: {"description": "`onboarding_required`"}}


@router.get("/rewards", response_model=Items[RewardOut])
async def list_rewards(session: SessionDep) -> Items[RewardOut]:
    """The rewards you can redeem now, cheapest first."""
    rows = await session.scalars(
        select(Reward).where(Reward.active).order_by(Reward.cost, Reward.id)
    )
    return Items(items=[RewardOut.model_validate(r) for r in rows])


@router.post(
    "/rewards/{reward_id}/redeem",
    response_model=VoucherOut,
    status_code=status.HTTP_201_CREATED,
    responses=PROFILE
    | {404: {"description": "`reward_not_found`"}, 409: {"description": "`not_enough_points`"}},
)
async def redeem_reward(reward_id: str, user: CurrentUserDep, session: SessionDep) -> VoucherOut:
    """Spend points on a reward. The voucher is valid for 30 days."""
    voucher = await rewards.redeem(session, user.id, reward_id)
    await session.commit()
    return VoucherOut.model_validate(voucher)


@router.get("/me/vouchers", response_model=Items[VoucherOut], responses=PROFILE)
async def my_vouchers(user: CurrentUserDep, session: SessionDep) -> Items[VoucherOut]:
    """Newest first."""
    vouchers = await rewards.user_vouchers(session, user.id)
    return Items(items=[VoucherOut.model_validate(v) for v in vouchers])


@router.post(
    "/vouchers/{code}/use",
    response_model=VoucherOut,
    dependencies=[Depends(require_permission(Permission.VOUCHERS_VALIDATE))],
    responses={
        403: {"description": "`missing_permission:vouchers:validate`"},
        404: {"description": "`voucher_not_found`"},
        409: {"description": "`voucher_used` or `voucher_expired`"},
    },
)
async def use_voucher(code: str, session: SessionDep) -> VoucherOut:
    """For shop staff: accept a customer's voucher. `code` is `LL-XXX-XXX` (or the whole
    text of its QR code, `lleida:val:LL-XXX-XXX`)."""
    voucher = await rewards.use_voucher(session, code)
    await session.commit()
    return VoucherOut.model_validate(voucher)


@router.get(
    "/places/{place_id}/qr",
    response_model=PlaceQr,
    dependencies=[Depends(require_permission(Permission.REPORTS_MODERATE))],
    responses={
        403: {"description": "`missing_permission:reports:moderate`"},
        404: {"description": "`place_not_found`"},
    },
)
async def place_qr(place_id: str, session: SessionDep) -> PlaceQr:
    """Staff: the signed text to print in a bus stop's or shop's QR code."""
    place = await session.get(Place, place_id)
    if place is None:
        raise HTTPException(status.HTTP_404_NOT_FOUND, detail="place_not_found")
    return PlaceQr(
        place_id=place.id, kind=place.kind, name=place.name, code=make_code(place.kind, place.id)
    )
