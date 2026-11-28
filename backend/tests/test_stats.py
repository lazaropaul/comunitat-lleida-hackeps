"""Step 9: statistics from the activity_daily continuous aggregate. Real database.

Events created in a test happen "today", after the aggregate's last materialized bucket.
Real-time aggregation reads them from the raw hypertable, inside the test's own
transaction, so they count straight away and disappear on rollback.

The database may hold demo data, so tests compare before and after, or use a unique
neighbourhood name.
"""

import uuid
from datetime import timedelta

import pytest
from sqlalchemy import func, select

from app.models import ActivityEvent
from tests.conftest import MODERATOR
from tests.factories import PAERIA


@pytest.fixture
def hood() -> str:
    return f"Barri de prova {uuid.uuid4().hex[:8]}"


async def make_activity(client, as_user, author, fan, neighborhood, category="graffiti"):
    """Create, like, comment on and resolve one report through the API."""
    body = {
        "title": "Pintada a la façana",
        "category": category,
        "latitude": PAERIA[0],
        "longitude": PAERIA[1],
        "neighborhood": neighborhood,
    }
    report_id = (await client.post("/reports", headers=as_user(author), json=body)).json()["id"]
    await client.post(f"/reports/{report_id}/like", headers=as_user(fan))
    await client.post(f"/reports/{report_id}/comments", headers=as_user(fan), json={"body": "Sí!"})
    await client.patch(
        f"/reports/{report_id}", headers=as_user(fan, MODERATOR), json={"status": "resolved"}
    )
    return report_id


async def test_summary_counts_new_activity(client, anna, bernat, as_user, hood):
    before = (await client.get("/stats/summary")).json()
    await make_activity(client, as_user, anna, bernat, hood)
    after = (await client.get("/stats/summary")).json()

    for key in (
        "reports_total",
        "resolved",
        "created_last_7d",
        "resolved_last_7d",
        "likes_last_7d",
    ):
        assert after[key] - before[key] == 1, key
    assert after["open"] == before["open"]  # created and resolved
    assert 0 <= after["resolved_pct"] <= 100


async def test_timeline_daily_with_gaps_filled(client, anna, bernat, as_user, hood):
    await make_activity(client, as_user, anna, bernat, hood)
    r = await client.get("/stats/timeline", params={"days": 5, "neighborhood": hood})
    assert r.status_code == 200, r.text
    points = r.json()["points"]
    assert len(points) == 5  # one per day, even the empty ones
    *earlier, today = points
    assert all(
        (p["reports_created"], p["reports_resolved"], p["likes"], p["comments"]) == (0, 0, 0, 0)
        for p in earlier
    )
    assert (today["reports_created"], today["reports_resolved"], today["likes"]) == (1, 1, 1)
    assert today["comments"] == 1
    starts = [p["start"] for p in points]
    assert starts == sorted(starts)


async def test_timeline_weekly(client, anna, bernat, as_user, hood):
    await make_activity(client, as_user, anna, bernat, hood)
    await make_activity(client, as_user, anna, bernat, hood)
    points = (
        await client.get(
            "/stats/timeline", params={"days": 28, "bucket": "week", "neighborhood": hood}
        )
    ).json()["points"]
    assert 4 <= len(points) <= 5
    assert sum(p["reports_created"] for p in points) == 2
    assert points[-1]["reports_created"] == 2


async def test_timeline_category_filter(client, anna, bernat, as_user, hood):
    await make_activity(client, as_user, anna, bernat, hood, category="trees")
    params = {"days": 1, "neighborhood": hood}
    trees = (await client.get("/stats/timeline", params=params | {"category": "trees"})).json()
    bins = (await client.get("/stats/timeline", params=params | {"category": "bins"})).json()
    assert trees["points"][-1]["reports_created"] == 1
    assert bins["points"][-1]["reports_created"] == 0


async def test_categories_lists_all_and_counts(client, anna, bernat, as_user, hood):
    def by_cat(rows):
        return {r["category"]: r for r in rows}

    before = by_cat((await client.get("/stats/categories", params={"days": 7})).json())
    await make_activity(client, as_user, anna, bernat, hood, category="noise")
    # One more open report in the same category.
    await client.post(
        "/reports",
        headers=as_user(anna),
        json={
            "title": "Soroll de nit",
            "category": "noise",
            "latitude": PAERIA[0],
            "longitude": PAERIA[1],
            "neighborhood": hood,
        },
    )
    after = by_cat((await client.get("/stats/categories", params={"days": 7})).json())

    assert len(after) == 9  # every category, even with no reports
    assert after["noise"]["reports_created"] - before["noise"]["reports_created"] == 2
    assert after["noise"]["reports_resolved"] - before["noise"]["reports_resolved"] == 1
    assert after["noise"]["open_now"] - before["noise"]["open_now"] == 1
    assert after["noise"]["likes"] - before["noise"]["likes"] == 1


async def test_neighborhoods(client, anna, bernat, as_user, hood):
    await make_activity(client, as_user, anna, bernat, hood)
    rows = (await client.get("/stats/neighborhoods")).json()
    mine = next(r for r in rows if r["neighborhood"] == hood)
    assert mine == {
        "neighborhood": hood,
        "open_now": 0,
        "reports_created": 1,
        "reports_resolved": 1,
        "likes": 1,
    }


async def test_resolution_times(client, db_session, hood):
    """Median and average from real event timestamps (48 h, 24 h and 96 h)."""
    now = await db_session.scalar(select(func.now()))
    for hours in (24, 48, 96):
        report_id = uuid.uuid4()
        common = {"report_id": report_id, "category": "potholes", "neighborhood": hood}
        db_session.add(
            ActivityEvent(
                event_type="report_created",
                occurred_at=now - timedelta(hours=hours),
                status="open",
                **common,
            )
        )
        db_session.add(
            ActivityEvent(event_type="status_changed", occurred_at=now, status="resolved", **common)
        )
    await db_session.flush()

    rows = (await client.get("/stats/resolution", params={"neighborhood": hood})).json()
    assert rows == [
        {"category": "potholes", "resolved_count": 3, "median_hours": 48.0, "avg_hours": 56.0}
    ]


async def test_resolution_ignores_reports_never_resolved(client, db_session, hood):
    db_session.add(
        ActivityEvent(
            event_type="report_created",
            report_id=uuid.uuid4(),
            category="bins",
            neighborhood=hood,
            status="open",
        )
    )
    await db_session.flush()
    assert (await client.get("/stats/resolution", params={"neighborhood": hood})).json() == []


@pytest.mark.parametrize(
    "url",
    [
        "/stats/timeline?days=0",
        "/stats/timeline?days=400",
        "/stats/timeline?bucket=year",
        "/stats/categories?days=-1",
        "/stats/timeline?category=aliens",
    ],
)
async def test_invalid_params(client, url):
    assert (await client.get(url)).status_code == 422
