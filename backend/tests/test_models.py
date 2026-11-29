import importlib.util
import re
from pathlib import Path

import pytest

from app.db.base import Base
from app.models.enums import (
    CATEGORY_OF_TYPE,
    TYPE_LABEL,
    AISource,
    CivicActionType,
    EventType,
    IncidentType,
    PlaceKind,
    PoiLayer,
    ReportCategory,
    ReportStatus,
    RewardKind,
    ShareKind,
)

VERSIONS_DIR = Path(__file__).resolve().parents[1] / "alembic" / "versions"
APP_POI_MODEL = Path(__file__).resolve().parents[2] / "lleida_map" / "lib" / "models" / "poi.dart"


def _migrations_newest_first():
    for path in sorted(VERSIONS_DIR.glob("*.py"), reverse=True):
        spec = importlib.util.spec_from_file_location(f"migration_{path.stem}", path)
        module = importlib.util.module_from_spec(spec)
        spec.loader.exec_module(module)
        yield module


def _latest_constant(name: str) -> str:
    """The newest migration that writes out this list of allowed values."""
    for module in _migrations_newest_first():
        if hasattr(module, name):
            return getattr(module, name)
    raise AssertionError(f"no migration defines {name}")


def _quoted_values(sql_list: str) -> set[str]:
    return set(re.findall(r"'([^']+)'", sql_list))


def test_all_tables_are_registered():
    import app.models  # noqa: F401

    assert set(Base.metadata.tables) == {
        "users",
        "reports",
        "report_photos",
        "follows",
        "likes",
        "rejections",
        "comments",
        "activity_events",
        "civic_actions",
        "media_files",
        "official_updates",
        "places",
        "pois",
        "report_perspectives",
        "rewards",
        "share_likes",
        "shares",
        "vouchers",
        "wrap_archetypes",
    }


@pytest.mark.parametrize(
    ("enum", "constant"),
    [
        (ReportCategory, "CATEGORIES"),
        (ReportStatus, "STATUSES"),
        (EventType, "EVENT_TYPES"),
        (IncidentType, "INCIDENT_TYPES"),
        (ReportStatus, "STAGES"),
        (ShareKind, "SHARE_KINDS"),
        (CivicActionType, "CIVIC_ACTIONS"),
        (PlaceKind, "PLACE_KINDS"),
        (RewardKind, "REWARD_KINDS"),
        (AISource, "AI_SOURCES"),
        (PoiLayer, "POI_LAYERS"),
    ],
)
def test_enums_match_migration_check_constraints(enum, constant):
    """Catch a value added in Python but missing from the database CHECK (or the reverse).

    If this fails after changing an enum, write a new migration that updates the CHECK
    constraint (and defines the new list). Don't edit old migrations.
    """
    assert {m.value for m in enum} == _quoted_values(_latest_constant(constant))


@pytest.mark.parametrize("table", ["activity_events", "civic_actions"])
def test_hypertable_primary_key_includes_time_column(table):
    """TimescaleDB requires every unique constraint on a hypertable to include its time column."""
    pk_cols = {c.name for c in Base.metadata.tables[table].primary_key.columns}
    assert "occurred_at" in pk_cols


def test_every_incident_type_has_a_category_and_label():
    assert set(CATEGORY_OF_TYPE) == set(IncidentType) == set(TYPE_LABEL)


def test_poi_layers_match_the_app():
    """PoiLayer values are the app's enum names (Poi.fromJson uses PoiLayer.values.byName)."""
    if not APP_POI_MODEL.exists():
        pytest.skip("the Flutter app isn't next to the backend")
    body = re.search(r"enum PoiLayer \{(.*?);", APP_POI_MODEL.read_text(), re.S).group(1)
    names = set(re.findall(r"^\s*(\w+)\(", body, re.M))
    assert {m.value for m in PoiLayer} == names
