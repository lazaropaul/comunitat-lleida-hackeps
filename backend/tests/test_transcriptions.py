"""POST /transcriptions, with a fake Gemini: the real API is never called in tests."""

import pytest

from app.main import app
from app.services.transcription import MAX_AUDIO_BYTES, TranscriptionFailed, get_transcriber

WAV = b"RIFF" + b"\x00" * 60  # the content doesn't matter to the fake


class FakeTranscriber:
    def __init__(self, text: str = "Hi ha un forat a la vorera", fail: bool = False):
        self.text = text
        self.fail = fail
        self.calls: list[tuple[int, str, str]] = []

    async def transcribe(self, audio: bytes, mime_type: str, language: str) -> str:
        self.calls.append((len(audio), mime_type, language))
        if self.fail:
            raise TranscriptionFailed
        return self.text


@pytest.fixture
def gemini(client):
    fake = FakeTranscriber()
    app.dependency_overrides[get_transcriber] = lambda: fake
    return fake


def _audio(data: bytes = WAV, content_type: str = "audio/wav"):
    return {"audio": ("nota.wav", data, content_type)}


async def test_transcribes_a_voice_note(client, gemini, anna, as_user):
    r = await client.post(
        "/transcriptions", files=_audio(), data={"language": "es"}, headers=as_user(anna)
    )
    assert r.status_code == 200, r.text
    assert r.json() == {"text": "Hi ha un forat a la vorera"}
    assert gemini.calls == [(len(WAV), "audio/wav", "es")]


async def test_needs_a_signed_in_user(client, gemini):
    r = await client.post("/transcriptions", files=_audio())
    assert r.status_code == 401
    assert gemini.calls == []


async def test_without_a_gemini_key_it_is_unavailable(client, anna, as_user):
    r = await client.post("/transcriptions", files=_audio(), headers=as_user(anna))
    assert r.status_code == 503
    assert r.json()["detail"] == "transcription_unavailable"


async def test_unknown_languages_fall_back_to_catalan(client, gemini, anna, as_user):
    await client.post(
        "/transcriptions", files=_audio(), data={"language": "xx"}, headers=as_user(anna)
    )
    assert gemini.calls[0][2] == "ca"


@pytest.mark.parametrize(
    ("data", "content_type", "status", "detail"),
    [
        (WAV, "image/png", 415, "unsupported_audio"),
        (b"", "audio/wav", 422, "audio_empty"),
        (b"\x00" * (MAX_AUDIO_BYTES + 1), "audio/wav", 413, "audio_too_large"),
    ],
)
async def test_rejects_bad_audio(client, gemini, anna, as_user, data, content_type, status, detail):
    r = await client.post(
        "/transcriptions", files=_audio(data, content_type), headers=as_user(anna)
    )
    assert r.status_code == status
    assert r.json()["detail"] == detail
    assert gemini.calls == []


async def test_gemini_errors_and_silence(client, gemini, anna, as_user):
    gemini.fail = True
    r = await client.post("/transcriptions", files=_audio(), headers=as_user(anna))
    assert (r.status_code, r.json()["detail"]) == (502, "transcription_failed")

    gemini.fail, gemini.text = False, ""
    r = await client.post("/transcriptions", files=_audio(), headers=as_user(anna))
    assert (r.status_code, r.json()["detail"]) == (422, "no_speech")
