"""Signed QR codes for bus stops and shops: `lleida:<kind>:<place_id>:<sig>`.

`sig` is the first 16 hex characters of HMAC-SHA256(QR_SECRET, "<kind>:<place_id>"), so
only the server can make a valid code and a printed one can't be edited into another
place. The place's name isn't in the code: the server knows it.
"""

import hashlib
import hmac
import re
from dataclasses import dataclass

from app.core.config import get_settings
from app.models.enums import PlaceKind

PREFIX = "lleida"
SIG_LENGTH = 16
PLACE_ID_PATTERN = re.compile(r"^[A-Za-z0-9_-]{1,60}$")


@dataclass(frozen=True)
class QrCode:
    kind: PlaceKind
    place_id: str


def signature(kind: PlaceKind | str, place_id: str, secret: str | None = None) -> str:
    key = (secret or get_settings().qr_secret).encode()
    message = f"{PlaceKind(kind).value}:{place_id}".encode()
    return hmac.new(key, message, hashlib.sha256).hexdigest()[:SIG_LENGTH]


def make_code(kind: PlaceKind | str, place_id: str, secret: str | None = None) -> str:
    return f"{PREFIX}:{PlaceKind(kind).value}:{place_id}:{signature(kind, place_id, secret)}"


def parse_code(raw: str, secret: str | None = None) -> QrCode | None:
    """The place in a validly signed code, or None: a bad format, a bad signature, or an
    old unsigned `lleida:bus:<id>:<name>` code."""
    parts = raw.strip().split(":")
    if len(parts) != 4 or parts[0] != PREFIX:
        return None
    _, kind, place_id, sig = parts
    if kind not in {k.value for k in PlaceKind} or not PLACE_ID_PATTERN.match(place_id):
        return None
    if not hmac.compare_digest(sig.lower(), signature(kind, place_id, secret)):
        return None
    return QrCode(PlaceKind(kind), place_id)
