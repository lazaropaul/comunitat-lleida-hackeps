# Auth0: what to implement

Ideas taken from Auth0's MLH get-started page (<https://developer.auth0.com/resources/get-started/mlh>) and the pages it links to, sorted by when we'll do them. How the backend checks tokens is in [auth-flow.md](auth-flow.md).

**Current focus: Phase 1.** Get login working end to end, from the Flutter app to `GET /me` on the backend.

---

## Phase 1: basic login (now)

| # | Idea | What it is | Where | Effort | Notes |
|---|---|---|---|---|---|
| 1 | **Flutter quickstart (`auth0_flutter`)** | The official SDK. `webAuthentication().login()` opens Auth0's login page and returns the tokens | Flutter | Core | Pass `audience: https://api.comunitat-lleida`, or the backend rejects the token |
| 2 | **Callback URLs** | Android: `https://{domain}/android/{package}/callback`. iOS uses the bundle id | Dashboard + Flutter | 5 min | Required. A wrong URL is the most common reason login fails |
| 3 | **`credentialsManager` and refresh tokens** | Stores tokens securely and renews them on its own. `hasValidCredentials()` skips the login screen. The default scopes include `offline_access` | Flutter (+ turn on *Allow Offline Access* on the API) | 15 min | Users stay logged in, and Flutter always sends a fresh token |
| 4 | **Google login** | New tenants already have `google-oauth2` enabled with Auth0's development keys | Dashboard | 0 min for the demo | The backend already handles `google-oauth2\|…` ids. Real Google keys are only needed for production |
| 8 | **RBAC (permissions in tokens)** | Gives city hall staff the `reports:moderate` permission | Dashboard | 5 min | **The backend side is done** (it reads the `permissions` claim). Setup steps are in [auth-flow.md](auth-flow.md#permissions-city-hall-staff) |

### Phase 1 checklist

**Auth0 dashboard**
- [ ] Create a tenant (free plan: 7,500 active users, no credit card).
- [ ] **Applications → APIs → Create API**:
  - [ ] Identifier `https://api.comunitat-lleida`, signing algorithm RS256.
  - [ ] Turn on **Allow Offline Access**.
  - [ ] Turn on **Enable RBAC** and **Add Permissions in the Access Token**.
  - [ ] Add the permission `reports:moderate`.
- [ ] **Applications → Create Application → Native** (for Flutter):
  - [ ] Write down the Domain and Client ID; the Flutter app needs both.
  - [ ] Add the Allowed Callback URLs and Allowed Logout URLs for Android and iOS.
- [ ] **Authentication → Social:** check that `google-oauth2` is enabled for the Native app.
- [ ] **User Management → Roles:** create "Ajuntament staff" with `reports:moderate`.

**Backend**
- [ ] Put the values in `backend/.env`:
  ```
  AUTH0_DOMAIN=<your-tenant>.eu.auth0.com
  AUTH0_AUDIENCE=https://api.comunitat-lleida
  ```
- [ ] Get a test token from the API's **Test** tab and call:
  ```bash
  curl -H "Authorization: Bearer <token>" http://localhost:8000/me
  ```
  Expected: `{"needs_onboarding": true, ...}`.

**Flutter**
- [ ] `flutter pub add auth0_flutter`. It needs Flutter 3.24+ and Dart 3.5+.
- [ ] Android: add `manifestPlaceholders` (`auth0Domain`, `auth0Scheme: "https"`) in `build.gradle`.
- [ ] Log in with `audience: 'https://api.comunitat-lleida'`.
- [ ] Use `credentialsManager.credentials()` to get the access token before each API call.
- [ ] Handle `GET /me`: if `needs_onboarding` is true, show the "pick a username" screen and send it with `PUT /me`.
- [ ] On **401**, try to refresh the token; if that fails, send the user back to login.

---

## Phase 2: polish for the demo (later, little or no code)

| # | Idea | What it is | Where | Effort | Notes |
|---|---|---|---|---|---|
| 5 | **Breached password detection** | Blocks passwords that have appeared in known data leaks | Dashboard toggle | 2 min | Free security with no code; good for the pitch |
| 6 | **Passkeys** | Fingerprint or Face ID login instead of a password, on Auth0's login page | Dashboard | 5 min | A strong demo moment, with no Flutter code. Needs Identifier First on and custom login pages off |
| 7 | **Biometric unlock** (`enableLocalAuthentication`) | Asks for a fingerprint before reusing the saved session | Flutter | 10 min | Android: `MainActivity` must extend `FlutterFragmentActivity` |
| 9 | **`useEphemeralSession`** | Removes the iOS "wants to sign in" popup, but turns off single sign-on | Flutter | 1 line | Fine for us, since there's only one app |
| 10 | **Passwordless (email code)** | Log in with a one-time code; examples in the SDK's EXAMPLES.md | Dashboard + Flutter | 20 min | Maybe. Passkeys plus Google already cover "no password" |

## Not doing (for now)

| # | Idea | What it is | Why not |
|---|---|---|---|
| 11 | **DPoP** | Ties tokens to the device, so a stolen token is useless elsewhere | The backend would need to check a proof on every request; hours of work. Mention it in the pitch as future work |
| 12 | **MFA** | A second factor at login | Slows citizens down when they're reporting. Maybe for staff accounts later |
| 13 | **Organizations** | Separate groups of users, one per customer | There's only one city |
| 14 | **Flask / Django / Express quickstarts** | Login for server-rendered websites, using sessions and a client secret | A different pattern. Ours is "Flutter logs in, the API checks the token". Don't follow them for the backend |

---

## Sources
- Auth0 MLH get started: <https://developer.auth0.com/resources/get-started/mlh>
- Flutter quickstart: <https://auth0.com/docs/quickstart/native/flutter/interactive>
- Flutter SDK examples (DPoP, passwordless): <https://github.com/auth0/auth0-flutter/blob/main/auth0_flutter/EXAMPLES.md>
- Google social connection lab: <https://developer.auth0.com/resources/labs/authentication/google-social-connection-to-login>
- Passkeys: <https://auth0.com/docs/authenticate/database-connections/passkeys/configure-passkey-policy>
- Breached password detection: <https://auth0.com/docs/secure/attack-protection/breached-password-detection>
- RBAC: <https://auth0.com/docs/manage-users/access-control/rbac>
