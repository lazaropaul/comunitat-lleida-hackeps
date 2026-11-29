# Comunitat Lleida — Backend

FastAPI + Tiger Data (PostgreSQL with TimescaleDB and PostGIS) + Auth0.
The full plan is in [../docs/backend-plan.md](../docs/backend-plan.md).

## Requirements

- [uv](https://docs.astral.sh/uv/) (it manages Python and the dependencies)
- A Tiger Data service and its connection string

## Setup

```bash
cd backend
cp .env.example .env        # then fill in DATABASE_URL
uv sync                     # creates .venv and installs everything
uv run alembic upgrade head # enables PostGIS + TimescaleDB
uv run fastapi dev app/main.py
```

- API: http://localhost:8000
- Interactive docs (Swagger): http://localhost:8000/docs
- OpenAPI schema for the Flutter team: http://localhost:8000/openapi.json

Check the setup with `GET /health`. It should return:

```json
{"status": "ok", "database": "ok", "extensions": {"postgis": true, "timescaledb": true}}
```

If the database can't be reached, it returns HTTP 503 with `"database": "unreachable"`.

## Common commands

| Task | Command |
|---|---|
| Run the dev server (auto-reload) | `uv run fastapi dev app/main.py` |
| Run tests | `uv run pytest` |
| Lint / format | `uv run ruff check .` / `uv run ruff format .` |
| New migration from model changes | `uv run alembic revision --autogenerate -m "add users"` |
| Apply migrations | `uv run alembic upgrade head` |
| Show migration SQL without running it | `uv run alembic upgrade head --sql` |
| Load demo data (14 users, 120 reports, 60 days of activity) | `uv run python scripts/seed.py` |
| Recreate / remove demo data | `uv run python scripts/seed.py --reset` / `--clear` |
| Copy photo files from before migration 0010 into the database (once) | `uv run python scripts/import_media.py` (`--dry-run` to only count) |
| Export the API schema for Flutter | `uv run python scripts/export_openapi.py` (writes `docs/openapi.json`) |
| Run in a container (migrations run on start) | `docker compose up --build` |

The API guide for the app is [docs/api.md](../docs/api.md).

## Deploying

The image runs `alembic upgrade head` and then starts the server, on `$PORT` if the platform sets it (Railway, Render, Fly). Set `RUN_MIGRATIONS=false` to skip the migrations.

1. Set the environment variables from `.env.example`: `DATABASE_URL`, `AUTH0_DOMAIN`, `AUTH0_AUDIENCE`, `QR_SECRET` (required in production), and `CORS_ORIGINS` (not `*` in production).
2. Nothing else to keep: photos are in the database. Only with `MEDIA_STORAGE=local`, mount a persistent volume at `/app/media`, or the photos are lost on every redeploy.
3. Check `GET /health`. It should report `database: ok` and both extensions.

## Tests

- Database tests run against `DATABASE_URL`: Tiger by default, or a local TimescaleDB container for ~5-second runs (see [docs/deployment.md](../docs/deployment.md), section 4). CI does the same automatically.
- Every test runs inside a transaction that is rolled back, so nothing is left behind. Without a database they are skipped.
- Auth0 is never called: the tests sign their own tokens with a test RSA key.
- Demo data can stay in the database. Tests only check their own rows, which are dated 2099 and use unique names and places.

## Layout

```
app/
  main.py        app factory, CORS, router
  core/          settings (config.py); Auth0 goes here in step 3
  db/            SQLAlchemy Base and async session
  models/        SQLAlchemy models (import each one in models/__init__.py)
  schemas/       Pydantic request/response models
  api/routes/    one file per area: health, users, reports, ...
  services/      business logic (reports, trending, stats, storage, activity)
alembic/         migrations (0001 extensions, 0002 schema, 0003 analytics)
scripts/         seed.py (demo data), import_media.py, export_openapi.py
tests/
```

## Notes

- `DATABASE_URL` accepts the `postgres://...?sslmode=require` string from the Tiger console as-is. The app converts it to the `postgresql+asyncpg://...?ssl=require` form that asyncpg needs.
- Alembic autogenerate only compares tables defined in `app/models`, so it won't try to drop the tables that PostGIS and TimescaleDB create.

## Photos

- Upload with `POST /reports/{id}/photos` as `multipart/form-data`, field name `files`. You can send several at once, up to 6 per report.
- JPEG, PNG and WebP are accepted, up to 10 MB each. Every photo is re-encoded as JPEG, resized to at most 1600 px, and has its EXIF metadata removed (that can include GPS and phone model).
- They're stored in the database, table `media_files` (migration 0010), and served at `/media/...` with `Cache-Control: immutable` and an `ETag`. Deleting a photo, its report or its author's account deletes the file too, in the same transaction (a trigger on `report_photos`).
- `MEDIA_STORAGE=local` keeps them as files in `backend/media/` (or `MEDIA_DIR`) instead, as before. Files from before migration 0010 are copied into the database with `uv run python scripts/import_media.py` (`--dry-run` to only count). See `app/services/storage.py`.
- **For the Flutter app:** photo URLs are relative paths such as `/media/reports/<id>/<file>.jpg`. Add the API base URL in front, for example `http://10.0.2.2:8000` on the Android emulator. That way the same data works on the emulator, on a phone over Wi-Fi, and when deployed.
