import asyncio
import uuid
from enum import StrEnum
from typing import Annotated

from fastapi import APIRouter, Depends, File, HTTPException, Query, Response, UploadFile, status
from sqlalchemy import func, select, tuple_
from sqlalchemy.exc import IntegrityError

from app.api.deps import ClaimsDep, CurrentUserDep, OptionalClaimsDep, OptionalUserDep, SessionDep
from app.api.pagination import (
    DEFAULT_LIMIT,
    TIME_ID,
    CursorQuery,
    LimitQuery,
    Page,
    decode_cursor,
    paginate,
)
from app.core.config import get_settings
from app.core.permissions import Permission
from app.core.security import TokenClaims
from app.models import Report, ReportPhoto
from app.models.enums import EventType, IncidentType, ReportCategory, ReportStatus
from app.schemas.report import PhotoOut, ReportCreate, ReportDetail, ReportSummary, ReportUpdate
from app.services.activity import record_report_event
from app.services.points import award_report_created
from app.services.report_status import change_report_status
from app.services.reports import (
    get_report_detail,
    get_report_or_404,
    make_point,
    report_summaries,
    report_summary_select,
)
from app.services.storage import InvalidImageError, PhotoStorage, get_storage, process_photo

router = APIRouter(prefix="/reports", tags=["reports"])

StorageDep = Annotated[PhotoStorage, Depends(get_storage)]

NOT_FOUND = {404: {"description": "`report_not_found`"}}
FORBIDDEN = {403: {"description": "`not_allowed`, or `onboarding_required`"}}


def _is_moderator(claims: TokenClaims | None) -> bool:
    return claims is not None and claims.has_permission(Permission.REPORTS_MODERATE)


class ReportSort(StrEnum):
    RECENT = "recent"
    POPULAR = "popular"


# --- List and create -----------------------------------------------------------------------


@router.get(
    "", response_model=Page[ReportSummary], responses={400: {"description": "`invalid_cursor`"}}
)
async def list_reports(
    session: SessionDep,
    viewer: OptionalUserDep,
    category: Annotated[list[ReportCategory] | None, Query()] = None,
    status_: Annotated[list[ReportStatus] | None, Query(alias="status")] = None,
    incident_type: Annotated[list[IncidentType] | None, Query()] = None,
    neighborhood: Annotated[str | None, Query(max_length=80)] = None,
    sort: ReportSort = ReportSort.RECENT,
    cursor: CursorQuery = None,
    limit: LimitQuery = DEFAULT_LIMIT,
) -> Page[ReportSummary]:
    """All reports, filtered and sorted. Repeat a filter to match several values:
    `?category=bins&category=trees`.

    `popular` sorts by likes, then newest.
    """
    query = report_summary_select(viewer.id if viewer else None).limit(limit + 1)
    if category:
        query = query.where(Report.category.in_([c.value for c in category]))
    if status_:
        query = query.where(Report.status.in_([s.value for s in status_]))
    if incident_type:
        query = query.where(Report.incident_type.in_([t.value for t in incident_type]))
    if neighborhood:
        query = query.where(Report.neighborhood == neighborhood)

    if sort is ReportSort.POPULAR:
        after = decode_cursor(cursor, (int, *TIME_ID))
        query = query.order_by(Report.like_count.desc(), Report.created_at.desc(), Report.id.desc())
        if after:
            query = query.where(
                tuple_(Report.like_count, Report.created_at, Report.id) < tuple_(*after)
            )
        cursor_of = lambda r: (r.like_count, r.created_at, r.id)  # noqa: E731
    else:
        after = decode_cursor(cursor)
        query = query.order_by(Report.created_at.desc(), Report.id.desc())
        if after:
            query = query.where(tuple_(Report.created_at, Report.id) < tuple_(*after))
        cursor_of = lambda r: (r.created_at, r.id)  # noqa: E731

    rows = (await session.execute(query)).all()
    page, next_cursor = paginate(rows, limit, cursor_of)
    return Page(items=await report_summaries(session, page), next_cursor=next_cursor)


@router.post(
    "",
    response_model=ReportDetail,
    status_code=status.HTTP_201_CREATED,
    responses={422: {"description": "Invalid fields, or `location_outside_lleida`"}},
)
async def create_report(
    body: ReportCreate, user: CurrentUserDep, claims: ClaimsDep, session: SessionDep
) -> ReportDetail:
    """Create a report. Add photos afterwards with POST /reports/{id}/photos."""
    fields = body.model_dump(exclude={"latitude", "longitude"}, mode="json")
    report = Report(author_id=user.id, location=make_point(body.latitude, body.longitude), **fields)
    session.add(report)
    await session.flush()  # get report.id for the event
    record_report_event(session, EventType.REPORT_CREATED, actor_id=user.id, report=report)
    await award_report_created(session, report)
    await session.commit()
    return await get_report_detail(
        session, report.id, viewer_id=user.id, is_moderator=_is_moderator(claims)
    )


# --- One report ----------------------------------------------------------------------------


@router.get("/{report_id}", response_model=ReportDetail, responses=NOT_FOUND)
async def get_report(
    report_id: uuid.UUID,
    session: SessionDep,
    viewer: OptionalUserDep,
    claims: OptionalClaimsDep,
) -> ReportDetail:
    return await get_report_detail(
        session,
        report_id,
        viewer_id=viewer.id if viewer else None,
        is_moderator=_is_moderator(claims),
    )


@router.patch("/{report_id}", response_model=ReportDetail, responses=NOT_FOUND | FORBIDDEN)
async def update_report(
    report_id: uuid.UUID,
    body: ReportUpdate,
    user: CurrentUserDep,
    claims: ClaimsDep,
    session: SessionDep,
) -> ReportDetail:
    """The author can change any field. Moderators can change only `status`."""
    report = await get_report_or_404(session, report_id)
    changes = body.model_dump(exclude_unset=True, mode="json")
    is_author = report.author_id == user.id
    is_moderator = _is_moderator(claims)

    if not is_author:
        if not is_moderator:
            raise HTTPException(status.HTTP_403_FORBIDDEN, detail="not_allowed")
        if set(changes) - {"status"}:
            raise HTTPException(
                status.HTTP_403_FORBIDDEN, detail="moderators_can_only_change_status"
            )

    new_status = changes.pop("status", None)
    lat, lng = changes.pop("latitude", None), changes.pop("longitude", None)
    if lat is not None:
        report.location = make_point(lat, lng)
    for name, value in changes.items():
        setattr(report, name, value)

    if new_status is not None:
        await change_report_status(session, report, new_status, actor_id=user.id)
    await session.commit()
    return await get_report_detail(session, report.id, viewer_id=user.id, is_moderator=is_moderator)


@router.delete(
    "/{report_id}", status_code=status.HTTP_204_NO_CONTENT, responses=NOT_FOUND | FORBIDDEN
)
async def delete_report(
    report_id: uuid.UUID,
    user: CurrentUserDep,
    claims: ClaimsDep,
    session: SessionDep,
    storage: StorageDep,
) -> Response:
    """The author or a moderator can delete. Photos, likes and comments go with it."""
    report = await get_report_or_404(session, report_id)
    if report.author_id != user.id and not _is_moderator(claims):
        raise HTTPException(status.HTTP_403_FORBIDDEN, detail="not_allowed")

    photo_urls = []
    if not storage.transactional:
        photo_urls = (
            await session.scalars(select(ReportPhoto.url).where(ReportPhoto.report_id == report.id))
        ).all()
    # In the database, the photos' files go with their rows (trigger, same transaction).
    await session.delete(report)
    await session.commit()
    # Files on disk go only after the database change is safe; a leftover file is harmless.
    for url in photo_urls:
        await storage.delete(url)
    return Response(status_code=status.HTTP_204_NO_CONTENT)


# --- Photos --------------------------------------------------------------------------------


@router.post(
    "/{report_id}/photos",
    response_model=list[PhotoOut],
    status_code=status.HTTP_201_CREATED,
    responses=NOT_FOUND
    | FORBIDDEN
    | {
        413: {"description": "`photo_too_large`"},
        415: {"description": "`unsupported_image` (JPEG, PNG and WebP are accepted)"},
        422: {"description": "`too_many_photos`"},
    },
)
async def upload_photos(
    report_id: uuid.UUID,
    files: Annotated[list[UploadFile], File(description="One or more images")],
    user: CurrentUserDep,
    session: SessionDep,
    storage: StorageDep,
) -> list[PhotoOut]:
    """Add photos to your report (multipart/form-data, field name `files`).

    They're re-encoded as JPEG with metadata removed, and shown in upload order.
    """
    settings = get_settings()
    report = await get_report_or_404(session, report_id)
    if report.author_id != user.id:
        raise HTTPException(status.HTTP_403_FORBIDDEN, detail="not_allowed")

    existing, last_position = (
        await session.execute(
            select(func.count(), func.max(ReportPhoto.position)).where(
                ReportPhoto.report_id == report.id
            )
        )
    ).one()
    if existing + len(files) > settings.max_photos_per_report:
        raise HTTPException(
            status.HTTP_422_UNPROCESSABLE_CONTENT,
            detail=f"too_many_photos (max {settings.max_photos_per_report})",
        )

    # Check and process everything before storing anything.
    processed: list[bytes] = []
    for upload in files:
        data = await upload.read(settings.max_photo_bytes + 1)
        if len(data) > settings.max_photo_bytes:
            raise HTTPException(status.HTTP_413_CONTENT_TOO_LARGE, detail="photo_too_large")
        try:
            processed.append(
                await asyncio.to_thread(process_photo, data, settings.photo_max_side_px)
            )
        except InvalidImageError as exc:
            raise HTTPException(
                status.HTTP_415_UNSUPPORTED_MEDIA_TYPE, detail="unsupported_image"
            ) from exc

    saved_urls: list[str] = []
    try:
        start = 0 if last_position is None else last_position + 1
        photos = []
        for offset, data in enumerate(processed):
            url = await storage.save(data, folder=f"reports/{report.id}")
            saved_urls.append(url)
            photo = ReportPhoto(report_id=report.id, url=url, position=start + offset)
            session.add(photo)
            photos.append(photo)
        # Database storage: the files and their photo rows are committed together.
        await session.commit()
    except BaseException as exc:
        await session.rollback()
        # The rollback already undid files saved in the database; files on disk stay.
        if not storage.transactional:
            for url in saved_urls:
                await storage.delete(url)
        if isinstance(exc, IntegrityError):
            # Two uploads to the same report at the same moment took the same position.
            raise HTTPException(status.HTTP_409_CONFLICT, detail="upload_conflict_retry") from exc
        raise

    return [PhotoOut.model_validate(p) for p in photos]


@router.delete(
    "/{report_id}/photos/{photo_id}",
    status_code=status.HTTP_204_NO_CONTENT,
    responses={404: {"description": "`photo_not_found`"}} | FORBIDDEN,
)
async def delete_photo(
    report_id: uuid.UUID,
    photo_id: uuid.UUID,
    user: CurrentUserDep,
    claims: ClaimsDep,
    session: SessionDep,
    storage: StorageDep,
) -> Response:
    """The author or a moderator can remove a photo."""
    report = await get_report_or_404(session, report_id)
    photo = await session.get(ReportPhoto, photo_id)
    if photo is None or photo.report_id != report.id:
        raise HTTPException(status.HTTP_404_NOT_FOUND, detail="photo_not_found")
    if report.author_id != user.id and not _is_moderator(claims):
        raise HTTPException(status.HTTP_403_FORBIDDEN, detail="not_allowed")

    url = photo.url
    # In the database, the file goes with the row (trigger, same transaction).
    await session.delete(photo)
    await session.commit()
    if not storage.transactional:
        await storage.delete(url)
    return Response(status_code=status.HTTP_204_NO_CONTENT)
