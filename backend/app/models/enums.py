"""Allowed values for the text columns that have CHECK constraints.

Pydantic schemas use these too. If you add a value here, also add a migration
that updates the matching CHECK constraint.
"""

from enum import StrEnum


class ReportCategory(StrEnum):
    SIDEWALK = "sidewalk"
    BINS = "bins"
    FURNITURE = "furniture"
    LIGHTING = "lighting"
    GRAFFITI = "graffiti"
    TREES = "trees"
    NOISE = "noise"
    POTHOLES = "potholes"
    OTHER = "other"


class ReportStatus(StrEnum):
    OPEN = "open"
    IN_PROGRESS = "in_progress"
    RESOLVED = "resolved"


class EventType(StrEnum):
    REPORT_CREATED = "report_created"
    LIKED = "liked"
    COMMENTED = "commented"
    STATUS_CHANGED = "status_changed"
    FOLLOWED = "followed"


def sql_in_list(enum: type[StrEnum]) -> str:
    """Render the enum's values for a CHECK, e.g. `'open', 'resolved'`."""
    return ", ".join(f"'{member.value}'" for member in enum)
