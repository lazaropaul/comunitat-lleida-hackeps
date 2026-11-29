"""SQLAlchemy models.

Every model must be imported here so Alembic autogenerate can see it.
"""

from app.models.activity import ActivityEvent
from app.models.ai import ReportPerspectives, WrapArchetype
from app.models.media import MediaFile
from app.models.official_update import OfficialUpdate
from app.models.poi import Poi
from app.models.points import CivicAction, Place, Reward, Voucher
from app.models.report import Report, ReportPhoto
from app.models.share import Share, ShareLike
from app.models.social import Comment, Follow, Like, Rejection
from app.models.user import User

__all__ = [
    "ActivityEvent",
    "CivicAction",
    "Comment",
    "Follow",
    "Like",
    "MediaFile",
    "OfficialUpdate",
    "Place",
    "Poi",
    "Rejection",
    "Report",
    "ReportPerspectives",
    "ReportPhoto",
    "Reward",
    "Share",
    "ShareLike",
    "User",
    "Voucher",
    "WrapArchetype",
]
