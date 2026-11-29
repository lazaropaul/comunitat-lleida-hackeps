"""AI texts: report perspectives and the monthly wrap's archetype, cached.

Revision ID: 0008
Revises: 0007
Create Date: 2026-11-29

- report_perspectives: how a report affects each kind of citizen, one row per report.
- wrap_archetypes: a user's archetype for a month of the wrap.

Both keep `content_hash`, the hash of what the text was written from, so a changed report
or month is written again. `source` is 'ai' (Claude) or 'rules' (a failed attempt, retried
later).

Allowed values are written out here, not imported, so this migration never changes.
"""

from collections.abc import Sequence

import sqlalchemy as sa
from sqlalchemy.dialects import postgresql

from alembic import op

revision: str = "0008"
down_revision: str | None = "0007"
branch_labels: str | Sequence[str] | None = None
depends_on: str | Sequence[str] | None = None

AI_SOURCES = "'ai', 'rules'"


def upgrade() -> None:
    op.create_table(
        "report_perspectives",
        sa.Column("report_id", sa.Uuid(), nullable=False),
        sa.Column("impacts", postgresql.JSONB(astext_type=sa.Text()), nullable=False),
        sa.Column("source", sa.String(10), nullable=False),
        sa.Column("model", sa.String(60), nullable=True),
        sa.Column("content_hash", sa.String(64), nullable=False),
        sa.Column("created_at", sa.DateTime(timezone=True), nullable=False),
        sa.PrimaryKeyConstraint("report_id", name="pk_report_perspectives"),
        sa.ForeignKeyConstraint(
            ["report_id"],
            ["reports.id"],
            name="fk_report_perspectives_report_id_reports",
            ondelete="CASCADE",
        ),
        sa.CheckConstraint(f"source IN ({AI_SOURCES})", name="ck_report_perspectives_source_valid"),
    )

    op.create_table(
        "wrap_archetypes",
        sa.Column("user_id", sa.Uuid(), nullable=False),
        sa.Column("month", sa.Date(), nullable=False),
        sa.Column("archetype", sa.String(80), nullable=False),
        sa.Column("description", sa.Text(), nullable=False),
        sa.Column("source", sa.String(10), nullable=False),
        sa.Column("model", sa.String(60), nullable=True),
        sa.Column("content_hash", sa.String(64), nullable=False),
        sa.Column("created_at", sa.DateTime(timezone=True), nullable=False),
        sa.PrimaryKeyConstraint("user_id", "month", name="pk_wrap_archetypes"),
        sa.ForeignKeyConstraint(
            ["user_id"], ["users.id"], name="fk_wrap_archetypes_user_id_users", ondelete="CASCADE"
        ),
        sa.CheckConstraint(f"source IN ({AI_SOURCES})", name="ck_wrap_archetypes_source_valid"),
    )


def downgrade() -> None:
    op.drop_table("wrap_archetypes")
    op.drop_table("report_perspectives")
