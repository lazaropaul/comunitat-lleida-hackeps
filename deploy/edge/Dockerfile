# The "edge" image: Caddy plus the built Flutter web app.
# The deploy workflow fills site/ with `flutter build web` (or the placeholder page).
FROM docker.io/library/caddy:2.11.9-alpine

COPY Caddyfile /etc/caddy/Caddyfile
COPY site/ /srv/
