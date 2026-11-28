"""Checking Auth0 access tokens. See docs/auth-flow.md for the whole flow."""

import asyncio
from dataclasses import dataclass, field
from typing import Any, Protocol

import jwt
from jwt import PyJWKClient, PyJWKClientConnectionError, PyJWKClientError

from app.core.config import Settings

ALGORITHMS = ["RS256"]  # never accept HS256 or "none"
CLOCK_LEEWAY_SECONDS = 30
JWKS_CACHE_SECONDS = 6 * 60 * 60


class InvalidTokenError(Exception):
    """The token is missing, malformed, expired, or not made for this API. Becomes a 401."""


class AuthUnavailableError(Exception):
    """Auth0's public keys can't be fetched, so no token can be checked. Becomes a 503."""


@dataclass(frozen=True)
class TokenClaims:
    sub: str
    permissions: frozenset[str] = field(default_factory=frozenset)
    raw: dict[str, Any] = field(default_factory=dict, repr=False, compare=False)

    def has_permission(self, permission: str) -> bool:
        return permission in self.permissions


class SigningKeySource(Protocol):
    """Anything that returns the public key for a token. Tests use a fake one."""

    def get_signing_key_from_jwt(self, token: str) -> Any: ...


class Auth0TokenVerifier:
    def __init__(
        self,
        *,
        issuer: str,
        audience: str,
        key_source: SigningKeySource,
    ) -> None:
        self.issuer = issuer
        self.audience = audience
        self.key_source = key_source

    @classmethod
    def from_settings(cls, settings: Settings) -> "Auth0TokenVerifier":
        return cls(
            issuer=settings.auth0_issuer,
            audience=settings.auth0_audience,
            # Caches the keys. A token with an unknown `kid` makes it fetch them again,
            # which handles Auth0 key rotation.
            key_source=PyJWKClient(
                settings.auth0_jwks_url, cache_keys=True, lifespan=JWKS_CACHE_SECONDS
            ),
        )

    async def verify(self, token: str) -> TokenClaims:
        try:
            # May do network I/O on a cache miss, and PyJWKClient is blocking: use a thread.
            signing_key = await asyncio.to_thread(self.key_source.get_signing_key_from_jwt, token)
        except PyJWKClientConnectionError as exc:
            raise AuthUnavailableError("could not fetch Auth0 signing keys") from exc
        except (PyJWKClientError, jwt.DecodeError) as exc:
            raise InvalidTokenError("unknown signing key or malformed token") from exc

        try:
            payload = jwt.decode(
                token,
                signing_key.key,
                algorithms=ALGORITHMS,
                audience=self.audience,
                issuer=self.issuer,
                leeway=CLOCK_LEEWAY_SECONDS,
                options={"require": ["exp", "iat", "iss", "aud", "sub"]},
            )
        except jwt.PyJWTError as exc:
            raise InvalidTokenError(str(exc)) from exc

        sub = payload.get("sub")
        if not isinstance(sub, str) or not sub:
            raise InvalidTokenError("token has no subject")

        # Auth0 puts RBAC permissions in a `permissions` list when "Add Permissions in the
        # Access Token" is on. Fall back to the space-separated `scope` string.
        permissions = payload.get("permissions")
        if not isinstance(permissions, list):
            permissions = str(payload.get("scope", "")).split()

        return TokenClaims(
            sub=sub,
            permissions=frozenset(p for p in permissions if isinstance(p, str)),
            raw=payload,
        )
