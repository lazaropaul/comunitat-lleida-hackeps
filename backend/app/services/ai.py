"""Calling Claude for short texts, with a fallback for every failure.

Used for the report perspectives (app/services/perspectives.py) and the monthly wrap's
archetype (app/services/wrap.py). Each caller has rules that write the same text without
AI: when there is no API key, or the call fails in any way, `generate_json` returns None
and the caller uses them. It never raises and never takes longer than its deadline.

Results are cached by the callers, keyed by a hash of what was sent (`content_hash`).
Docs: docs/api-ai.md.
"""

import asyncio
import hashlib
import json
import logging
from dataclasses import dataclass
from datetime import datetime, timedelta
from functools import lru_cache
from typing import Annotated, Any

import anthropic
from fastapi import Depends

from app.core.config import get_settings

logger = logging.getLogger(__name__)

MODEL = "claude-opus-5-5"
MAX_TOKENS = 2000
# Per HTTP attempt, and one retry: the SDK retries 429, 5xx and connection errors once.
REQUEST_TIMEOUT_S = 20.0
MAX_RETRIES = 1
# A safety refusal is retried server-side on another model instead of just stopping.
FALLBACK_BETA = "server-side-fallback-2026-07-01"
# After a failed attempt, the rules are served for this long before Claude is asked again.
RETRY_AFTER = timedelta(minutes=10)


@lru_cache
def _client_for(api_key: str) -> anthropic.AsyncAnthropic:
    return anthropic.AsyncAnthropic(
        api_key=api_key, timeout=REQUEST_TIMEOUT_S, max_retries=MAX_RETRIES
    )


def get_ai_client() -> anthropic.AsyncAnthropic | None:
    """FastAPI dependency: the Claude client, or None when no key is configured.

    One client per process (it keeps a connection pool). Tests override this.
    """
    api_key = get_settings().anthropic_api_key
    return _client_for(api_key) if api_key else None


AIClientDep = Annotated[anthropic.AsyncAnthropic | None, Depends(get_ai_client)]


@dataclass(frozen=True)
class Generated:
    data: dict[str, Any]
    model: str


def content_hash(payload: dict[str, Any]) -> str:
    """sha256 of the payload as canonical JSON. Include a prompt version in it."""
    encoded = json.dumps(payload, sort_keys=True, ensure_ascii=False, separators=(",", ":"))
    return hashlib.sha256(encoded.encode()).hexdigest()


def should_retry(source: str, created_at: datetime, now: datetime) -> bool:
    """A cached `rules` row is an earlier failure: ask again once RETRY_AFTER has passed."""
    return source != "ai" and now - created_at >= RETRY_AFTER


def json_schema(properties: dict[str, Any]) -> dict[str, Any]:
    """An object schema for structured outputs: every property required, nothing else."""
    return {
        "type": "object",
        "properties": properties,
        "required": list(properties),
        "additionalProperties": False,
    }


async def generate_json(
    client: anthropic.AsyncAnthropic | None,
    *,
    task: str,
    system: str,
    user: str,
    schema: dict[str, Any],
    deadline_s: float,
) -> Generated | None:
    """Ask Claude for one JSON object matching `schema`. None on any failure.

    `task` names the call in logs. The caller still validates the content.
    """
    if client is None:
        return None
    try:
        async with asyncio.timeout(deadline_s):
            response = await client.with_options(
                timeout=REQUEST_TIMEOUT_S, max_retries=MAX_RETRIES
            ).beta.messages.create(
                model=MODEL,
                max_tokens=MAX_TOKENS,
                system=system,
                messages=[{"role": "user", "content": user}],
                output_config={
                    "effort": "low",
                    "format": {"type": "json_schema", "schema": schema},
                },
                betas=[FALLBACK_BETA],
                fallbacks="default",
            )
    except anthropic.RateLimitError:
        logger.warning("AI %s: rate limited, using the rules", task)
        return None
    except anthropic.APIStatusError as exc:
        logger.warning("AI %s: API error %s, using the rules", task, exc.status_code)
        return None
    except anthropic.APITimeoutError:
        logger.warning("AI %s: request timed out, using the rules", task)
        return None
    except anthropic.APIConnectionError:
        logger.warning("AI %s: connection error, using the rules", task)
        return None
    except anthropic.APIError as exc:  # anything else from the SDK, e.g. an unexpected body
        logger.warning("AI %s: %s, using the rules", task, exc.__class__.__name__)
        return None
    except TimeoutError:
        logger.warning("AI %s: no answer within %.0f s, using the rules", task, deadline_s)
        return None

    if response.stop_reason in ("refusal", "max_tokens"):
        logger.warning("AI %s: stopped with %s, using the rules", task, response.stop_reason)
        return None
    text = next((block.text for block in response.content if block.type == "text"), None)
    try:
        data = json.loads(text) if text is not None else None
    except ValueError:
        data = None
    if not isinstance(data, dict):
        logger.warning("AI %s: the answer is not a JSON object, using the rules", task)
        return None
    logger.info(
        "AI %s: %s, %s input + %s output tokens",
        task,
        response.model,
        response.usage.input_tokens,
        response.usage.output_tokens,
    )
    return Generated(data=data, model=str(response.model or MODEL))
