#!/usr/bin/env python3
"""Regenera assets/osm_pois_snapshot.json, la còpia d'OpenStreetMap que porta
l'app per mostrar els punts a l'instant la primera vegada que s'obre.

Fa servir exactament la consulta de lib/data/overpass_poi_repository.dart i
desa el mateix format compacte que la memòria cau de l'app.

Ús (des de lleida_map/):  python3 tool/update_osm_snapshot.py
Dades © OpenStreetMap contributors, llicència ODbL.
"""
import json
import pathlib
import re
import sys
import time
import urllib.parse
import urllib.request

ROOT = pathlib.Path(__file__).resolve().parent.parent
DART = (ROOT / "lib/data/overpass_poi_repository.dart").read_text(encoding="utf-8")
OUT = ROOT / "assets/osm_pois_snapshot.json"

bbox = re.search(r"static const _bbox = '([^']+)';", DART).group(1)
query = re.search(r"static const _query = '''\n(.*?)''';", DART, re.S).group(1)
query = query.replace("$_bbox", bbox)
keep = set(re.findall(r"'([a-z_:]+)'", re.search(r"_keepTags = \{(.*?)\};", DART, re.S).group(1)))

ENDPOINTS = ["https://overpass-api.de/api/interpreter",
             "https://overpass.kumi.systems/api/interpreter"]


def download():
    body = urllib.parse.urlencode({"data": query}).encode()
    for attempt, wait in enumerate([0, 15, 45]):
        time.sleep(wait)
        for url in ENDPOINTS:
            req = urllib.request.Request(url, data=body, headers={"User-Agent": "lleida-civic-dev/0.1"})
            try:
                with urllib.request.urlopen(req, timeout=180) as r:
                    return json.load(r)["elements"]
            except Exception as e:  # servidor saturat: es torna a provar
                print(f"  {url}: {e}", file=sys.stderr)
    sys.exit("No s'ha pogut descarregar d'Overpass")


def compact(e):
    c = e.get("center") or {}
    tags = e.get("tags", {})
    return {
        "type": e["type"], "id": e["id"],
        "lat": e.get("lat", c.get("lat")), "lon": e.get("lon", c.get("lon")),
        "tags": {k: str(v) for k, v in tags.items() if k in keep or k.startswith("recycling:")},
    }


elements = [compact(e) for e in download()]
OUT.parent.mkdir(exist_ok=True)
OUT.write_text(json.dumps({
    "fetched_at": time.strftime("%Y-%m-%dT%H:%M:%SZ", time.gmtime()),
    "source": "© OpenStreetMap contributors (ODbL)",
    "elements": elements,
}, ensure_ascii=False, separators=(",", ":")), encoding="utf-8")
print(f"{len(elements)} elements -> {OUT.relative_to(ROOT)} ({OUT.stat().st_size // 1024} KB)")
