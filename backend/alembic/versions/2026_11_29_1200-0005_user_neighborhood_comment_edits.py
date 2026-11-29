"""Users' neighbourhood, and edited or official comments.

Revision ID: 0005
Revises: 0004
Create Date: 2026-11-29

- users.neighborhood: the app groups people and rankings by neighbourhood.
- comments.edited_at: set when the author edits a comment.
- comments.is_official: written by city hall staff; the app pins it.
"""

from collections.abc import Sequence

import sqlalchemy as sa

from alembic import op

revision: str = "0005"
down_revision: str | None = "0004"
branch_labels: str | Sequence[str] | None = None
depends_on: str | Sequence[str] | None = None


def upgrade() -> None:
    op.add_column("users", sa.Column("neighborhood", sa.String(80), nullable=True))
    op.add_column("comments", sa.Column("edited_at", sa.DateTime(timezone=True), nullable=True))
    op.add_column(
        "comments",
        sa.Column("is_official", sa.Boolean(), server_default=sa.false(), nullable=False),
    )


def downgrade() -> None:
    op.drop_column("comments", "is_official")
    op.drop_column("comments", "edited_at")
    op.drop_column("users", "neighborhood")
