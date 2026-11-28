from functools import lru_cache

from pydantic import field_validator
from pydantic_settings import BaseSettings, SettingsConfigDict
from sqlalchemy.engine import make_url


class Settings(BaseSettings):
    """App settings, read from environment variables or a `.env` file."""

    model_config = SettingsConfigDict(env_file=".env", env_file_encoding="utf-8", extra="ignore")

    app_name: str = "Comunitat Lleida API"
    environment: str = "development"
    debug: bool = False

    # Tiger Data connection string. The plain `postgres://...?sslmode=require` form
    # copied from the Tiger console is accepted and converted for asyncpg.
    database_url: str

    # Auth0 (used from step 3)
    auth0_domain: str = ""
    auth0_audience: str = ""

    # Comma-separated list of allowed CORS origins ("*" while developing).
    cors_origins: str = "*"

    @field_validator("database_url")
    @classmethod
    def normalize_database_url(cls, value: str) -> str:
        url = make_url(value)
        if url.drivername in ("postgres", "postgresql", "postgresql+psycopg2"):
            url = url.set(drivername="postgresql+asyncpg")
        # asyncpg doesn't understand libpq's `sslmode`; it takes `ssl` instead.
        query = dict(url.query)
        if "sslmode" in query:
            query["ssl"] = query.pop("sslmode")
            url = url.set(query=query)
        return url.render_as_string(hide_password=False)

    @property
    def cors_origin_list(self) -> list[str]:
        return [origin.strip() for origin in self.cors_origins.split(",") if origin.strip()]


@lru_cache
def get_settings() -> Settings:
    return Settings()
