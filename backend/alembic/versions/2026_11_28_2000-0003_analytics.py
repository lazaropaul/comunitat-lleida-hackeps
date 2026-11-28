"""Analytics: event status, the activity_daily continuous aggregate, and columnstore.

Revision ID: 0003
Revises: 0002
Create Date: 2026-11-28

- activity_events.status: the report's status after the event. For "status_changed"
  that is the new status, which is how resolutions are counted and timed.
- activity_daily: a continuous aggregate with daily counts per event type, category,
  neighborhood and status. Created WITH NO DATA and refreshed by a policy over an
  explicit window, as the Tiger docs recommend, with real-time aggregation on so the
  newest events show up immediately.
- Columnstore on activity_events: chunks older than 30 days are converted to compressed
  columnar storage.
"""

from collections.abc import Sequence

import sqlalchemy as sa

from alembic import op

revision: str = "0003"
down_revision: str | None = "0002"
branch_labels: str | Sequence[str] | None = None
depends_on: str | Sequence[str] | None = None


def upgrade() -> None:
    op.add_column("activity_events", sa.Column("status", sa.String(20), nullable=True))
    op.create_check_constraint(
        "ck_activity_events_status_valid",
        "activity_events",
        "status IS NULL OR status IN ('open', 'in_progress', 'resolved')",
    )

    # Continuous aggregates and policy procedures can't run inside a transaction block.
    with op.get_context().autocommit_block():
        op.execute(
            """
            CREATE MATERIALIZED VIEW activity_daily
            WITH (timescaledb.continuous, timescaledb.materialized_only = false) AS
            SELECT time_bucket(INTERVAL '1 day', occurred_at) AS day,
                   event_type,
                   category,
                   neighborhood,
                   status,
                   count(*) AS events
            FROM activity_events
            GROUP BY day, event_type, category, neighborhood, status
            WITH NO DATA
            """
        )
        op.execute(
            """
            SELECT add_continuous_aggregate_policy(
                'activity_daily',
                start_offset => INTERVAL '90 days',
                end_offset => INTERVAL '1 hour',
                schedule_interval => INTERVAL '30 minutes'
            )
            """
        )
        op.execute(
            """
            ALTER TABLE activity_events SET (
                timescaledb.enable_columnstore,
                timescaledb.segmentby = 'event_type',
                timescaledb.orderby = 'occurred_at DESC'
            )
            """
        )
        op.execute("CALL add_columnstore_policy('activity_events', after => INTERVAL '30 days')")


def downgrade() -> None:
    with op.get_context().autocommit_block():
        op.execute("CALL remove_columnstore_policy('activity_events', if_exists => true)")
        # convert_to_rowstore is a procedure (CALL, not SELECT), so loop over chunks.
        op.execute(
            """
            DO $$
            DECLARE chunk regclass;
            BEGIN
                FOR chunk IN SELECT show_chunks('activity_events') LOOP
                    CALL convert_to_rowstore(chunk, if_columnstore => true);
                END LOOP;
            END $$
            """
        )
        op.execute("ALTER TABLE activity_events SET (timescaledb.enable_columnstore = false)")
        op.execute("DROP MATERIALIZED VIEW IF EXISTS activity_daily")
    op.drop_constraint("ck_activity_events_status_valid", "activity_events", type_="check")
    op.drop_column("activity_events", "status")
