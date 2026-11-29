"""The Claude client: only built with a key, and never called without one."""

import anthropic

from app.core.config import Settings
from app.services import ai

URL = "postgresql+asyncpg://u:p@h/d"


def test_no_key_no_client(monkeypatch):
    settings = Settings(database_url=URL, anthropic_api_key=None)  # even if the env has one
    monkeypatch.setattr(ai, "get_settings", lambda: settings)
    assert ai.get_ai_client() is None


def test_the_key_is_passed_explicitly(monkeypatch):
    settings = Settings(database_url=URL, anthropic_api_key="sk-ant-test-only")
    monkeypatch.setattr(ai, "get_settings", lambda: settings)
    client = ai.get_ai_client()
    assert isinstance(client, anthropic.AsyncAnthropic)
    assert client.api_key == "sk-ant-test-only"
    assert client.max_retries == ai.MAX_RETRIES
    assert ai.get_ai_client() is client  # one per process


async def test_generate_without_a_client_returns_none():
    result = await ai.generate_json(
        None, task="test", system="s", user="u", schema=ai.json_schema({}), deadline_s=1
    )
    assert result is None


def test_content_hash_is_stable():
    assert ai.content_hash({"b": 1, "a": "è"}) == ai.content_hash({"a": "è", "b": 1})
    assert ai.content_hash({"a": 1}) != ai.content_hash({"a": 2})
