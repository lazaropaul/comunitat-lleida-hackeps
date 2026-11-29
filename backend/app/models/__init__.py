"""SQLAlchemy models.

Every model must be imported here so Alembic autogenerate can see it.
"""

from app.models.activity import ActivityEvent
from app.models.points import CivicAction, Place, Reward, Voucher
from app.models.report import Report, ReportPhoto
from app.models.social import Comment, Follow, Like, Rejection
from app.models.user import User

__all__ = [
    "ActivityEvent",
    "CivicAction",
    "Comment",
    "Follow",
    "Like",
    "Place",
    "Rejection",
    "Report",
    "ReportPhoto",
    "Reward",
    "User",
    "Voucher",
]
