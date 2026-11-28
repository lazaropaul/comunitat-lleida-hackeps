#!/bin/sh
# Apply database migrations, then start the API.
# Set RUN_MIGRATIONS=false to skip them (for example, when several copies start at once).
set -e

if [ "${RUN_MIGRATIONS:-true}" = "true" ]; then
    echo "Applying database migrations..."
    alembic upgrade head
fi

# Hosting platforms such as Railway, Render and Fly set PORT.
exec fastapi run app/main.py --host 0.0.0.0 --port "${PORT:-8000}" --proxy-headers
