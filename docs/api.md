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
| Photo URLs | Relative (`/media/reports/…jpg`). Put the base URL in front |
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
| GET | `/reports` | Optional | Filters: `category`, `status` (repeat for several values); `sort=recent\|popular`; paginated |
| POST | `/reports` | Profile | `{title, category, latitude, longitude, description?, address?, neighborhood?}`. Must be inside Lleida |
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
| POST · DELETE | `/reports/{id}/like` | Profile | Like means "I've seen it too". Safe to repeat. Not allowed on your own report |
| GET | `/reports/{id}/likes` | Optional | Who liked it, paginated |
| GET | `/reports/{id}/comments` | Optional | Oldest first, paginated, with `can_delete` on each comment |
| POST | `/reports/{id}/comments` | Profile | `{body}`, 1–2000 characters |
| DELETE | `/reports/{id}/comments/{comment_id}` | Profile | The comment's author, the report's author, or staff |

### Feed, explore and map
| Method | Path | Auth | Notes |
|---|---|---|---|
| GET | `/feed` | Profile | Reports from people you follow, plus your own. Empty means "follow people", so show explore |
| GET | `/explore` | Optional | Trending: `window=24h\|7d\|30d`, plus `category` and `status` filters |
| GET | `/reports/map` | Optional | `bbox=minLng,minLat,maxLng,maxLat` for the visible area. If `truncated` is `true`, more reports exist: zoom in |
| GET | `/reports/nearby` | Optional | `lat`, `lng`, `radius_m` (10–5000). Closest first, with `distance_m` |

### City statistics (public)
| Method | Path | Notes |
|---|---|---|
| GET | `/stats/summary` | Headline numbers: totals, % resolved, this week compared with last week |
| GET | `/stats/timeline` | `days`, `bucket=day\|week`, plus `category` and `neighborhood` filters. One point per bucket, with gaps as 0, ready for a chart |
| GET | `/stats/categories` | All 9 categories: open now, plus created, resolved and likes in the window |
| GET | `/stats/neighborhoods` | Ranked by open reports |
| GET | `/stats/resolution` | Median and average hours to resolve, per category |

## Values

- **category:** `sidewalk`, `bins`, `furniture`, `lighting`, `graffiti`, `trees`, `noise`, `potholes`, `other`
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
| 422 | `cannot_follow_yourself`, `cannot_like_own_report`, `too_many_photos (max 6)` | Hide or disable that action |
| 422 | Field errors | FastAPI's standard list: `detail[].loc` names the field |
| 400 | `invalid_cursor` | Reload the list from the start |
| 503 | `auth_unavailable` | Auth0 is unreachable: retry later. Don't log the user out |
