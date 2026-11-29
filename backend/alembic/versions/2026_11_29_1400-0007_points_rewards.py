"""Points, rankings and rewards: the civic_actions ledger, points_daily, rewards and QR places.

Revision ID: 0007
Revises: 0006
Create Date: 2026-11-29

- places: bus stops and shops with a printed QR code, with a few demo ones.
- civic_actions: the points ledger, a hypertable on occurred_at (7-day chunks).
- points_daily: a continuous aggregate of points per user and Europe/Madrid day, for the
  rankings. Created WITH NO DATA and refreshed by a policy, with real-time aggregation
  on, like activity_daily (0003).
- rewards: what local shops give for points, with the app's 6 demo rewards.
- vouchers: redeemed rewards, with the cost copied at redeem time.

Allowed values and demo rows are written out here, not imported, so this migration
never changes.
"""

from collections.abc import Sequence

import sqlalchemy as sa

from alembic import op

revision: str = "0007"
down_revision: str | None = "0006"
branch_labels: str | Sequence[str] | None = None
depends_on: str | Sequence[str] | None = None

UUID_V7 = sa.text("uuidv7()")
NOW = sa.text("now()")

CIVIC_ACTIONS = (
    "'report', 'confirm_report', 'report_resolved', 'recycle', 'public_transport', "
    "'walk', 'local_shop', 'share_stats'"
)
PLACE_KINDS = "'bus', 'comerc'"
REWARD_KINDS = "'food', 'culture', 'sport', 'shop', 'transport'"

PLACES = [
    {"id": "L3-12", "kind": "bus", "name": "Parada Rambla Ferran"},
    {"id": "L1-05", "kind": "bus", "name": "Parada Av. Prat de la Riba"},
    {"id": "L2-03", "kind": "bus", "name": "Parada Plaça Ricard Viñes"},
    {"id": "L4-07", "kind": "bus", "name": "Parada Hospital Arnau de Vilanova"},
    {"id": "L7-02", "kind": "bus", "name": "Parada Campus de Cappont"},
    {"id": "L5-10", "kind": "bus", "name": "Parada Av. Blondel"},
    {"id": "fleca-cappont", "kind": "comerc", "name": "Fleca Cappont"},
    {"id": "llibreria-fatxenda", "kind": "comerc", "name": "Llibreria La Fatxenda"},
    {"id": "mercat-pla", "kind": "comerc", "name": "Mercat del Pla"},
    {"id": "forn-pardinyes", "kind": "comerc", "name": "Forn de Pardinyes"},
]

# The app's demo rewards (DemoFeedRepository._rewards).
REWARDS = [
    {
        "id": "r1",
        "shop": "Fleca Cappont",
        "title": "Un cafè i un croissant",
        "cost": 60,
        "neighborhood": "Cappont",
        "kind": "food",
    },
    {
        "id": "r2",
        "shop": "Llibreria La Fatxenda",
        "title": "10% de descompte en llibres",
        "cost": 120,
        "neighborhood": "Centre Històric",
        "kind": "culture",
    },
    {
        "id": "r3",
        "shop": "Teatre de la Llotja",
        "title": "2x1 en una entrada",
        "cost": 250,
        "neighborhood": "Rambla Ferran",
        "kind": "culture",
    },
    {
        "id": "r4",
        "shop": "Piscines Municipals",
        "title": "Una entrada gratis",
        "cost": 180,
        "neighborhood": "Pardinyes",
        "kind": "sport",
    },
    {
        "id": "r5",
        "shop": "Mercat del Pla",
        "title": "5 € en fruita de l'Horta",
        "cost": 200,
        "neighborhood": "Pardinyes",
        "kind": "shop",
    },
    {
        "id": "r6",
        "shop": "Autobusos de Lleida",
        "title": "Targeta de 10 viatges",
        "cost": 400,
        "neighborhood": "Lleida",
        "kind": "transport",
    },
]


def upgrade() -> None:
    places = op.create_table(
        "places",
        sa.Column("id", sa.String(60), nullable=False),
        sa.Column("kind", sa.String(10), nullable=False),
        sa.Column("name", sa.String(120), nullable=False),
        sa.Column("active", sa.Boolean(), server_default=sa.true(), nullable=False),
        sa.PrimaryKeyConstraint("id", name="pk_places"),
        sa.CheckConstraint(f"kind IN ({PLACE_KINDS})", name="ck_places_kind_valid"),
    )
    op.bulk_insert(places, PLACES)

    op.create_table(
        "civic_actions",
        sa.Column("id", sa.Uuid(), server_default=UUID_V7, nullable=False),
        sa.Column("occurred_at", sa.DateTime(timezone=True), server_default=NOW, nullable=False),
        sa.Column("user_id", sa.Uuid(), nullable=False),
        sa.Column("action", sa.String(30), nullable=False),
        sa.Column("base_points", sa.Integer(), nullable=False),
        sa.Column("streak_bonus", sa.Integer(), server_default="0", nullable=False),
        sa.Column("surprise_bonus", sa.Integer(), server_default="0", nullable=False),
        sa.Column("verified_bonus", sa.Integer(), server_default="0", nullable=False),
        sa.Column("challenge_bonus", sa.Integer(), server_default="0", nullable=False),
        sa.Column("total", sa.Integer(), nullable=False),
        sa.Column("verified", sa.Boolean(), server_default="false", nullable=False),
        sa.Column("report_id", sa.Uuid(), nullable=True),
        sa.Column("place_id", sa.String(60), nullable=True),
        sa.PrimaryKeyConstraint("id", "occurred_at", name="pk_civic_actions"),
        sa.ForeignKeyConstraint(
            ["user_id"], ["users.id"], name="fk_civic_actions_user_id_users", ondelete="CASCADE"
        ),
        sa.ForeignKeyConstraint(
            ["report_id"],
            ["reports.id"],
            name="fk_civic_actions_report_id_reports",
            ondelete="SET NULL",
        ),
        sa.ForeignKeyConstraint(
            ["place_id"], ["places.id"], name="fk_civic_actions_place_id_places"
        ),
        sa.CheckConstraint(f"action IN ({CIVIC_ACTIONS})", name="ck_civic_actions_action_valid"),
        sa.CheckConstraint(
            "total = base_points + streak_bonus + surprise_bonus + verified_bonus"
            " + challenge_bonus",
            name="ck_civic_actions_total_is_sum",
        ),
    )
    # Also creates the default `civic_actions_occurred_at_idx` index (occurred_at DESC).
    op.execute(
        "SELECT create_hypertable('civic_actions', by_range('occurred_at', INTERVAL '7 days'))"
    )
    op.create_index(
        "ix_civic_actions_user_id_occurred_at", "civic_actions", ["user_id", "occurred_at"]
    )
    op.create_index(
        "ix_civic_actions_report_id_occurred_at", "civic_actions", ["report_id", "occurred_at"]
    )

    rewards = op.create_table(
        "rewards",
        sa.Column("id", sa.String(40), nullable=False),
        sa.Column("shop", sa.String(120), nullable=False),
        sa.Column("title", sa.String(200), nullable=False),
        sa.Column("cost", sa.Integer(), nullable=False),
        sa.Column("neighborhood", sa.String(80), nullable=False),
        sa.Column("kind", sa.String(20), nullable=False),
        sa.Column("active", sa.Boolean(), server_default=sa.true(), nullable=False),
        sa.PrimaryKeyConstraint("id", name="pk_rewards"),
        sa.CheckConstraint(f"kind IN ({REWARD_KINDS})", name="ck_rewards_kind_valid"),
        sa.CheckConstraint("cost > 0", name="ck_rewards_cost_positive"),
    )
    op.bulk_insert(rewards, REWARDS)

    op.create_table(
        "vouchers",
        sa.Column("code", sa.String(10), nullable=False),
        sa.Column("user_id", sa.Uuid(), nullable=False),
        sa.Column("reward_id", sa.String(40), nullable=False),
        sa.Column("cost", sa.Integer(), nullable=False),
        sa.Column("created_at", sa.DateTime(timezone=True), server_default=NOW, nullable=False),
        sa.Column("expires_at", sa.DateTime(timezone=True), nullable=False),
        sa.Column("used_at", sa.DateTime(timezone=True), nullable=True),
        sa.PrimaryKeyConstraint("code", name="pk_vouchers"),
        sa.ForeignKeyConstraint(
            ["user_id"], ["users.id"], name="fk_vouchers_user_id_users", ondelete="CASCADE"
        ),
        sa.ForeignKeyConstraint(
            ["reward_id"], ["rewards.id"], name="fk_vouchers_reward_id_rewards"
        ),
        sa.CheckConstraint("code ~ '^LL-[A-Z0-9]{3}-[A-Z0-9]{3}$'", name="ck_vouchers_code_format"),
        sa.CheckConstraint("cost > 0", name="ck_vouchers_cost_positive"),
    )
    op.create_index("ix_vouchers_user_id_created_at", "vouchers", ["user_id", "created_at"])

    # Continuous aggregates and policy procedures can't run inside a transaction block.
    with op.get_context().autocommit_block():
        # Days are Europe/Madrid days, the same days streaks and daily limits use.
        op.execute(
            """
            CREATE MATERIALIZED VIEW points_daily
            WITH (timescaledb.continuous, timescaledb.materialized_only = false) AS
            SELECT time_bucket(INTERVAL '1 day', occurred_at, 'Europe/Madrid') AS day,
                   user_id,
                   sum(total) AS points,
                   count(*) AS actions
            FROM civic_actions
            GROUP BY day, user_id
            WITH NO DATA
            """
        )
        op.execute(
            """
            SELECT add_continuous_aggregate_policy(
                'points_daily',
                start_offset => INTERVAL '90 days',
                end_offset => INTERVAL '1 hour',
                schedule_interval => INTERVAL '30 minutes'
            )
            """
        )


def downgrade() -> None:
    with op.get_context().autocommit_block():
        # Dropping the view also removes its refresh policy.
        op.execute("DROP MATERIALIZED VIEW IF EXISTS points_daily")
    op.drop_table("vouchers")
    op.drop_table("rewards")
    op.drop_table("civic_actions")
    op.drop_table("places")
