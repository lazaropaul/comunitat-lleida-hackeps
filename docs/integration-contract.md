# Contract for removing the app's mock data

> **Implemented.** This was the plan agreed before building it. The current API is documented in [api.md](api.md) and its area guides ([api-social.md](api-social.md), [api-points.md](api-points.md), [api-ai.md](api-ai.md)), which also list the small choices made where this contract was silent. Section 3's containers added by users were left out on purpose: the map section of the app isn't changed.

The API that replaces everything the Flutter app still fakes (see the list in [frontend-backend-integration.md](frontend-backend-integration.md)). The backend and the app were built against this at the same time.

Same rules as the existing API: errors are `{"detail": "<code>"}`, lists are `{"items": [...], "next_cursor": ...}`, times are UTC ISO 8601, and ids are UUID strings. "Profile" means a token plus a finished onboarding; "Staff" means the `reports:moderate` permission.

**Decisions taken here**
- **Likes on reports are the support vote** (as today). The app hides its separate heart on report posts; share posts have their own likes.
- **Share posts exist on the backend** (`shares`), and the app's feed reads reports and shares from one endpoint, `/posts`.
- **Points are calculated only on the server.** The app shows what the server answers.

---

## 1. Social (migration `0006`)

### Users
- `PUT /me` also accepts `neighborhood` (≤ 80 characters; `null` clears it).
- `neighborhood` is added to `UserProfile`, `ProfileResponse`, `UserSummary` and `AuthorSummary` (so every report's `author` has it).
- `GET /users/by-id/{user_id}`: Optional auth. Same response as `/users/{username}`. 404 `user_not_found`.
- `GET /users/active?hours=24&limit=20`: Optional auth. `{"items": [UserSummary]}`. The people with any activity (as actor in `activity_events`) in the last `hours` (1–168), most recent first, without the caller. Not paginated.

### Comments
- `CommentOut` gains `edited_at` (or null), `is_official` and `can_edit` (only the author).
- `POST /reports/{id}/comments` sets `is_official = true` when the caller is Staff.
- `PATCH /reports/{id}/comments/{comment_id}` with `{body}` (1–2000): Profile, only the author (403 `not_allowed`). Sets `edited_at`. Returns `CommentOut`. 404 `comment_not_found`.

### City hall official updates
- Table `official_updates`: `id`, `report_id` (cascade), `author_id` (set null), `stage` (`open` | `in_progress` | `resolved`), `message` (1–2000), `created_at`.
- `POST /reports/{id}/updates` with `{stage, message}`: **Staff** (403 `not_allowed`). Changes the report's status through `app.services.report_status.change_report_status`, the one helper every status change uses. Returns `OfficialUpdateOut`.
- `GET /reports/{id}/updates`: Optional auth, oldest first, not paginated.
- `OfficialUpdateOut = {id, stage, message, created_at, author: AuthorSummary | null}`.
- **Every `ReportSummary` gains `updates: [OfficialUpdateOut]`**, oldest first: lists, map pins and detail. Load them for a whole page in one query (no N+1).

### Share posts
- Table `shares`: `id`, `author_id` (cascade), `kind` (`stats` | `wrap` | `achievement`), `text` (≤ 500, nullable), `payload` (JSONB object, ≤ 10 KB), `like_count`, `created_at`. Table `share_likes` (`user_id`, `share_id`, `created_at`).
- `payload` is what the app sends: for `stats`, the app's `ActivityStats.toJson()` (`bus_trips`, `recycled_kg`, `reports`, `resolved_reports`); for `wrap`, the same JSON as `GET /me/wrap/monthly`.
- `POST /shares` with `{kind, text?, payload}`: Profile. Returns `ShareOut`.
- `DELETE /shares/{id}`: the author or Staff. 204. 404 `share_not_found`.
- `POST` / `DELETE /shares/{id}/like`: Profile. `{liked, like_count}`. Safe to repeat.
- `ShareOut = {id, kind, text, payload, author: AuthorSummary, like_count, liked_by_me, created_at}`.

### The app's feed
- `GET /posts?scope=explore|following|neighborhood&neighborhood=…`: newest first, paginated, reports and shares mixed.
  - `explore`: everything. Optional auth.
  - `following`: people you follow, plus yourself. Profile.
  - `neighborhood`: reports in that neighbourhood, and shares by people who live there. `neighborhood` defaults to yours; 422 `neighborhood_required` if there's neither.
- `GET /users/{username}/posts`: the same items, by one person.
- Each item is `{"type": "report", "report": ReportSummary}` or `{"type": "share", "share": ShareOut}`.

## 2. Points, rankings and rewards (migration `0007`)

### The points ledger
- `civic_actions` is a **hypertable** on `occurred_at`: one row per points award, with `user_id`, `action`, `base_points`, `streak_bonus`, `surprise_bonus`, `verified_bonus`, `challenge_bonus`, `total`, `verified`, `report_id` and `place_id` (both nullable).
- `action` values: `report`, `confirm_report`, `report_resolved`, `recycle`, `public_transport`, `walk`, `local_shop`, `share_stats`. They're the app's `CivicActionType` names in snake_case.
- The rules are the app's `PointsEngine` (lleida_map/lib/features/feed/gamification/points_engine.dart):
  - Base points: report 20, confirm 5, resolved 30, recycle 10, bus 8, walk 5, local shop 12, share 5.
  - Streak bonus: +10% per day of streak, up to 10 days.
  - Surprise: a 20% chance of ×2 (70%), ×3 (25%) or ×5 (5%) of the base.
  - A verified (QR) action adds its base again.
  - 25 welcome points.
  - Levels start at 0, 100, 300, 700 and 1500.
- **Awarded automatically, in the same transaction:**
  - `report`, to the author when a report is created.
  - `confirm_report`, the first time someone supports a report (never twice for the same report).
  - `report_resolved`, to the author the first time the report becomes `resolved`, in `change_report_status`.
- **Days and streaks** use Europe/Madrid days. A streak is the number of consecutive days with at least one action, ending today or yesterday. Freezes: you earn one per 7 days of streak (2 at most), and a freeze covers one missed day automatically.

### Endpoints
- `POST /actions` with `{action, qr_code?}`: Profile. Returns `ActionResult`.
  - Only `recycle`, `public_transport`, `walk`, `local_shop` and `share_stats`. The others get 422 `action_is_automatic`.
  - A valid `qr_code` of the right kind (`bus` for `public_transport`, `comerc` for `local_shop`) makes the action verified. A bad one is 422 `invalid_qr`. `local_shop` needs one: 422 `qr_required`.
  - Limits answer 429:
    - `daily_limit_reached`: unverified recycle and bus 3 times a day each, walk 10, share 1.
    - `place_used_recently`: the same bus stop once an hour, the same shop once a day.
- `ActionResult = {action, base_points, streak_bonus, surprise_bonus, verified_bonus, challenge_bonus, total, verified, place: {id, kind, name} | null, occurred_at, points, balance, level, streak_days}`. The last four are the totals after this action.
- `GET /me/actions?limit=20`: Profile. Your latest awards, newest first, as `ActionResult`. The app uses it to show the points the server gave for a report or a support vote.
- `GET /me/points`: Profile.
  - Returns `{points, balance, level, next_level_points, streak_days, streak_freezes, actions_today}`.
  - `points` is everything earned, including the welcome points. `balance` is points minus what vouchers cost.
- `GET /challenges/today`: Optional auth.
  - Returns `{action, goal, progress, reward_points, completed}`. `progress` is 0 when anonymous.
  - The same for everyone on a given day (worked out from the date). Completing it adds `reward_points` as the `challenge_bonus` of the action that completes it.
- `GET /me/stats/weekly`: Profile. `{bus_trips, recycled_kg, reports, resolved_reports}` for the last 7 days.
  - `bus_trips` counts `public_transport` actions.
  - `recycled_kg` is 1.2 per `recycle`.
  - `reports` is reports you created. `resolved_reports` is your reports resolved in the window.
- `GET /me/wrap/monthly?month=YYYY-MM` (default: this month): Profile. The exact keys of the app's `MonthlyWrap.fromJson`:
  - `month` ("2026-11-01")
  - `stats` (as above)
  - `points` (earned that month)
  - `kudos_received` (support votes on your reports that month)
  - `longest_streak`
  - `top_category` (the app's incident type name you reported most; `altres` if none)
  - `favourite_stop` (the name of the bus stop you scanned most, or `""`)
  - `neighborhood` (yours, or `"Lleida"`)
  - `top_percent` (1–100, your rank among users by points that month)
  - `archetype` and `archetype_description`: from simple rules on the stats for now; the AI replaces them later.
- `GET /rankings/neighborhoods?days=30`: Optional auth. `{"items": [{neighborhood, points, active_neighbours}]}` by users' neighbourhood, highest first.
- `GET /rankings/users?scope=city|neighborhood&neighborhood=…&days=30&limit=50`: Optional auth.
  - Returns `{"items": [{position, user: AuthorSummary, points}], "me": {position, user, points} | null}`.
  - `neighborhood` defaults to yours.
  - Both rankings read a **continuous aggregate** of daily points per user.

### Rewards and vouchers
- `rewards` table, with today's 6 rewards from the app's demo as data: `id`, `shop`, `title`, `cost`, `neighborhood`, `kind` (`food` | `culture` | `sport` | `shop` | `transport`) and `active`.
- `GET /rewards`: `{"items": [RewardOut]}` (active ones).
- `POST /rewards/{id}/redeem`: Profile. Checks the balance and creates the voucher in one transaction, serialized per user. 409 `not_enough_points`, 404 `reward_not_found`. Returns `VoucherOut`.
- `GET /me/vouchers`: Profile, newest first, not paginated.
- `VoucherOut = {code, reward: RewardOut, created_at, expires_at, used_at}`.
  - `code` is `LL-XXX-XXX`: random, unambiguous capitals and digits.
  - A voucher is valid for 30 days.
- `POST /vouchers/{code}/use`: shop staff, the `vouchers:validate` permission. Returns `VoucherOut`. 404 `voucher_not_found`, 409 `voucher_used` or `voucher_expired`.

### QR codes
- `places` table: `id` (text, e.g. `L3-12`, `fleca-cappont`), `kind` (`bus` | `comerc`), `name`, `active`. A few demo places are added as data.
- **Signed format: `lleida:<kind>:<place_id>:<sig>`.** `sig` is the first 16 hex characters of HMAC-SHA256(`QR_SECRET`, `"<kind>:<place_id>"`).
  - The name isn't in the code: the server returns it in `ActionResult.place`.
  - Old unsigned codes are rejected.
- `QR_SECRET` is a new setting. In development it has a default and logs a warning; it's required when `ENVIRONMENT=production`.
- `GET /places/{place_id}/qr`: Staff. Returns `{place_id, kind, name, code}` for printing. `scripts/print_qr_codes.py` prints all of them.

## 3. Later (second wave)
- `GET /pois?bbox=…` and `POST /pois` for containers added by users.
- AI: the "how it affects each person" perspectives per report, and the monthly archetype, generated with Claude.
