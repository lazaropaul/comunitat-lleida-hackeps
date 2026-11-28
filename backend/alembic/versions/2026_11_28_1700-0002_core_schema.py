"""Core schema: users, reports, photos, follows, likes, comments, activity_events.

Revision ID: 0002
Revises: 0001
Create Date: 2026-11-28

Allowed values are written out in full here, not imported from app.models.enums.
That way this migration always does the same thing, even after the enums change.
"""

from collections.abc import Sequence

import geoalchemy2
import sqlalchemy as sa

from alembic import op

revision: str = "0002"
down_revision: str | None = "0001"
branch_labels: str | Sequence[str] | None = None
depends_on: str | Sequence[str] | None = None

UUID_V7 = sa.text("uuidv7()")
NOW = sa.text("now()")

CATEGORIES = (
    "'sidewalk', 'bins', 'furniture', 'lighting', 'graffiti', 'trees', 'noise', 'potholes', 'other'"
)
STATUSES = "'open', 'in_progress', 'resolved'"
EVENT_TYPES = "'report_created', 'liked', 'commented', 'status_changed', 'followed'"


def _timestamps(*, updated: bool = True) -> list[sa.Column]:
    cols = [sa.Column("created_at", sa.DateTime(timezone=True), server_default=NOW, nullable=False)]
    if updated:
        cols.append(
            sa.Column("updated_at", sa.DateTime(timezone=True), server_default=NOW, nullable=False)
        )
    return cols


def upgrade() -> None:
    op.create_table(
        "users",
        sa.Column("id", sa.Uuid(), server_default=UUID_V7, nullable=False),
        sa.Column("auth0_sub", sa.String(255), nullable=False),
        sa.Column("username", sa.String(30), nullable=False),
        sa.Column("display_name", sa.String(80)),
        sa.Column("bio", sa.Text()),
        sa.Column("avatar_url", sa.Text()),
        *_timestamps(),
        sa.PrimaryKeyConstraint("id", name="pk_users"),
        sa.UniqueConstraint("auth0_sub", name="uq_users_auth0_sub"),
        sa.UniqueConstraint("username", name="uq_users_username"),
        sa.CheckConstraint("username ~ '^[a-z0-9_.]{3,30}$'", name="ck_users_username_format"),
    )

    op.create_table(
        "reports",
        sa.Column("id", sa.Uuid(), server_default=UUID_V7, nullable=False),
        sa.Column("author_id", sa.Uuid(), nullable=False),
        sa.Column("title", sa.String(120), nullable=False),
        sa.Column("description", sa.Text()),
        sa.Column("category", sa.String(20), nullable=False),
        sa.Column("status", sa.String(20), server_default="open", nullable=False),
        sa.Column(
            "location",
            geoalchemy2.Geography(geometry_type="POINT", srid=4326, spatial_index=False),
            nullable=False,
        ),
        sa.Column("address", sa.String(255)),
        sa.Column("neighborhood", sa.String(80)),
        sa.Column("like_count", sa.Integer(), server_default="0", nullable=False),
        sa.Column("comment_count", sa.Integer(), server_default="0", nullable=False),
        *_timestamps(),
        sa.PrimaryKeyConstraint("id", name="pk_reports"),
        sa.ForeignKeyConstraint(
            ["author_id"], ["users.id"], name="fk_reports_author_id_users", ondelete="CASCADE"
        ),
        sa.CheckConstraint(f"category IN ({CATEGORIES})", name="ck_reports_category_valid"),
        sa.CheckConstraint(f"status IN ({STATUSES})", name="ck_reports_status_valid"),
        sa.CheckConstraint("like_count >= 0", name="ck_reports_like_count_non_negative"),
        sa.CheckConstraint("comment_count >= 0", name="ck_reports_comment_count_non_negative"),
    )
    op.create_index("ix_reports_created_at_id", "reports", ["created_at", "id"])
    op.create_index("ix_reports_author_id_created_at", "reports", ["author_id", "created_at"])
    op.create_index("ix_reports_category_created_at", "reports", ["category", "created_at"])
    op.create_index("ix_reports_location", "reports", ["location"], postgresql_using="gist")

    op.create_table(
        "report_photos",
        sa.Column("id", sa.Uuid(), server_default=UUID_V7, nullable=False),
        sa.Column("report_id", sa.Uuid(), nullable=False),
        sa.Column("url", sa.Text(), nullable=False),
        sa.Column("position", sa.SmallInteger(), server_default="0", nullable=False),
        *_timestamps(updated=False),
        sa.PrimaryKeyConstraint("id", name="pk_report_photos"),
        sa.ForeignKeyConstraint(
            ["report_id"],
            ["reports.id"],
            name="fk_report_photos_report_id_reports",
            ondelete="CASCADE",
        ),
        sa.UniqueConstraint("report_id", "position", name="uq_report_photos_report_id_position"),
        sa.CheckConstraint("position >= 0", name="ck_report_photos_position_non_negative"),
    )

    op.create_table(
        "follows",
        sa.Column("follower_id", sa.Uuid(), nullable=False),
        sa.Column("followee_id", sa.Uuid(), nullable=False),
        *_timestamps(updated=False),
        sa.PrimaryKeyConstraint("follower_id", "followee_id", name="pk_follows"),
        sa.ForeignKeyConstraint(
            ["follower_id"], ["users.id"], name="fk_follows_follower_id_users", ondelete="CASCADE"
        ),
        sa.ForeignKeyConstraint(
            ["followee_id"], ["users.id"], name="fk_follows_followee_id_users", ondelete="CASCADE"
        ),
        sa.CheckConstraint("follower_id <> followee_id", name="ck_follows_no_self_follow"),
    )
    op.create_index("ix_follows_followee_id", "follows", ["followee_id"])

    op.create_table(
        "likes",
        sa.Column("user_id", sa.Uuid(), nullable=False),
        sa.Column("report_id", sa.Uuid(), nullable=False),
        *_timestamps(updated=False),
        sa.PrimaryKeyConstraint("user_id", "report_id", name="pk_likes"),
        sa.ForeignKeyConstraint(
            ["user_id"], ["users.id"], name="fk_likes_user_id_users", ondelete="CASCADE"
        ),
        sa.ForeignKeyConstraint(
            ["report_id"], ["reports.id"], name="fk_likes_report_id_reports", ondelete="CASCADE"
        ),
    )
    op.create_index("ix_likes_report_id", "likes", ["report_id"])

    op.create_table(
        "comments",
        sa.Column("id", sa.Uuid(), server_default=UUID_V7, nullable=False),
        sa.Column("report_id", sa.Uuid(), nullable=False),
        sa.Column("author_id", sa.Uuid(), nullable=False),
        sa.Column("body", sa.Text(), nullable=False),
        *_timestamps(updated=False),
        sa.PrimaryKeyConstraint("id", name="pk_comments"),
        sa.ForeignKeyConstraint(
            ["report_id"], ["reports.id"], name="fk_comments_report_id_reports", ondelete="CASCADE"
        ),
        sa.ForeignKeyConstraint(
            ["author_id"], ["users.id"], name="fk_comments_author_id_users", ondelete="CASCADE"
        ),
        sa.CheckConstraint("char_length(body) BETWEEN 1 AND 2000", name="ck_comments_body_length"),
    )
    op.create_index("ix_comments_report_id_created_at", "comments", ["report_id", "created_at"])

    op.create_table(
        "activity_events",
        sa.Column("id", sa.Uuid(), server_default=UUID_V7, nullable=False),
        sa.Column("occurred_at", sa.DateTime(timezone=True), server_default=NOW, nullable=False),
        sa.Column("event_type", sa.String(30), nullable=False),
        sa.Column("actor_id", sa.Uuid()),
        sa.Column("report_id", sa.Uuid()),
        sa.Column("target_user_id", sa.Uuid()),
        sa.Column("category", sa.String(20)),
        sa.Column("neighborhood", sa.String(80)),
        sa.PrimaryKeyConstraint("id", "occurred_at", name="pk_activity_events"),
        sa.CheckConstraint(
            f"event_type IN ({EVENT_TYPES})", name="ck_activity_events_event_type_valid"
        ),
    )
    # Turn it into a hypertable with 7-day chunks. This also creates the default
    # `activity_events_occurred_at_idx` index (occurred_at DESC).
    op.execute(
        "SELECT create_hypertable('activity_events', by_range('occurred_at', INTERVAL '7 days'))"
    )
    op.create_index(
        "ix_activity_events_event_type_occurred_at",
        "activity_events",
        ["event_type", "occurred_at"],
    )
    op.create_index(
        "ix_activity_events_report_id_occurred_at",
        "activity_events",
        ["report_id", "occurred_at"],
    )


def downgrade() -> None:
    op.drop_table("activity_events")
    op.drop_table("comments")
    op.drop_table("likes")
    op.drop_table("follows")
    op.drop_table("report_photos")
    op.drop_table("reports")
    op.drop_table("users")
