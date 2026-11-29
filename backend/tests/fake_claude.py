"""A fake Claude API for the AI tests (the `claude` fixture in conftest.py).

FakeClaude().client is a real `anthropic.AsyncAnthropic` whose HTTP goes to a handler in
this file, never to the internet: the SDK builds and sends the real request (so tests see
its body and headers) and parses canned responses, errors and timeouts like real ones.
"""

import asyncio
import json

import anthropic
import httpx2

from app.main import app
from app.services.ai import get_ai_client

# Fast SDK retries in tests (the real default backoff is ~0.5 s and more).
NO_WAIT = {"retry-after-ms": "1"}


def message(
    data: dict | str, *, stop_reason: str = "end_turn", model: str = "claude-opus-5-5"
) -> dict:
    """A Messages API response whose text block is `data` (as JSON unless it's a str)."""
    text = data if isinstance(data, str) else json.dumps(data, ensure_ascii=False)
    return {
        "id": "msg_test",
        "type": "message",
        "role": "assistant",
        "model": model,
        "content": [{"type": "text", "text": text}],
        "stop_reason": stop_reason,
        "stop_sequence": None,
        "usage": {"input_tokens": 900, "output_tokens": 300},
    }


def refusal() -> dict:
    body = message("", stop_reason="refusal")
    body["content"] = []
    body["stop_details"] = {"type": "refusal", "category": None, "explanation": None}
    return body


class Status:
    """An HTTP error from the API."""

    def __init__(self, code: int, error_type: str = "api_error"):
        self.code, self.error_type = code, error_type


class Timeout:
    """The connection times out."""


class Slow:
    """Answers, but only after `seconds`."""

    def __init__(self, seconds: float, body: dict):
        self.seconds, self.body = seconds, body


class FakeClaude:
    def __init__(self):
        self.requests: list[httpx2.Request] = []
        self._replies: list = []
        self.client = anthropic.AsyncAnthropic(
            api_key="test-key-not-real",
            base_url="http://claude.test",
            http_client=httpx2.AsyncClient(transport=httpx2.MockTransport(self._handle)),
        )

    def reply(self, *replies) -> None:
        """Queue replies. The last one is repeated for any further request (retries)."""
        self._replies = list(replies)

    @property
    def bodies(self) -> list[dict]:
        return [json.loads(r.content) for r in self.requests]

    async def _handle(self, request: httpx2.Request) -> httpx2.Response:
        self.requests.append(request)
        if not self._replies:
            raise AssertionError("unexpected call to the Claude API")
        reply = self._replies.pop(0) if len(self._replies) > 1 else self._replies[0]
        if isinstance(reply, Timeout):
            raise httpx2.ReadTimeout("timed out", request=request)
        if isinstance(reply, Status):
            error = {"type": "error", "error": {"type": reply.error_type, "message": "test"}}
            return httpx2.Response(reply.code, json=error, headers=NO_WAIT)
        if isinstance(reply, Slow):
            await asyncio.sleep(reply.seconds)
            reply = reply.body
        return httpx2.Response(200, json=reply)


def remove_key() -> None:
    """From now on, no API key (as if ANTHROPIC_API_KEY were removed)."""
    app.dependency_overrides[get_ai_client] = lambda: None


def restore_key(fake: FakeClaude) -> None:
    app.dependency_overrides[get_ai_client] = lambda: fake.client
