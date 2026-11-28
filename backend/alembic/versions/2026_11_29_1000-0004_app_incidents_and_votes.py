"""The Flutter app's incidents: incident types, POI links and "no support" votes.

Revision ID: 0004
Revises: 0003
Create Date: 2026-11-29

- reports.incident_type: the app's 9 types. Existing reports get a type derived from
  their category, then the column becomes required.
- reports.poi_id: the container or bus stop a report is about (NULL = on the street).
- rejections: "no support" votes. Together with likes (support), a user has at most one
  vote per report. reports.no_support_count is the stored total.
- activity_events accepts the new event type "rejected".

Allowed values are written out here, not imported, so this migration never changes.
"""

from collections.abc import Sequence

import sqlalchemy as sa

from alembic import op

revision: str = "0004"
down_revision: str | None = "0003"
branch_labels: str | Sequence[str] | None = None
depends_on: str | Sequence[str] | None = None

INCIDENT_TYPES = (
    "'contenidorPle', 'contenidorTrencat', 'residusFora', 'paradaMalmesa', "
    "'paradaSenseInfo', 'calcada', 'enllumenat', 'abocament', 'altres'"
)
EVENT_TYPES = "'report_created', 'liked', 'rejected', 'commented', 'status_changed', 'followed'"
OLD_EVENT_TYPES = "'report_created', 'liked', 'commented', 'status_changed', 'followed'"


def upgrade() -> None:
    op.add_column("reports", sa.Column("incident_type", sa.String(30), nullable=True))
    op.execute(
        """
        UPDATE reports SET incident_type = CASE category
            WHEN 'bins' THEN 'contenidorPle'
            WHEN 'lighting' THEN 'enllumenat'
            WHEN 'potholes' THEN 'calcada'
            WHEN 'sidewalk' THEN 'calcada'
            ELSE 'altres'
        END
        """
    )
    # The server default keeps older code (which doesn't send a type) working, for
    # example during a rollback. New code always sets the type.
    op.alter_column("reports", "incident_type", nullable=False, server_default="altres")
    op.create_check_constraint(
        "ck_reports_incident_type_valid", "reports", f"incident_type IN ({INCIDENT_TYPES})"
    )

    op.add_column("reports", sa.Column("poi_id", sa.String(100), nullable=True))
    op.create_index("ix_reports_poi_id", "reports", ["poi_id"])

    op.add_column(
        "reports",
        sa.Column("no_support_count", sa.Integer(), server_default="0", nullable=False),
    )
    op.create_check_constraint(
        "ck_reports_no_support_count_non_negative", "reports", "no_support_count >= 0"
    )

    op.create_table(
        "rejections",
        sa.Column("user_id", sa.Uuid(), nullable=False),
        sa.Column("report_id", sa.Uuid(), nullable=False),
        sa.Column(
            "created_at",
            sa.DateTime(timezone=True),
            server_default=sa.text("now()"),
            nullable=False,
        ),
        sa.PrimaryKeyConstraint("user_id", "report_id", name="pk_rejections"),
        sa.ForeignKeyConstraint(
            ["user_id"], ["users.id"], name="fk_rejections_user_id_users", ondelete="CASCADE"
        ),
        sa.ForeignKeyConstraint(
            ["report_id"],
            ["reports.id"],
            name="fk_rejections_report_id_reports",
            ondelete="CASCADE",
        ),
    )
    op.create_index("ix_rejections_report_id", "rejections", ["report_id"])

    _replace_event_type_check(EVENT_TYPES)


def downgrade() -> None:
    op.execute("DELETE FROM activity_events WHERE event_type = 'rejected'")
    _replace_event_type_check(OLD_EVENT_TYPES)
    op.drop_table("rejections")
    op.drop_constraint("ck_reports_no_support_count_non_negative", "reports", type_="check")
    op.drop_column("reports", "no_support_count")
    op.drop_index("ix_reports_poi_id", table_name="reports")
    op.drop_column("reports", "poi_id")
    op.drop_constraint("ck_reports_incident_type_valid", "reports", type_="check")
    op.drop_column("reports", "incident_type")


def _replace_event_type_check(values: str) -> None:
    op.drop_constraint("ck_activity_events_event_type_valid", "activity_events", type_="check")
    op.create_check_constraint(
        "ck_activity_events_event_type_valid", "activity_events", f"event_type IN ({values})"
    )
