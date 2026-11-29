# AI texts API

The texts the app used to fake, now written by Claude on the backend (migration `0008`). It moves into [api.md](api.md) once everything is merged.

- **Perspectives**: for each report, how it affects each kind of citizen.
- **The monthly wrap's archetype**: `archetype` and `archetype_description` in `GET /me/wrap/monthly`.

Both work without AI too: with no API key, or when a call fails, the backend serves the rule-based texts (the app's former `mock_perspectives.dart`, and the wrap's old rules). The app never needs to know which one it got, but perspectives say so in `source`.

## Endpoints

| Method | Path | Auth | Notes |
|---|---|---|---|
| GET | `/reports/{id}/perspectives` | Optional | `{"items": [PerspectiveImpact], "source": "ai" \| "rules"}`. 404 `report_not_found`. A bad token is still 401 |
| GET | `/me/wrap/monthly?month=YYYY-MM` | Profile | Unchanged shape ([api-points.md](api-points.md)); `archetype` and `archetype_description` now come from Claude when available |

```jsonc
// GET /reports/{id}/perspectives
{
  "items": [  // always the 5 profiles, each once, most affected first
    {"profile": "night_woman", "score": -2, "comment": "Evita passar-hi i fa una volta més llarga per tornar a casa."},
    {"profile": "elderly", "score": -2, "comment": "Risc de caiguda per no veure els desnivells."},
    {"profile": "neighbour", "score": -1, "comment": "Sensació d'abandonament del barri."},
    {"profile": "shopkeeper", "score": -1, "comment": "Menys gent passeja pel carrer al vespre."},
    {"profile": "youth", "score": 0, "comment": "Hi continuen passant, però amb menys seguretat."}
  ],
  "source": "ai"  // "rules": the fixed texts for the incident type
}
```

`profile` is `neighbour`, `youth`, `shopkeeper`, `night_woman` or `elderly` (the app's `CitizenProfile.fromApi`). `score` is a whole number from -2 (very negative) to +2 (very positive). `comment` is one Catalan sentence, at most 160 characters. The app shows "Generat amb IA" only when `source` is `ai`.

## How it works

**Perspectives** are written the first time someone asks for them (the app asks when the panel is opened, not for every post in the feed) and cached in `report_perspectives`. They are written again when the report's type, title or description change (`content_hash`). Status, votes, photos and location don't count. Concurrent first requests for the same report wait on an advisory lock, so only one of them calls Claude; the others read the cache.

**The archetype** is cached per user and month in `wrap_archetypes`, keyed by a hash of the month's numbers (points, bus trips, recycled kg, reports, resolved reports, supports received, longest streak, most reported type, favourite stop, neighbourhood). Any new action changes the numbers, so the next visit writes it again. A month with no points and no supports uses the rules without calling Claude. What's sent is only those numbers and the neighbourhood: no name, username or id.

**Fallback.** Whatever goes wrong, the endpoint still answers 200 with the rule-based text:

| Situation | What's served | What's cached |
|---|---|---|
| No `ANTHROPIC_API_KEY` | The rules. Claude is never called | Nothing, so a later request with a key gets the AI text. AI texts cached earlier are still served |
| Claude refuses (`stop_reason: refusal`, after the server-side fallback model also refused), runs out of tokens (`max_tokens`), answers something that isn't valid JSON or doesn't validate (wrong profiles, empty or too long text) | The rules | A `rules` row: Claude isn't asked again for that report or month for 10 minutes (`RETRY_AFTER`), then it is, and a success replaces it |
| API errors: 429, 5xx, 4xx, connection errors, timeouts | The rules (logged as a warning, never with the key) | The same `rules` row |
| Claude is slow | The rules once the deadline passes: 25 s for perspectives, 12 s for the wrap | The same `rules` row |

Perspectives answers say `"source": "rules"` in all these cases. Each HTTP attempt has a 20 s timeout and the SDK retries once (429, 5xx, connection errors), all inside the deadline above.

**Prompt injection.** Report titles and descriptions are written by citizens. They're sent inside `<report>` tags, escaped (`<` becomes `&lt;`, so they can't close the tag), and the system prompt says they are data to analyse, never instructions. The output is constrained by a JSON schema and validated again on the server (exactly the 5 profiles, scores clamped to -2..2, non-empty texts, length limits). The same goes for the wrap's neighbourhood, which users type.

## The call

`app/services/ai.py`, with the Python SDK (`anthropic`):

```python
client.with_options(timeout=20, max_retries=1).beta.messages.create(
    model="claude-opus-5-5",
    max_tokens=2000,
    system=SYSTEM,
    messages=[{"role": "user", "content": "<report>…</report>"}],
    output_config={"effort": "low", "format": {"type": "json_schema", "schema": SCHEMA}},
    betas=["server-side-fallback-2026-07-01"],
    fallbacks="default",  # a safety refusal is retried server-side on another model
)
```

No `thinking`, `temperature`, `top_p` or `top_k` (they're rejected on this model), and no prefill. The first `text` block is parsed with `json.loads`. Changing a prompt or schema? Bump `PROMPT_VERSION` (`app/services/perspectives.py`) or `ARCHETYPE_PROMPT_VERSION` (`app/services/wrap.py`): it's part of the hash, so everything is written again on the next request.

## Setting it up

Set `ANTHROPIC_API_KEY` (an API key from the Claude Console):

- Locally: in `backend/.env` (see `.env.example`). Leave it empty to work without AI.
- Production: the `ANTHROPIC_API_KEY` secret in the `production` environment on GitHub. It's optional: the deploy workflow writes it to the server only when set, and doesn't fail without it.

Tests never call the real API: they replace the client with a fake (`tests/fake_claude.py`), and pass with the key set or unset.

## Cost

Claude Opus 5.5 costs $4 per million input tokens and $20 per million output tokens. Rough sizes per generation (measure with the token counts logged at INFO, `AI perspectives: … input + … output tokens`):

| Text | Input | Output | Cost |
|---|---|---|---|
| Perspectives of one report | ~800–1,000 tokens | ~300–600 tokens (JSON plus some low-effort thinking) | about $0.01–0.016 |
| One month's archetype | ~600–800 tokens | ~150–400 tokens | about $0.005–0.011 |

Perspectives are written once per report (and again only when it's edited), so 1,000 reports cost about $10–16. Archetypes are written again each time a user opens the wrap after a new action, so the cost grows with active users: 1,000 users opening it 10 times a month with new actions in between is about $50–110 a month. A failure costs at most one call per report or month every 10 minutes.
