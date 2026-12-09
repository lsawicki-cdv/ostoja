# cloud-password-grant: Supla Cloud webapp password grant (RQ1)

- Source repo: https://github.com/SUPLA/supla-cloud, default branch, pinned commit
  `4e2bfb5b503078f32d36f062f49fec9c7019c7d5` (2026-11-23, "Deduplicate public client ids before migration").
- Access date: 2026-12-06. All source was read raw through the GitHub MCP tools at that SHA; no live request sent.
- Line numbers: the MCP raw output has none, so findings cite file plus symbol or key. M1's line numbers
  (cloudrest-auth.md) come from an older commit and no longer match this SHA (for example `supla.yaml:86`).
- Secrets: the webapp client's secret is not read or reproduced here; only the file and symbol are named.

## F1. Endpoints and request fields

- `POST /api/webapp-auth` and `POST /api/webapp-tokens`, both in `src/Controller/Api/TokenController.php`
  (`webappAuthAction`, `issueTokenForWebappAction`). Request fields: `username` (the e-mail) and `password`;
  `grant_type` is optional and defaults to `password`. Missing username or password gives 401 with `invalid_grant`
  (`webappAuthAction`) or an assertion error (`webapp-tokens`).
- Both are `PUBLIC_ACCESS` in `config/packages/security.yaml` (access_control entry listing
  `webapp-tokens|webapp-auth`). The regex allows `/api/` or `/api/<d.d.d>/` prefixes. A `/api/v3/` prefix does not
  match `\d\.\d\.\d`; whether `v3` is routed some other way is not shown in these files (gap G2).
- `webapp-auth` first asks the autodiscover service which cloud holds the user (`SuplaAutodiscover::getAuthServerForUser`
  with the e-mail). If that cloud is local it calls the same code as `webapp-tokens`; otherwise it forwards the e-mail
  and password to the target cloud (`TargetSuplaCloudRequestForwarder::issueWebappToken`). `webapp-tokens` does no
  forwarding.
- The standard `POST /oauth/v2/token` firewall (`oauth_token`, `security: false`) also exists, but that is the
  generic OAuth endpoint and needs a client id and secret.
- Confidence: High (code read directly). Test confirms 200 with `access_token` and a `download_token`
  (`tests/Integration/Controller/TokensControllerIntegrationTest.php`, `testIssuingTokenForWebapp`,
  `testIssuingTokenForWebappViaWebappAuthBroker`).

## F2. Client id and secret: the caller sends none

- `issueTokenForWebappAction` loads the webapp client with `ApiClientRepository::getWebappClient()` and puts its
  public id and secret into an internal token request on the server side, then calls
  `SuplaOAuth2::grantAccessToken`. A class comment says the idea of "issuing tokens without client & secret" comes from
  a public gist.
- The web front end calls only `api.post('webapp-auth', {username, password})`
  (`frontend/src/stores/current-user-store.js`, `authenticate`). No client id or secret is in the front end.
- The webapp client is created by `OAuthCreateWebappClientInitializationCommand` with grant types `password` and
  `refresh_token`, type `WEBAPP`. Its secret lives in the database, not in the JS bundle.
- So the answer to "is the webapp client's secret public in the front end" is no; the server injects it. A third
  party needs no secret at all, which also means the endpoint is open to anyone with e-mail and password.
- Intended use: not documented. The API docs source annotates only `/token-info` in this controller (`@OA\Get`); the
  two webapp routes have no OpenAPI annotation, so they are not in the public API docs. The Supla wiki
  "Integrations" page (digest via https://github-wiki-see.page/m/SUPLA/supla-cloud/wiki/Integrations, accessed
  2026-12-06) recommends OAuth Apps (authorization code) for apps shared with others and personal access tokens for
  own use, and does not mention password grant or webapp tokens. A web search found no SUPLA mention of a password
  grant either (digest). Verdict: the use is possible, not documented as meant for third parties.
- Confidence: High for mechanism; Medium for "not meant for third parties" (inferred from absence of docs and the
  `webapp` naming).

## F3. Token lifetime and refresh

- Access token lifetime for type `webapp`: `config/packages/supla.yaml`, `supla.oauth.tokens_lifetime.webapp.access`
  = `%env(int:SUPLA_TOKEN_LIFETIME_WEBAPP)%`, default `'1200'` (s). `when@dev` sets 28800. Self-hosted clouds can set
  the env var, so the value can differ per host.
- `SuplaOAuth2::randomizeTokenLifetime` adds 0.1 to 10 percent, so the real lifetime is about 1201 to 1320 s on the
  default.
- No `refresh` entry exists for `webapp` in `tokens_lifetime`. The refresh flag passed to the parent is
  `OAuthScope($scope)->hasScope('offline_access')`, and the webapp scope set removes `offline_access`
  (`OAuthScope::removeNonWebappScopes`). The integration test asserts `refresh_token` is absent
  (`assertArrayNotHasKey('refresh_token', ...)`). Re-login with e-mail and password is the only renewal.
- Response also carries `download_token` (scope `channels_files`, same lifetime), `target_url`, and `expires_in`
  (used by the front end).
- Re-verification of M1: "webapp password grant (1200 s, no refresh)" holds at this SHA, with the caveats that 1200 is
  the default (env override) and the real lifetime is randomised upward by up to 10 percent.
- Confidence: High.

## F4. Scopes granted

- `OAuthScope::getScopeForWebappToken()` = all supported scopes minus `offline_access`, `state_webhook`,
  `mqtt_broker`. Supported scopes = known scopes minus `restapi`. The set therefore contains: `channels_ea`,
  `channelgroups_ea`, `channels_files`, `scenes_ea`, and `_r`/`_rw` for accessids, account, channels, channelgroups,
  clientapps, directlinks, iodevices, locations, scenes, schedules.
- Required by Ostoja: `channels_r`, `channels_rw`, `channels_ea`, `locations_r` are all included.
- The webapp token is broader than a PAT scoped to those four: it also has `account_rw`, `iodevices_rw`,
  `clientapps_rw`, `schedules_rw`, `accessids_rw`, `directlinks_rw`. The webapp-only API (for example
  `GET /api/oauth-personal-tokens`) answers 200 to this token (`testAccessingWebappOnlyApiWithIssuedWebappToken`),
  so it can mint PATs; the download token gets 403 there.
- The scope cannot be narrowed by the caller: the request builds `scope` server-side; a `scope` field in the body is
  not read.
- Confidence: High.

## F5. Does the token work against /api/3 REST like a PAT?

- Both PATs and OAuth tokens are checked by the same authenticator, `SuplaOAuth2Authenticator` (firewall `api`,
  `^/api/`, stateless). It takes `Authorization: Bearer <token>`, turns each scope into a `ROLE_<SCOPE>`, and adds
  `ROLE_WEBAPP` for webapp tokens. The token string has the form `<random>.<base64 of cloud url>` for every token
  (`SuplaOAuth2::genAccessToken`), so Ostoja's `DecodeCloudAccount` would parse a webapp token the same way.
- The Supla web app itself uses this token to call the same REST API (`api.get('users/current')`, channel and
  location stores). Tests: `/api/server-info` and `/api/token-info` return 200 with it.
- `GET /token-info` returns `scope` and `expiresAt` for the used token (annotated in `TokenController`), so the app's
  existing verifier call works unchanged.
- Not found in these files: a specific test of `/api/v3/channels` with a webapp token. Role hierarchy
  (`ROLE_CHANNELS_RW` implies `ROLE_CHANNELS_R`) is in `security.yaml`. Inference, not a recorded test.
- Confidence: High that the auth layer is shared; Medium that every v3 channel route accepts it (no direct test seen).

## F6. 2FA, captcha, account lock, throttling

- 2FA and captcha: a code search for `captcha`, `recaptcha`, `totp`, `2fa` over the whole repo at this SHA returned
  zero hits, and `frontend/src/login/login-form.vue` has only e-mail and password fields. No second factor exists in
  this code (absence of evidence; the search covers the repo only, not an external gateway in front of the hosted
  cloud). Confidence: High for the code, Low for the production deployment.
- Lock-out: `supla.brute_force_auth_prevention` in `supla.yaml`: enabled by default
  (`SUPLA_BRUTE_FORCE_AUTH_PREVENTION_ENABLED`), `max_failed_attempts: 3`, `block_time_seconds: 1200`.
  `FailedAuthAttemptsUserBlocker::isAuthenticationFailureLimitExceeded` counts the last 3 audit entries for the
  username and client IP in the window; it is locked only if all 3 are `AUTHENTICATION_FAILURE`.
  Key is username plus IP, so one IP is blocked, not the whole account.
- Error contract of `webapp-tokens` after a failed grant: locked gives 429 `{error: locked}`; user not confirmed
  gives 409 `{error: disabled}`; any other failure gives 401. The front end maps 401 to wrong password, 409 to
  "not confirmed", 429 to "locked" (`login-page.vue`). `UserProvider::loadUserByIdentifier` also throws on lock and on
  disabled accounts.
- Request rate limit `SUPLA_API_RATE_LIMIT_*` (1000 per 3600 s per user, 320 per 60 s global, non-blocking by
  default) applies to the API, not specifically to sign-in.
- Confidence: High (code).

## F7. Other facts relevant to a design

- The password goes to Supla as a form or JSON field; password hashing is bcrypt server-side (`security.yaml`).
- Because `webapp-auth` calls autodiscover with the e-mail and may forward credentials to another cloud, the e-mail
  determines the target host; the response's `target_url` and the token suffix carry the host.
- Behaviour with an account that has signed in elsewhere: nothing in the code limits concurrent webapp tokens.
  Not verified further.

## Gaps and unverified

- G1. Whether a user-created OAuth app (type ADMIN) may use `grant_type=password` on `/oauth/v2/token`: not shown;
  default allowed grant types for new clients were not read. Would need `ApiClientRepository`/`ClientManager`.
- G2. Exact public URL path and version prefix of `webapp-auth` on the hosted cloud (routing prefix not read; the
  front end's `api` base was not opened).
- G3. Whether hosted cloud adds WAF, captcha or extra throttling in front: not observable from source; no live test
  allowed.
- G4. Supla's stance on third-party use of `webapp-auth`: no statement found; could ask in the Supla forum.

## Rejected Information

| Information | Source | Why Rejected | Re-include If |
| --- | --- | --- | --- |
| Authorization-code flow details (PKCE, redirect URI checks, refresh rotation, broker forwarding) | `src/Auth/SuplaOAuth2.php`, `src/Auth/OAuthPkce` | Belongs to route (b), `cloud-auth-code` gatherer | Routes are merged or compared side by side |
| Client lifetimes for `client_app`, `admin`, `user`, `broker` (3600 s access, 60 d refresh; broker 86400 s) | `config/packages/supla.yaml`, `oauth.tokens_lifetime` | Not the password-grant client; relevant to auth-code | Auth-code route is evaluated |
| Personal access token creation limits (webapp session needed) | `OAuthController` as quoted in M1 cloudrest-auth.md | PAT flow is today's mechanism, not RQ1 | A hybrid "sign in, then mint a PAT" route is considered |
| Fixture credentials in tests and SQL dumps | tests and `frontend/tests/e2e/.../00_required.sql` | Test data, and secrets are never copied | Never |
| Design opinion on whether to use the endpoint | n/a | Gather evidence only | Design phase |

## Actor Relevance

Research plan has no Actors section at the time of reading for this category; no actor tagging applied.
