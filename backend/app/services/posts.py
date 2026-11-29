"""The app's feed: reports and share posts mixed, newest first.

One UNION ALL query finds the page's (type, id, created_at), newest first, with the same
(created_at, id) keyset cursor as every other list. Then the page is filled with one
query for its reports, one for their official updates and one for its shares: four
queries per page, however many items it has.
"""

import uuid

from sqlalchemy import ColumnElement, String, literal, select, tuple_, union_all
from sqlalchemy.ext.asyncio import AsyncSession

from app.api.pagination import Cursor, paginate
from app.models import Report, Share
from app.schemas.posts import PostItem, ReportPost, SharePost
from app.services.reports import report_summaries, report_summary_select
from app.services.shares import share_select, to_share_out

REPORT, SHARE = "report", "share"


async def list_posts(
    session: AsyncSession,
    *,
    viewer_id: uuid.UUID | None,
    reports_where: list[ColumnElement[bool]],
    shares_where: list[ColumnElement[bool]],
    cursor: Cursor | None,
    limit: int,
) -> tuple[list[PostItem], str | None]:
    """`reports_where` filters reports, `shares_where` filters shares (empty = all)."""
    reports = select(literal(REPORT, String).label("type"), Report.id, Report.created_at).where(
        *reports_where
    )
    shares = select(literal(SHARE, String).label("type"), Share.id, Share.created_at).where(
        *shares_where
    )
    if cursor:
        # In each branch, so each one can use its (created_at, id) index.
        reports = reports.where(tuple_(Report.created_at, Report.id) < tuple_(*cursor))
        shares = shares.where(tuple_(Share.created_at, Share.id) < tuple_(*cursor))
    posts = union_all(reports, shares).subquery()
    query = (
        select(posts.c.type, posts.c.id, posts.c.created_at)
        .order_by(posts.c.created_at.desc(), posts.c.id.desc())
        .limit(limit + 1)
    )
    keys, next_cursor = paginate(
        (await session.execute(query)).all(), limit, lambda r: (r.created_at, r.id)
    )

    report_ids = [k.id for k in keys if k.type == REPORT]
    share_ids = [k.id for k in keys if k.type == SHARE]
    found: dict[tuple[str, uuid.UUID], PostItem] = {}
    if report_ids:
        rows = await session.execute(
            report_summary_select(viewer_id).where(Report.id.in_(report_ids))
        )
        for summary in await report_summaries(session, rows.all()):
            found[REPORT, summary.id] = ReportPost(type=REPORT, report=summary)
    if share_ids:
        rows = await session.execute(share_select(viewer_id).where(Share.id.in_(share_ids)))
        for row in rows.all():
            found[SHARE, row.id] = SharePost(type=SHARE, share=to_share_out(row))

    # Something deleted between the two queries is simply left out.
    items = [found[k.type, k.id] for k in keys if (k.type, k.id) in found]
    return items, next_cursor
