# Connecting the Flutter app to the backend

The plan to replace the app's local and demo data with the real backend. It is based on the app on the `mireia` branch (`lleida_map/`), which already contains everything from `miriam`.

Related: [api.md](api.md) (the API), [auth-flow.md](auth-flow.md) (login), [deployment.md](deployment.md) (deploy pipeline), [local-run.md](local-run.md) (backend on your computer).

---

## What we're connecting

All of the app's data goes through **four interfaces**, wired up in `main.dart` and `app_shell.dart`. Connecting the app means writing an `Api…` version of each one, without changing the screens.

| Interface (app) | Today | Backend coverage |
|---|---|---|
| `IncidentRepository` (map): fetch, add, vote, delete | On the device (`shared_preferences`) | 🟡 Mostly. Gaps listed below |
| `LocalUserPoiStore`: containers added by users | On the device | 🔴 Missing |
| `FeedRepository`: about 25 methods | Demo data | 🟡 About a third. Gamification, rewards and the city hall panel are missing |
| `OverpassPoiRepository`: OSM containers and bus stops | Live OpenStreetMap | ✅ Stays as it is; doesn't need our backend |

### Mismatches between the app's model and the backend

| App | Backend now | Fix |
|---|---|---|
| 9 `IncidentType` values (`contenidorPle`, `paradaMalmesa`, …) | 9 different categories (`bins`, `sidewalk`, …) | Backend stores the app's type (decision 1) |
| `poiId`: links an incident to an OSM container or bus stop | Not stored | New `poi_id` column |
| No title | `title` is required | Make `title` optional, or default it to the type's label |
| `suport` and `noSuport` votes | Likes only, which equal support | Turn likes into votes of +1 or −1 |
| `supporters` and `rejecters` as lists of user ids | Counts plus `liked_by_me` | App switches to counts plus `myVote`, which keeps other users' ids private |
| Photo inside the incident, as base64 | Separate upload, returned as a URL | App switches to `photoUrl` and a multipart upload |
| Status `oberta` / `resolta` | `open` / `in_progress` / `resolved` | App adds an "in progress" state, which the ticket tracker needs anyway |
| `authorId` from `UserIdentity`, an anonymous device id | The Auth0 user plus a username | App uses Auth0 login and `GET /me` |

### `FeedRepository` method by method

| Method(s) | Backend | Phase |
|---|---|---|
| `currentUser`, `userProfile`, `userPosts`, `setFollow` | ✅ Existing. Add a lookup by user id | 4 |
| `fetchFeed` (explore, following, neighborhood) | ✅ `/explore`, `/feed`, `/reports`. Add a `neighborhood` filter | 4 |
| `setLike`, `setSupport` | 🟡 Likes become support or no-support votes | 2 |
| `comments`, `addComment`, `deleteComment` | ✅ Existing | 4 |
| `editComment` | 🔴 New `PATCH` | 4 |
| `addOfficialUpdate` | 🔴 Official updates | 5 |
| `registerAction`, `weeklyStats`, `monthlyWrap`, `barriRanking`, `neighbourRanking`, `dailyChallenge` | 🔴 Gamification | 6 |
| `balance`, `rewards`, `vouchers`, `redeem` | 🔴 Rewards | 7 |
| `publishStats`, `publishWrap` | 🔴 Share posts (decision 4) | 4 / later |

---

## The steps

### Phase 0: decisions and preparation (before any code)
- [x] Merge `mireia` into `main`. CI then checks the app, and every deploy publishes the web app.
- [ ] Create our own API in Auth0 (for example `https://api.comunitat-lleida`) to replace the Management API audience. Without it, the city hall permission (`reports:moderate`) never reaches the token. *Pending on the Auth0 dashboard: the steps are in [auth-flow.md](auth-flow.md#auth0-dashboard-setup-for-the-app).*
- [x] Settle the decisions listed [at the end](#decisions).

### Phase 1: plumbing in the app (Flutter)
- [x] `lib/core/config.dart`, reading `API_BASE_URL`, `AUTH0_DOMAIN`, `AUTH0_CLIENT_ID` and `AUTH0_AUDIENCE` from `--dart-define`. The deploy pipeline already passes these.
- [x] `ApiClient` (`lib/data/api/api_client.dart`), one place that:
  - adds the base URL and `Authorization: Bearer`
  - turns the API's error codes into messages (see [api.md](api.md))
  - prefixes relative `/media/…` photo URLs
  - sends `X-Tunnel-Skip-AntiPhishing-Page` in debug builds, for VS Code tunnels
- [x] Auth0 login with `auth0_flutter`, `credentialsManager` and `audience`.
- [x] Then `GET /me`. If `needs_onboarding` is true, show the username screen and send `PUT /me`.
- [ ] Retire `UserIdentity`. *Kept: the map still uses it, and the map section isn't changed. The session writes the backend user id to its `user_id` key on sign-in and removes it on sign-out (`SessionController.writeMapUserId`).*
- [x] **Always the backend:** the app no longer falls back to local or demo data. Without `API_BASE_URL` it uses the local development backend (`http://127.0.0.1:8080`, or `http://10.0.2.2:8080` on the Android emulator). The local and demo classes remain for the tests only.

### Phase 2: incidents on the map, the MVP (backend, then app)
**Backend**
- [x] An `incident_type` matching the app's enum, plus `poi_id`. `title` becomes optional.
- [x] Votes: support or no support with `PUT /reports/{id}/vote`. `like_count` stays as the support count, plus `no_support_count` and `my_vote`.
- [x] A `neighborhood` filter (and `incident_type`) on `/reports` and `/reports/map`.
- [x] Migration `0004`, tests, and updated demo data.
- [x] `/reports/map` returns full reports, so the app's `fetchAll` needs a single request.

**App**
- [x] `ApiIncidentRepository` (`lib/data/api/api_incident_repository.dart`). It keeps the list for 10 seconds, because the demo feed asks for it many times when it opens:

  | Method | API |
  |---|---|
  | `fetchAll()` | `GET /reports/map?bbox=…`: each pin already has everything an `Incident` needs |
  | `add()` | `POST /reports`, then `POST /reports/{id}/photos` (multipart, field `files`) |
  | `setVote()` | `PUT /reports/{id}/vote` with `{"vote": "support" \| "no_support" \| null}` |
  | `delete()` | `DELETE /reports/{id}` |

- [x] Update `Incident` with `photoUrl`, the vote counts, `myVote`, and the `in_progress` status (`enCurs`).
- [ ] Reporting, voting and deleting need the Auth0 login (Phase 1). Until then they get "Cal iniciar sessió".
- **Note:** the map screens were put back exactly as the app's author left them. With a backend, the **map keeps its own data on the device**; the feed (and reporting from the feed) uses the backend.

**Done when** two phones see each other's incidents and votes.

### Phase 3: containers added by users
*Skipped on purpose: it's part of the map section, which isn't changed.*
- [ ] Backend: a `pois` table, `GET /pois?bbox=…` and `POST /pois` (login required, inside Lleida).
- [ ] App: `ApiUserPoiStore`. `CombinedPoiRepository` keeps merging these with OSM.

### Phase 4: the social feed (endpoints mostly exist already)
- [x] `fetchFeed`: `following` → `/feed`, `explore` → `/explore` or `/reports`, `neighborhood` → `/reports?neighborhood=`.
- [x] Comments: use the existing endpoints, and add `PATCH /reports/{id}/comments/{comment_id}` for editing.
- [x] Profiles: add a lookup by user id, because the app uses ids and the backend uses usernames.
- [x] Add a `neighborhood` field to users, since `UserSummary` has one.
- [x] Share posts (`statsShare`, `wrapShare`, `achievement`) have no backend counterpart yet. Decision 4 settles them. *Done: `shares` and `/posts`, which mixes reports and shares.*

### Phase 5: city hall panel (small, high value for the demo)
- [x] Backend: an `official_updates` table, and `POST /reports/{id}/updates` (stage plus message, requires `reports:moderate`). It also changes the report's status. Report detail returns the updates, pinned.
- [x] App: `addOfficialUpdate` calls it. `TicketStage` (`received`, `inProgress`, `resolved`) maps onto `open`, `in_progress` and `resolved`.

### Phase 6: points, streaks and rankings, moved to the server
**Backend**
- [x] A `civic_actions` **hypertable**: a ledger of every point earned. Time-series data suits TimescaleDB well.
- [x] The `PointsEngine` rules move to the server, including the streak and random bonuses.
- [x] Points for reporting, confirming and resolutions are awarded **automatically** when those things happen. The app never sends them, which prevents double counting.
- [x] Endpoints:
  - `POST /actions`
  - `GET /me/points` (balance, level, streak)
  - `GET /rankings/neighborhoods` and `GET /rankings/users`, using a continuous aggregate
  - `GET /challenges/today`
  - `GET /me/stats/weekly` and `GET /me/wrap/monthly`

**App**
- [x] The gamification methods of `FeedRepository` call these endpoints. The points shown after an action come from the server's response.

### Phase 7: QR verification and shop rewards
- [x] **QR codes must be signed.** Today's format, `lleida:bus:<id>:<name>`, can be typed by anyone. The backend issues codes with an HMAC signature, checks them, and limits how often each person can use each place.
- [x] Backend: a `rewards` catalogue and a `vouchers` table per user.
- [x] Backend: `POST /rewards/{id}/redeem` checks the balance and spends the points in one transaction.
- [x] Backend: an endpoint for shops to mark a voucher as used.
- [x] App: `balance`, `rewards`, `vouchers` and `redeem` call the API. The QR scanner sends the scanned code to `POST /actions`.

### Phase 8: AI extras (optional)
- [x] Citizen perspectives (`mock_perspectives`) and the monthly wrap's archetype, both "generated by the AI", from a backend endpoint using the Claude API.
- [x] They stay mocked until everything above works. *Done: without `ANTHROPIC_API_KEY` the backend serves the rule-based texts.*

### Phase 9: finishing
- [x] Demo data for the new tables in `scripts/seed.py`.
- [x] Regenerate `docs/openapi.json` and keep `docs/api.md` up to date.
- [ ] Remove the demo repositories, or keep them only for offline demos.
- [ ] Merge to `main`, which deploys automatically.

---

## Order for the hackathon

**0 → 1 → 2 → 5 → 4 → 3 → 6 → 7 → 8**

- Phases 2 and 5 give a convincing demo: a real login, a shared map, and the city hall responding to reports.
- Phases 6 and 7 are the biggest. The demo can keep its current local points until they're done.

## Decisions

- [x] **1. Incident types.** *Chosen: store the app's types, derive the category.* Store the app's 9 types in the backend and derive the statistics category from them (**recommended**: no lossy mapping), or convert them into today's categories?
- [x] **2. The "I don't support this" vote.** *For now: a counter only; one vote per person, not on your own report.* Should it have consequences, such as hiding a report or flagging it for city hall review after N votes? Or is it only a counter?
- [x] **3. Where points are calculated.** On the server (**recommended**: client-side points are trivial to cheat), or on the phone for now? *Chosen: on the server.*
- [x] **4. Share posts** (stats, monthly wrap, achievements). Add them to the backend now, or keep the feed to reports at first? *Chosen: on the backend (`shares`, `/posts`). Likes on reports are the support vote.*
- [ ] **5. Who does what.** Who does each phase's backend part and its app part?
