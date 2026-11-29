"""POST /transcriptions: a dictated incident description, as text (Google Gemini)."""

from typing import Annotated

from fastapi import APIRouter, File, Form, HTTPException, UploadFile, status
from pydantic import BaseModel

from app.api.deps import CurrentUserDep
from app.services.transcription import (
    AUDIO_TYPES,
    LANGUAGES,
    MAX_AUDIO_BYTES,
    TranscriberDep,
    TranscriptionFailed,
)

router = APIRouter(tags=["transcriptions"])


class TranscriptionOut(BaseModel):
    text: str


@router.post(
    "/transcriptions",
    response_model=TranscriptionOut,
    responses={
        413: {"description": "`audio_too_large` (over 2 MB)"},
        415: {"description": "`unsupported_audio`"},
        422: {"description": "`audio_empty` or `no_speech`"},
        502: {"description": "`transcription_failed`: Gemini didn't answer"},
        503: {"description": "`transcription_unavailable`: no GEMINI_API_KEY"},
    },
)
async def transcribe(
    audio: Annotated[UploadFile, File(description="A short voice note (WAV, WebM, OGG, MP3…)")],
    user: CurrentUserDep,  # signed in with a profile: nobody spends the Gemini quota anonymously
    transcriber: TranscriberDep,
    language: Annotated[str, Form(description="The app's language: ca, es or en")] = "ca",
) -> TranscriptionOut:
    del user
    if transcriber is None:
        raise HTTPException(status.HTTP_503_SERVICE_UNAVAILABLE, detail="transcription_unavailable")

    mime_type = (audio.content_type or "").split(";")[0].strip().lower()
    if mime_type not in AUDIO_TYPES:
        raise HTTPException(status.HTTP_415_UNSUPPORTED_MEDIA_TYPE, detail="unsupported_audio")

    data = await audio.read(MAX_AUDIO_BYTES + 1)
    if len(data) > MAX_AUDIO_BYTES:
        raise HTTPException(status.HTTP_413_CONTENT_TOO_LARGE, detail="audio_too_large")
    if not data:
        raise HTTPException(status.HTTP_422_UNPROCESSABLE_CONTENT, detail="audio_empty")

    try:
        text = await transcriber.transcribe(
            data, mime_type, language if language in LANGUAGES else "ca"
        )
    except TranscriptionFailed:
        raise HTTPException(status.HTTP_502_BAD_GATEWAY, detail="transcription_failed") from None
    if not text:
        raise HTTPException(status.HTTP_422_UNPROCESSABLE_CONTENT, detail="no_speech")
    return TranscriptionOut(text=text)
