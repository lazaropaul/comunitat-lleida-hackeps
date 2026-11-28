from fastapi import APIRouter, HTTPException, status
from sqlalchemy.exc import IntegrityError

from app.api.deps import ClaimsDep, SessionDep, get_user_by_sub
from app.models.user import User
from app.schemas.user import MeResponse, ProfileUpdate, UserProfile

router = APIRouter(prefix="/me", tags=["me"])


def _me_response(user: User | None, permissions: frozenset[str]) -> MeResponse:
    return MeResponse(
        needs_onboarding=user is None,
        user=UserProfile.model_validate(user) if user else None,
        permissions=sorted(permissions),
    )


@router.get("", response_model=MeResponse)
async def get_me(claims: ClaimsDep, session: SessionDep) -> MeResponse:
    """Who am I? A new user gets `needs_onboarding: true` and should call PUT /me."""
    user = await get_user_by_sub(session, claims.sub)
    return _me_response(user, claims.permissions)


@router.put(
    "",
    response_model=MeResponse,
    responses={
        409: {"description": "`username_taken`"},
        422: {"description": "Invalid fields, or `username_required` on the first call"},
    },
)
async def put_me(body: ProfileUpdate, claims: ClaimsDep, session: SessionDep) -> MeResponse:
    """Create your profile (first call) or update it. Only the fields you send change."""
    changes = body.model_dump(exclude_unset=True, mode="json")
    if "username" in changes and changes["username"] is None:
        raise HTTPException(status.HTTP_422_UNPROCESSABLE_CONTENT, detail="username_required")

    user = await get_user_by_sub(session, claims.sub)
    if user is None:
        if "username" not in changes:
            raise HTTPException(status.HTTP_422_UNPROCESSABLE_CONTENT, detail="username_required")
        user = User(auth0_sub=claims.sub, **changes)
        session.add(user)
    else:
        for name, value in changes.items():
            setattr(user, name, value)

    try:
        await session.commit()
    except IntegrityError as exc:
        await session.rollback()
        # The driver's message names the violated constraint, e.g. "... "uq_users_username"".
        message = str(exc.orig)
        if "uq_users_username" in message:
            raise HTTPException(status.HTTP_409_CONFLICT, detail="username_taken") from exc
        if "uq_users_auth0_sub" in message:
            # Two first-time PUTs raced; the other one created the profile. Retry is safe.
            raise HTTPException(status.HTTP_409_CONFLICT, detail="profile_exists_retry") from exc
        raise

    await session.refresh(user)
    return _me_response(user, claims.permissions)
