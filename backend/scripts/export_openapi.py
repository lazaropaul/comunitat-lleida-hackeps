"""Write the API schema to docs/openapi.json for the Flutter team.

    uv run python scripts/export_openapi.py

Generate a Dart client from it, for example:
    openapi-generator generate -i docs/openapi.json -g dart-dio -o lib/api
"""

import json
import sys
from pathlib import Path

BACKEND = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(BACKEND))

from app.main import app  # noqa: E402

OUT = BACKEND.parent / "docs" / "openapi.json"

if __name__ == "__main__":
    OUT.write_text(json.dumps(app.openapi(), indent=2, ensure_ascii=False) + "\n")
    print(f"Wrote {OUT.relative_to(BACKEND.parent)} ({len(app.openapi()['paths'])} paths)")
