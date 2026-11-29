# Running the backend locally, exposed with VS Code port forwarding

The quickest way to share the backend with the team or the Flutter app: it runs on your computer, and VS Code gives it a public HTTPS address. For the real server, see [deployment.md](deployment.md).

```
Flutter app / browser ──HTTPS──► https://<id>-8000.<region>.devtunnels.ms ──► VS Code ──► 127.0.0.1:8000 (FastAPI)
                                                                                                ├─► Tiger Data
                                                                                                └─► Auth0 (public keys)
```

## 1. Configure (once)

`backend/.env` (git ignores it):
```ini
DATABASE_URL=postgres://tsdbadmin:<password>@<host>:<port>/tsdb?sslmode=require   # from the Tiger console
AUTH0_DOMAIN=dev-zuvgx0pwv2roerjg.us.auth0.com      # include the region (.us.)
AUTH0_AUDIENCE=<the identifier of your Auth0 API>
CORS_ORIGINS=*
```

## 2. Start the backend

```bash
cd backend
uv sync
uv run alembic upgrade head
uv run fastapi dev app/main.py --host 127.0.0.1 --port 8000 --proxy-headers --forwarded-allow-ips='*'
```
- `127.0.0.1` means it's reachable only through the tunnel, not from other devices on your Wi-Fi.
- The `--proxy-headers` flags make links and redirects use the tunnel's `https://` address.
- It reloads by itself when you change code. Stop it with `Ctrl+C`.

## 3. Expose it with VS Code

1. Open the **Ports** panel (next to Terminal), then **Forward a Port**, and type `8000`.
2. Right-click the port, then **Port Visibility → Public**. A *Private* port asks for a GitHub login, which apps can't do.
3. Copy the **Forwarded Address**, for example `https://abc123-8000.euw.devtunnels.ms`.

## 4. Check it works

- Open `https://<forwarded-address>/health`. It should show `"database":"ok"`.
- `https://<forwarded-address>/docs` has the interactive API. Use **Authorize** to paste an Auth0 token.

## 5. Use it from the Flutter app

All the app's data comes from the backend; there's no offline or demo mode. Without `API_BASE_URL`, the app uses the local development backend on port **8080**: `http://127.0.0.1:8080` on the web, desktop and the iOS simulator, and `http://10.0.2.2:8080` on the Android emulator (see `lib/core/config.dart`). So start the backend with `--port 8080` (or pass `API_BASE_URL` with your port).

In a browser on this computer (no tunnel needed):
```bash
cd lleida_map
flutter run -d web-server --web-hostname 127.0.0.1 --web-port 5000
```
Then open http://127.0.0.1:5000. Release builds get `API_BASE_URL` from the deploy ([deployment.md](deployment.md)).

On a phone, through the tunnel:
```bash
flutter run --dart-define=API_BASE_URL=https://<forwarded-address> \
  --dart-define=AUTH0_DOMAIN=dev-zuvgx0pwv2roerjg.us.auth0.com \
  --dart-define=AUTH0_CLIENT_ID=<client id> --dart-define=AUTH0_AUDIENCE=<audience>
```
- The app's `ApiClient` already sends the header that skips the dev tunnel's warning page, and completes the relative photo URLs (`/media/…`).

## Good to know

- **The address can change** when VS Code restarts. Check the Ports panel and update `API_BASE_URL`.
- **Public means anyone with the URL can call the API.** Stop forwarding when you're done.
- **Data:** this uses the real Tiger database with its demo data. Remove the demo data with `uv run python scripts/seed.py --clear`.
- **Auth0 audience:** if it's the Management API (`…/api/v2/`), logins work, but Auth0 doesn't add `permissions`, so staff features (`reports:moderate`) won't work. Create an API in Auth0 (for example `https://api.comunitat-lleida`) and use its identifier.

| Problem | Fix |
|---|---|
| The tunnel shows 502 or "connection refused" | The backend isn't running, or isn't on port 8000 |
| The app gets 401 | Missing token, or the token's audience isn't `AUTH0_AUDIENCE` |
| 503 `auth_unavailable` | `AUTH0_DOMAIN` is wrong (check the region) or there's no internet |
| The browser gets CORS errors | Set `CORS_ORIGINS=*` (or the app's address) in `backend/.env` |
