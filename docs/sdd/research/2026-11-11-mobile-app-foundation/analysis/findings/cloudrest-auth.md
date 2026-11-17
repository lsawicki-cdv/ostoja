# Findings: cloud-rest, authentication, OAuth2 and tokens (supla-cloud)

Category: `cloud-rest` (local-only), prefix `cloudrest-`. Answers RQ2 (REST side: OAuth2 grants, personal tokens,
how a mobile client is authorised, target-cloud / broker auth).
Layers: Implementation.
Repo: `/home/lsawicki/Projects/CDV/supla/supla-cloud`, git HEAD `099f50f73`. Citations are relative to that root.
Vendor library behaviour (FOSOAuthServerBundle, bshaffer `OAuth2` library) is NOT verified: `vendor/` is not
installed. Where a claim depends on it, it is marked "library, unverified".

Confidence: High for code in this repo. Medium where a claim depends on library defaults.

---

## 1. OAuth2 server configuration

- Bundle wiring: `config/packages/fos_oauth_server.yaml:3-14`. Entities: access token, auth code, client,
  refresh token (`:4-7`). Custom token manager `App\Auth\SuplaAccessTokenManager` (`:13`), storage
  `App\Auth\SuplaOAuthStorage` (`:14`).
- Configured defaults `access_token_lifetime: 300` and `refresh_token_lifetime: 500` (`:11-12`). These are NOT the
  effective lifetimes: `SuplaOAuth2::createAccessToken()` passes explicit lifetimes from `supla.oauth.tokens_lifetime`
  to every call (`src/Auth/SuplaOAuth2.php:82`, `:88-95`). Other callers of the library default were not traced.
- Token endpoints (all served by the broker-aware controller): `GET,POST /oauth/v2/token`,
  `/api/{version}/oauth/v2/token`, `/api/oauth/v2/token` (`src/Controller/OAuth/BrokerTokenController.php:66-68`).
  Firewall: `config/packages/security.yaml:42-44` marks `^(/api)?(/v\d.\d.\d)?/oauth/v2/token$` as `security: false`.
- Authorisation endpoint: `/oauth/v2/auth` (`src/Controller/OAuth/BrokerAuthorizeController.php:53`). Browser login
  is a form login (`config/packages/security.yaml:46-52`, `check_path: _oauth_login_check`) and requires
  `IS_AUTHENTICATED_FULLY` (`:61`). The consent page is `templates/oauth/authorize.html.twig:23`, which includes the
  bundle's `authorize_content` template.
- Static contract matches: `config/supla-api-docs.yaml:2430-2435` declares only `authorizationCode`, with the same
  two URLs.
- Grant types seen in code:
  - `authorization_code`, `refresh_token`: user-created clients (`src/Controller/Api/OAuthController.php:93`),
    broker clients (`src/Controller/OAuth/AuthorizeOAuthController.php:200`), autodiscover public client stub
    (`src/Auth/AutodiscoverPublicClientStub.php:30`).
  - `authorization_code` only: clients created by the dev/admin CLI (`src/Command/OAuthCreateClientCommand.php:37`).
  - `password`, `refresh_token`: the webapp client (`src/Command/Initialization/OAuthCreateWebappClientInitializationCommand.php:40`).
- PKCE: no `code_challenge` or PKCE handling in `src/` or `config/` (grep, no hit). Library support unverified.
- Auth-code expiry: not set in repo. Library default, unverified.

## 2. Client types

`src/Enums/ApiClientType.php:29-39`:

| Type | Value | Meaning per code comment | Observed use |
| --- | --- | --- | --- |
| WEBAPP | 1 | Client for the SUPLA Cloud web app (`:31`) | Password grant for `/api/webapp-tokens`; looked up by `ApiClientRepository::getWebappClient()` (`src/Repository/ApiClientRepository.php:13-14`) |
| CLIENT_APP | 2 | "API Clients for client apps (smartphones)" (`:33`) | Defined; no assignment found in `src/` (grep) |
| ADMIN | 3 | Created by administrator CLI (`:35`) | `src/Entity/Main/OAuth/ApiClient.php:83` |
| USER | 4 | Created by users via the web GUI (`:37`) | Fixtures set USER (`src/DataFixtures/OAuthClientsFixture.php:43`); the API creates clients for the current user (`OAuthController.php:90-96`) |
| BROKER | 5 | Public clients mapped from Autodiscover (`:39`) | `src/Controller/OAuth/AuthorizeOAuthController.php:200` |

Consequence: the only documented self-service path for a third-party client (such as a Flutter app) is a USER client
created through the web-app session (section 3.1). The CLIENT_APP type exists in code but its creation path was not
found.

## 3. How a mobile client obtains a token (cloud side)

### 3.1 Authorization-code flow with a user-created client
1. Owner creates a client: `POST /api/oauth-clients` (`src/Controller/Api/OAuthController.php:87`). Requires
   `ROLE_WEBAPP` (`:85-86` annotation block). Limit check `isLimitOAuthClientExceeded` (`:92`). Grant types
   auth-code + refresh (`:93`). Redirect URIs are stored (`:107` on update).
2. Client opens `/oauth/v2/auth?client_id=...&redirect_uri=...&scope=...` in a browser; login form and consent
   (section 1).
3. Code exchanged at `POST /oauth/v2/token`.
4. Refresh token is issued only when scope contains `offline_access`
   (`src/Auth/SuplaOAuth2.php:93`; `(new OAuthScope($scope))->hasScope('offline_access')`).

Client creation is also possible from the CLI: `supla:dev:create-client`, auth-code only
(`src/Command/OAuthCreateClientCommand.php:19`, `:37`).

### 3.2 Password grant through the webapp client (`webapp-auth` / `webapp-tokens`)
- `POST /api/webapp-auth` (`src/Controller/Api/TokenController.php:77-78`) takes `username`, `password`. It looks up
  the user's authoritative cloud (`getAuthServerForUser`, `:87`). Local cloud: issues a token directly. Other cloud
  (broker mode only): forwards the request.
- `POST /api/webapp-tokens` (`TokenController.php:97-99`) builds a password-grant request with the webapp client's
  `client_id` and `client_secret` read server-side (`:100-103`) and scope =
  `OAuthScope::getScopeForWebappToken()` (`:106`; definition `src/Auth/OAuthScope.php:132-134`).
- Both routes are PUBLIC in the firewall (`config/packages/security.yaml:62`). A client therefore gets a webapp token
  with only username and password. Grant type comes from the request, default `password` (`TokenController.php:101`; the webapp client only allows `password` and `refresh_token`, see section 1).
- Scope set for webapp tokens removes `offline_access`, `state_webhook`, `mqtt_broker`
  (`src/Auth/OAuthScope.php:117-122`). Consequence: no refresh token is issued (`SuplaOAuth2.php:93`), so a webapp
  token cannot be refreshed. Lifetime: 1200 s in production (`config/packages/supla.yaml:23`, `:86`), 28800 s in dev
  (`config/packages/supla.yaml:103-106`). Actual lifetime is randomised up to +10% (`SuplaOAuth2.php:123-125`).
- Failure handling: 3 failed attempts lock the username for 1200 s (`config/packages/supla.yaml:54-57`;
  `TokenController.php:120-127`); a not-yet-confirmed account returns HTTP 409 with `error: disabled`
  (`TokenController.php:125-131`).
- The webapp token additionally gets a `download_token` with scope `channels_files` (`SuplaOAuth2.php:100-109`).
- The response carries `target_url` (`SuplaOAuth2.php:110`).

### 3.3 Personal access tokens
- Create: `POST /api/oauth-personal-tokens` (`src/Controller/Api/OAuthController.php:158`), `ROLE_WEBAPP` only
  (`@Security` at `:159`). Name and scope required (`:162-171`), `removeNonWebappScopes()` applied (`:170`).
- Creation (`src/Auth/SuplaOAuth2.php:114-121`): scope made explicit with implicit `_r` expansion, token string
  generated, no refresh token, no client authorisation row.
- Expiry: `AccessToken` constructor sets `expiresAt = 0` (`src/Entity/Main/OAuth/AccessToken.php:98-99`), so the token
  does not expire. Cleanup preserves such rows: `SuplaAccessTokenManager::deleteExpired()` only deletes rows with
  `expiresAt > 0` and `< time()` (`src/Auth/SuplaAccessTokenManager.php:44-52`; reasoning in docblock `:31-43`).
- List: `GET /api/oauth-personal-tokens` (`OAuthController.php:149`). Revoke:
  `DELETE /api/oauth-personal-tokens/{accessToken}` and alias `DELETE /api/access-tokens/{accessToken}`
  (`OAuthController.php:181-182`), both `ROLE_WEBAPP`.
- Creating a personal token therefore requires a webapp session token; a personal token cannot mint another one
  (`@Security` at `:159`).

### 3.4 Public / broker clients and target-cloud registration
- Autodiscover-backed client resolution: when an unknown `client_id` arrives at login, the cloud calls
  `fetchClientFromAutodiscover()` (`src/Controller/OAuth/AuthorizeOAuthController.php:106-108`, method at `:194`),
  which calls `/mapped-client-public-id/{id}` (`src/Supla/SuplaAutodiscover.php:181-186`). The branch is inside
  `if ($this->autodiscover->enabled())` and does NOT test `isBroker()` (`AuthorizeOAuthController.php:96-109`,
  as read). So a non-broker cloud with autodiscover enabled also calls out for unknown client ids. Default
  `SUPLA_AUTODISCOVER_URL` is `https://autodiscover.supla.org` (`config/packages/supla.yaml:17`).
- `enabled()` is "URL non-empty" (`src/Supla/SuplaAutodiscover.php:76-78`); `isBroker()` is the broker flag
  (`:80-82`).
- Broker mode (`SUPLA_ACT_AS_BROKER_CLOUD`, default false: `config/packages/supla.yaml:14`) resolves a user's home
  cloud from Autodiscover `/users/{username}` (`src/Supla/SuplaAutodiscover.php:96-111`, `:139-148`).
- Target-cloud registration (for a private cloud): `POST /api/register-target-cloud` (`AuthorizeOAuthController.php:212`)
  checks the email, rejects names containing "supla" in the domain (`:230-234`), requires remote cloud
  version >= 2.3.0 (`:242-246`), and gets a registration token from Autodiscover (`:248`). Remove flow:
  `POST /api/remove-target-cloud` (`:253`) and `DELETE /api/remove-target-cloud/{targetCloudId}/{token}` (`:278`).
- Public apps list: `GET /api/public-oauth-apps` returns non-hidden public clients when the cloud is a target,
  otherwise HTTP 406 (`src/Controller/Api/OAuthController.php:209-211`, body follows).
- Token forwarding for broker clients: `SuplaOAuth2::forwardIssueTokenRequestIfBroker()` verifies a
  `base64`-suffixed refresh/auth code against Autodiscover and throws `ForwardRequestToTargetCloudException`
  (`src/Auth/SuplaOAuth2.php:148-166`).
- Access token format: `<random>.<base64(local cloud address)>` (`src/Auth/SuplaOAuth2.php:65-67`), so a token
  identifies its issuing cloud.
- Broker token lifetimes: access 86400 s, refresh 5184000 s (`config/packages/supla.yaml:90`).

### 3.5 Client-app registration on the device server (not OAuth)
- `ClientAppController` lists and edits device-server client registrations (`src/Controller/Api/ClientAppController.php:71`,
  `:97`, `:135`); these are `supla_client` rows, not OAuth clients.
- Registration windows for these clients: `clients_registration.registration_active_time` initial 604800 s, manual
  86400 s (`config/packages/supla.yaml:58-61`).
- Push token columns on the same entity: `src/Entity/Main/ClientApp.php:124-128`. See the REST findings for why
  push-token registration is not a REST route.

## 4. Token lifetimes and refresh (effective values)

Source: `config/packages/supla.yaml:84-90` (`supla.oauth.tokens_lifetime`), applied in `SuplaOAuth2.php:82-95`.

| Client type | Access (s) | Refresh (s) | Notes |
| --- | --- | --- | --- |
| webapp | `SUPLA_TOKEN_LIFETIME_WEBAPP`, default 1200 (`supla.yaml:23`, `:86`) | none (no offline_access) | dev 28800 (`:103-106`) |
| client_app | 3600 (`:87`) | 5184000 = 60 days (`:87`) | declared "60 days" in comment |
| admin | 3600 | 5184000 (`:88`) | |
| user | 3600 | 5184000 (`:89`) | user-created OAuth clients (type USER) |
| broker | 86400 | 5184000 (`:90`) | |

- Randomisation: `randomizeTokenLifetime()` adds up to +10% (`src/Auth/SuplaOAuth2.php:123-125`).
- Refresh rotation: the presented refresh token is consumed and linked to the new access token
  (`src/Auth/SuplaOAuth2.php:83-87`, `:97-99`).
- Reuse detection is DISABLED: the call to `refreshTokenReuseDetected()` is commented out
  (`src/Auth/SuplaOAuth2.php:139-143`, the call at `:142`). The method exists at `src/Auth/SuplaOAuthStorage.php:221`.
- Token info: `GET /api/token-info` returns `scope` and `expiresAt` for the presenting token
  (`src/Controller/Api/TokenController.php:150-158`).

## 5. Presenting a token and scopes

### 5.1 Presentation
- Header `Authorization: Bearer <token>` (`src/Auth/SuplaOAuth2Authenticator.php:159-168`).
- Query `access_token` or form body `access_token` are accepted ONLY for the `channels_files` scope
  (`src/Auth/SuplaOAuth2Authenticator.php:97-108`, error text at `:104`). This is the mechanism for image and CSV
  download links.

### 5.2 Scopes
Known scopes (`src/Auth/OAuthScope.php:136-161`): `restapi` (deprecated, `:138`), `offline_access`, `channels_ea`,
`channelgroups_ea`, `channels_files`, `state_webhook`, `mqtt_broker`, `scenes_ea`, plus `_r` and `_rw` pairs for
`accessids`, `account`, `channels`, `channelgroups`, `clientapps`, `directlinks`, `iodevices`, `locations`, `scenes`,
`schedules` (`:147-160`). Supported = known minus `restapi` (`:128-130`).

Mobile-relevant scope names: `channels_r`, `channels_rw`, `channels_ea`, `channels_files`, `scenes_r`, `scenes_rw`,
`scenes_ea`, `schedules_r`, `schedules_rw`, `iodevices_r`, `locations_r`, `account_r`, `notifications` (no such
scope; notifications are gated by channel roles), `offline_access`.

Mapping to Symfony roles (`src/Auth/SuplaOAuth2Authenticator.php:86-96`): each scope name becomes `ROLE_<SCOPE>`;
webapp tokens get `ROLE_WEBAPP`, broker tokens `ROLE_PUBLIC_OAUTH_APP`.

Role hierarchy (`config/packages/security.yaml:76-98`):
- `ROLE_*_RW` implies `ROLE_*_R` for accessids, account, channels, channelgroups, clientapps, iodevices, locations,
  schedules. `channels_files` is implied by `channels_r` (`:80`).
- `channels_ea`, `channelgroups_ea`, `scenes_ea` are NOT implied by any `_rw` (not in the hierarchy). A token needs
  the EA scope explicitly to execute actions. Note: `ROLE_RESTAPI` (`:86-98`) bundles the RW roles and EA roles
  except scenes; this is the legacy `restapi` scope.

Observed scope-pair behaviour: `OAuthScope::addImplicitScopes()` adds `_r` when `_rw` is present
(`src/Auth/OAuthScope.php:72-83`); `hasScope()` respects implicit scopes by default (`:85-91`).

### 5.3 Scope sets issued by the cloud
- Personal token: scope from request minus non-webapp scopes (`OAuthController.php:170`).
- Webapp token: all supported scopes minus `offline_access`, `state_webhook`, `mqtt_broker` (`OAuthScope.php:117-134`).
- Test-only: `UserFixtures` sets the full supported scope set (`tests/Integration/Traits/UserFixtures.php:63`).

## 6. Token-based flows that mobile apps would use (summary)

| Flow | Entry | Auth needed | Refresh | Lifetime (prod default) |
| --- | --- | --- | --- | --- |
| Webapp password grant | `POST /api/webapp-tokens` | username + password, public | no | 1200 s |
| Auth-code (user client) | `/oauth/v2/auth` then `/oauth/v2/token` | user login + consent; client created by webapp token | yes if `offline_access` | client_app/user: 3600 s; refresh 60 days |
| Personal token | `POST /api/oauth-personal-tokens` | webapp token | no | never (expiresAt 0) |

## 7. Gaps (no evidence found)

- Query `code_challenge|PKCE` over `src/` and `config/`: no hit (section 1).
- Query `pushToken|push_token|deviceToken|device_token|fcm_token|registration_id` over `src/` and `config/`: only the
  ORM column on `ClientApp` (`src/Entity/Main/ClientApp.php:124-128`) (see REST findings).
- Client type CLIENT_APP assignment: no path found in `src/` (section 2).
- Library defaults (auth-code lifetime, refresh-token rotation semantics in bshaffer OAuth2, header name for API
  versioning in FOSRest): unverified (`vendor/` missing).
- Actual runtime behaviour of the webapp password grant for a mobile user-agent: not exercised; code path only.

---

## Declarative Conclusions

| # | Claim | Speaker | Timestamp | Supporting Reasons (quoted) | Unsupported? |
| --- | --- | --- | --- | --- | --- |
| 1 | `[DECLARATIVE: src/Auth/SuplaAccessTokenManager.php:31-43]` "Two scenarios produce non-expiring tokens we MUST preserve" | Repo author (docblock, undated) | not stated | "AccessToken's constructor initialises the typed `int $expiresAt` property to 0 ... so they end up in the database with 0. Without the `expiresAt > 0` guard ... the hourly cleanup wipes them." Supported by `src/Entity/Main/OAuth/AccessToken.php:99` and guard at `SuplaAccessTokenManager.php:48`. | No (supported by code). |
| 2 | `[DECLARATIVE: config/packages/fos_oauth_server.yaml:11-12]` Access tokens last 300 s and refresh tokens 500 s | Repo config (undated) | not stated | No comment. Overridden at runtime for all `createAccessToken()` calls (`src/Auth/SuplaOAuth2.php:82-95`) by `supla.oauth.tokens_lifetime` (`config/packages/supla.yaml:84-90`). | Yes as an effective value; would mislead anyone who reads only the fos file. |
| 3 | `[DECLARATIVE: src/Auth/OAuthScope.php:138]` "restapi, // deprecated, remove in v3" | Repo author | not stated | Still used: `config/packages/security.yaml:86-98` (`ROLE_RESTAPI`). | Partly: deprecation stated, removal not done. |
| 4 | `[DECLARATIVE: src/Auth/SuplaOAuth2.php:139-143]` Refresh reuse handling exists (call commented out) | Repo author | not stated | The try/catch around the refresh grant has the reuse call commented out (`:142`). No note explains why. | Stated without justification; the disabled behaviour is a finding in its own right. |
| 5 | `[DECLARATIVE: config/supla-api-docs.yaml:2-6]` (auth side) the static spec's OAuth2 flow is the cloud's authorisation contract | Repo author | not stated | Only `authorizationCode` is declared (`:2433`). Code also has the password grant for webapp (`TokenController.php:97-106`) and the Autodiscover broker flows. | Yes: the password grant and broker flows are undocumented in the static contract. |

## Rejected Information

| # | Information | Source | Rejection Reason | Re-include If |
| --- | --- | --- | --- | --- |
| 1 | Full Autodiscover broker flows (`/users`, `/mapped-client*`, `/target-cloud-*`, `/unlock-device`, `/broker-clouds`, `/esp-updates`) | `src/Supla/SuplaAutodiscover.php:96-453` | Multi-cloud and device-unlock internals; only the flows a mobile login touches are summarised | Multi-cloud or broker deployment is in scope |
| 2 | Auto-discovery of new device-server accounts (`/new-account-server`) | `src/Supla/SuplaAutodiscover.php:113-124` | Account creation on a broker, not a mobile login path | Account creation via broker in scope |
| 3 | Brute-force and failed-auth audit internals (`FailedAuthAttemptsUserBlocker`, `UserLoginAttemptListener`) | `src/Model/Audit/FailedAuthAttemptsUserBlocker.php`, `src/Auth/UserLoginAttemptListener.php` | Summarised: limits only | Security review of login throttling |
| 4 | Password hashing and legacy md5 migration in `SuplaOAuthStorage` | `src/Auth/SuplaOAuthStorage.php:79-125` | Implementation detail; no effect on token flow | Password storage or migration review |
| 5 | Admin-only OAuth client CLI and webapp client initialisation | `src/Command/OAuthCreateClientCommand.php`, `src/Command/Initialization/OAuthCreateWebappClientInitializationCommand.php` | Summarised in section 1 and 2 | Dev environment or CI setup in scope |
| 6 | Voter-based access control (`src/Auth/Voter/*`) | `src/Auth/Voter/` | Per-object rules; the route-level role model is in scope | Per-object permissions designed |
| 7 | User-password reset and e-mail flows | `src/Controller/Api/UserController.php:462-569` | Account lifecycle; route existence is in the REST findings | Account features designed |
| 8 | `SuplaOAuth2Authenticator` debug and error payload formats | `src/Auth/SuplaOAuth2Authenticator.php:44-70` | Error text only | Client error handling designed |

## Actor Relevance

Plan defines actors as Supla ecosystem roles (`planning/research-plan.md`, Actors section): mobile client, Supla Cloud
(REST + server), device/gateway.

| Actor | Relevance | Key Takeaway |
| --- | --- | --- |
| Mobile client | High | Three cloud-side token routes exist (webapp password grant, auth-code with a user client, personal token). Only the auth-code route refreshes; the webapp route has no refresh token |
| Supla Cloud (REST + server) | High | Token lifetimes are config-driven (`config/packages/supla.yaml:84-90`); reuse detection off (`SuplaOAuth2.php:142`); Autodiscover is called by default |
| Device/gateway | Low | Not an OAuth actor; device auth is outside this REST category (core-protocol) |
