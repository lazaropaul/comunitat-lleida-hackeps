"""Step 8: map and "near me", with PostGIS.

These paths sit under /reports. This router is included BEFORE the reports router,
otherwise /reports/{report_id} would catch "map" and "nearby" and fail with 422.
"""

from typing import Annotated

from fastapi import APIRouter, HTTPException, Query, status
from geoalchemy2 import Geography
from sqlalchemy import cast, func

from app.api.deps import OptionalUserDep, SessionDep
from app.api.pagination import MAX_LIMIT
from app.models import Report
from app.models.enums import IncidentType, ReportCategory, ReportStatus
from app.schemas.report import MapPin, MapResponse, NearbyReport
from app.services.official_updates import attach_updates
from app.services.reports import geog_point, report_summary_select, to_report_summary

router = APIRouter(prefix="/reports", tags=["map"])

MAX_PINS = 1000
MAX_BBOX_DEGREES = 1.0  # roughly 110 km: much more than the whole municipality

CategoryFilter = Annotated[list[ReportCategory] | None, Query()]
StatusFilter = Annotated[list[ReportStatus] | None, Query(alias="status")]
TypeFilter = Annotated[list[IncidentType] | None, Query()]
NeighborhoodFilter = Annotated[str | None, Query(max_length=80)]


def _parse_bbox(bbox: str) -> tuple[float, float, float, float]:
    try:
        min_lng, min_lat, max_lng, max_lat = (float(v) for v in bbox.split(","))
    except ValueError:
        raise HTTPException(
            status.HTTP_422_UNPROCESSABLE_CONTENT,
            detail="bbox must be minLng,minLat,maxLng,maxLat",
        ) from None
    valid = (
        -180 <= min_lng < max_lng <= 180
        and -90 <= min_lat < max_lat <= 90
        and max_lng - min_lng <= MAX_BBOX_DEGREES
        and max_lat - min_lat <= MAX_BBOX_DEGREES
    )
    if not valid:
        raise HTTPException(status.HTTP_422_UNPROCESSABLE_CONTENT, detail="invalid_bbox")
    return min_lng, min_lat, max_lng, max_lat


def _filters(query, category, status_, incident_type=None, neighborhood=None):
    if category:
        query = query.where(Report.category.in_([c.value for c in category]))
    if status_:
        query = query.where(Report.status.in_([s.value for s in status_]))
    if incident_type:
        query = query.where(Report.incident_type.in_([t.value for t in incident_type]))
    if neighborhood:
        query = query.where(Report.neighborhood == neighborhood)
    return query


@router.get("/map", response_model=MapResponse, responses={422: {"description": "`invalid_bbox`"}})
async def map_pins(
    session: SessionDep,
    viewer: OptionalUserDep,
    bbox: Annotated[
        str,
        Query(
            description="The visible map area: minLng,minLat,maxLng,maxLat",
            examples=["0.58,41.59,0.66,41.64"],
        ),
    ],
    category: CategoryFilter = None,
    status_: StatusFilter = None,
    incident_type: TypeFilter = None,
    neighborhood: NeighborhoodFilter = None,
    limit: Annotated[int, Query(ge=1, le=MAX_PINS)] = 500,
) -> MapResponse:
    """Reports in the visible part of the map, newest first, in one request.

    Each pin has everything the app shows on the map and in the card (type, status,
    votes, your vote, cover photo, description), so no extra request per marker is
    needed. Uses the GIST index.
    """
    min_lng, min_lat, max_lng, max_lat = _parse_bbox(bbox)
    envelope = cast(func.ST_MakeEnvelope(min_lng, min_lat, max_lng, max_lat, 4326), Geography)
    query = (
        report_summary_select(viewer.id if viewer else None)
        .add_columns(Report.description)
        .where(func.ST_Intersects(Report.location, envelope))
        .order_by(Report.created_at.desc(), Report.id.desc())
        .limit(limit + 1)
    )
    query = _filters(query, category, status_, incident_type, neighborhood)
    rows = (await session.execute(query)).all()
    pins = [
        MapPin(**to_report_summary(r).model_dump(), description=r.description) for r in rows[:limit]
    ]
    return MapResponse(pins=await attach_updates(session, pins), truncated=len(rows) > limit)


@router.get("/nearby", response_model=list[NearbyReport])
async def nearby(
    session: SessionDep,
    viewer: OptionalUserDep,
    lat: Annotated[float, Query(ge=-90, le=90, examples=[41.6146])],
    lng: Annotated[float, Query(ge=-180, le=180, examples=[0.6237])],
    radius_m: Annotated[int, Query(ge=10, le=5000, description="Search radius in meters")] = 500,
    category: CategoryFilter = None,
    status_: StatusFilter = None,
    limit: Annotated[int, Query(ge=1, le=MAX_LIMIT)] = 20,
) -> list[NearbyReport]:
    """Reports within `radius_m` of a point, closest first.

    Also useful before creating a report: "Is this the same problem as one of these?"
    (call it with the new report's location and category).
    """
    here = geog_point(lat, lng)
    distance = func.ST_Distance(Report.location, here)
    query = (
        report_summary_select(viewer.id if viewer else None)
        .add_columns(distance.label("distance_m"))
        .where(func.ST_DWithin(Report.location, here, radius_m))
        .order_by(distance, Report.id)
        .limit(limit)
    )
    rows = (await session.execute(_filters(query, category, status_))).all()
    return await attach_updates(
        session,
        [
            NearbyReport(**to_report_summary(r).model_dump(), distance_m=round(r.distance_m, 1))
            for r in rows
        ],
    )
