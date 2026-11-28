from typing import Annotated

from fastapi import APIRouter, Depends, Response, status
from pydantic import BaseModel
from sqlalchemy import text
from sqlalchemy.ext.asyncio import AsyncSession

from app.db.session import get_session

router = APIRouter(tags=["health"])

REQUIRED_EXTENSIONS = ("postgis", "timescaledb")


class HealthResponse(BaseModel):
    status: str
    database: str
    extensions: dict[str, bool] = {}


@router.get("/health", response_model=HealthResponse)
async def health(
    response: Response,
    session: Annotated[AsyncSession, Depends(get_session)],
) -> HealthResponse:
    """Check that the API is up and can reach Tiger Data, and which extensions are enabled."""
    try:
        result = await session.execute(
            text("SELECT extname FROM pg_extension WHERE extname = ANY(:names)"),
            {"names": list(REQUIRED_EXTENSIONS)},
        )
        installed = set(result.scalars().all())
    except Exception:
        response.status_code = status.HTTP_503_SERVICE_UNAVAILABLE
        return HealthResponse(status="degraded", database="unreachable")

    return HealthResponse(
        status="ok",
        database="ok",
        extensions={name: name in installed for name in REQUIRED_EXTENSIONS},
    )
