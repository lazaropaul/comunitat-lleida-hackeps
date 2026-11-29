# Deploying Comunitat Lleida

Deployment is automated. After a one-time setup (about 30 minutes), **every push to `main` tests, builds and deploys the whole system by itself**, and rolls back on its own if the new version is unhealthy.

```
 push to main
     │
     ▼
 GitHub Actions ──────────────────────────────────────────────────────────────────────────
  1. CI         backend: lint · migrations (up, check, down, up) · 178 tests on a
                TimescaleDB 18.7 + PostGIS container · Flutter: analyze + test
  2. Build      API image ─┐
                Flutter web + Caddy → edge image ─┴─► GitHub Container Registry
  3. Deploy     SSH → server: write config from secrets, start new images,
                wait for health over HTTPS ─► OK: done │ fails: roll back + red run
 ─────────────────────────────────────────────────────────────────────────────────────────
     │
     ▼
 Clouding.io server (Docker)                      Managed services
  edge  (Caddy: HTTPS, web app) ──► api ─────────► Tiger Data (Postgres + TimescaleDB + PostGIS,
  app.example.com · api.example.com                 and the report photos)
                                                   Auth0 (login)
```

| What | Automated? |
|---|---|
| Tests on every pull request and branch | ✅ `.github/workflows/ci.yml` |
| Building and deploying the backend and the web app on every push to `main` | ✅ `.github/workflows/deploy.yml` |
| Database migrations | ✅ Run when the API container starts |
| HTTPS certificates | ✅ Caddy gets and renews them |
| Rollback when a deploy is unhealthy | ✅ `deploy/deploy.sh` |
| Android APK | ❌ Manual: `flutter build apk` (section 5) |
| iOS | ❌ Manual: needs a Mac and Apple signing (section 5) |
| Accounts, DNS, secrets, preparing the server | Once, by hand (section 1) |

Replace `example.com` with your domain and `your-tenant.eu.auth0.com` with your Auth0 domain.

---

## 1. One-time setup

### 1.1 Auth0
Follow Phase 1 of [auth0-ideas.md](auth0-ideas.md):
- **The API:** identifier `https://api.comunitat-lleida`. Turn on RBAC, Add Permissions in the Access Token, and Allow Offline Access. Add the permission `reports:moderate`.
- **A Native application** (Android and iOS). Callback and logout URLs:
  `lleidacivic://your-tenant.eu.auth0.com/android/cat.lleida.lleida_civic/callback`,
  `cat.lleida.lleidaCivic://your-tenant.eu.auth0.com/ios/cat.lleida.lleidaCivic/callback`
- **A Single Page Application** (web). Callback URLs, Logout URLs and Web Origins: `https://app.example.com`

### 1.2 Server and DNS
1. Create an **Ubuntu 24.04** server in Clouding.io (2 GB of RAM is enough). In its firewall settings, allow ports 22, 80 and 443.
2. Point the DNS `A` records for `api.example.com` and `app.example.com` at the server's IP. **Do this before the first deploy**, because HTTPS certificates need it.
3. Create a key pair just for deployments, on your computer:
   ```bash
   ssh-keygen -t ed25519 -N "" -C github-deploy -f lleida_deploy
   ```
4. Prepare the server. This installs Docker, a `deploy` user, the firewall and automatic security updates:
   ```bash
   ssh root@SERVER_IP 'sh -s' < deploy/bootstrap.sh "$(cat lleida_deploy.pub)"
   ```
5. Get the server's host key, for the `SSH_KNOWN_HOSTS` secret below:
   ```bash
   ssh-keyscan -t ed25519 SERVER_IP
   ```

### 1.3 GitHub
On GitHub, go to **Settings → Environments → New environment** and name it `production`. Add:

| Kind | Name | Value |
|---|---|---|
| Secret | `SSH_PRIVATE_KEY` | The contents of `lleida_deploy`, the private key. Then delete the file from your computer |
| Secret | `SSH_KNOWN_HOSTS` | The output of `ssh-keyscan` |
| Secret | `DATABASE_URL` | The Tiger connection string (`postgres://…?sslmode=require`) |
| Secret | `QR_SECRET` | Signs the bus stop and shop QR codes: `python -c 'import secrets; print(secrets.token_hex(32))'`. Changing it invalidates every printed code |
| Variable | `SSH_HOST` | The server's IP |
| Variable | `API_DOMAIN` | `api.example.com` |
| Variable | `APP_DOMAIN` | `app.example.com` |
| Variable | `AUTH0_DOMAIN` | `your-tenant.eu.auth0.com` |
| Variable | `AUTH0_AUDIENCE` | `https://api.comunitat-lleida` |
| Variable | `AUTH0_WEB_CLIENT_ID` | The Client ID of the Auth0 SPA |

Optional, but recommended: under **Settings → Branches**, protect `main` so it requires pull requests and a passing **CI** check.

**No server yet?** Leave `SSH_HOST` unset. The **Deploy to the server** job is then skipped with a notice instead of failing, while CI and the image builds still run. Without `API_DOMAIN`, the web app is built without a backend and use their sample data.

### 1.4 First deploy
Push to `main`, or open **Actions → Deploy → Run workflow**. When it goes green:
- `https://api.example.com/health` returns `"database": "ok"`.
- `https://app.example.com` loads the app, or a placeholder page if the app isn't on `main` yet.

If a value is missing, the deploy job stops at **Check the configuration** and lists the missing names.

### 1.5 Web app on Cloudflare Workers (alternative to the server's web app)
Cloudflare builds the web app itself through its Git integration (Worker → **Settings → Build**). It deploys production when `main` changes, and builds every other branch as a preview, with the link posted as a comment on the PR. The build variables (`API_BASE_URL`, `AUTH0_DOMAIN`, `AUTH0_CLIENT_ID` of the SPA, `AUTH0_AUDIENCE`) live in Cloudflare, not in GitHub.

| Setting | Value |
|---|---|
| Root directory | `lleida_map` |
| Build command | `git clone https://github.com/flutter/flutter.git -b stable --depth 1 $HOME/flutter && export PATH="$HOME/flutter/bin:$PATH" && flutter config --no-analytics && flutter pub get && flutter build web --release --dart-define=API_BASE_URL=$API_BASE_URL --dart-define=AUTH0_DOMAIN=$AUTH0_DOMAIN --dart-define=AUTH0_CLIENT_ID=$AUTH0_CLIENT_ID --dart-define=AUTH0_AUDIENCE=$AUTH0_AUDIENCE` |
| Deploy command | `npx wrangler deploy --assets=./build/web --name=comunitat-lleida --compatibility-date=2026-11-01` |
| Non-production branch deploy command | `npx wrangler versions upload --assets=./build/web --name=comunitat-lleida --compatibility-date=2026-11-01` |

Branches without `lleida_map/` fail to build there. Add the Worker's address to the SPA in Auth0 and to the backend's allowed origins.

---

## 2. Day to day

| I want to… | Do this |
|---|---|
| Ship a change | Merge the pull request into `main`. Watch the run under **Actions** |
| Re-deploy the current `main` | Actions → Deploy → **Run workflow** |
| Undo a bad release | **Revert the commit and push.** That deploys the previous code the normal way. For an emergency without waiting: `ssh deploy@SERVER /opt/lleida/deploy.sh <old-tag>` (the previous image is kept on the server) |
| See API logs | `ssh deploy@SERVER 'cd /opt/lleida && docker compose logs -f api'` |
| Change a secret or a domain | Edit it in the `production` environment, then **Run workflow**. The config files on the server are rewritten on every deploy |
| Back up photos | They're in the database (table `media_files`), so Tiger's backups include them. Nothing on the server needs backing up |

**If a deploy fails** (a red run):
- The server keeps running, or has already rolled back to, the last version that passed its health check.
- The run's log includes the new API's last log lines.

**About migrations and rollbacks:** rolling back the code doesn't undo migrations. Write migrations that only add things (tables, nullable columns), so the previous version still works with the new schema.

### Photos

Report photos live in the database (table `media_files`, migration 0010) and the API serves them at `/media/…`, so replacing the server or the container loses nothing. Their URLs didn't change.

- **Upgrading a server that had photos on disk** (before migration 0010 they were files in `/opt/lleida/media`): after the deploy, copy them into the database once. Until then those older photos return 404. The command is safe to repeat and changes nothing on disk:
  ```bash
  ssh deploy@SERVER 'cd /opt/lleida && docker compose exec api python scripts/import_media.py --dry-run'
  ssh deploy@SERVER 'cd /opt/lleida && docker compose exec api python scripts/import_media.py'
  ```
  It should end with "Every photo has its file in the database". After that, `/opt/lleida/media` is no longer used. The compose file still mounts it, which does no harm; you can delete the folder once the photos show in the app.
- **Keeping photos on disk instead:** set `MEDIA_STORAGE=local` for the backend. On the server that means adding `echo "MEDIA_STORAGE=local"` to the `api.env` block of `.github/workflows/deploy.yml`, because that file is rewritten on every deploy. Keep the `./media:/app/media` volume, and back up `/opt/lleida/media` yourself.
- **Size:** every photo is re-encoded as a JPEG of at most 1600 px, typically 100–400 KB; at most 6 per report. 10,000 photos are a few GB of database storage.

## 3. What the Flutter app needs

The pipeline builds the app with `--dart-define-from-file`, passing these keys:

| Key | Value in production |
|---|---|
| `API_BASE_URL` | `https://<API_DOMAIN>` |
| `AUTH0_DOMAIN` | `AUTH0_DOMAIN` |
| `AUTH0_CLIENT_ID` | The SPA's Client ID for the web build, the Native app's for Android and iOS |
| `AUTH0_AUDIENCE` | `AUTH0_AUDIENCE` |

The app reads them with `String.fromEnvironment`. Code work still needed in `lleida_map/` before it uses the backend:

1. **`lib/config.dart`:**
   ```dart
   class Config {
     static const apiBaseUrl = String.fromEnvironment('API_BASE_URL', defaultValue: 'http://10.0.2.2:8000');
     static const auth0Domain = String.fromEnvironment('AUTH0_DOMAIN');
     static const auth0ClientId = String.fromEnvironment('AUTH0_CLIENT_ID');
     static const auth0Audience = String.fromEnvironment('AUTH0_AUDIENCE', defaultValue: 'https://api.comunitat-lleida');
   }
   ```
2. **Login:**
   - Add `auth0_flutter` and follow the [Flutter quickstart](https://auth0.com/docs/quickstart/native/flutter/interactive). Always pass `audience: Config.auth0Audience`.
   - Android: use the scheme `lleidacivic`, through `manifestPlaceholders` and `webAuthentication(scheme: "lleidacivic")`.
   - Web: use `Auth0Web`.
   - Replace `UserIdentity` with `GET /me`, plus the onboarding step `PUT /me`.
3. **Data:** add an `ApiIncidentRepository` that implements the existing `IncidentRepository` interface:

   | `IncidentRepository` | API |
   |---|---|
   | `fetchAll()` | `GET /reports/map?bbox=…`, then `GET /reports/{id}` |
   | `add()` | `POST /reports`, then `POST /reports/{id}/photos` |
   | `setSupport()` | `POST` / `DELETE /reports/{id}/like` |
   | `delete()` | `DELETE /reports/{id}` |

   Photo URLs come back relative (`/media/…`), so put `Config.apiBaseUrl` in front. The whole API is in [api.md](api.md).

The web app is only deployed once `lleida_map/` is on `main`. Until then, `app.example.com` shows a placeholder page.

## 4. Running things locally

```bash
# Backend tests against a local database, about 5 seconds (Tiger takes about 3 minutes):
docker run -d --name lleida-db -e POSTGRES_PASSWORD=ci -p 127.0.0.1:55432:5432 \
  timescale/timescaledb-ha:pg18.7-ts2.32.1
cd backend
export DATABASE_URL=postgresql+asyncpg://postgres:ci@127.0.0.1:55432/postgres
uv run alembic upgrade head && uv run pytest -q

# The app against a local API:
flutter run --dart-define=API_BASE_URL=http://10.0.2.2:8000 \
  --dart-define=AUTH0_DOMAIN=... --dart-define=AUTH0_CLIENT_ID=...
```

## 5. Mobile apps (manual)

**Android**, inside `lleida_map/`. `AUTH0_DOMAIN` is also needed as an environment variable, for the login callback:
```bash
AUTH0_DOMAIN=... flutter build apk --release --dart-define=API_BASE_URL=https://api.example.com \
  --dart-define=AUTH0_DOMAIN=... --dart-define=AUTH0_CLIENT_ID=<native client id> \
  --dart-define=AUTH0_AUDIENCE=https://api.comunitat-lleida
```
The APK is written to `build/app/outputs/flutter-apk/app-release.apk`.

**iOS**, on a Mac, inside `lleida_map/`:
```bash
flutter build ipa --release --dart-define=API_BASE_URL=https://api.example.com \
  --dart-define=AUTH0_DOMAIN=... --dart-define=AUTH0_CLIENT_ID=<native client id> \
  --dart-define=AUTH0_AUDIENCE=https://api.comunitat-lleida
```
Then Xcode → Organizer → **Distribute → TestFlight**. The bundle id is `cat.lleida.lleidaCivic`. Automating this later means a macOS runner plus signing certificates, for example with fastlane match.

## 6. Troubleshooting

| Symptom | Likely cause |
|---|---|
| The run stops at "Check the configuration" | A secret or variable is missing from the `production` environment. The error lists which |
| "Host key verification failed" | `SSH_KNOWN_HOSTS` doesn't match the server, for example after rebuilding it. Run `ssh-keyscan` again |
| The deploy times out on the first run | DNS doesn't point at the server yet, so Caddy can't get a certificate |
| The deploy is red with "rolled back" | The new API didn't become healthy. The API logs are in the run output |
| "Check from the internet" fails but the deploy passed | DNS, or the Clouding firewall is blocking port 443 |
| Every API call returns 401 | The app logged in without `audience`, or `AUTH0_AUDIENCE` is different |
| CORS errors in the browser | `APP_DOMAIN` must be exactly the address the web app is served from |
| Login says "callback URL mismatch" | The Auth0 callback URLs don't match exactly (section 1.1) |
| The camera doesn't work on web | The page isn't on HTTPS |

## 7. Security notes

- Secrets live only in GitHub's `production` environment. The server's `api.env` is rewritten on every deploy with mode `600`, and nothing secret is in the repository.
- The `deploy` user can run Docker, which is equivalent to root on that server. Its key is used only by GitHub Actions.
- The API isn't reachable directly from outside, only through Caddy over HTTPS. The firewall allows only ports 22, 80 and 443.
- SSH uses a pinned host key, so the pipeline never connects to a server it doesn't recognise.
