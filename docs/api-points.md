# Points, rankings and rewards API

Section 2 of [integration-contract.md](integration-contract.md), as built (migration `0007`). It moves into [api.md](api.md) once everything is merged.

Same rules as the rest of the API: errors are `{"detail": "<code>"}`, times are UTC ISO 8601. "Profile" means a token plus a finished onboarding (otherwise 401 `not_authenticated` / 403 `onboarding_required`). "Staff" means the `reports:moderate` permission. Lists that aren't paginated are `{"items": [...]}`.

**Points are calculated only on the server.** The app sends what happened and shows what the server answers. Don't add points locally.

## Endpoints

| Method | Path | Auth | Notes |
|---|---|---|---|
| POST | `/actions` | Profile | `{action, qr_code?}` → **201** `ActionResult`. See [Registering actions](#registering-actions) |
| GET | `/me/actions?limit=20` | Profile | `{"items": [ActionResult]}`, newest first, `limit` 1–50. Includes the automatic awards: read it after creating a report or supporting one to show the points |
| GET | `/me/points` | Profile | `{points, balance, level, next_level_points, streak_days, streak_freezes, actions_today}` |
| GET | `/challenges/today` | Optional | `{action, goal, progress, reward_points, completed}`. `progress` is 0 when anonymous |
| GET | `/me/stats/weekly` | Profile | `{bus_trips, recycled_kg, reports, resolved_reports}`, the last 7 days including today. The same JSON as `ActivityStats.toJson()` |
| GET | `/me/wrap/monthly?month=YYYY-MM` | Profile | The keys of `MonthlyWrap.fromJson`. Default: this month. A bad `month` is 422 |
| GET | `/rankings/neighborhoods?days=30` | Optional | `{"items": [{neighborhood, points, active_neighbours}]}`, highest first. `days` 1–365 |
| GET | `/rankings/users?scope=city\|neighborhood&neighborhood=…&days=30&limit=50` | Optional | `{"items": [{position, user, points}], "me": {position, user, points} \| null}`. `limit` 1–100 |
| GET | `/rewards` | None | `{"items": [RewardOut]}`, active ones, cheapest first |
| POST | `/rewards/{id}/redeem` | Profile | **201** `VoucherOut`. 404 `reward_not_found`, 409 `not_enough_points` |
| GET | `/me/vouchers` | Profile | `{"items": [VoucherOut]}`, newest first |
| POST | `/vouchers/{code}/use` | `vouchers:validate` | 200 `VoucherOut`. 404 `voucher_not_found`, 409 `voucher_used` / `voucher_expired`. A profile isn't needed |
| GET | `/places/{place_id}/qr` | Staff | `{place_id, kind, name, code}`. 404 `place_not_found` |

### Shapes

```jsonc
// ActionResult. The last four are your totals right after this action.
{"action": "public_transport", "base_points": 8, "streak_bonus": 2, "surprise_bonus": 0,
 "verified_bonus": 8, "challenge_bonus": 0, "total": 18, "verified": true,
 "place": {"id": "L3-12", "kind": "bus", "name": "Parada Rambla Ferran"},  // or null
 "occurred_at": "2026-11-29T10:31:00Z", "points": 143, "balance": 83, "level": 2, "streak_days": 3}

// GET /me/points
{"points": 143, "balance": 83, "level": 2, "next_level_points": 300,  // null at level 5
 "streak_days": 3, "streak_freezes": 0, "actions_today": 2}

// RewardOut and VoucherOut
{"id": "r1", "shop": "Fleca Cappont", "title": "Un cafè i un croissant", "cost": 60,
 "neighborhood": "Cappont", "kind": "food", "active": true}
{"code": "LL-7KQ-M3X", "reward": {/* RewardOut */}, "created_at": "…", "expires_at": "…",  // +30 days
 "used_at": null}

// GET /me/wrap/monthly
{"month": "2026-11-01", "stats": {"bus_trips": 13, "recycled_kg": 28.8, "reports": 6, "resolved_reports": 2},
 "points": 1912, "kudos_received": 7, "longest_streak": 12, "top_category": "calcada",
 "favourite_stop": "Parada Av. Prat de la Riba", "neighborhood": "Pardinyes", "top_percent": 16,
 "archetype": "Sentinella de Pardinyes", "archetype_description": "Detectes els problemes…"}
```

- `user` in the rankings is an `AuthorSummary`.
- In `/rankings/users`, ties share a position (1, 2, 2, 4). `me` is your own line even when you're outside `items`. If you have no points in the window it's `{position: <everyone with points> + 1, points: 0}`. It's null when anonymous, or with `scope=neighborhood` for a neighbourhood you don't live in.
- `scope=neighborhood` uses your `users.neighborhood` when `neighborhood` isn't sent. With neither, it's 422 `neighborhood_required`. `scope=city` ignores `neighborhood`.
- `/rankings/neighborhoods` groups by where people live (`users.neighborhood`). People without one aren't counted.
- Rankings count points awarded in the window, without the welcome points.

## Registering actions

`POST /actions` takes only `recycle`, `public_transport`, `walk`, `local_shop` and `share_stats`.

| Answer | When |
|---|---|
| 422 `action_is_automatic` | `report`, `confirm_report` or `report_resolved`: the server awards these itself |
| 422 `invalid_qr` | `qr_code` isn't a valid signed code, is of the wrong kind (`bus` for `public_transport`, `comerc` for `local_shop`), is for an unknown or inactive place, or comes with an action nothing verifies (`recycle`, `walk`, `share_stats`). Old unsigned codes (`lleida:bus:L3-12:Parada Rambla Ferran`) are rejected |
| 422 `qr_required` | `local_shop` without a code. A blank `qr_code` counts as none |
| 429 `daily_limit_reached` | Without a QR code: `recycle` 3 a day, `public_transport` 3, `walk` 10, `share_stats` 1. Verified bus trips don't count towards this |
| 429 `place_used_recently` | The same bus stop again within an hour, or the same shop again on the same day |

**Automatic awards**, in the same transaction as what earns them:
- `report` (20) to the author when a report is created.
- `confirm_report` (5) the first time a user supports a report, through `PUT /reports/{id}/vote` or `POST /reports/{id}/like`. Never twice for the same user and report, even after removing the vote.
- `report_resolved` (30) to the author the first time the report becomes `resolved`. Reopening and resolving again gives nothing.

## The point rules

They're the app's old `PointsEngine`, in `backend/app/services/points_engine.py`.

- **Base points:** report 20, confirm_report 5, report_resolved 30, recycle 10, public_transport 8, walk 5, local_shop 12, share_stats 5.
- **Streak bonus:** +10% of the base per day of streak, up to 10 days, rounded half up. It uses the streak *before* the action, so today's first action uses yesterday's streak.
- **Surprise:** a 20% chance of ×2 (70%), ×3 (25%) or ×5 (5%) of the base. `surprise_bonus` is the extra, for example base × 1 for ×2.
- **Verified (QR):** adds the base again (`verified_bonus`).
- **Daily challenge:** the same for everyone on a Europe/Madrid day, picked from the date. The action that reaches `goal` gets `reward_points` as its `challenge_bonus`. Automatic actions count too, for example supports for a `confirm_report` challenge.
- `total` = base + streak + surprise + verified + challenge.
- **Welcome points:** everyone starts with 25. They're in `points`, not in the ledger or the rankings.
- **Levels:** 1 from 0 points, 2 from 100, 3 from 300, 4 from 700, 5 from 1500. They're computed from `points`, so spending never lowers your level.
- **Balance:** `points` minus the cost of every voucher (used or not).
- **Days** are Europe/Madrid days for streaks, daily limits, the challenge, weekly stats, the wrap's months and the rankings' `days`.
- **Streak:** consecutive days with at least one action, ending today or yesterday.
- **Freezes:** you earn one each time the streak reaches a multiple of 7 days (2 at most). Each one covers one missed day automatically and is used up. A covered day keeps the streak but doesn't add to it. When the streak is lost, so are the freezes.

**Weekly stats and wrap:** `bus_trips` counts `public_transport` actions. `recycled_kg` is 1.2 per `recycle`. `reports` and `resolved_reports` count the `report` and `report_resolved` awards in the period.

In the wrap:
- `kudos_received` is the support votes cast on your reports that month.
- `longest_streak` is the longest streak reached on a day of that month.
- `top_category` is your most reported incident type that month, or `altres`.
- `favourite_stop` is the bus stop you scanned most, or `""`.
- `neighborhood` is yours, or `"Lleida"`.
- `top_percent` is your rank by points that month among everyone with points, city-wide (1 = the top, 100 with no points).
- `archetype` and `archetype_description` come from simple rules (`archetype_for` in `backend/app/services/wrap.py`), in Catalan. The AI will replace them later.

## Vouchers

- `code` is `LL-XXX-XXX`, random, from capitals and digits that can't be misread (no I, O, 0 or 1).
- A voucher is valid for 30 days.
- The app's voucher QR holds `lleida:val:<code>`. `POST /vouchers/{code}/use` accepts the plain code, the whole QR text, and lower case.
- Redeeming is serialized per user, so two quick taps can't spend the same points twice.

## QR codes of places

**Format:** `lleida:<kind>:<place_id>:<sig>`, where `kind` is `bus` or `comerc`. `sig` is the first 16 hex characters of HMAC-SHA256(`QR_SECRET`, `"<kind>:<place_id>"`).

The name isn't in the code: the server returns it in `ActionResult.place`. The app should send the scanned text as it is and stop parsing names out of it (`QrPlace.parse`).

**Demo places** (migration 0007):

| Kind | Places |
|---|---|
| Bus stops | `L3-12` Parada Rambla Ferran, `L1-05` Parada Av. Prat de la Riba, `L2-03` Parada Plaça Ricard Viñes, `L4-07` Parada Hospital Arnau de Vilanova, `L7-02` Parada Campus de Cappont, `L5-10` Parada Av. Blondel |
| Shops | `fleca-cappont` Fleca Cappont, `llibreria-fatxenda` Llibreria La Fatxenda, `mercat-pla` Mercat del Pla, `forn-pardinyes` Forn de Pardinyes |

**Printing:** run this, with the same `QR_SECRET` as the server that will check the codes:
```bash
cd backend
uv run python scripts/print_qr_codes.py              # table
uv run python scripts/print_qr_codes.py --csv        # place_id,kind,name,code
uv run python scripts/print_qr_codes.py --kind bus
```
Then turn the `code` column into QR images with any generator. Staff can also get one code with `GET /places/{place_id}/qr`.

## Configuration

- **`QR_SECRET`** (new setting) signs the QR codes. In development it has a default and logs a warning. It's **required when `ENVIRONMENT=production`**, and the server won't start without it. Generate one with `python -c 'import secrets; print(secrets.token_hex(32))'`. Changing it invalidates every printed code. For deploys it's a secret in the GitHub `production` environment (see [deployment.md](deployment.md)).
- **`vouchers:validate`** (new Auth0 permission) is for shop staff who accept vouchers. Add it under the Auth0 API's Permissions tab and give it to a role, such as "Comerç".

## Demo data

`uv run python scripts/seed.py --reset` also adds civic actions for the demo users over the last 60 days, a neighbourhood for each demo user who has none, and a few vouchers. All of it goes through the same rules (`scripts/seed_points.py`). `--clear` removes it.
