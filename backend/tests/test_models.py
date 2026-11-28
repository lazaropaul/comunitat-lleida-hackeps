import importlib.util
import re
from pathlib import Path

import pytest

from app.db.base import Base
from app.models.enums import EventType, ReportCategory, ReportStatus

VERSIONS_DIR = Path(__file__).resolve().parents[1] / "alembic" / "versions"


def _load_migration(revision: str):
    (path,) = VERSIONS_DIR.glob(f"*-{revision}_*.py")
    spec = importlib.util.spec_from_file_location(f"migration_{revision}", path)
    module = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(module)
    return module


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
        "comments",
        "activity_events",
    }


@pytest.mark.parametrize(
    ("enum", "constant"),
    [(ReportCategory, "CATEGORIES"), (ReportStatus, "STATUSES"), (EventType, "EVENT_TYPES")],
)
def test_enums_match_migration_check_constraints(enum, constant):
    """Catch a value added in Python but missing from the database CHECK (or the reverse).

    If this fails after changing an enum, write a new migration that updates the CHECK
    constraint. Don't edit 0002.
    """
    migration = _load_migration("0002")
    assert {m.value for m in enum} == _quoted_values(getattr(migration, constant))


def test_activity_events_primary_key_includes_time_column():
    """TimescaleDB requires every unique constraint on a hypertable to include its time column."""
    pk_cols = {c.name for c in Base.metadata.tables["activity_events"].primary_key.columns}
    assert "occurred_at" in pk_cols
