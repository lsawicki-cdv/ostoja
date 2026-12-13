# Findings: auth-scopes (category `auth-scopes`, local)

Research: web and management (M7b, issue #27). Sub-question 6: token scopes for management features.
Source: `supla-cloud` checkout (read-only), Ostoja ADRs and app code. No live probe was made in this category.
Every claim below is from code reading (verified in code) unless tagged `declarative` (stated without a runtime check)
or `unverified` (inferred, not confirmed against a row or a response).

Line numbers are `supla-cloud/` paths unless a path is given.

## 1. Scope catalogue

The cloud's known scope list is `getAllKnownScopes()` in `src/Auth/OAuthScope.php:136-165`. The supported list is the
known list minus `restapi` (`OAuthScope.php:128-130`). The known list is 8 special scopes plus 10 families with an `_r`
and `_rw` scope each (`OAuthScope.php:137-163`).

| Scope | Meaning in code | Issued to PAT? | Issued to webapp token? | Source |
| --- | --- | --- | --- | --- |
| `restapi` | Deprecated, "remove in v3". Not supported, rejected by `ensureThatAllScopesAreSupported` | No | No | `OAuthScope.php:128-130, 137-138, 51-57` |
| `offline_access` | Makes the grant issue a refresh token | No (stripped) | No (stripped) | `OAuthScope.php:117-122`; `OAuthController.php:170`; `TokenController.php:106`; `SuplaOAuth2.php:93` |
| `state_webhook` | Gates the state-webhook routes (`ROLE_STATE_WEBHOOK`) | No (stripped) | No (stripped) | `StateWebhookController.php:65, 111, 125`; `OAuthScope.php:117-122` |
| `mqtt_broker` | Gates the MQTT settings route (`ROLE_MQTT_BROKER`); needs the user's MQTT enabled | No (stripped) | No (stripped) | `MqttSettingsController.php:60`; `OAuthEventListener.php:94`; `OAuthScope.php:117-122` |
| `channels_files` | Downloads only (CSV, icon images). Only scope allowed for a token in the URL or form body | Yes | Yes (also a separate `download_token`) | `SuplaOAuth2Authenticator.php:97-104`; `SuplaOAuth2.php:101-108`; `ChannelMeasurementLogsController.php:734`; `UserIconController.php:266` |
| `channels_r`, `channels_rw`, `channels_ea` | Read, write, execute channel actions | Yes | Yes | `ChannelController.php:157-555` |
| `channelgroups_r`, `channelgroups_rw`, `channelgroups_ea` | Read, write, act on groups | Yes | Yes | `ChannelGroupController.php:118-311` |
| `scenes_r`, `scenes_rw`, `scenes_ea` | Read, write; `scenes_ea` is a standalone scope, not in the `_rw` family loop | Yes | Yes | `OAuthScope.php:145, 157-162`; `ScenesController.php:150-383` |
| `schedules_r`, `schedules_rw` | Read; write (create, change, delete, enable) | Yes | Yes | `ScheduleController.php:121-287` |
| `locations_r`, `locations_rw` | Read; write | Yes | Yes | `LocationController.php:112-226` |
| `iodevices_r`, `iodevices_rw` | Read; write (includes PATCH actions such as factory reset) | Yes | Yes | `IODeviceController.php:124-469` |
| `accessids_r`, `accessids_rw` | Read; write | Yes | Yes | `AccessIDController.php:123-217` |
| `account_r`, `account_rw` | Read; write of the current user | Yes | Yes | `UserController.php:211-225, 341` |
| `clientapps_r`, `clientapps_rw` | Read; write of client apps | Yes | Yes | `ClientAppController.php:72-136` |
| `directlinks_r`, `directlinks_rw` | Read; write of direct links | Yes | Yes | `DirectLinkController.php:107-259` |

Verified in code, `OAuthScope.php:72-83`: `addImplicitScopes()` adds `X_r` when `X_rw` is present. Nothing else is
implied. So `_ea` scopes never imply `_r`, which matches ADR-0016 K8 (`docs/adr/0016-token-requires-scene-and-group-scopes.md`).
The same implication exists as a Symfony role hierarchy in `config/packages/security.yaml:76-93`. That file also makes
`ROLE_CHANNELS_R` inherit `ROLE_CHANNELS_FILES` (`security.yaml:80`), so a header token with `channels_r` can reach the
`channels_files` routes (CSV export, icon image). Declarative consequence, not probed.

## 2. Route to scope map for management features

Format: method and path, the scope the annotation requires, and the file and line of the `@Security` annotation.
Routes are listed by the scope they need. Routes that need only a webapp role are in section 3.

### accessids
- `GET /accessids`, `GET /accessids/{id}`: `accessids_r` (`AccessIDController.php:123, 146`)
- `POST /accessids`, `DELETE /accessids/{id}`: `accessids_rw` (`AccessIDController.php:158, 184`)
- `PUT /accessids/{id}`: ownership only, no scope expression on the annotation (`AccessIDController.php:217`). Gap, see section 6.

### channels and devices
- `GET /channels`, `GET /channels/states`, `GET /channels/{id}`: `channels_r` (`ChannelController.php:157, 226, 271`)
- `PUT /channels/{id}`, `PATCH /channels/{id}/settings`, `DELETE /channels/{id}`, `POST /channels` (virtual channel),
  `PATCH /channels/{id}/subdevice`: `channels_rw` (`ChannelController.php:316, 555, 634, 759, 720`)
- `PATCH /channels/{id}` (the action: `OPEN`, `TURN_ON`, `SHUT`, and so on): `channels_ea` (`ChannelController.php:529`)
- `GET /channels/{id}/measurement-logs` and the other log reads: `channels_r` (`ChannelMeasurementLogsController.php:354-507`)
- `DELETE /channels/{id}/measurement-logs` (history deletion): `channels_rw` (`ChannelMeasurementLogsController.php:674`)
- `GET /channels/{id}/measurement-logs-csv` (download): `channels_files` (`ChannelMeasurementLogsController.php:734`)
- `GET /iodevices`, `GET /iodevices/{id}`, `GET /subdevices`: `iodevices_r` (`IODeviceController.php:124, 200, 447`)
- `PUT /iodevices/{id}`: `iodevices_rw` (`IODeviceController.php:281`)
- `PATCH /iodevices/{id}`, which also carries device actions (firmware update, factory reset): `iodevices_rw`
  (`IODeviceController.php:367`; the `factoryReset` branch follows in the same handler, `IODeviceController.php:385-392`)
- `DELETE /iodevices/{id}`: `iodevices_rw` (`IODeviceController.php:469`)
- `GET /channels/{id}/reactions`, `GET /reactions`, and their `POST`, `PUT`, `DELETE`: `channels_r` or `channels_rw`
  (`ReactionController.php:81-205`)
- `GET /channels/{id}/notifications`, `GET /notifications/{id}`: `channels_r`; `PUT /notifications/{id}`: `channels_rw`;
  `PATCH /notifications` (send test): `channels_ea` (`NotificationController.php:70, 89, 113, 162`)
- `GET /iodevices/{id}/notifications`: `iodevices_r` (`NotificationController.php:187`)
- `PUT /integrations/amazon-alexa`, `PUT /integrations/google-home`: `channels_ea` (`IntegrationsController.php:45, 74`)
- OCR images, weather cities, energy-price parameters: `channels_r` (`IntegrationsController.php:101, 126, 151, 163`)
- `POST /user-icons`, `POST /user-icons.base64`, `DELETE /user-icons/{id}`: `channels_rw`; list and read: `channels_r`;
  image: `channels_files` (`UserIconController.php:90, 126, 224, 251, 266, 289`)
- `DELETE /integrations/state-webhook`: `state_webhook` only (`StateWebhookController.php:65`)

### locations, channel groups, scenes, schedules
- `GET /locations`, `GET /locations/{id}`: `locations_r` (`LocationController.php:112, 160`)
- `POST /locations`, `PUT /locations/{id}`, `DELETE /locations/{id}`: `locations_rw` (`LocationController.php:129, 173, 226`)
- `GET /channel-groups`, `GET /channel-groups/{id}`: `channelgroups_r` (`ChannelGroupController.php:118, 164`)
- `POST`, `PUT`, `DELETE /channel-groups`: `channelgroups_rw` (`ChannelGroupController.php:187, 237, 261`)
- `PATCH /channel-groups/{id}` (group action): `channelgroups_ea` (`ChannelGroupController.php:311`)
- `GET /scenes`, `GET /scenes/{id}`: `scenes_r` (`ScenesController.php:150, 219`)
- `POST`, `PUT`, `DELETE /scenes`: `scenes_rw` (`ScenesController.php:272, 317, 341`)
- `PATCH /scenes/{id}` (run or stop): `scenes_ea` (`ScenesController.php:383`)
- `GET /schedules`, `GET /schedules/{id}`, the next-run queries (`POST /schedules/next-run-dates`,
  `POST /schedules/next-schedule-executions`): `schedules_r` (`ScheduleController.php:121, 162, 272, 287`)
- `POST /schedules`, `PUT /schedules/{id}`, `PATCH /schedules` (enable), `DELETE /schedules/{id}`: `schedules_rw`
  (`ScheduleController.php:170, 187, 242, 261`)

### direct links and client apps
- `GET /direct-links`, `GET /direct-links/{id}` and the audit: `directlinks_r` (`DirectLinkController.php:107, 191, 259`)
- `POST`, `PUT`, `DELETE /direct-links`: `directlinks_rw` (`DirectLinkController.php:199, 227, 247`)
- `GET /client-apps`: `clientapps_r` (`ClientAppController.php:72`); `PUT`, `DELETE /client-apps/{id}`: `clientapps_rw`
  (`ClientAppController.php:98, 136`)

### account
- `GET /users/current`, `GET /users/current/audit`: `account_r` (`UserController.php:211, 341`)
- `PATCH /users/current`: `account_rw` (`UserController.php:225`)
- Account deletion (`/account-deletion`) and password reset (`/forgotten-password`) are on the public list and carry no
  scope (`security.yaml:62`; `UserController.php` routes listed in section 3). Their mechanics are a category 4 item.

## 3. Routes that need the webapp role, not a scope

`ROLE_WEBAPP` is granted only when the token's client is of type WEBAPP and the token has `channels_ea`
(`src/Entity/Main/OAuth/AccessToken.php:159-162`; `src/Auth/SuplaOAuth2Authenticator.php:91-92`).

Routes that require `ROLE_WEBAPP` (all in `src/Controller/Api/OAuthController.php`):
- `GET`, `POST /oauth-personal-tokens` (list and create personal access tokens): lines 148-178, `@Security` at 150, 159
- `DELETE /access-tokens/{id}` and `DELETE /oauth-personal-tokens/{id}`: 180-191, `@Security` at 183
- `GET /access-tokens` (list of non-personal tokens): 223-238, `@Security` at 224
- `POST /logout`: 193-206, `@Security` at 194
- `GET`, `POST`, `PUT`, `DELETE /oauth-clients` and `GET`, `DELETE /oauth-authorized-clients`: `@Security` at 67-138

Further webapp-only checks inside handlers:
- Device password change (`setCfgModePassword`): `Assertion::true($this->isGranted('ROLE_WEBAPP'), 'Device password can be changed from the web interface only.')`
  (`IODeviceController.php:398`).
- Opening a valve that was closed by hand or is flooding: without `ROLE_WEBAPP` the cloud answers 409
  (`src/Model/ChannelActionExecutor/OpenActionExecutor.php:50-64`). The guard applies to `VALVEOPENCLOSE` only.

Consequence (code, `unverified` at runtime): a personal access token (PAT) gets no client, so it never has
`ROLE_WEBAPP`. See section 4 for why. A PAT therefore cannot list, create or revoke PATs, cannot log out via the API,
cannot change a device password, and cannot open a manually closed valve.

## 4. Token issuance, expiry and lifetime

### 4.1 Webapp token (`POST /api/webapp-auth`, `POST /api/webapp-tokens`)
- Route is public: `security.yaml:62` lists `webapp-auth` and `webapp-tokens` under `PUBLIC_ACCESS`.
- Local account: `TokenController.php:87-89` calls `issueTokenForWebappAction`. A remote account is forwarded to its own cloud
  (`TokenController.php:90-92`).
- Scope: `OAuthScope::getScopeForWebappToken()` = all supported scopes minus `offline_access`, `state_webhook`,
  `mqtt_broker` (`OAuthScope.php:132-134`). That is 24 scopes: 10 families times `_r` and `_rw` (20), plus
  `channels_ea`, `channelgroups_ea`, `scenes_ea`, `channels_files` (4). Verified by counting the list in `OAuthScope.php:136-165`.
- Lifetime: `SUPLA_TOKEN_LIFETIME_WEBAPP`, default 1200 s (`config/packages/supla.yaml:23`, used at `supla.yaml:86`). The
  issued lifetime is `1200 + floor(1200 * 0.001 * rand(1, 100))`, that is 1200 to 1320 s (`SuplaOAuth2.php:82, 123-125`).
  Matches CLAUDE.md ("about 1200 s").
- Refresh: none, because `offline_access` is stripped (`SuplaOAuth2.php:93`).
- Second token: a webapp grant also issues a `channels_files` token as `download_token`, with the same lifetime
  (`SuplaOAuth2.php:100-109`).
- Brute-force guard (verified config): `max_failed_attempts: 3`, `block_time_seconds: 1200` (`config/packages/supla.yaml:56-57`);
  the blocked response is 429 (`TokenController.php:120-124`), a disabled account is 409 (`TokenController.php:125-129`),
  wrong credentials are 401 (`TokenController.php:131`).

### 4.2 Personal access token (`POST /api/3/oauth-personal-tokens`)
- Route needs `ROLE_WEBAPP` (`OAuthController.php:159`), so only a webapp token can create one.
- Requested scopes: a form field `scope`, space-separated. `removeNonWebappScopes()` strips `offline_access`,
  `state_webhook`, `mqtt_broker` (`OAuthController.php:170`; `OAuthScope.php:117-122`). At least one scope must remain
  (`OAuthController.php:171`). Unsupported scopes fail (`SuplaOAuth2.php:116` through `ensureThatAllScopesAreSupported`).
- Stored scope: `addImplicitScopes()` adds the `_r` of each `_rw` (`SuplaOAuth2.php:116`; `OAuthScope.php:72-83`). So
  `token-info` returns the expanded set, not the requested one (`TokenController.php:154`).
- Ceiling: a PAT can carry any of the 24 scopes in section 4.1, the same ceiling as a webapp token. `channels_files` is
  included (not stripped).
- Expiry: `expiresAt` is 0, so the token never expires (`AccessToken.php:98-99`; `hasExpired` returns false for 0 at
  `AccessToken.php:118-123`; `isPersonal()` at `AccessToken.php:155-157`). The hourly cleanup keeps rows with 0
  (`SuplaAccessTokenManager.php:44-52`). `token-info` reports `expiresAt` 0 for a PAT (`AccessToken.php:129-131`).
- Scope change: there is no edit route. `oauth-personal-tokens` has only GET, POST and DELETE (`OAuthController.php:148-191`).
  A scope set is fixed at creation, as ADR-0016 K8 says.
- Count: the creation path has no limit on PATs. The only limit found in this controller is for OAuth clients
  (`OAuthController.php:92`, `isLimitOAuthClientExceeded`). `declarative`: the account can hold many PATs.
- Client: `createPersonalAccessToken` does not set a client (`SuplaOAuth2.php:114-121`), and the column is nullable
  (`AccessToken.php:47-50`). `unverified`: a PAT row therefore has no client, so `isForWebapp()` is false.
- Rate limit: webapp, public-app and access-id tokens are exempt; a PAT is not (`ApiRateLimitListener.php:98-115`).
  Limits are set by environment (`config/packages/supla.yaml:49-53`), so not stated here.

### 4.3 OAuth authorization-code tokens (for comparison, not re-investigated)
- Access lifetime 3600 s, refresh 60 days for `client_app` and `user` (`config/packages/supla.yaml:87, 89`:
  `access: 3600, refresh: 5184000`). Refresh is issued only with `offline_access` (`SuplaOAuth2.php:93`).
- `state_webhook` and `mqtt_broker` are issued only through this path (they are stripped for PAT and webapp tokens).
  `OAuthEventListener.php:94` requires the user's MQTT to be enabled for `mqtt_broker`.
- `config/packages/fos_oauth_server.yaml:11-12` sets 300 s and 500 s defaults. `declarative`: they are not used by
  `SuplaOAuth2::createAccessToken`, which passes explicit lifetimes (`SuplaOAuth2.php:88-95`).

### 4.4 Token authentication
- The bearer token's scopes become roles `ROLE_<SCOPE>` (`SuplaOAuth2Authenticator.php:83-89`).
- The `/api/` firewall requires authentication (`security.yaml:64-68`), except the public list (`security.yaml:62`).
- `GET /token-info` needs only a valid token, no scope (`TokenController.php:148-157`).

## 5. Comparison: one broad PAT, several PATs, re-authentication

Input to an ADR that supersedes ADR-0018. Facts above, options below. No recommendation (research scope).

### Option A: one PAT with a broad scope set (current model, extended)
- Scope ceiling: any of the 24 scopes (section 4.2).
- Lifetime: never expires (`AccessToken.php:98-99`).
- Revocation: only in the web UI (section 3, no PAT can revoke PATs).
- Destructive reach of the current 10 scopes, verified in code:
  - `channels_rw`: delete a channel (`ChannelController.php:634`), delete measurement logs (`ChannelMeasurementLogsController.php:674`),
    change captions and settings (`ChannelController.php:316`).
  - `iodevices_rw`: delete a device (`IODeviceController.php:469`), PATCH actions including factory reset (`IODeviceController.php:367-392`).
    Note this is an existing grant, not a new one. ADR-0018 lists only schedules, scenes and groups as new scopes.
  - `scenes_rw`, `schedules_rw`, `channelgroups_rw`, `locations_rw`, `accessids_rw`, `directlinks_rw`, `clientapps_rw`:
    delete or change their own kind (section 2).
- Reach of a token with `channels_ea` alone: actions on channels, groups, scenes and notifications, and integration
  updates (`ChannelController.php:529`; `ChannelGroupController.php:311`; `ScenesController.php:383`;
  `IntegrationsController.php:45`).
- Current app token: `channels_rw` and `iodevices_r` are not both needed by the app; `iodevices_rw` is not in the ten
  scopes. The ten scopes in `apps/mobile/lib/use_cases/save_access_token.dart:5-16` already allow deleting channels and
  measurement logs through `channels_rw`.

### Option B: several PATs, one per feature group
- Scope ceiling per PAT: any subset of the 24 scopes, chosen at creation.
- Lifetime: each never expires.
- Revocation: each separately, in the web UI only.
- Creation: each needs a webapp token (password, or a web UI session), so each new PAT needs one sign-in or one web UI visit.
- Name scheme: the app names PATs `Ostoja · <install id>` and deletes earlier ones of the same name
  (ADR-0015 and ADR-0018 flow). With several PATs the name scheme must carry the group, and cleanup must match all names.
- Count limit: none found (section 4.2). `declarative`: the web UI may still show many.
- Compromise surface: a leak of one PAT gives only its group's scopes. Read-only PATs cannot write.

### Option C: re-authentication (no stored PAT, or a short-lived webapp token per operation)
- Scope ceiling: the webapp set, 24 scopes, including `channels_ea` and `ROLE_WEBAPP` (section 3). So a webapp token can
  do everything a PAT can and also the webapp-only actions in section 3.
- Lifetime: 1200 to 1320 s, no refresh (section 4.1). The app must sign in again after each one.
- Credentials: the password must be typed again, or stored. ADR-0015 says it is never stored.
- Brute-force guard: 3 wrong passwords lock sign-in for 1200 s (`config/packages/supla.yaml:56-57`). Retypes after a
  mistake count toward it.
- Use: as a step-up for webapp-only actions (valve open after manual close, device password change), not as the daily token.
  `declarative`: a PAT cannot do these at all (section 3).

### Option D: OAuth authorization-code client (not chosen by ADR-0015; listed for completeness)
- Only route to `state_webhook` and `mqtt_broker`, and to refresh tokens of 60 days (sections 4.3).
- Needs a registered client per cloud or a public client, as ADR-0015 K5 and K6 say (not re-checked here).

### Scope-change cost for the ADR
- Each new scope means a new token and one-time sign-in for every user (ADR-0016, ADR-0018 consequences). The PAT's scope
  set cannot be edited (section 4.2), so adding a scope to an existing PAT is not possible; the user must create a new PAT.
- A PAT created by the webapp token cannot gain `ROLE_WEBAPP` later (section 3), so webapp-only actions always need a
  webapp token.

## 6. Gaps, inconsistencies and things to check

1. `PUT /accessids/{id}` has `@Security("accessId.belongsToUser(user)")` with no scope expression
   (`AccessIDController.php:217`). The other write routes check `_rw`. `unverified`: the handler may check the scope itself.
2. `GET /notifications` (`NotificationController.php`, no `@Security`), `PATCH /confirm-device-unlock/{device}`
   (`IODeviceController.php`, no `@Security`), and `getSubdevices` have no scope expression in the annotation I read. `unverified`.
   Recheck with the category 1 and 3 agents.
3. `ROLE_CHANNELS_R` inherits `ROLE_CHANNELS_FILES` (`security.yaml:80`), so a read-only channel token can reach
   CSV and icon image routes in the header. `declarative` consequence.
4. Docs inconsistency in Ostoja: `docs/adr/0018-token-requires-schedule-scopes.md:4` says "Status: superseded by ADR-0020".
   ADR-0020 is about SRPC live values (`docs/adr/0020-live-values-over-srpc.md`), and it is itself superseded by ADR-0021.
   `CLAUDE.md` treats ADR-0018 as the current token rule. The status line should be fixed in the ADR that supersedes 0018.
5. The app's required set (`apps/mobile/lib/use_cases/save_access_token.dart:5-16`) matches ADR-0018 exactly (10 scopes).
   `token-info` reports implicit `_r` scopes too, so the start check is correct for the two `_rw` scopes.
6. `fos_oauth_server.yaml` lifetimes (300 s, 500 s) differ from `supla.yaml` lifetimes. Which applies to which grant is
   `declarative`; the code path in section 4.3 suggests `supla.yaml` wins.
7. No runtime probe was done in this category. Every PAT behaviour above (no client, no `ROLE_WEBAPP`, no expiry, scope
   expansion) is from code and should be confirmed with one read-only `GET /api/3/token-info` on the account's token
   before the ADR relies on it. Only the account's own token would show `expiresAt` and `scope`.

## Confidence

- Scope catalogue and route map (sections 1-2): High, from annotations read in the controllers.
- Webapp-only gates (section 3): High for the annotations; Medium for PAT client absence (`unverified` at runtime).
- Lifetimes and webapp scope set (section 4.1): High, from config and code.
- PAT expiry, count and scope fixing (section 4.2): High from code; the count has no limit in code read, not proven absent.
- Options (section 5): Medium. Trade-offs are reasoning on verified facts, not measured.

## Rejected Information

| # | Information | Source | Rejection Reason | Re-include If |
| --- | --- | --- | --- | --- |
| 1 | `nelmio_cors.yaml` allow-origin and methods for `/api/` | `supla-cloud/config/packages/nelmio_cors.yaml:1-12` | CORS belongs to category cors-live | Scope expands to CORS or the web proxy |
| 2 | Route request and response shapes (channel captions, schedule bodies, direct-link fields) | `supla-cloud/src/Controller/Api/*` | Shapes are a category 1-4 item; this category is scopes only | ADR needs request shapes per scope |
| 3 | Account deletion and password-reset flows (e-mail token steps) | `UserController.php`, `security.yaml:62` | Feature flow belongs to category 4; no scope involved | Account deletion becomes a web-only or scoped feature |
| 4 | Device password change via `setCfgModePassword` request body and validation | `IODeviceController.php:398-402` | Feature detail, not a scope question; the webapp-only gate is recorded in section 3 | Device management feature is designed |
| 5 | Limits of the OAuth client count (`isLimitOAuthClientExceeded`) | `OAuthController.php:92` | Concerns OAuth clients, not PATs | OAuth client route is chosen (Option D) |
| 6 | Rate-limit environment values | `config/packages/supla.yaml:49-53, 113-119` | Operational setting, varies by deployment | Rate limit affects a PAT-based design |
| 7 | `supla-core` scheduler and relay (how the cloud sends a schedule to devices) | `supla-core/` | Relay detail, outside the token question | Scope question moves to device-side authorisation |
| 8 | Exact list of event listeners and OAuth authorization UI | `OAuthEventListener.php`, `SuplaOAuth2Authenticator.php` (other parts) | Concerns the OAuth flow, not PAT or webapp scopes | Option D is chosen |
