"""Signed QR codes and the QR_SECRET setting."""

import hashlib
import hmac
import logging

import pytest
from pydantic import ValidationError

from app.core.config import DEV_QR_SECRET, Settings
from app.models.enums import PlaceKind
from app.services.qr import make_code, parse_code, signature

DB = "postgresql+asyncpg://u:p@h/d"
SECRET = "test-secret"


def test_code_format_and_signature():
    code = make_code("bus", "L3-12", SECRET)
    expected = hmac.new(SECRET.encode(), b"bus:L3-12", hashlib.sha256).hexdigest()[:16]
    assert code == f"lleida:bus:L3-12:{expected}"
    assert signature(PlaceKind.BUS, "L3-12", SECRET) == expected


def test_valid_code_is_parsed():
    parsed = parse_code(make_code("comerc", "fleca-cappont", SECRET), SECRET)
    assert (parsed.kind, parsed.place_id) == (PlaceKind.COMERC, "fleca-cappont")
    # Scanners may add spaces, or capitals in the signature.
    head, sig = make_code("bus", "L3-12", SECRET).rsplit(":", 1)
    assert parse_code(f" {head}:{sig.upper()} ", SECRET) is not None


@pytest.mark.parametrize(
    "code",
    [
        "lleida:bus:L3-12:Parada Rambla Ferran",  # the app's old unsigned format
        "lleida:comerc:fleca-cappont:Fleca Cappont",
        "lleida:bus:L3-12",
        "",
        "hello",
        "other:bus:L3-12:0000000000000000",
    ],
)
def test_unsigned_or_malformed_codes_are_rejected(code):
    assert parse_code(code, SECRET) is None


def test_tampered_codes_are_rejected():
    sig = signature("bus", "L3-12", SECRET)
    assert parse_code(f"lleida:bus:L1-05:{sig}", SECRET) is None  # another stop
    assert parse_code(f"lleida:comerc:L3-12:{sig}", SECRET) is None  # another kind
    assert parse_code(f"lleida:tram:L3-12:{sig}", SECRET) is None  # unknown kind
    assert parse_code(make_code("bus", "L3-12", "another-secret"), SECRET) is None


# --- QR_SECRET -----------------------------------------------------------------------------


def test_qr_secret_is_required_in_production():
    with pytest.raises(ValidationError, match="QR_SECRET is required"):
        Settings(database_url=DB, environment="production", qr_secret="")
    with pytest.raises(ValidationError, match="QR_SECRET is required"):
        Settings(database_url=DB, environment="production", qr_secret=DEV_QR_SECRET)
    settings = Settings(database_url=DB, environment="production", qr_secret="s3cret")
    assert settings.qr_secret == "s3cret"


def test_development_default_warns(caplog):
    with caplog.at_level(logging.WARNING, logger="app.core.config"):
        settings = Settings(database_url=DB, qr_secret="")
    assert settings.qr_secret == DEV_QR_SECRET
    assert "QR_SECRET is not set" in caplog.text
