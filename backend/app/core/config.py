from functools import lru_cache
from pathlib import Path

from pydantic import Field, field_validator
from pydantic_settings import BaseSettings, SettingsConfigDict
from sqlalchemy.engine import make_url


class Settings(BaseSettings):
    """App settings, read from environment variables or a `.env` file."""

    # backend/.env, found the same way whatever directory you run from.
    model_config = SettingsConfigDict(
        env_file=Path(__file__).resolve().parents[2] / ".env",
        env_file_encoding="utf-8",
        extra="ignore",
    )

    app_name: str = "Comunitat Lleida API"
    environment: str = "development"
    debug: bool = False

    # Tiger Data connection string. The plain `postgres://...?sslmode=require` form
    # copied from the Tiger console is accepted and converted for asyncpg.
    database_url: str

    # Auth0. Both values are public; the backend needs no Auth0 secret.
    auth0_domain: str = Field(min_length=1, examples=["your-tenant.eu.auth0.com"])
    auth0_audience: str = Field(min_length=1, examples=["https://api.comunitat-lleida"])

    # Comma-separated list of allowed CORS origins ("*" while developing).
    cors_origins: str = "*"

    @field_validator("database_url")
    @classmethod
    def normalize_database_url(cls, value: str) -> str:
        if "<" in value:
            raise ValueError(
                "DATABASE_URL still contains a placeholder such as <password> or <port>. "
                "Paste the real connection string from the Tiger console into backend/.env."
            )
        url = make_url(value)
        if url.drivername in ("postgres", "postgresql", "postgresql+psycopg2"):
            url = url.set(drivername="postgresql+asyncpg")
        # asyncpg doesn't understand libpq's `sslmode`; it takes `ssl` instead.
        query = dict(url.query)
        if "sslmode" in query:
            query["ssl"] = query.pop("sslmode")
            url = url.set(query=query)
        return url.render_as_string(hide_password=False)

    @field_validator("auth0_domain")
    @classmethod
    def normalize_auth0_domain(cls, value: str) -> str:
        # Accept "https://tenant.eu.auth0.com/" as well as "tenant.eu.auth0.com".
        return value.removeprefix("https://").removeprefix("http://").rstrip("/")

    @property
    def auth0_issuer(self) -> str:
        return f"https://{self.auth0_domain}/"

    @property
    def auth0_jwks_url(self) -> str:
        return f"https://{self.auth0_domain}/.well-known/jwks.json"

    @property
    def cors_origin_list(self) -> list[str]:
        return [origin.strip() for origin in self.cors_origins.split(",") if origin.strip()]


@lru_cache
def get_settings() -> Settings:
    return Settings()
