# How a request is authenticated

The Flutter app signs users in with Auth0. The backend never sees passwords. It only checks the access token the app sends with each request.

```
Flutter ──login──► Auth0 ──► access token (JWT, signed with Auth0's private key)
   │
   └─ GET /me   Authorization: Bearer <token>
                    │
                    ▼
        backend: 1. fetch Auth0's public keys (cached)
                 2. check signature, issuer, audience, expiry
                 3. take `sub` (e.g. "google-oauth2|1234")
                 4. look up users.auth0_sub
                    ├─ found     → that user
                    └─ not found → "needs onboarding" (pick a username)
```

## The steps

1. **Public keys.** The backend downloads Auth0's public signing keys from `https://<AUTH0_DOMAIN>/.well-known/jwks.json` and caches them. If Auth0 rotates its keys, a token signed with a new key makes the backend fetch them again.
2. **Token checks.** All of these must pass:
   - The signature is valid, and the algorithm is RS256 only.
   - The issuer is `https://<AUTH0_DOMAIN>/`.
   - The audience is `AUTH0_AUDIENCE`.
   - The token hasn't expired (30 seconds of leeway for clock drift).
3. **Identity.** The `sub` claim is the user's Auth0 id. It stays the same across logins and depends on the login method, for example `auth0|...` or `google-oauth2|...`.
4. **User lookup.** `sub` is matched against `users.auth0_sub`. A user logging in for the first time has no row yet, so the app shows the onboarding screen and calls `PUT /me` with a username.

## What the app gets back

| Situation | Response |
|---|---|
| No token, or the token fails a check | **401** with `WWW-Authenticate: Bearer error="invalid_token"`. Refresh the token or log in again |
| Valid token, no profile yet, calling `GET /me` | **200** `{"needs_onboarding": true}` |
| Valid token, no profile yet, calling any other protected route | **403** `onboarding_required` |
| Valid token and a profile | The normal response |
| Public route (profiles, explore) with no token | The normal response, as an anonymous user |
| Valid token, but missing a permission the route needs | **403** `missing_permission:<name>` |
| Auth0's public keys can't be fetched | **503** `auth_unavailable`. Not the user's fault; retry later |

## Permissions (city hall staff)

Some actions, such as changing any report's status, need a permission. They use Auth0 RBAC, and the backend reads the `permissions` claim in the access token.

| Permission | Allows |
|---|---|
| `reports:moderate` | Changing any report's status and moderating content |

Setup in the Auth0 dashboard:
1. **Applications → APIs → (our API) → Settings:** turn on **Enable RBAC** and **Add Permissions in the Access Token**.
2. **Permissions tab:** add `reports:moderate`. The name must match `app/core/permissions.py` exactly.
3. **User Management → Roles:** create a role (for example "Ajuntament staff"), give it the permission, and assign it to staff accounts.

`GET /me` returns the caller's `permissions`, so the app can show staff-only buttons. The backend still checks the permission on every request; hiding a button is not security.

## Configuration

The backend needs only two public values and **no Auth0 secret**:

```
AUTH0_DOMAIN=your-tenant.eu.auth0.com
AUTH0_AUDIENCE=https://api.comunitat-lleida
```

The Flutter app must ask for the same audience when it logs in. Otherwise Auth0 returns a token the backend won't accept.
