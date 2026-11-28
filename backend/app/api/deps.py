"""Shared FastAPI dependencies: database session, authentication and permissions."""

from collections.abc import Awaitable, Callable
from functools import lru_cache
from typing import Annotated

from fastapi import Depends, HTTPException, status
from fastapi.security import HTTPAuthorizationCredentials, HTTPBearer
from sqlalchemy import select
from sqlalchemy.ext.asyncio import AsyncSession

from app.core.config import get_settings
from app.core.permissions import Permission
from app.core.security import (
    Auth0TokenVerifier,
    AuthUnavailableError,
    InvalidTokenError,
    TokenClaims,
)
from app.db.session import get_session
from app.models.user import User

SessionDep = Annotated[AsyncSession, Depends(get_session)]

# auto_error=False: we return our own 401 with a proper WWW-Authenticate header.
# This also adds the "Authorize" button to /docs.
_bearer = HTTPBearer(auto_error=False, description="Auth0 access token")


@lru_cache
def get_verifier() -> Auth0TokenVerifier:
    """One verifier per process, so the Auth0 key cache is shared. Tests override this."""
    return Auth0TokenVerifier.from_settings(get_settings())


def _unauthorized(detail: str) -> HTTPException:
    return HTTPException(
        status_code=status.HTTP_401_UNAUTHORIZED,
        detail=detail,
        headers={"WWW-Authenticate": 'Bearer error="invalid_token"'},
    )


async def _verify(credentials: HTTPAuthorizationCredentials, verifier: Auth0TokenVerifier):
    try:
        return await verifier.verify(credentials.credentials)
    except InvalidTokenError as exc:
        raise _unauthorized("invalid_token") from exc
    except AuthUnavailableError as exc:
        raise HTTPException(
            status_code=status.HTTP_503_SERVICE_UNAVAILABLE, detail="auth_unavailable"
        ) from exc


async def get_optional_claims(
    credentials: Annotated[HTTPAuthorizationCredentials | None, Depends(_bearer)],
    verifier: Annotated[Auth0TokenVerifier, Depends(get_verifier)],
) -> TokenClaims | None:
    """No token: None (anonymous). A token that fails the checks is still a 401, never ignored."""
    if credentials is None:
        return None
    return await _verify(credentials, verifier)


async def get_claims(
    claims: Annotated[TokenClaims | None, Depends(get_optional_claims)],
) -> TokenClaims:
    """A valid token is required. The user may not have a profile yet (see /me)."""
    if claims is None:
        raise _unauthorized("not_authenticated")
    return claims


ClaimsDep = Annotated[TokenClaims, Depends(get_claims)]
OptionalClaimsDep = Annotated[TokenClaims | None, Depends(get_optional_claims)]


async def get_user_by_sub(session: AsyncSession, sub: str) -> User | None:
    return await session.scalar(select(User).where(User.auth0_sub == sub))


async def get_current_user(claims: ClaimsDep, session: SessionDep) -> User:
    """A valid token and a finished profile are required."""
    user = await get_user_by_sub(session, claims.sub)
    if user is None:
        raise HTTPException(status_code=status.HTTP_403_FORBIDDEN, detail="onboarding_required")
    return user


async def get_optional_user(claims: OptionalClaimsDep, session: SessionDep) -> User | None:
    """For public routes: the user if logged in with a profile, otherwise None."""
    if claims is None:
        return None
    return await get_user_by_sub(session, claims.sub)


CurrentUserDep = Annotated[User, Depends(get_current_user)]
OptionalUserDep = Annotated[User | None, Depends(get_optional_user)]


def require_permission(permission: Permission) -> Callable[..., Awaitable[TokenClaims]]:
    """Dependency factory: `Depends(require_permission(Permission.REPORTS_MODERATE))`."""

    async def check(claims: ClaimsDep) -> TokenClaims:
        if not claims.has_permission(permission):
            raise HTTPException(
                status_code=status.HTTP_403_FORBIDDEN, detail=f"missing_permission:{permission}"
            )
        return claims

    return check
