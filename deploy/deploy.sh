#!/bin/sh
# Runs ON THE SERVER, called by the deploy workflow:  ./deploy.sh <image-tag>
#
# 1. Starts the new images.
# 2. Waits until the API reports healthy and answers through HTTPS.
# 3. If it doesn't, goes back to the last version that worked and exits with an error,
#    so the workflow run fails and you notice.
#
# Rolling back the code doesn't undo database migrations. Keep migrations additive
# (new columns and tables) so the previous version still works with the new schema.
set -eu

cd "$(dirname "$0")"
NEW_TAG="$1"
LAST_GOOD_FILE=.last_good_tag
PREV_TAG="$(cat "$LAST_GOOD_FILE" 2>/dev/null || true)"
HEALTH_TIMEOUT="${HEALTH_TIMEOUT:-180}"

# shellcheck disable=SC1091
. ./.env  # API_DOMAIN, IMAGE_PREFIX, HTTPS_PORT (optional)

set_tag() {
    sed -i "s/^IMAGE_TAG=.*/IMAGE_TAG=$1/" .env
}

# healthy <tag>: the running containers use <tag>, and the API answers through HTTPS.
healthy() {
    for service in api edge; do
        container="$(docker compose ps -q "$service")"
        [ -n "$container" ] || return 1
        # The containers must run the image being deployed: if `up` failed and left the
        # old ones running, a plain health check would wrongly pass.
        image="$(docker inspect -f '{{.Config.Image}}' "$container")"
        [ "$image" = "$IMAGE_PREFIX/comunitat-$service:$1" ] || return 1
    done
    [ "$(docker inspect -f '{{.State.Health.Status}}' "$(docker compose ps -q api)")" = "healthy" ] ||
        return 1
    # Through Caddy and HTTPS, resolved locally so it works before DNS changes.
    # -k only on first deploys, while Caddy may still be fetching the certificate.
    curl -fsS -k --max-time 5 --resolve "$API_DOMAIN:${HTTPS_PORT:-443}:127.0.0.1" \
        "https://$API_DOMAIN:${HTTPS_PORT:-443}/health" | grep -q '"database":"ok"'
}

# wait_healthy <tag>
wait_healthy() {
    waited=0
    while [ "$waited" -lt "$HEALTH_TIMEOUT" ]; do
        if healthy "$1"; then return 0; fi
        sleep 5
        waited=$((waited + 5))
    done
    return 1
}

echo "==> Deploying $NEW_TAG (last good: ${PREV_TAG:-none})"
set_tag "$NEW_TAG"
# SKIP_PULL=1 only for testing this script with locally built images.
[ "${SKIP_PULL:-0}" = 1 ] || docker compose pull
# Don't stop here if it fails (e.g. the new API never gets healthy): the health
# check below decides, and rolls back.
docker compose up -d --remove-orphans || echo "!!! 'docker compose up' reported an error"

if wait_healthy "$NEW_TAG"; then
    echo "$NEW_TAG" > "$LAST_GOOD_FILE"
    echo "==> $NEW_TAG is live and healthy"
    # Keep only the new and previous images, for a quick manual rollback.
    for image in comunitat-api comunitat-edge; do
        docker images --format '{{.Repository}}:{{.Tag}}' "$IMAGE_PREFIX/$image" |
            grep -v -e ":$NEW_TAG\$" -e ":${PREV_TAG:-none}\$" |
            xargs -r docker rmi >/dev/null 2>&1 || true
    done
    exit 0
fi

echo "!!! $NEW_TAG did not become healthy within ${HEALTH_TIMEOUT}s. Last API logs:"
docker compose logs --tail 60 api || true

if [ -n "$PREV_TAG" ]; then
    echo "==> Rolling back to $PREV_TAG"
    set_tag "$PREV_TAG"
    docker compose up -d --remove-orphans || true
    if wait_healthy "$PREV_TAG"; then
        echo "==> Rolled back: $PREV_TAG is live again"
    else
        echo "!!! Rollback to $PREV_TAG is not healthy either. Check the server."
    fi
else
    echo "!!! No previous version to roll back to (first deploy)."
fi
exit 1
