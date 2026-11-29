"""Speech to text with Google Gemini, for incident descriptions dictated in the app.

The app records a short clip and sends it to POST /transcriptions; this module sends it to
Gemini's dedicated speech-to-text model (gemini-3.5-transcribe, Interactions API) and
returns the text. The Gemini key stays on the server (GEMINI_API_KEY). Without a key,
`get_transcriber` returns None and the endpoint answers 503, so the app hides the mic.

Choices, tested with Catalan and Spanish notes (docs/api.md, "Voice notes"):
- The language is detected automatically. People in Lleida dictate in Catalan or Spanish
  whatever the app's language is, and a wrong hint makes it translate (a `ca-ES` hint
  turned Spanish into Catalan) or produce nonsense (an `es-419` hint on Catalan).
- "smart" mode: clean text without filler words. Verbatim dropped words in Catalan.
- The custom vocabulary only has Lleida's proper names: common Catalan words in it made
  Spanish notes start in Catalan.
- store=False: Google doesn't keep the voice notes. They aren't stored here either.
"""

import base64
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
# Usually 1–3 s, but a busy Gemini sometimes took ~50 s in tests.
REQUEST_TIMEOUT_S = 60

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

# The app's languages. Accepted for compatibility, but not sent as a hint (see above).
LANGUAGES = {"ca", "es", "en"}

# Lleida's proper names that a generic model gets wrong. Only names: see above.
LLEIDA_VOCABULARY = [
    "Lleida",
    "Paeria",
    "Seu Vella",
    "Gardeny",
    "Blondel",
    "Rambla Ferran",
    "Rambla d'Aragó",
    "Prat de la Riba",
    "Alcalde Costa",
    "Cappont",
    "Pardinyes",
    "Bordeta",
    "Balàfia",
    "Magraners",
    "Mariola",
    "Secà de Sant Pere",
    "Noguerola",
    "Templers",
    "Ciutat Jardí",
    "Joc de la Bola",
    "Llívia",
    "Raimat",
    "Segre",
]


class TranscriptionFailed(Exception):
    """Gemini didn't answer, or answered with an error."""


class Transcriber(Protocol):
    async def transcribe(self, audio: bytes, mime_type: str, language: str) -> str: ...


class GeminiTranscriber:
    def __init__(self, client: genai.Client, model: str) -> None:
        self._client = client
        self._model = model

    async def transcribe(self, audio: bytes, mime_type: str, language: str) -> str:
        del language  # detected automatically: see the module docstring
        try:
            interaction = await self._client.aio.interactions.create(
                model=self._model,
                store=False,
                input=[
                    {
                        "type": "audio",
                        "data": base64.b64encode(audio).decode("ascii"),
                        "mime_type": mime_type,
                    }
                ],
                generation_config={
                    "transcription_config": {
                        "mode": "smart",
                        "custom_vocabulary": LLEIDA_VOCABULARY,
                    }
                },
            )
        except Exception as error:  # network, quota, busy model, invalid audio…
            logger.warning("Gemini transcription failed: %s", error)
            raise TranscriptionFailed from error
        return (interaction.output_text or "").strip()


@lru_cache
def _transcriber_for(api_key: str, model: str) -> GeminiTranscriber:
    client = genai.Client(
        api_key=api_key,
        # The transcription model is served on v1beta (Gemini docs, "Audio transcription").
        http_options=types.HttpOptions(api_version="v1beta", timeout=REQUEST_TIMEOUT_S * 1000),
    )
    return GeminiTranscriber(client, model)


def get_transcriber() -> Transcriber | None:
    """FastAPI dependency: the Gemini transcriber, or None without a key. Tests override it."""
    settings = get_settings()
    if not settings.gemini_api_key:
        return None
    return _transcriber_for(settings.gemini_api_key, settings.gemini_model)


TranscriberDep = Annotated[Transcriber | None, Depends(get_transcriber)]
