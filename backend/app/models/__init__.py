"""SQLAlchemy models.

Every model must be imported here so Alembic autogenerate can see it.
"""

from app.models.activity import ActivityEvent
from app.models.official_update import OfficialUpdate
from app.models.report import Report, ReportPhoto
from app.models.share import Share, ShareLike
from app.models.social import Comment, Follow, Like, Rejection
from app.models.user import User

__all__ = [
    "ActivityEvent",
    "Comment",
    "Follow",
    "Like",
    "OfficialUpdate",
    "Rejection",
    "Report",
    "ReportPhoto",
    "Share",
    "ShareLike",
    "User",
]
