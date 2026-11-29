"""Containers added by citizens, shown on everyone's map. See docs/api-pois.md."""

from typing import Annotated

from fastapi import APIRouter, Query, status

from app.api.deps import ClaimsDep, CurrentUserDep, OptionalClaimsDep, SessionDep
from app.api.routes.geo import MAX_PINS, parse_bbox
from app.core.permissions import Permission
from app.schemas.poi import PoiIn, PoiMapResponse, PoiOut
from app.services import pois

router = APIRouter(prefix="/pois", tags=["pois"])

PROFILE = {403: {"description": "`onboarding_required`"}}


@router.get("", response_model=PoiMapResponse, responses={422: {"description": "`invalid_bbox`"}})
async def list_pois(
    session: SessionDep,
    _claims: OptionalClaimsDep,  # optional, but a bad token is still a 401
    bbox: Annotated[
        str,
        Query(
            description="The visible map area: minLng,minLat,maxLng,maxLat",
            examples=["0.58,41.59,0.66,41.64"],
        ),
    ],
    limit: Annotated[int, Query(ge=1, le=MAX_PINS)] = 500,
) -> PoiMapResponse:
    """Containers citizens added in the visible part of the map, newest first.

    Each item is what the app's `Poi.fromJson` reads, plus `author` and `created_at`.
    """
    items, truncated = await pois.pois_in_bbox(session, parse_bbox(bbox), limit)
    return PoiMapResponse(items=items, truncated=truncated)


@router.post(
    "",
    response_model=PoiOut,
    status_code=status.HTTP_201_CREATED,
    responses=PROFILE
    | {
        409: {"description": "`poi_exists`"},
        422: {"description": "Invalid fields, `location_outside_lleida` or `too_many_tags`"},
        429: {"description": "`daily_limit_reached`"},
    },
)
async def create_poi(body: PoiIn, user: CurrentUserDep, session: SessionDep) -> PoiOut:
    """Add a container that OpenStreetMap lacks, with the id the app made.

    `tags.source` is always saved as `"user"`. At most 20 per person per day
    (Europe/Madrid).
    """
    poi = await pois.create_poi(session, user.id, body)
    await session.commit()
    return poi


@router.delete(
    "/{poi_id}",
    status_code=status.HTTP_204_NO_CONTENT,
    responses={
        403: {"description": "`not_allowed` or `onboarding_required`"},
        404: {"description": "`poi_not_found`"},
    },
)
async def delete_poi(
    poi_id: str, user: CurrentUserDep, claims: ClaimsDep, session: SessionDep
) -> None:
    """Its author, or staff with `reports:moderate`."""
    await pois.delete_poi(
        session,
        poi_id,
        user.id,
        is_moderator=claims.has_permission(Permission.REPORTS_MODERATE),
    )
    await session.commit()
