# Comunitat Lleida API: guide for the app

How the Flutter app talks to the backend. The full, exact schema is in [openapi.json](openapi.json), and the backend serves an interactive version at `/docs`. You can generate a Dart client from it:

```bash
openapi-generator generate -i docs/openapi.json -g dart-dio -o lib/api
```

Regenerate the file after backend changes with `uv run python scripts/export_openapi.py` (from `backend/`).

## Basics

| Topic | Rule |
|---|---|
| Base URL | Local: `http://10.0.2.2:8000` (Android emulator) or `http://<your-PC-IP>:8000` (phone on the same Wi-Fi) |
| Auth | `Authorization: Bearer <Auth0 access token>`. Log in with `audience: https://api.comunitat-lleida`. See [auth-flow.md](auth-flow.md) |
| Public routes | Work without a token. With one, they add personal fields (`liked_by_me`, `is_following`, …) |
| Errors | JSON `{"detail": "<code>"}`. Show a message based on the code (list below) |
| Times | ISO 8601 in UTC (`2026-11-28T17:30:00Z`). Convert to local time in the app |
| Photo URLs | Relative (`/media/reports/…jpg`). Put the base URL in front. They're served from the database (`GET /media/…`, public, no token) and never change, so cache them forever: the response says `Cache-Control: immutable` and has an `ETag`. A deleted photo returns 404 |
| Ids | UUID strings |

### Pagination (infinite scroll)

Lists return `{"items": [...], "next_cursor": "..."}`. To load more, call the same URL with `?cursor=<next_cursor>`. When `next_cursor` is `null`, you've reached the end. `?limit=` takes 1–50 (default 20). Never build cursors yourself.

## First login

1. Log in with Auth0, then call `GET /me`.
2. If `needs_onboarding` is `true`, show the "choose a username" screen and send `PUT /me` with `{"username": "...", "display_name": "..."}`.
   - Usernames are 3–30 characters: letters, numbers, `_` and `.`. They're lowercased automatically.
   - **409** `username_taken`: ask for another one.
3. `GET /me` also returns `permissions`. If it contains `reports:moderate`, show the city hall staff tools.

## Endpoints

### Me and users
| Method | Path | Auth | Notes |
|---|---|---|---|
| GET | `/me` | Token | `needs_onboarding`, `user`, `permissions` |
| PUT | `/me` | Token | Create or update the profile. Only the fields you send change |
| GET | `/users/{username}` | Optional | Profile with counts, plus `is_me`, `is_following` and `follows_you` |
| GET | `/users/{username}/reports` | Optional | Paginated, newest first |
| GET | `/users/{username}/followers` · `/following` | Optional | Paginated, with `is_following` on each person |
| POST · DELETE | `/users/{username}/follow` | Profile | Follow or unfollow. Safe to repeat. Returns `{following, follower_count}` |

### Reports
| Method | Path | Auth | Notes |
|---|---|---|---|
| GET | `/reports` | Optional | Filters: `incident_type`, `category`, `status` (repeat for several values), `neighborhood`; `sort=recent\|popular`; paginated |
| POST | `/reports` | Profile | The app sends `{incident_type, latitude, longitude, poi_id?, description?, address?, neighborhood?}`. `title` defaults to the type's label and `category` is derived. Older clients can send `category` instead of `incident_type`. Must be inside Lleida |
| GET | `/reports/{id}` | Optional | Detail with `photos` and the flags `can_edit`, `can_change_status` and `can_delete` |
| PATCH | `/reports/{id}` | Profile | The author can change anything. Staff (`reports:moderate`) can change only `status` |
| DELETE | `/reports/{id}` | Profile | Author or staff |
| POST | `/reports/{id}/photos` | Author | `multipart/form-data`, field `files` (one or more). JPEG, PNG or WebP, up to 10 MB each, 6 per report |
| DELETE | `/reports/{id}/photos/{photo_id}` | Profile | Author or staff |

**Creating a report with photos:** first `POST /reports`, then `POST /reports/{id}/photos`. With `image_picker`, set `imageQuality` so iPhone HEIC photos are saved as JPEG.

**Before creating one**, you can call `GET /reports/nearby?lat=…&lng=…&radius_m=50&category=…&status=open` and ask "Is it one of these?". That avoids duplicate reports.

### Likes and comments
| Method | Path | Auth | Notes |
|---|---|---|---|
| PUT | `/reports/{id}/vote` | Profile | `{"vote": "support" \| "no_support" \| null}`. **One vote per person**: a new vote replaces the old one, and `null` removes it. Safe to repeat. Not on your own report. Returns `{my_vote, like_count, no_support_count}` |
| POST · DELETE | `/reports/{id}/like` | Profile | Older shortcut for voting `support` and removing it. Same vote as above |
| GET | `/reports/{id}/likes` | Optional | Who liked it, paginated |
| GET | `/reports/{id}/comments` | Optional | Oldest first, paginated, with `can_delete` on each comment |
| POST | `/reports/{id}/comments` | Profile | `{body}`, 1–2000 characters |
| DELETE | `/reports/{id}/comments/{comment_id}` | Profile | The comment's author, the report's author, or staff |

### Feed, explore and map
| Method | Path | Auth | Notes |
|---|---|---|---|
| GET | `/feed` | Profile | Reports from people you follow, plus your own. Empty means "follow people", so show explore |
| GET | `/explore` | Optional | Trending: `window=24h\|7d\|30d`, plus `category` and `status` filters |
| GET | `/reports/map` | Optional | `bbox=minLng,minLat,maxLng,maxLat` for the visible area, plus the same filters as `/reports`. **Each pin is a full report** (type, `poi_id`, status, description, cover photo, author, votes, `my_vote`), so the map and its cards need only this request. If `truncated` is `true`, more reports exist: zoom in |
| GET | `/reports/nearby` | Optional | `lat`, `lng`, `radius_m` (10–5000). Closest first, with `distance_m` |

### Voice notes (speech to text)

| Method | Path | Auth | Notes |
|---|---|---|---|
| POST | `/transcriptions` | Profile | Multipart: `audio` (≤ 2 MB: WAV, WebM, OGG, MP3, M4A/AAC or FLAC) and optional `language` (`ca`, `es`, `en`; default `ca`). Returns `{"text": "..."}`, transcribed by Google Gemini (`gemini-3.5-transcribe`, smart mode). The language is detected automatically (Catalan or Spanish, whatever the app's language): `language` is accepted but not used as a hint, because a wrong hint made Gemini translate. Neither Google (`store=False`) nor the backend keeps the audio. Errors: 413 `audio_too_large`, 415 `unsupported_audio`, 422 `audio_empty` / `no_speech`, 502 `transcription_failed`, 503 `transcription_unavailable` (no `GEMINI_API_KEY`) |

### City statistics (public)
| Method | Path | Notes |
|---|---|---|
| GET | `/stats/summary` | Headline numbers: totals, % resolved, this week compared with last week |
| GET | `/stats/timeline` | `days`, `bucket=day\|week`, plus `category` and `neighborhood` filters. One point per bucket, with gaps as 0, ready for a chart |
| GET | `/stats/categories` | All 9 categories: open now, plus created, resolved and likes in the window |
| GET | `/stats/neighborhoods` | Ranked by open reports |
| GET | `/stats/resolution` | Median and average hours to resolve, per category |

### More endpoints, by area
Each guide has the endpoints, shapes, rules and error codes of its area:

| Guide | What's in it |
|---|---|
| [api-social.md](api-social.md) | Users' `neighborhood`, `/users/by-id/{id}`, `/users/active`, editing comments and official comments, **city hall's official updates** (`updates` on every report), **share posts**, and **`/posts`**, the app's feed mixing reports and shares |
| [api-points.md](api-points.md) | **Points** (`civic_actions` ledger, automatic awards, streaks, the daily challenge), `/actions`, `/me/points`, weekly stats, the monthly wrap, **rankings**, **rewards and vouchers**, and **signed QR codes** of bus stops and shops |
| [api-ai.md](api-ai.md) | **Perspectives** ("how it affects each person") per report and the monthly wrap's archetype, generated with Claude, with rule-based texts when there's no `ANTHROPIC_API_KEY` |
| [api-pois.md](api-pois.md) | **Containers added by citizens**: `GET /pois?bbox=…` for the map, `POST /pois` (the app's `Poi.toJson()`, 20 a day), `DELETE /pois/{id}` (author or staff) |

Permissions in the Auth0 token: `reports:moderate` (city hall staff: official updates, status changes, QR codes for printing) and `vouchers:validate` (shop staff: marking vouchers as used).

## Values

- **incident_type** (the app's `IncidentType` names): `contenidorPle`, `contenidorTrencat`, `residusFora`, `paradaMalmesa`, `paradaSenseInfo`, `calcada`, `enllumenat`, `abocament`, `altres`
- **category** (for statistics, derived from the type): `sidewalk`, `bins`, `furniture`, `lighting`, `graffiti`, `trees`, `noise`, `potholes`, `other`
- **vote:** `support` ("I've seen it too"; counted in `like_count`), `no_support` (counted in `no_support_count`)
- **poi_id:** the app's `Poi.id`, for example `osm-node-123456`. `null` means the incident is on the street
- **status:** `open` → `in_progress` → `resolved`

## Error codes

| HTTP | `detail` | What the app should do |
|---|---|---|
| 401 | `not_authenticated`, `invalid_token` | Refresh the token; if that fails, log in again |
| 403 | `onboarding_required` | Send the user to the username screen |
| 403 | `not_allowed`, `moderators_can_only_change_status`, `missing_permission:…` | Hide or disable that action |
| 404 | `user_not_found`, `report_not_found`, `photo_not_found`, `comment_not_found` | Show "not found" and go back |
| 409 | `username_taken` | Ask for another username |
| 409 | `profile_exists_retry`, `upload_conflict_retry` | Retry once |
| 413 | `photo_too_large` | Max 10 MB |
| 415 | `unsupported_image` | Only JPEG, PNG and WebP are accepted |
| 422 | `location_outside_lleida` | The pin must be inside the municipality |
| 422 | `cannot_follow_yourself`, `cannot_like_own_report`, `cannot_vote_own_report`, `too_many_photos (max 6)` | Hide or disable that action |
| 422 | `incident_type_required`, `category_conflicts_with_incident_type` | A bug in the app: send `incident_type` (and no conflicting `category`) |
| 422 | Field errors | FastAPI's standard list: `detail[].loc` names the field |
| 400 | `invalid_cursor` | Reload the list from the start |
| 503 | `auth_unavailable` | Auth0 is unreachable: retry later. Don't log the user out |
