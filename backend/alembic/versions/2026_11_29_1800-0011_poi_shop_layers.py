"""The map's local shop and mobile recycling centre layers in pois.

Revision ID: 0011
Revises: 0010
Create Date: 2026-11-29

- pois.layer also accepts the app's local shop layers (botiga*) and the mobile
  recycling centre (deixalleriaMobil), so the CHECK matches PoiLayer in the app.

Allowed values are written out here, not imported, so this migration never changes.
"""

from collections.abc import Sequence

from alembic import op

revision: str = "0011"
down_revision: str | None = "0010"
branch_labels: str | Sequence[str] | None = None
depends_on: str | Sequence[str] | None = None

# The app's PoiLayer names (lleida_map/lib/models/poi.dart).
POI_LAYERS = (
    "'busStop', 'botigaAlimentacio', 'botigaRoba', 'botigaElectro', 'botigaBellesa', "
    "'botigaAltres', 'envasos', 'paper', 'vidre', 'organica', 'rebuig', 'illa', "
    "'deixalleria', 'deixalleriaMobil', 'altres'"
)

OLD_POI_LAYERS = (
    "'busStop', 'envasos', 'paper', 'vidre', 'organica', 'rebuig', 'illa', 'deixalleria', 'altres'"
)


def upgrade() -> None:
    op.drop_constraint("ck_pois_layer_valid", "pois", type_="check")
    op.create_check_constraint("ck_pois_layer_valid", "pois", f"layer IN ({POI_LAYERS})")


def downgrade() -> None:
    op.execute(f"DELETE FROM pois WHERE layer NOT IN ({OLD_POI_LAYERS})")
    op.drop_constraint("ck_pois_layer_valid", "pois", type_="check")
    op.create_check_constraint("ck_pois_layer_valid", "pois", f"layer IN ({OLD_POI_LAYERS})")
