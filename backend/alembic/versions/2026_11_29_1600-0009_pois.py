"""Containers added by citizens: the pois table.

Revision ID: 0009
Revises: 0008
Create Date: 2026-11-29

- pois: points of the app's map that citizens add when OpenStreetMap lacks them, with
  the id the app made (`user-<microseconds>`), the app's layer and OSM-style tags. Kept
  (without author) when the account is deleted.

Allowed values are written out here, not imported, so this migration never changes.
"""

from collections.abc import Sequence

import geoalchemy2
import sqlalchemy as sa
from sqlalchemy.dialects import postgresql

from alembic import op

revision: str = "0009"
down_revision: str | None = "0008"
branch_labels: str | Sequence[str] | None = None
depends_on: str | Sequence[str] | None = None

NOW = sa.text("now()")

# The app's PoiLayer names (lleida_map/lib/models/poi.dart).
POI_LAYERS = (
    "'busStop', 'envasos', 'paper', 'vidre', 'organica', 'rebuig', 'illa', 'deixalleria', 'altres'"
)


def upgrade() -> None:
    op.create_table(
        "pois",
        sa.Column("id", sa.Text(), nullable=False),
        sa.Column("author_id", sa.Uuid(), nullable=True),
        sa.Column("layer", sa.String(20), nullable=False),
        sa.Column(
            "location",
            geoalchemy2.Geography(geometry_type="POINT", srid=4326, spatial_index=False),
            nullable=False,
        ),
        sa.Column("name", sa.String(120), nullable=True),
        sa.Column("tags", postgresql.JSONB(astext_type=sa.Text()), nullable=False),
        sa.Column("created_at", sa.DateTime(timezone=True), server_default=NOW, nullable=False),
        sa.PrimaryKeyConstraint("id", name="pk_pois"),
        sa.ForeignKeyConstraint(
            ["author_id"], ["users.id"], name="fk_pois_author_id_users", ondelete="SET NULL"
        ),
        sa.CheckConstraint(f"layer IN ({POI_LAYERS})", name="ck_pois_layer_valid"),
        sa.CheckConstraint("jsonb_typeof(tags) = 'object'", name="ck_pois_tags_is_object"),
    )
    op.create_index("ix_pois_location", "pois", ["location"], postgresql_using="gist")
    # The daily limit per user.
    op.create_index("ix_pois_author_id_created_at", "pois", ["author_id", "created_at"])


def downgrade() -> None:
    op.drop_table("pois")
