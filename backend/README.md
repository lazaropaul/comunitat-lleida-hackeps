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
| Build and run with Docker | `docker build -t comunitat-api . && docker run --env-file .env -p 8000:8000 comunitat-api` |

## Layout

```
app/
  main.py        app factory, CORS, router
  core/          settings (config.py); Auth0 goes here in step 3
  db/            SQLAlchemy Base and async session
  models/        SQLAlchemy models (import each one in models/__init__.py)
  schemas/       Pydantic request/response models
  api/routes/    one file per area: health, users, reports, ...
  services/      business logic
alembic/         migrations
tests/
```

## Notes

- `DATABASE_URL` accepts the `postgres://...?sslmode=require` string from the Tiger console as-is. The app converts it to the `postgresql+asyncpg://...?ssl=require` form that asyncpg needs.
- Alembic autogenerate only compares tables defined in `app/models`, so it won't try to drop the tables that PostGIS and TimescaleDB create.

## Photos

- Upload with `POST /reports/{id}/photos` as `multipart/form-data`, field name `files`. You can send several at once, up to 6 per report.
- JPEG, PNG and WebP are accepted, up to 10 MB each. Every photo is re-encoded as JPEG, resized to at most 1600 px, and has its EXIF metadata removed (that can include GPS and phone model).
- Files are stored on local disk in `backend/media/`, which git ignores, and served at `/media/...`.
- **For the Flutter app:** photo URLs are relative paths such as `/media/reports/<id>/<file>.jpg`. Add the API base URL in front, for example `http://10.0.2.2:8000` on the Android emulator. That way the same data works on the emulator, on a phone over Wi-Fi, and when deployed.
- With Docker, `media/` lives inside the container and is lost on redeploy. Mount a volume (`-v ./media:/app/media`) until we move to cloud storage. See `app/services/storage.py`.
