import logging
from functools import lru_cache
from pathlib import Path
from typing import Literal

from pydantic import Field, field_validator, model_validator
from pydantic_settings import BaseSettings, SettingsConfigDict
from sqlalchemy.engine import make_url

BACKEND_DIR = Path(__file__).resolve().parents[2]

logger = logging.getLogger(__name__)

# Only for development: anyone with the source code can sign QR codes with it.
DEV_QR_SECRET = "dev-only-qr-secret-change-me"


class Settings(BaseSettings):
    """App settings, read from environment variables or a `.env` file."""

    # backend/.env, found the same way whatever directory you run from.
    model_config = SettingsConfigDict(
        env_file=BACKEND_DIR / ".env",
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

    # Photo uploads, served at /media/... Where the bytes live:
    #   "database": the media_files table (default), so they survive replacing the server;
    #   "local":    files under media_dir, which then needs a persistent volume.
    media_storage: Literal["database", "local"] = "database"
    media_dir: Path = BACKEND_DIR / "media"
    max_photo_bytes: int = 10 * 1024 * 1024
    max_photos_per_report: int = 6
    photo_max_side_px: int = 1600

    # Reports must be inside this box: the municipality of Lleida, including Raimat and
    # Sucs, with a margin.
    city_min_lat: float = 41.54
    city_max_lat: float = 41.74
    city_min_lng: float = 0.40
    city_max_lng: float = 0.72

    # Comma-separated list of allowed CORS origins ("*" while developing).
    cors_origins: str = "*"

    # Signs the QR codes of bus stops and shops (HMAC-SHA256). Changing it invalidates
    # every printed code. Required in production.
    qr_secret: str = DEV_QR_SECRET

    # Claude API key for the AI texts (report perspectives, the wrap's archetype).
    # Optional: without it the API is never called and the rule-based texts are used.
    anthropic_api_key: str | None = Field(default=None, repr=False)

    # Google Gemini, for speech to text: the app's dictated incident descriptions.
    # Optional: without a key POST /transcriptions answers 503 and the app hides the mic.
    gemini_api_key: str | None = Field(default=None, repr=False)
    # Gemini's speech-to-text model (Interactions API). It must be a transcription model.
    gemini_model: str = "gemini-3.5-transcribe"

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

    @field_validator("anthropic_api_key", "gemini_api_key")
    @classmethod
    def empty_key_is_none(cls, value: str | None) -> str | None:
        # An empty key (ANTHROPIC_API_KEY=, GEMINI_API_KEY=) means "not configured".
        value = (value or "").strip()
        return value or None

    @field_validator("media_storage", mode="before")
    @classmethod
    def normalize_media_storage(cls, value: object) -> object:
        # MEDIA_STORAGE=" Database " is fine; any other name is an error at startup.
        return value.strip().lower() if isinstance(value, str) else value

    @field_validator("auth0_domain")
    @classmethod
    def normalize_auth0_domain(cls, value: str) -> str:
        # Accept "https://tenant.eu.auth0.com/" as well as "tenant.eu.auth0.com".
        return value.removeprefix("https://").removeprefix("http://").rstrip("/")

    @model_validator(mode="after")
    def check_qr_secret(self) -> "Settings":
        if self.qr_secret in ("", DEV_QR_SECRET):
            if self.environment == "production":
                raise ValueError(
                    "QR_SECRET is required when ENVIRONMENT=production. Generate one with "
                    "`python -c 'import secrets; print(secrets.token_hex(32))'`."
                )
            logger.warning("QR_SECRET is not set: using the development default.")
            self.qr_secret = DEV_QR_SECRET
        return self

    @property
    def auth0_issuer(self) -> str:
        return f"https://{self.auth0_domain}/"

    @property
    def auth0_jwks_url(self) -> str:
        return f"https://{self.auth0_domain}/.well-known/jwks.json"

    def is_inside_city(self, lat: float, lng: float) -> bool:
        return (
            self.city_min_lat <= lat <= self.city_max_lat
            and self.city_min_lng <= lng <= self.city_max_lng
        )

    @property
    def cors_origin_list(self) -> list[str]:
        return [origin.strip() for origin in self.cors_origins.split(",") if origin.strip()]


@lru_cache
def get_settings() -> Settings:
    return Settings()
