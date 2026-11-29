"""Weekly stats and the monthly wrap."""

from datetime import UTC, datetime, timedelta

import pytest

from app.models import Like
from app.models.enums import CivicActionType as A
from app.schemas.points import ActivityStats
from app.services.wrap import archetype_for
from tests.factories import BASE_TIME, make_report, make_user

# Every key the app's MonthlyWrap.fromJson reads (lleida_map/.../monthly_wrap.dart).
WRAP_KEYS = {
    "month",
    "stats",
    "points",
    "kudos_received",
    "longest_streak",
    "top_category",
    "favourite_stop",
    "neighborhood",
    "top_percent",
    "archetype",
    "archetype_description",
}
STATS_KEYS = {"bus_trips", "recycled_kg", "reports", "resolved_reports"}

# A month entirely in the frozen future, so no demo data is in it.
MONTH = "2099-03"
IN_MONTH = datetime(2099, 3, 10, 12, tzinfo=UTC)


def minutes_from_base(moment: datetime) -> int:
    """make_report's `minutes` for a report created at `moment`."""
    return int((moment - BASE_TIME).total_seconds() // 60)


async def test_weekly_stats(client, anna, as_user, now, add_action):
    for days in (0, 2, 6):
        await add_action(anna, now - timedelta(days=days), A.RECYCLE)
    await add_action(anna, now - timedelta(hours=1), A.PUBLIC_TRANSPORT)
    await add_action(anna, now - timedelta(days=3), A.PUBLIC_TRANSPORT)
    await add_action(anna, now - timedelta(days=1), A.REPORT)
    await add_action(anna, now - timedelta(days=1), A.REPORT_RESOLVED)
    await add_action(anna, now - timedelta(days=1), A.WALK)
    # Before the 7 days.
    await add_action(anna, now - timedelta(days=8), A.RECYCLE)
    await add_action(anna, now - timedelta(days=9), A.REPORT)

    r = await client.get("/me/stats/weekly", headers=as_user(anna))
    assert r.status_code == 200
    assert r.json() == {"bus_trips": 2, "recycled_kg": 3.6, "reports": 1, "resolved_reports": 1}
    assert (await client.get("/me/stats/weekly")).status_code == 401


async def test_weekly_stats_count_real_reports(client, anna, as_user, now):
    from tests.test_app_incidents import APP_INCIDENT

    await client.post("/reports", headers=as_user(anna), json=APP_INCIDENT)
    stats = (await client.get("/me/stats/weekly", headers=as_user(anna))).json()
    assert (stats["reports"], stats["recycled_kg"]) == (1, 0.0)


async def test_monthly_wrap(client, db_session, anna, bernat, as_user, clock_at, add_action):
    clock_at(datetime(2099, 3, 20, 12, tzinfo=UTC))
    anna.neighborhood = "Cappont"
    await db_session.flush()

    # Reports: two lighting, one bin. A report from February doesn't count.
    for minutes, kind in ((0, "enllumenat"), (1, "enllumenat"), (2, "contenidorPle")):
        report = await make_report(
            db_session, anna, minutes=minutes_from_base(IN_MONTH) + minutes, incident_type=kind
        )
    february = minutes_from_base(IN_MONTH - timedelta(days=30))
    old = await make_report(db_session, anna, minutes=february, incident_type="calcada")
    # Support votes on her reports: 2 in March, 1 in February.
    carla = await make_user(db_session, "carla")
    db_session.add_all(
        [
            Like(user_id=bernat.id, report_id=report.id, created_at=IN_MONTH),
            Like(user_id=carla.id, report_id=report.id, created_at=IN_MONTH),
            Like(user_id=bernat.id, report_id=old.id, created_at=IN_MONTH - timedelta(days=30)),
        ]
    )
    # Actions: a 3-day streak, the favourite stop, and something in February.
    for day in (5, 6, 7):
        await add_action(anna, IN_MONTH.replace(day=day), A.REPORT, total=20)
    await add_action(anna, IN_MONTH, A.PUBLIC_TRANSPORT, place_id="L3-12", verified=True)
    await add_action(anna, IN_MONTH, A.PUBLIC_TRANSPORT, place_id="L3-12", verified=True)
    await add_action(anna, IN_MONTH, A.PUBLIC_TRANSPORT, place_id="L1-05", verified=True)
    await add_action(anna, IN_MONTH, A.RECYCLE)
    await add_action(anna, IN_MONTH, A.REPORT_RESOLVED)
    await add_action(anna, IN_MONTH - timedelta(days=30), A.RECYCLE, total=500)
    # Someone with more points this month.
    await add_action(bernat, IN_MONTH, A.WALK, total=1000)

    r = await client.get(f"/me/wrap/monthly?month={MONTH}", headers=as_user(anna))
    assert r.status_code == 200, r.text
    body = r.json()
    assert set(body) == WRAP_KEYS and set(body["stats"]) == STATS_KEYS
    assert body["month"] == "2099-03-01"
    assert body["stats"] == {
        "bus_trips": 3,
        "recycled_kg": 1.2,
        "reports": 3,
        "resolved_reports": 1,
    }
    assert body["points"] == 60 + 24 + 10 + 30
    assert body["kudos_received"] == 2
    assert body["longest_streak"] == 3
    assert body["top_category"] == "enllumenat"
    assert body["favourite_stop"] == "Parada Rambla Ferran"
    assert body["neighborhood"] == "Cappont"
    assert body["top_percent"] == 100  # second of two
    assert body["archetype"] == "Sentinella de Cappont"
    assert "1 de les teves incidències" in body["archetype_description"]

    bernat_wrap = await client.get(f"/me/wrap/monthly?month={MONTH}", headers=as_user(bernat))
    assert bernat_wrap.json()["top_percent"] == 50


async def test_empty_wrap(client, anna, as_user, now):
    r = await client.get("/me/wrap/monthly", headers=as_user(anna))  # this month
    assert r.status_code == 200
    body = r.json()
    assert body["month"] == now.date().replace(day=1).isoformat()
    assert body | {"month": None, "archetype_description": None} == {
        "month": None,
        "stats": {"bus_trips": 0, "recycled_kg": 0.0, "reports": 0, "resolved_reports": 0},
        "points": 0,
        "kudos_received": 0,
        "longest_streak": 0,
        "top_category": "altres",
        "favourite_stop": "",
        "neighborhood": "Lleida",
        "top_percent": 100,
        "archetype": "Pausa merescuda",
        "archetype_description": None,
    }


@pytest.mark.parametrize("month", ["2099-13", "2099-3", "march", "2099-03-01"])
async def test_invalid_month(client, anna, as_user, now, month):
    r = await client.get(f"/me/wrap/monthly?month={month}", headers=as_user(anna))
    assert r.status_code == 422


@pytest.mark.parametrize(
    ("stats", "points", "kudos", "archetype"),
    [
        ((0, 0.0, 3, 1), 90, 0, "Sentinella de Pardinyes"),
        ((5, 0.0, 1, 0), 40, 0, "Ruta verda"),
        ((0, 6.0, 0, 0), 50, 0, "Cor reciclador"),
        ((0, 0.0, 1, 0), 20, 12, "Veu del barri"),
        ((0, 0.0, 0, 0), 5, 0, "Llavor cívica"),
        ((0, 0.0, 0, 0), 0, 0, "Pausa merescuda"),
    ],
)
def test_archetype_rules(stats, points, kudos, archetype):
    fields = dict(zip(STATS_KEYS_ORDER, stats, strict=True))
    name, description = archetype_for(
        ActivityStats(**fields), points=points, kudos=kudos, neighborhood="Pardinyes"
    )
    assert name == archetype and description


STATS_KEYS_ORDER = ("bus_trips", "recycled_kg", "reports", "resolved_reports")
