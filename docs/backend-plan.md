# Backend Plan — Comunitat Lleida

A social app where people report problems they find in Lleida (damaged sidewalks, full bins, broken street furniture, and more). It works like Letterboxd: users post reports, follow each other, and like and comment on reports.

This document covers the backend: **Python (FastAPI) + Auth0 + Tiger Data**.

> **Status (2026-11-28): all steps (0–10) are implemented and tested.** The API guide for the app is [api.md](api.md). Still to do outside the code: create the Auth0 tenant and API ([auth0-ideas.md](auth0-ideas.md), Phase 1) and choose where to deploy.

---

## Architecture

```
Flutter app ──(login)──► Auth0 ──► access token (JWT)
     │
     └──(Bearer JWT)──► FastAPI (Python) ──► Tiger Data (Postgres + TimescaleDB + PostGIS)
                              │
                              └──► Object storage for photos (S3 / R2 / local for the demo)
```

**Stack**

| Concern | Choice |
|---|---|
| Web framework | FastAPI + uvicorn |
| ORM / DB driver | SQLAlchemy 2.0 (async) + asyncpg |
| Migrations | Alembic |
| Validation | Pydantic v2 |
| Auth | Auth0, with tokens checked by PyJWT (`PyJWKClient`) |
| Database | Tiger Data (managed PostgreSQL with TimescaleDB and PostGIS) |
| Photos | Object storage. The database stores only URLs |

Tiger Data is managed PostgreSQL, so it holds all the social data. It also gives us **PostGIS** for map and "near me" queries, and **TimescaleDB** for activity analytics.

---

## Step 0: Accounts and setup

1. **Tiger Data**
   - Create a service and copy the connection string.
   - Enable the extensions: `CREATE EXTENSION IF NOT EXISTS postgis;` and `timescaledb`.
2. **Auth0**
   - Create a **Native Application** for Flutter and set the callback and logout URLs that `auth0_flutter` needs.
   - Create an **API** with an identifier such as `https://api.comunitat-lleida` (this is the *audience*) and RS256 signing.
   - Optional: add a Post-Login Action that puts `email` into the access token as a custom claim.
3. **Photo storage:** pick a provider now (see [Decisions still open](#decisions-still-open)).

## Step 1: Project scaffold

```
backend/
  app/
    main.py
    core/        config.py (env settings), security.py (Auth0)
    db/          session.py, base.py
    models/      SQLAlchemy models
    schemas/     Pydantic request/response models
    api/routes/  users.py, reports.py, social.py, feed.py, stats.py
    services/    business logic (feed, trending, storage)
  alembic/
  tests/
  pyproject.toml  Dockerfile  .env.example
```

Done when `GET /health` returns OK and confirms the database connection.

Environment variables (`.env.example`):

```
DATABASE_URL=postgresql+asyncpg://user:pass@host:port/tsdb
AUTH0_DOMAIN=your-tenant.eu.auth0.com
AUTH0_AUDIENCE=https://api.comunitat-lleida
STORAGE_BUCKET=...
```

## Step 2: Data model

| Table | Key columns | Notes |
|---|---|---|
| `users` | `id`, `auth0_sub` (unique), `username` (unique), `display_name`, `avatar_url`, `bio`, `created_at` | Links Auth0 identities to our users |
| `reports` | `id`, `author_id`, `title`, `description`, `category`, `status`, `location geography(Point, 4326)`, `address`, `neighborhood`, `like_count`, `comment_count`, `created_at`, `updated_at` | `category`: sidewalk, bins, furniture, lighting, graffiti, trees, noise, potholes, other. `status`: open, in_progress, resolved |
| `report_photos` | `id`, `report_id`, `url`, `position` | |
| `follows` | PK(`follower_id`, `followee_id`), `created_at` | CHECK `follower_id <> followee_id` |
| `likes` | PK(`user_id`, `report_id`), `created_at` | The composite primary key stops double likes |
| `comments` | `id`, `report_id`, `author_id`, `body`, `created_at` | Letterboxd-style discussion |
| `activity_events` | `occurred_at`, `actor_id`, `event_type`, `report_id`, `category`, `neighborhood` | **Timescale hypertable.** Append-only, used for analytics and trending |

**Why only one hypertable?** A unique constraint on a hypertable has to include its time column, so `likes` and `follows` can't be hypertables and still block duplicates. The social tables stay as regular Postgres tables. The hypertable is used for the append-only event stream, which is where Timescale is strongest.

**Indexes**
- GIST on `reports.location`
- `reports (author_id, created_at DESC)`
- `reports (created_at DESC, id DESC)` for cursor pagination
- `follows (followee_id)`
- `likes (report_id)`

## Step 3: Auth0 integration

1. `get_current_user` dependency:
   - Reads the `Authorization: Bearer <token>` header.
   - Checks the signature with `PyJWKClient` against `https://<AUTH0_DOMAIN>/.well-known/jwks.json`. The client caches the keys.
   - Checks `iss`, `aud` and `exp`.
   - Takes `sub` from the token and looks up the matching user.
2. **First-login onboarding:** if no user has that `sub`, `GET /me` returns `needs_onboarding: true`. Flutter then calls `PUT /me` with a username to create the profile.
3. `get_optional_user`: a second dependency for public routes (profiles, explore) that works with or without a token.

## Step 4: Users and profiles

| Method | Path | Description |
|---|---|---|
| GET | `/me` | Current user, or `needs_onboarding` |
| PUT | `/me` | Create or update your profile (username, display name, bio, avatar) |
| GET | `/users/{username}` | Profile with follower, following and report counts, plus `is_following` |
| GET | `/users/{username}/reports` | That user's reports |
| GET | `/users/{username}/followers` | Followers |
| GET | `/users/{username}/following` | Who they follow |

## Step 5: Reports

| Method | Path | Description |
|---|---|---|
| POST | `/reports` | Create a report. Rejects coordinates outside Lleida's bounding box. Fills in `neighborhood` if a GeoJSON of Lleida's neighbourhoods is available |
| GET | `/reports/{id}` | Report detail |
| PATCH | `/reports/{id}` | Edit (author only) |
| DELETE | `/reports/{id}` | Delete (author only) |
| POST | `/reports/{id}/photos` | Upload photos (multipart), or hand out presigned URLs so Flutter uploads straight to storage |
| GET | `/reports?category=&status=&sort=recent\|popular` | List or filter reports |

## Step 6: Social features

| Method | Path | Description |
|---|---|---|
| POST / DELETE | `/users/{username}/follow` | Follow or unfollow |
| POST / DELETE | `/reports/{id}/like` | Like or unlike. Updates `like_count` in the same transaction |
| GET / POST | `/reports/{id}/comments` | List or add comments |

Every action also writes a row to `activity_events`.

## Step 7: Feeds

| Method | Path | Description |
|---|---|---|
| GET | `/feed` | Recent reports from people you follow |
| GET | `/explore` | Trending: the most likes in the last 24 hours or 7 days, counted from `activity_events` |

- Use **cursor pagination** on `(created_at, id)` everywhere. It works well with infinite scroll in Flutter.
- Each report in a response includes `liked_by_me`.

## Step 8: Map and geo (PostGIS)

| Method | Path | Description |
|---|---|---|
| GET | `/reports/map?bbox=minLng,minLat,maxLng,maxLat` | Lightweight pins for the map view |
| GET | `/reports/nearby?lat=&lng=&radius=` | Reports near a point, using `ST_DWithin` |

## Step 9: Analytics with Tiger Data

This step is a strong demo for the judges.

- **Continuous aggregates** on `activity_events`: reports per category, per neighbourhood, per day or week.
- `GET /stats/neighborhoods` and `GET /stats/categories?bucket=week` can power a "city health" screen in the app.
- Optional: track time to resolution once reports get marked `resolved`.

## Step 10: Flutter contract, demo data and deploy

- **API contract:** FastAPI generates `/openapi.json` (and `/docs`) automatically. Share it with the Flutter team, or generate a Dart client from it with `openapi-generator`.
- **Seed script:** fake users, follows and around 100 reports spread across Lleida, so the feed and map look full in the demo.
- **Deploy:** run the API in Docker on Railway, Render or Fly.io, with the secrets in env vars.
- **Tests:** pytest for auth, creating a report, like/unlike and the feed.

---

## Priority order for the hackathon

1. **MVP:** steps 0–6, plus a simple `/feed` that returns reports from people you follow, newest first.
2. **Strong demo:** step 7 (explore and trending) and step 8 (map).
3. **Extra points:** step 9 (Timescale analytics), plus moderation features such as flagging reports.

## Decisions

- [x] **Photo storage:** in the database (table `media_files`, served at `/media`), so everything lives in Tiger and the server keeps nothing. `MEDIA_STORAGE=local` keeps files on disk instead. Moving to S3/R2 means writing one class in `app/services/storage.py`.
- [x] **Who can change a report's status:** the author, or city hall staff with the Auth0 permission `reports:moderate`. Staff can change only the status, not the content.
- [x] **Comments in the MVP:** included.
- [x] **Likes:** "I've seen it too". You can't like your own report, so popularity reflects other people confirming the problem.
