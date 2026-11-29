"""Speech to text with Google Gemini, for incident descriptions dictated in the app.

The app records a short clip and sends it to POST /transcriptions; this module sends it to
Gemini and returns the text. The Gemini key stays on the server (GEMINI_API_KEY). Without a
key, `get_transcriber` returns None and the endpoint answers 503, so the app hides the mic.

Audio is only passed through: it isn't stored here or in the database.
"""

import logging
from functools import lru_cache
from typing import Annotated, Protocol

from fastapi import Depends
from google import genai
from google.genai import types

from app.core.config import get_settings

logger = logging.getLogger(__name__)

# About 60 s of 16 kHz mono WAV, the app's format; compressed formats fit many minutes.
MAX_AUDIO_BYTES = 2 * 1024 * 1024
REQUEST_TIMEOUT_S = 20

# What the app sends (WAV) and what browsers and phones usually record.
AUDIO_TYPES = {
    "audio/wav",
    "audio/x-wav",
    "audio/wave",
    "audio/webm",
    "audio/ogg",
    "audio/mpeg",
    "audio/mp3",
    "audio/mp4",
    "audio/aac",
    "audio/flac",
}

LANGUAGES = {"ca": "Catalan", "es": "Spanish", "en": "English"}

PROMPT = (
    "Transcribe this voice note exactly as spoken. It is a citizen describing a problem in "
    "the street in Lleida (Catalonia) for a city incident report. The speaker most likely "
    "uses {language}, but write whatever language is actually spoken. Return only the "
    "transcription, with normal punctuation: no quotes, labels, translation or comments. "
    "If there is no speech, return an empty response."
)


class TranscriptionFailed(Exception):
    """Gemini didn't answer, or answered with an error."""


class Transcriber(Protocol):
    async def transcribe(self, audio: bytes, mime_type: str, language: str) -> str: ...


class GeminiTranscriber:
    def __init__(self, client: genai.Client, model: str) -> None:
        self._client = client
        self._model = model

    async def transcribe(self, audio: bytes, mime_type: str, language: str) -> str:
        prompt = PROMPT.format(language=LANGUAGES.get(language, LANGUAGES["ca"]))
        try:
            response = await self._client.aio.models.generate_content(
                model=self._model,
                contents=[types.Part.from_bytes(data=audio, mime_type=mime_type), prompt],
                config=types.GenerateContentConfig(temperature=0),
            )
        except Exception as error:  # network, quota, invalid audio…
            logger.warning("Gemini transcription failed: %s", error)
            raise TranscriptionFailed from error
        return (response.text or "").strip()


@lru_cache
def _transcriber_for(api_key: str, model: str) -> GeminiTranscriber:
    client = genai.Client(
        api_key=api_key, http_options=types.HttpOptions(timeout=REQUEST_TIMEOUT_S * 1000)
    )
    return GeminiTranscriber(client, model)


def get_transcriber() -> Transcriber | None:
    """FastAPI dependency: the Gemini transcriber, or None without a key. Tests override it."""
    settings = get_settings()
    if not settings.gemini_api_key:
        return None
    return _transcriber_for(settings.gemini_api_key, settings.gemini_model)


TranscriberDep = Annotated[Transcriber | None, Depends(get_transcriber)]
