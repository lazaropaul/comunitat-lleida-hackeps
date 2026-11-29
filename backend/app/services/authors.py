"""The author columns every list query selects, and the AuthorSummary built from them."""

from sqlalchemy import Row

from app.models import User
from app.schemas.report import AuthorSummary


def author_columns() -> tuple:
    """User columns labelled `author_*`. Join (or outer join) `User` yourself."""
    return (
        User.id.label("author_id"),
        User.username.label("author_username"),
        User.display_name.label("author_display_name"),
        User.avatar_url.label("author_avatar_url"),
        User.neighborhood.label("author_neighborhood"),
    )


def to_author(row: Row) -> AuthorSummary | None:
    """None when an outer-joined author is missing (a deleted account)."""
    if row.author_id is None:
        return None
    return AuthorSummary(
        id=row.author_id,
        username=row.author_username,
        display_name=row.author_display_name,
        avatar_url=row.author_avatar_url,
        neighborhood=row.author_neighborhood,
    )
