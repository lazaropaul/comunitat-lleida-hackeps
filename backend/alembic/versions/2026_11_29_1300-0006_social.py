"""Social: city hall's official updates, and share posts with their likes.

Revision ID: 0006
Revises: 0005
Create Date: 2026-11-29

- official_updates: messages from city hall staff on a report. Each one also sets the
  report's status to its stage. Kept if the staff account is deleted (author set null).
- shares: posts where people share their stats, monthly wrap or an achievement.
  `payload` is the app's JSON for the card.
- share_likes: likes on share posts (reports use support votes instead).
  shares.like_count is the stored total.

Allowed values are written out here, not imported, so this migration never changes.
"""

from collections.abc import Sequence

import sqlalchemy as sa
from sqlalchemy.dialects import postgresql

from alembic import op

revision: str = "0006"
down_revision: str | None = "0005"
branch_labels: str | Sequence[str] | None = None
depends_on: str | Sequence[str] | None = None

UUID_V7 = sa.text("uuidv7()")
NOW = sa.text("now()")

STAGES = "'open', 'in_progress', 'resolved'"
SHARE_KINDS = "'stats', 'wrap', 'achievement'"


def upgrade() -> None:
    op.create_table(
        "official_updates",
        sa.Column("id", sa.Uuid(), server_default=UUID_V7, nullable=False),
        sa.Column("report_id", sa.Uuid(), nullable=False),
        sa.Column("author_id", sa.Uuid(), nullable=True),
        sa.Column("stage", sa.String(20), nullable=False),
        sa.Column("message", sa.Text(), nullable=False),
        sa.Column("created_at", sa.DateTime(timezone=True), server_default=NOW, nullable=False),
        sa.PrimaryKeyConstraint("id", name="pk_official_updates"),
        sa.ForeignKeyConstraint(
            ["report_id"],
            ["reports.id"],
            name="fk_official_updates_report_id_reports",
            ondelete="CASCADE",
        ),
        sa.ForeignKeyConstraint(
            ["author_id"],
            ["users.id"],
            name="fk_official_updates_author_id_users",
            ondelete="SET NULL",
        ),
        sa.CheckConstraint(f"stage IN ({STAGES})", name="ck_official_updates_stage_valid"),
        sa.CheckConstraint(
            "char_length(message) BETWEEN 1 AND 2000", name="ck_official_updates_message_length"
        ),
    )
    op.create_index(
        "ix_official_updates_report_id_created_at",
        "official_updates",
        ["report_id", "created_at"],
    )

    op.create_table(
        "shares",
        sa.Column("id", sa.Uuid(), server_default=UUID_V7, nullable=False),
        sa.Column("author_id", sa.Uuid(), nullable=False),
        sa.Column("kind", sa.String(20), nullable=False),
        sa.Column("text", sa.String(500), nullable=True),
        sa.Column("payload", postgresql.JSONB(), nullable=False),
        sa.Column("like_count", sa.Integer(), server_default="0", nullable=False),
        sa.Column("created_at", sa.DateTime(timezone=True), server_default=NOW, nullable=False),
        sa.PrimaryKeyConstraint("id", name="pk_shares"),
        sa.ForeignKeyConstraint(
            ["author_id"], ["users.id"], name="fk_shares_author_id_users", ondelete="CASCADE"
        ),
        sa.CheckConstraint(f"kind IN ({SHARE_KINDS})", name="ck_shares_kind_valid"),
        sa.CheckConstraint("char_length(text) <= 500", name="ck_shares_text_length"),
        sa.CheckConstraint("jsonb_typeof(payload) = 'object'", name="ck_shares_payload_is_object"),
        sa.CheckConstraint("like_count >= 0", name="ck_shares_like_count_non_negative"),
    )
    op.create_index("ix_shares_created_at_id", "shares", ["created_at", "id"])
    op.create_index("ix_shares_author_id_created_at", "shares", ["author_id", "created_at"])

    op.create_table(
        "share_likes",
        sa.Column("user_id", sa.Uuid(), nullable=False),
        sa.Column("share_id", sa.Uuid(), nullable=False),
        sa.Column("created_at", sa.DateTime(timezone=True), server_default=NOW, nullable=False),
        sa.PrimaryKeyConstraint("user_id", "share_id", name="pk_share_likes"),
        sa.ForeignKeyConstraint(
            ["user_id"], ["users.id"], name="fk_share_likes_user_id_users", ondelete="CASCADE"
        ),
        sa.ForeignKeyConstraint(
            ["share_id"], ["shares.id"], name="fk_share_likes_share_id_shares", ondelete="CASCADE"
        ),
    )
    op.create_index("ix_share_likes_share_id", "share_likes", ["share_id"])


def downgrade() -> None:
    op.drop_table("share_likes")
    op.drop_table("shares")
    op.drop_table("official_updates")
