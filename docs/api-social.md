# Social API: neighbourhoods, official updates, share posts and `/posts`

What section 1 of [integration-contract.md](integration-contract.md) added to the backend (migration `0006`). The basics (base URL, auth, errors, pagination) are the same as in [api.md](api.md). When everything is merged, this goes into api.md.

"Profile" means a token plus a finished onboarding. "Staff" means the `reports:moderate` permission (listed in `GET /me` → `permissions`).

## New fields on existing responses

| Where | Field | Notes |
|---|---|---|
| `UserProfile` (`/me`), `ProfileResponse`, `UserSummary`, `AuthorSummary` | `neighborhood` | String or `null`. Every report's `author` has it too |
| `ReportSummary`, so also `ReportDetail`, `MapPin`, `NearbyReport`, `TrendingReport` | `updates` | `[OfficialUpdateOut]`, oldest first. Always present (`[]` when there are none), in every list, the map, the feed and the detail. You don't need an extra request per report |
| `ProfileResponse` (`/users/{username}`, `/users/by-id/{id}`) | `points`, `level`, `streak_days`, `week_stats` | That person's points: the same numbers `/me/points` (`points`, `level`, `streak_days`) and `/me/stats/weekly` give them. See [Users](#users) |
| `CommentOut` | `edited_at` | `null` until the author edits it |
| `CommentOut` | `is_official` | `true` when city hall staff wrote it: pin and highlight it |
| `CommentOut` | `can_edit` | Only the author. Moderators and the report's author can delete (`can_delete`), never edit |

## Endpoints

### Users
| Method | Path | Auth | Notes |
|---|---|---|---|
| PUT | `/me` | Token | Also accepts `neighborhood` (up to 80 characters, trimmed). `null` clears it. Use the same names as the reports' `neighborhood` (e.g. `Pardinyes`, `Centre Històric`), or the neighbourhood feed won't match |
| GET | `/users/{username}` | Optional | As before, plus the person's points (below) |
| GET | `/users/by-id/{user_id}` | Optional | The same response as `/users/{username}`. For when you only have an id, like a report's `author.id` |
| GET | `/users/active?hours=24&limit=20` | Optional | `{"items": [UserSummary]}`. People with any activity in the last `hours` (1–168), most recent first, without you. `limit` 1–50. Not paginated |
| GET | `/users/{username}/posts` | Optional | That person's reports and share posts, mixed, newest first. Paginated like `/posts` |

`ProfileResponse` now also has the person's points, for their public profile. They're the same numbers that person sees in `GET /me/points` and `GET /me/stats/weekly`:

```jsonc
{"id": "…", "username": "marta.pardinyes", "…": "…", "report_count": 12, "follows_you": false,
 "points": 1430,            // everything earned, with the 25 welcome points (not the balance)
 "level": 4,                // 1 to 5
 "streak_days": 6,          // 0 when the streak is broken; still alive if they acted yesterday
 "week_stats": {"bus_trips": 3, "recycled_kg": 2.4, "reports": 1, "resolved_reports": 0}}  // last 7 days, ActivityStats.fromJson
```

A person with no actions has `points: 25`, `level: 1`, `streak_days: 0` and zeros in `week_stats`.

### Comments
| Method | Path | Auth | Notes |
|---|---|---|---|
| POST | `/reports/{id}/comments` | Profile | As before. A staff member's comment comes back with `is_official: true` |
| PATCH | `/reports/{id}/comments/{comment_id}` | Profile, author only | `{"body": "..."}`, 1–2000 characters. Sets `edited_at`. Returns `CommentOut` |

### City hall's official updates
| Method | Path | Auth | Notes |
|---|---|---|---|
| POST | `/reports/{id}/updates` | Staff | `{"stage": "open" \| "in_progress" \| "resolved", "message": "..."}` (1–2000). **Also sets the report's status to `stage`**, with the same side effects as any status change. Posting the current stage again just adds a message. Returns **201** with `OfficialUpdateOut` |
| GET | `/reports/{id}/updates` | Optional | `{"items": [OfficialUpdateOut]}`, oldest first, not paginated. The same list as the report's `updates` |

`OfficialUpdateOut = {id, stage, message, created_at, author: AuthorSummary | null}`. `author` is `null` if the staff account was deleted (the update stays).

To show the staff tools, check `permissions` in `GET /me` for `reports:moderate`. For staff, posting an update is the way to change a report's status with a message; `PATCH /reports/{id}` with `status` still works, without a message.

### Share posts
| Method | Path | Auth | Notes |
|---|---|---|---|
| POST | `/shares` | Profile | `{"kind": "stats" \| "wrap" \| "achievement", "text"?: "...", "payload": {...}}`. Returns **201** with `ShareOut` |
| DELETE | `/shares/{id}` | Profile: author or staff | 204 |
| POST · DELETE | `/shares/{id}/like` | Profile | Like or unlike. Safe to repeat. Returns `{liked, like_count}`. You can like your own posts |

- `text`: optional, up to 500 characters (trimmed).
- `payload`: a JSON object, up to 10 KB, stored and returned exactly as sent. For `stats`, send `ActivityStats.toJson()` (`bus_trips`, `recycled_kg`, `reports`, `resolved_reports`). For `wrap`, send the JSON of `GET /me/wrap/monthly`.
- `ShareOut = {id, kind, text, payload, author: AuthorSummary, like_count, liked_by_me, created_at}`. `liked_by_me` is `false` when anonymous.
- Likes on **reports** are still the support vote (`PUT /reports/{id}/vote`). Only share posts have these likes.

### The app's feed
| Method | Path | Auth | Notes |
|---|---|---|---|
| GET | `/posts?scope=explore` | Optional | Everything. `explore` is the default |
| GET | `/posts?scope=following` | Profile | People you follow, plus yourself |
| GET | `/posts?scope=neighborhood&neighborhood=…` | Optional | Reports **in** that neighbourhood (the report's `neighborhood`), and share posts by people who **live** there (the author's `neighborhood`). `neighborhood` defaults to yours |

All three are newest first and paginated (`cursor`, `limit` 1–50, as in api.md), with reports and shares mixed in one list:

```json
{
  "items": [
    {"type": "share", "share": {"id": "…", "kind": "stats", "payload": {"bus_trips": 4, "…": "…"}, "…": "…"}},
    {"type": "report", "report": {"id": "…", "incident_type": "contenidorPle", "updates": [], "…": "…"}}
  ],
  "next_cursor": "…"
}
```

Read `type` first, then the field of the same name. `report` is a full `ReportSummary` (with `my_vote`, `updates`, …) and `share` is a `ShareOut`.

## Error codes

| HTTP | `detail` | What the app should do |
|---|---|---|
| 401 | `not_authenticated` | `/posts?scope=following` and every Profile route without a token: log in, or show `explore` |
| 403 | `onboarding_required` | Send the user to the username screen |
| 403 | `not_allowed` | Not your comment (PATCH), not staff (official updates), not your share and not staff (DELETE). Hide the action |
| 404 | `user_not_found`, `report_not_found`, `comment_not_found`, `share_not_found` | Show "not found" and go back |
| 422 | `neighborhood_required` | `scope=neighborhood` with no `neighborhood` and none on your profile: ask the user to choose one (`PUT /me`) |
| 422 | Field errors | Bad `stage`, `kind`, empty `message`/`body`, `text` over 500 characters, `payload` not an object. `detail[].msg` contains `payload_too_large` when `payload` is over 10 KB |
| 400 | `invalid_cursor` | Reload the list from the start |
