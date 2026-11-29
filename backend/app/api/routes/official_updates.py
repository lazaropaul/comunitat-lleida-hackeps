"""City hall's official updates on a report: "we're on it", "fixed".

Posting one moves the report to the update's stage, through change_report_status like
every other status change, so the status_changed event (and anything else hooked there)
always happens.
"""

import uuid

from fastapi import APIRouter, HTTPException, status

from app.api.deps import ClaimsDep, CurrentUserDep, SessionDep
from app.core.permissions import Permission
from app.models import OfficialUpdate
from app.schemas.posts import Items
from app.schemas.report import AuthorSummary, OfficialUpdateCreate, OfficialUpdateOut
from app.services.official_updates import list_updates
from app.services.report_status import change_report_status
from app.services.reports import get_report_or_404

router = APIRouter(prefix="/reports", tags=["official updates"])

NOT_FOUND = {404: {"description": "`report_not_found`"}}


@router.post(
    "/{report_id}/updates",
    response_model=OfficialUpdateOut,
    status_code=status.HTTP_201_CREATED,
    responses=NOT_FOUND | {403: {"description": "`not_allowed` (staff only)"}},
)
async def post_official_update(
    report_id: uuid.UUID,
    body: OfficialUpdateCreate,
    user: CurrentUserDep,
    claims: ClaimsDep,
    session: SessionDep,
) -> OfficialUpdateOut:
    """Staff only (`reports:moderate`). Sets the report's status to `stage`.

    The same stage as the current status is fine: it adds a message without a change.
    """
    report = await get_report_or_404(session, report_id)
    if not claims.has_permission(Permission.REPORTS_MODERATE):
        raise HTTPException(status.HTTP_403_FORBIDDEN, detail="not_allowed")

    await change_report_status(session, report, body.stage, actor_id=user.id)
    update = OfficialUpdate(
        report_id=report.id, author_id=user.id, stage=body.stage.value, message=body.message
    )
    session.add(update)
    await session.commit()
    await session.refresh(update)
    return OfficialUpdateOut(
        id=update.id,
        stage=update.stage,
        message=update.message,
        created_at=update.created_at,
        author=AuthorSummary.model_validate(user, from_attributes=True),
    )


@router.get("/{report_id}/updates", response_model=Items[OfficialUpdateOut], responses=NOT_FOUND)
async def get_official_updates(
    report_id: uuid.UUID, session: SessionDep
) -> Items[OfficialUpdateOut]:
    """Oldest first. Not paginated: a report gets a handful at most.

    The same list comes in every report's `updates`; this is for refreshing just it.
    """
    report = await get_report_or_404(session, report_id)
    return Items(items=await list_updates(session, report.id))
