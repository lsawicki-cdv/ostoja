# Findings summary: email-sign-in

Research question: which route lets the Ostoja app sign in with the Supla account's e-mail and password (PAT kept as
an option): (a) the password route, (b) OAuth authorization code, (c) the SRPC token? See
`../../planning/research-brief.md`.

Sources were pinned as follows:

- **supla-cloud:** `4e2bfb5b` (v26.11.02). Production runs v26.11.01 (`b68e449f`), one tag behind; the
  difference does not touch OAuth (`gaps-deployment-forum.md` 1.4).
- **supla-core:** `18abf34c`.
- **supla-android:** `a206dd38`.
- **supla-ios:** `05bd9617`.
- **Ostoja:** `bdb3d45`.

Ten findings files from eight gatherers (six planned, two gap-fill).

## Files

| File | Category | Covers |
| --- | --- | --- |
| `ostoja-signin-findings.md` | ostoja-signin (local) | Current flow, never-expires assumptions A–K, per-route app change map |
| `ostoja-test-safety-tests-fake-cloud.md` | ostoja-test-safety (local) | Fake cloud auth, tests touching sign-in, live-suite limits |
| `ostoja-test-safety-rules-and-m1-claims.md` | ostoja-test-safety (local) | PSP/threat/design rules, M1 K2/K4/K16 claims to re-verify |
| `cloud-password-grant-webapp-tokens.md` | cloud-password-grant (web) | Route (a): `webapp-auth` / `webapp-tokens` |
| `cloud-auth-code-oauth-authorization-code.md` | cloud-auth-code (web) | Route (b): clients, redirects, PKCE, refresh, Flutter packages |
| `srpc-registration-route-c.md` | srpc-registration (web) | Route (c): SRPC sequence, token scope and lifetime, licences |
| `cloud-multiserver-terms-multiserver.md` | cloud-multiserver-terms (web) | Autodiscover, broker/target, how apps find the server |
| `cloud-multiserver-terms-scopes-limits-terms.md` | cloud-multiserver-terms (web) | Scope tables, lockout, rate limit, captcha, 2FA, terms |
| `gaps-deployment-forum.md` | gap fill (web, live public GETs) | Deployed version, forum/wiki, regulations, third-party clients |
| `gaps-code.md` | gap fill (web) | Broker `/api/oauth/authorize`, webapp path rules, lockout IP, client scopes and grants, official apps' REST URL, Flutter packages |

## Merged facts per route

### Route (a): password route, `POST /api/webapp-auth` (or `/api/webapp-tokens` on the account's own cloud)

| # | Fact | Confidence | Source |
| --- | --- | --- | --- |
| A1 | Body `username` (e-mail), `password`; no client id or secret from the caller: the server injects the webapp client. No Origin/Referer/CSRF/cookie/User-Agent check stops a native app. | High | password-grant; gaps-code Q2 |
| A2 | `webapp-auth` asks autodiscover for the user's cloud and forwards to its `webapp-tokens`; the token is relayed with `target_url`. | High (code) | password-grant; multiserver M-* |
| A3 | Public only at `/api/webapp-auth` and `/api/<d.d.d>/…`; `/api/3/` and `/api/v3/` fall to the authenticated catch-all. | High (regex), not run | gaps-code Q2 |
| A4 | Token: `<random>.<base64 cloud url>` (works with `DecodeCloudAccount`), all scopes except `offline_access`, `state_webhook`, `mqtt_broker`, so the four Ostoja scopes and many more (`account_rw`, `clientapps_rw`, …); the caller cannot narrow them. | High | password-grant; scopes-limits |
| A5 | Lifetime `SUPLA_TOKEN_LIFETIME_WEBAPP` default 1200 s (+0.1–10 % jitter); no refresh token (integration test asserts it). | High (code); production value not observed | password-grant |
| A6 | Lockout: 3 failures per (e-mail, IP) blocks for 1200 s → 429 `locked`; unconfirmed account 409 `disabled`; else 401. No captcha, no 2FA in code. | High (code) | password-grant; scopes-limits; gaps-code |
| A7 | Through a broker the target sees the broker's IP (only `X-Real-Ip` sent, honoured only from known brokers). All 8 probed hosts are brokers, so either the lock is shared by all brokered logins or it does not fire. | Medium (not run) | gaps-code Q3; deployment 1.3 |
| A8 | Undocumented for third parties (no OpenAPI annotation, not in wiki/API docs), and not forbidden by the EN/PL regulations. No Supla statement either way found (forum unreadable). | Medium | password-grant; deployment §2–3 |
| A9 | Two open-source self-hosted tools use `webapp-auth` with e-mail and password; one uses it once to mint a PAT or OAuth app and keeps only that. | High | deployment §4 |
| A10 | A webapp token can create a PAT (`oauth-personal-tokens` is webapp-only) and OAuth clients. | High (code) | password-grant; auth-code |

### Route (b): OAuth authorization code

| # | Fact | Confidence | Source |
| --- | --- | --- | --- |
| B1 | User clients: created in the web app (webapp-token only), max 20 per user, grants fixed to `authorization_code` + `refresh_token` (never `password`), valid only on their creator's cloud. | High | auth-code; gaps-code Q4–Q5 |
| B2 | Public clients work on every cloud through the broker; listing is by Supla admin on request, no published criteria. | Medium | auth-code; deployment 2.2–2.4 |
| B3 | `/oauth/v2/auth`, `/oauth/v2/token`; client secret required for code and refresh grants; `redirect_uri` required at both; `state` not enforced. | High | auth-code |
| B4 | Redirect URIs: http/https only (custom scheme refused); prefix match with equal host and port; loopback `http://127.0.0.1:<fixed port>` and https App Links register. | High (code) | auth-code; gaps-code Q4 |
| B5 | Access 3600 s (+jitter), refresh 60 days only with `offline_access`, rotating, reuse detection off; a rotated token gives `invalid_grant`. | High | auth-code (wiki says ~30 days: contradiction C1) |
| B6 | PKCE optional, S256 only, verifier in POST body; added 2026-10-20 and deployed (v26.11.01 contains it). | High | auth-code; deployment 1.4–1.5 |
| B7 | Consent screen shows client and scopes; user cannot narrow; revocation in web app. Any supported scope may be requested. | High | auth-code; gaps-code Q4 |
| B8 | `flutter_appauth`: S256 PKCE by default, client secret via Basic; Android redirects only via custom scheme or hand-written intent filter; https App Link on Android not documented. `flutter_web_auth_2`: https callback with Digital Asset Links, no PKCE/exchange of its own. No maintained Android loopback listener package. | Medium | auth-code; gaps-code Q7 |

### Broker `POST /api/oauth/authorize` (found during research; a variant of b)

| # | Fact | Confidence | Source |
| --- | --- | --- | --- |
| C1 | Takes `username` + `password` (or `target_token`), `client_id`, `redirect_uri`, `scope`, `decision=approve`, optional PKCE; returns `{outcome, redirectUrl}` holding the code. Codes live 30 s and are exchanged at `/oauth/v2/token`. | High (code) | gaps-code Q1 |
| C2 | Works only for autodiscover public clients (unmapped → 400 `invalid_client`), only on a broker; may grant `offline_access` (refresh 60 days). Shares the lockout. | High (code) | gaps-code Q1 |
| C3 | Live: routed in production (`GET` → 405 `Allow: POST`), `oauthAuthorizationApiVersion` 1 advertised; called "dormant" (no UI uses it). Not POSTed. | High (routing), unknown behaviour | deployment 1.6; gaps-code Q1 |

### Route (c): SRPC token

| # | Fact | Confidence | Source |
| --- | --- | --- | --- |
| D1 | Token scope is `channels_r channels_files` only: no `channels_rw`, `channels_ea`, `locations_r`. The official apps send actions over SRPC, REST only for history, icons, photos. | High | srpc F1 |
| D2 | Lifetime default 300 s, no refresh; the apps ask again over SRPC. | High (code), production value unknown | srpc F5 |
| D3 | Sequence: TLS 2016, `REGISTER_CLIENT_D` (87) with e-mail, optional password, GUID, AuthKey → result 96; `OAUTH_TOKEN_REQUEST` 340 → 350. Password authorises one registration (superuser). | High | srpc F2–F4 |
| D4 | The C client verifies no certificate; server allows TLS 1.0–1.3 at OpenSSL level 0. | Medium-High | srpc F6 |
| D5 | All four repos GPL-2.0(-or-later); a Dart client must be clean-room. | High (metadata) | srpc F9 |

### Shared

| # | Fact | Confidence | Source |
| --- | --- | --- | --- |
| E1 | Autodiscover `GET https://autodiscover.supla.org/users/<e-mail>` (no auth) returns `email`, `server`; closed source; the official apps use it only for the SRPC host and take the REST URL from the token suffix. | Medium-High | multiserver; srpc F7; gaps-code Q6 |
| E2 | API rate limit 1000/h per user, 320/min global, non-blocking by default; `/oauth/v2/token` and webapp-token requests are outside it. | High (code) | scopes-limits; gaps-code Q4 |
| E3 | Home Assistant's SUPLA integration uses server address + PAT, not OAuth. | Medium-Low | scopes-limits |

### App side (Ostoja)

| # | Fact | Confidence | Source |
| --- | --- | --- | --- |
| F1 | Flow is PAT-only: paste → decode URL from token → confirm host → `token-info` scope check (four scopes) → store URL + token in secure storage. | High | signin §1 |
| F2 | Never-expires assumptions: two-key store with no expiry; `CloudAccount` without expiry; client fixed to one token; `expiresAt` unread; 401/403 both `Unauthorized`, which signs out and clears history; no single-flight across poll, writes, history, icons. | High | signin §2 A–I |
| F3 | Fake cloud: one fixed bearer, `expiresAt` 0, no token/OAuth/webapp routes, no SRPC. Live suite has only a PAT; no password variable. | High | test-safety-tests |
| F4 | No password rule in PSP, ADRs, design or threats; PSP §5 rows (d), (g), (k) are blank; threats T1 assumes the token never expires. | High | test-safety-rules |

## Contradictions (detail in `99-verification.md`)

C1 refresh 60 days (code) vs ~30 days (wiki); C2 M1 "no PKCE" vs optional S256 now; C3 M1 K2 "apps get their REST
token over SRPC" holds, but the token is read-mostly (D1), so it is not a general REST token; C4 brief's "Home
Assistant uses OAuth" vs PAT; C5 design `mobile-app-foundation.md` scope list (three) vs ADR-0014 and code (four).
