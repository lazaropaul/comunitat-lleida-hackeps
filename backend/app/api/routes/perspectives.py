"""AI texts about a report. See docs/api-ai.md."""

import uuid

from fastapi import APIRouter, Depends

from app.api.deps import SessionDep, get_optional_claims
from app.schemas.perspectives import PerspectivesOut
from app.services import perspectives
from app.services.ai import AIClientDep
from app.services.reports import get_report_or_404

router = APIRouter(prefix="/reports", tags=["ai"])


@router.get(
    "/{report_id}/perspectives",
    response_model=PerspectivesOut,
    responses={404: {"description": "`report_not_found`"}},
    # Public: a token is accepted (and checked) but not needed.
    dependencies=[Depends(get_optional_claims)],
)
async def get_perspectives(
    report_id: uuid.UUID, session: SessionDep, ai_client: AIClientDep
) -> PerspectivesOut:
    """How the report affects each kind of citizen: `neighbour`, `youth`, `shopkeeper`,
    `night_woman` and `elderly`, each with a `score` from -2 to +2 and a Catalan `comment`.

    Written by Claude on the first request and cached until the report's type, title or
    description change. `source` is `rules` when the fixed texts per incident type were
    used instead (no API key, or the call failed); those are upgraded on a later request.
    """
    report = await get_report_or_404(session, report_id)
    result = await perspectives.report_perspectives(session, report, ai_client)
    await session.commit()
    return result
