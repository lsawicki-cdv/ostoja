# Findings: cloud-rest, REST API surface (supla-cloud)

Category: `cloud-rest` (local-only), prefix `cloudrest-`. Answers RQ2 (REST side), RQ3, RQ6.
Layers: Modeling, Implementation.
Repo: `/home/lsawicki/Projects/CDV/supla/supla-cloud`, git HEAD `099f50f73` ("npm audit fix").
All `path:line` citations below are relative to that repo root unless shown absolute.
Method: static reading of `config/supla-api-docs.yaml`, controllers under `src/Controller/Api/` and
`src/Controller/OAuth/`, config under `config/`. Route annotation table produced by a grep/parse script over
the controller files (151 annotations). `vendor/` is not installed, so FOSRestBundle and swagger-php behaviour is
inferred from repo code only; no test suite was run.

Confidence: High for facts read in code. Medium where a behaviour depends on a vendor library (flagged inline).

---

## 1. API versions

### 1.1 Declared versions
- Static contract declares `servers: https://cloud.supla.org/api/v2.3.0` and `info.version: '2.3.0'`
  (`config/supla-api-docs.yaml:1-6`).
- Code enumerates versions in `src/Model/ApiVersions.php:17-24`: `V2_1 = 2.1.0`, `V2_2`, `V2_3`, `V2_4`,
  `V3 = '3'`, `DEFAULT = V2_1` (line 23), `LATEST = V3` (line 24).
- `/server-info` advertises them as `supportedApiVersions` (`src/Controller/Api/ServerController.php:99`).

### 1.2 How the version is selected
- URL prefix: `config/routes.yaml:13-17` maps the `supla_api` resource under `prefix: /api/{version}`; a second
  resource under `/api` (`config/routes.yaml:19-24`) serves unversioned paths.
- Header: `config/packages/fos_rest.yaml:14` sets `versioning: true` (FOSRestBundle). The integration helper sends
  `HTTP_X_ACCEPT_VERSION` (`tests/Integration/TestClient.php:24-26`, `tests/Integration/Traits/SuplaApiHelper.php:59-61`).
  No `src/` file reads that header; the mapping is assumed to come from FOSRestBundle (vendor not inspected,
  so the exact header name is unverified).
- `ApiVersions::fromRequest()` reads `$request->get('version', DEFAULT)` (`src/Model/ApiVersions.php:34-36`).
- Missing version resolves to `2.1.0` (`ApiVersions.php:23`, `:59-60`). Unknown version returns HTTP 400 with the
  supported list (`ApiVersions.php:52-55`).

Implication for a mobile client: an unversioned call gets 2.1.0 response shapes. The yaml's example URL is 2.3.0.

### 1.3 Behaviour gates by version (selection, not exhaustive)
| Gate | Behaviour | Evidence |
| --- | --- | --- |
| `< 2.2` | `GET /channels/{id}` returns merged `connected`, `enabled`, state (no `config`, `function` objects) | `src/Controller/Api/ChannelController.php:273-291` (2.2 branch at `:274`, else-branch from `:282`) |
| `>= 2.2` | Channel action responds 204 (2.2) and 202 from 2.3 (`PATCH /channels/{id}`) | `ChannelController.php:537-538` |
| `>= 2.2` | Measurement history endpoint available; below 2.2 throws 404 | `src/Controller/Api/ChannelMeasurementLogsController.php:510` |
| `>= 2.2` | `/server-info` adds `authenticated`, `cloudVersion`, `apiVersion`, `config` | `ServerController.php:90-116` |
| `>= 2.3` | `X-Total-Count` header on `GET /channels` and `GET /client-apps` | `ChannelController.php:214-217`, `ClientAppController.php:77-79` |
| `>= 2.3` | Schedules: `subject`, `closestExecutions` serialization groups; `subjectId` field used | `ScheduleController.php:103`, `:193`, `:215-219` |
| `>= 2.4` | Scenes (all `/scenes*` routes) return 404 below 2.4 | `ScenesController.php:128-131` (helper), used by every scene route, e.g. `:153`, `:386` |
| `>= 2.4` | Reactions (all `/reactions*` and `/channels/{channel}/reactions*`) | `ReactionController.php:218-220` (helper, called at `:85`, `:129`) |
| `>= 2.4` | Direct links list gated | `DirectLinkController.php:111` |
| `>= 2.4` | `PATCH /notifications` (send) and `PUT /notifications/{id}` gated; 404 below 2.4 | `NotificationController.php:92-93`, `:116-117` |
| `>= 2.4` | `serverStatus` in `/server-info` | `ServerController.php:117-119` |
| `>= 2.4` | `POST /schedules/next-run-dates` is `@deprecated` and rejected at 2.4+ | `ScheduleController.php:267-276` |
| `== V3` | Integrations endpoints (`/integrations/amazon-alexa`, `google-home`, `ocr/*`, `openweather/*`, `energy-price-forecast/*`) require v3 | `IntegrationsController.php:109`, `:134`, `:154`, `:170` |
| `>= 3` | `config` accepted on `PUT /iodevices/{id}` | `IODeviceController.php:329` |

Impact: a client must send a version consistently. Scenes, reactions, and notification send need `>= 2.4`.

---

## 2. Static contract vs live code

### 2.1 What `config/supla-api-docs.yaml` covers
- 28 path items and 52 operations (counted from `paths:` at `config/supla-api-docs.yaml:7`, ending before
  `security:` at `:1418`). Path items: `/accessids` (`:8`), `/channels` (`:106`), `/channels/{id}` (`:157`),
  `/channels/{id}/schedules` (`:291`), `/channels/{id}/measurement-logs-csv` (`:326`),
  `/channels/{id}/measurement-logs` (`:372`), `/channel-groups` (`:443`), `/client-apps` (`:572`),
  `/direct-links*` (`:640-740`), `/iodevices*` (`:777-884`), `/locations*` (`:918-961`), `/server-status` (`:1035`),
  `/server-info` (`:1047`), `/token-info` (`:1100`), `/schedules*` (`:1115-1179`), `/user-icons*` (`:1243-1335`),
  `/users/current` (`:1358`).
- A text search of the path section (`config/supla-api-docs.yaml:1-1417`) finds no `scene`, `notification`,
  `mqtt`, `webhook`, `reaction`, `enum`, `oauth-personal-tokens`, `access-tokens`, `register`, or `channels/states`
  path. The static file therefore omits every endpoint group listed in section 3 that is marked "not in yaml".

### 2.2 What the live code exposes
- 151 route annotations in `src/Controller/Api/*.php` and `src/Controller/OAuth/*.php` (aliases included).
  Full list with file:line is in section 5 (condensed).
- Served spec: `/api-docs/supla-api-docs.yaml` returns the static file with the host replaced
  (`src/Controller/DefaultController.php:73-79`).
- Generated spec: `/api-docs/supla-api-docs-v3.yaml` is produced at request time by `zircote/swagger-php`
  `Generator::scan()` over `src/Controller`, `src/Enums`, `src/Model` (`DefaultController.php:120-141`,
  dependency `composer.json:65`). It declares `@OA\Server(url="https://cloud.supla.org/api/v3")` (`DefaultController.php:85`).
  Only the static yaml is checked into `config/`; the v3 yaml is generated, not stored (`config/` has no v3 file).
- Conclusion: the live contract is the annotation set; the checked-in yaml is a subset of it (17 of 28 path items
  are unquoted, 11 are quoted, see `config/supla-api-docs.yaml` grep of `^  /` and `^  '/`).

### 2.3 Scopes in the static contract
- `securitySchemes.OAuth2` declares only `authorizationCode` with `authorizationUrl: https://cloud.supla.org/oauth/v2/auth`
  and `tokenUrl: https://cloud.supla.org/oauth/v2/token` (`config/supla-api-docs.yaml:2430-2435`).
- Scope list in the yaml (`:2436-2458`) lacks `scenes_r`, `scenes_rw`, `scenes_ea`, `state_webhook`, `mqtt_broker`,
  `restapi`. Code knows all of them (`src/Auth/OAuthScope.php:136-161`); the generated v3 scope list includes
  `scenes_*` (`DefaultController.php:110-112`).

---

## 3. Endpoint groups relevant to a mobile client

Notation: `/api/...` is the route; `[v]` is the minimum version where a gate exists; `[scope]` is the role the
annotation requires (role names map from scopes, see auth findings). "yaml" = present in the static contract.

### 3.1 Server and session
| Need | Endpoint (file:line) | Auth | Version | yaml |
| --- | --- | --- | --- | --- |
| Server address, version, time | `GET /server-info` (`ServerController.php:78`) | none (`security.yaml:62` PUBLIC) | 2.2+ fields | `:1047` |
| Liveness of device server | `GET /server-status` (`ServerController.php:133`) | none | - | `:1035` |
| Token introspection | `GET /token-info` (`TokenController.php:148`) | bearer | - | `:1100` |
| Logout (delete current access token) | `POST /logout` (`OAuthController.php:195`) | webapp role | - | no |

### 3.2 Account
| Need | Endpoint (file:line) | Auth | Version | yaml |
| --- | --- | --- | --- | --- |
| Current user | `GET /users/current` (`UserController.php:210`, `ROLE_ACCOUNT_R`) | `account_r` | - | `:1358` |
| Update user (timezone, password, consents) | `PATCH /users/current` (`UserController.php:224`, `ROLE_ACCOUNT_RW`) | `account_rw` | - | `:1388` |
| Account registration | `POST /register-account` (`UserController.php:365`), `POST /register` (`:379`), `PATCH /confirm/{token}` (`:491`) | public | - | no |
| Forgotten password | `POST`/`PATCH /forgotten-password`, `PUT /forgotten-password/{token}` (`UserController.php:566-569`) | public | - | no |
| Account deletion | `PUT`/`PATCH /account-deletion`, `GET /account-deletion/{token}` (`UserController.php:502-542`) | public or bearer | - | no |
| Audit trail of account | `GET /users/current/audit` (`UserController.php:340`) | `ROLE_ACCOUNT_R` | - | no |

Registration is gated by `supla.accounts_registration_enabled` (`config/packages/supla.yaml:22`, `:47`).

### 3.3 Channels (list, detail, state, action)
| Need | Endpoint (file:line) | Auth | Version | yaml |
| --- | --- | --- | --- | --- |
| Channel list (filters `function`, `io`, `hasFunction`, `include`) | `GET /channels` (`ChannelController.php:156`) | `ROLE_CHANNELS_R` | `X-Total-Count` at 2.3 | `:106` |
| Channels by I/O device | `GET /iodevices/{ioDevice}/channels` (`ChannelController.php:613`) | `ROLE_CHANNELS_R` | - | `/iodevices/{id}/channels` |
| Channel detail | `GET /channels/{channel}` (`ChannelController.php:270`) | `ROLE_CHANNELS_R` + `accessIdContains` | shape changes `<2.2` | `:157` |
| Bulk state poll (states + device connectivity + checksums) | `GET /channels/states` (`ChannelController.php:225-257`) | `ROLE_CHANNELS_R` | no gate | **no** |
| Execute action on channel | `PATCH /channels/{channel}` (`ChannelController.php:528`) | `ROLE_CHANNELS_EA` | 204 (2.2), 202 (2.3+) | `:252` (`/channels/{id}` patch) |
| Channel settings (caption, icon, location, hidden) | `PATCH /channels/{channel}/settings` (`ChannelController.php:554`) | `ROLE_CHANNELS_RW` | - | no |
| Rename/update channel | `PUT /channels/{channel}` (`ChannelController.php:315`) | `ROLE_CHANNELS_RW` | - | `:194` |
| Channel groups list/detail/action | `GET /channel-groups` (`ChannelGroupController.php:117`), `GET /channel-groups/{id}` (`:163`), `PATCH /channel-groups/{id}` (`:310`, `ROLE_CHANNELGROUPS_EA`) | per route | - | `:443`, `:483`, `:526` |

`GET /channels/states` returns `{ states: [{id, iodeviceId, state, checksum}], devices: [{id, connected, checksum}] }`
(`ChannelController.php:228-257`). It is the only bulk state endpoint found; it is not in the static yaml.

### 3.4 Scenes (v2.4+)
| Need | Endpoint (file:line) | Auth | Version |
| --- | --- | --- | --- |
| Scene list | `GET /scenes` (`ScenesController.php:149`, `ROLE_SCENES_R`) | `scenes_r` | 2.4 |
| Scene detail | `GET /scenes/{scene}` (`:239`) | `scenes_r` | 2.4 |
| Scenes that reference a channel | `GET /channels/{channel}/scenes` (`:180`) | - | 2.4 |
| Create / update / delete scene | `POST /scenes` (`:271`), `PUT /scenes/{scene}` (`:316`), `DELETE /scenes/{scene}` (`:340`) | `scenes_rw` | 2.4 |
| Execute scene | `PATCH /scenes/{scene}` (`:382-383`, `ROLE_SCENES_EA`) | `scenes_ea` | 2.4 |

Scene execution is the PATCH on `/scenes/{scene}`, not a dedicated path. Its body takes `action` (same shape as
channel actions; annotation at `:362-381`).

### 3.5 Schedules
| Need | Endpoint (file:line) | Auth | Version | yaml |
| --- | --- | --- | --- | --- |
| All schedules | `GET /schedules` (`ScheduleController.php:120`, `ROLE_SCHEDULES_R`) | `schedules_r` | `subject`/`closestExecutions` groups `>=2.3` | `:1115` |
| Schedules for channel / group / scene | `GET /channels/{channel}/schedules` (`:129`), `/channel-groups/{id}/schedules` (`:137`), `/scenes/{scene}/schedules` (`:145`) | `schedules_r` | - | `/channels/{id}/schedules` `:291` |
| Schedule detail | `GET /schedules/{schedule}` (`:163`) | - | - | `:1179` |
| Create / update / delete | `POST /schedules` (`:171`), `PUT /schedules/{id}` (`:188`), `DELETE /schedules/{id}` (`:262`) | not in 4-line window; verify | - | `:1115`, `:1179` |
| Enable/disable many | `PATCH /schedules` (`:243`) | not in window; verify | - | `:1158` |
| Preview next executions | `POST /schedules/next-schedule-executions` (`:286`) | `schedules_r` | all | no |
| Preview next run dates (deprecated) | `POST /schedules/next-run-dates` (`:271`) | `schedules_r` | rejected at 2.4+ | no |

### 3.6 Measurement history
| Need | Endpoint (file:line) | Auth | Version | yaml |
| --- | --- | --- | --- | --- |
| Log items (paged) | `GET /channels/{channel}/measurement-logs` (`ChannelMeasurementLogsController.php:506`) | `ROLE_CHANNELS_R` | 2.2+ | `:372` |
| Log items by type (temperature, humidity, EM types) | `GET /channels/{channel}/temperature-log-items` (`:387`), `/temperature-and-humidity-items` (`:408`), counts (`:353`, `:370`) | `ROLE_CHANNELS_R` | - | no |
| CSV export | `GET /channels/{channel}/measurement-logs-csv` (`:733`) | `ROLE_CHANNELS_FILES` | - | `:326` |
| Delete logs | `DELETE /channels/{channel}/measurement-logs` (`:673`) | `ROLE_CHANNELS_RW` | - | no |

Query parameters of `measurement-logs` (from the annotation block at `ChannelMeasurementLogsController.php:428-445`):
`afterTimestamp`, `beforeTimestamp`, `order` (ASC/DESC), `logsType` (`default`, `voltageHistory`,
`powerActiveHistory`, `currentHistory`, `voltageAberrations`), `limit` (1-5000, default 5000), `offset`.
Response headers: `X-Total-Count`, `X-Count`, `X-Min-Timestamp`, `X-Max-Timestamp` (same block).
Log storage is TimescaleDB when configured (see docker findings).

### 3.7 Notifications (push log) and push plumbing
| Need | Endpoint (file:line) | Auth | Version |
| --- | --- | --- | --- |
| Notifications feed | `GET /notifications` (`NotificationController.php:199`) | none in window (verify) | - |
| Per channel / per device | `GET /channels/{channel}/notifications` (`:161`), `GET /iodevices/{device}/notifications` (`:186`) | `ROLE_CHANNELS_R` / `ROLE_IODEVICES_R` | - |
| One notification | `GET /notifications/{notification}` (`:69`) | `ROLE_CHANNELS_R` | - |
| Send a notification | `PATCH /notifications` (`:88`, `ROLE_CHANNELS_EA`) | `channels_ea` | 2.4 |
| Edit notification | `PUT /notifications/{notification}` (`:112`) | `ROLE_CHANNELS_RW` | 2.4 |

Push delivery is not performed by the REST layer. `PushMessageHandler::send()` creates a `PushNotification` and
executes the `SEND` action (`src/Message/PushMessageHandler.php:21-33`). Push-limit lookup is a command to the
device server, `PN-GET-LIMIT:<userId>` (`src/Supla/SuplaServer.php:230-243`). Details of the delivery path belong
to the core-protocol category.

### 3.8 Other groups a mobile client may touch
- Access identifiers: `GET /accessids` (`AccessIDController.php:122`), `/accessids/{id}` (`:145`), CRUD.
- Client apps (device-server client registrations): `GET /client-apps` (`ClientAppController.php:71`), `PUT`/`DELETE /client-apps/{clientApp}` (`:97`, `:135`).
- Locations: `GET /locations` (`LocationController.php:111`), `GET /locations/{location}` (`:159`), CRUD.
- I/O devices: `GET /iodevices` (`IODeviceController.php:123`), `GET /iodevices/{ioDevice}` (`:199`), `GET /iodevices/{guid}` (`:254`), `PATCH /iodevices/{ioDevice}` (`:368`, device action).
- Enumerations: `GET /enum/functions` (`EnumController.php:34`), `/enum/actions` (`:45`), `/enum/channel-types` (`:56`), `/enum/virtual-channel-types` (`:67`). Annotations have no `@Security` line within 4 lines; verify before relying.
- User icons: `GET /user-icons` (`UserIconController.php:223`), image `GET /user-icons/{userIcon}/{imageIndex}` (`:265`, `ROLE_CHANNELS_FILES`).
- Reactions (2.4): `GET /reactions` (`ReactionController.php:169`), `/channels/{channel}/reactions` (`:82-206`).
- Direct links (2.4): `GET /direct-links` (`DirectLinkController.php:106`), per channel/group/scene (`:134`, `:153`, `:172`), CRUD (`:198-246`), audit (`:258`).
- Integrations (v3 only): see 1.3. Out of mobile core scope, see rejected information.

---

## 4. Realtime, push, and alternative channels (evidence of absence and presence)

### 4.1 Searches with no hit
- Query `websocket|text/event-stream|mercure|\bsse\b` over `src/`, `config/`: no matches.
- Query `pushToken|push_token|deviceToken|device_token|fcm_token|registration_id` over `src/` and `config/`: the only hit is the ORM column on `ClientApp`
  (`src/Entity/Main/ClientApp.php:124-128`). No REST route sets or reads a push token.
- Query `code_challenge|PKCE` over `src/`, `config/`: no matches.
- Query `executeScene` over `src/Controller`: no hit. Scene execution is the PATCH route (section 3.4).
- Push token storage: stored procedure `supla_update_push_notification_client_token` (sets `push_token`, `platform`,
  `app_id`, `devel_env`, `profile_name` on `supla_client`) in `migrations/mariadb/procedures/supla_update_push_notification_client_token.sql:1-12`.
  No PHP caller of that procedure found in `src/` (grep). The writer is therefore outside this repo, most likely the
  device server (core-protocol category to confirm).

### 4.2 Presence
- Device connectivity inside REST responses comes from the device server over a Unix socket
  (`src/Supla/SuplaServer.php:148-163`, `src/Supla/SuplaServerReal.php:27-31`). Socket path:
  `config/packages/supla.yaml:4` (`/var/run/supla/supla-server-ctrl.sock`).
- MQTT: `POST /integrations/mqtt-credentials` returns host, port, TLS, username, password for an external broker
  (`src/Controller/Api/MqttSettingsController.php:59-99`). It requires `supla.mqtt_broker.enabled`, default `false`
  (`config/packages/supla.yaml:33`). No broker service exists in this repo (see docker findings).
- State webhooks: `PUT /integrations/state-webhook` takes `url`, `functions`, `accessToken`, `refreshToken`,
  `expiresAt` and validates `expiresAt` between +1 day and +90 days (`src/Controller/Api/StateWebhookController.php:50-90`).
  The cloud stores the client's tokens; delivery is performed outside this repo (device server, core category).
- Polling is the only REST mechanism for state change: `GET /channels/states` with per-item `checksum`
  (`ChannelController.php:225-257`). How `checksum` is computed was not traced.

### 4.3 Rate limits and brute-force limits relevant to polling
- Defaults (`config/packages/supla.yaml:25-28`): `SUPLA_API_RATE_LIMIT_USER_DEFAULT_LIMIT=1000/3600`,
  `SUPLA_API_RATE_LIMIT_GLOBAL_LIMIT=320/60`, `SUPLA_API_RATE_LIMIT_BLOCKING=false` (`:26`).
- With blocking off the listener sets `X-RateLimit-*` headers but does not reject (`src/EventListener/ApiRateLimit/ApiRateLimitListener.php:72-76`, `:188-193`).
  When blocking is on, the response is HTTP 429 with `Retry-After` (`:78-84`).
- Global limit applies across all users (`:57-61`). Per-user override field: `$user->getApiRateLimit()` (`:129`).
- Brute force: 3 failed attempts block for 1200 s (`config/packages/supla.yaml:54-57`), enforced in token issue
  (`src/Controller/Api/TokenController.php:120-128`) and browser login (`src/Controller/OAuth/AuthorizeOAuthController.php:133-134`).

---

## 5. Route index (condensed, file:line of the annotation, security where declared within 4 lines)

Format: `file:line | METHOD path | @Security`. Full list had 151 rows; this is grouped and trimmed.

- `Api/AccessIDController.php`: 122 GET /accessids; 145 GET /accessids/{accessId}; 157 POST /accessids; 183 DELETE /accessids/{accessId}; 216 PUT /accessids/{accessId}
- `Api/ChannelController.php`: 156 GET /channels; 225 GET /channels/states; 270 GET /channels/{channel}; 315 PUT /channels/{channel}; 528 PATCH /channels/{channel} (EA); 554 PATCH /channels/{channel}/settings; 613 GET /iodevices/{ioDevice}/channels; 635 DELETE /channels/{channel}; 721 PATCH /channels/{channel}/subdevice; 760 POST /channels
- `Api/ChannelGroupController.php`: 117, 142, 163, 186, 236, 260, 310 (channel-groups list/detail/CRUD/action)
- `Api/ChannelMeasurementLogsController.php`: 353, 370, 387, 408 (temperature counts/items); 506 GET measurement-logs; 673 DELETE measurement-logs; 733 GET measurement-logs-csv
- `Api/ClientAppController.php`: 71 GET /client-apps; 97 PUT /client-apps/{clientApp}; 135 DELETE /client-apps/{clientApp}
- `Api/DirectLinkController.php`: 106, 134, 153, 172, 190, 198, 226, 246, 258
- `Api/EnumController.php`: 34, 45, 56, 67
- `Api/IODeviceController.php`: 123 GET /iodevices; 199 GET /iodevices/{ioDevice}; 254 GET /iodevices/{guid}; 280 PUT; 368 PATCH (device action); 446 GET /subdevices; 468 DELETE; 513 PATCH /confirm-device-unlock/{device}
- `Api/IntegrationsController.php`: 46 PUT amazon-alexa; 75 PUT google-home; 100, 125 OCR images; 150 openweather cities; 162 energy-price-forecast parameters (v3)
- `Api/LocationController.php`: 111, 128, 159, 172, 225 (locations)
- `Api/MqttSettingsController.php`: 59 POST /integrations/mqtt-credentials; 97 GET /settings/mqtt-broker
- `Api/NotificationController.php`: 69, 88, 112, 161, 186, 199 (notifications)
- `Api/OAuthController.php`: 68, 77, 87, 101, 114 (oauth-clients); 126, 137 (oauth-authorized-clients); 149, 158, 181, 182 (personal tokens and access-tokens delete); 195 POST /logout; 209 GET /public-oauth-apps; 225 GET /access-tokens
- `Api/ReactionController.php`: 82, 121, 151, 169, 190, 206
- `Api/ScenesController.php`: 149, 180, 200, 220, 239, 271, 316, 340, 382 (PATCH execute)
- `Api/ScheduleController.php`: 120, 129, 137, 145, 163, 171, 188, 243, 262, 271, 286
- `Api/ServerController.php`: 78 GET /server-info; 133 GET /server-status
- `Api/StateWebhookController.php`: 64 PUT, 110 DELETE, 124 GET (`/integrations/state-webhook`)
- `Api/TokenController.php`: 77 POST /webapp-auth; 97 POST webapp-tokens; 148 GET /token-info
- `Api/UserController.php`: 191 PATCH /user-info; 210, 224, 340 (users/current, audit); 365, 379, 462-463, 491, 502, 511, 542, 566-569 (registration, confirmation, deletion, password)
- `Api/UserIconController.php`: 91, 127 (create), 223, 250, 265, 288
- `OAuth/AuthorizeOAuthController.php`: 85-87 (login pages), 212 POST /api/register-target-cloud, 253 POST /api/remove-target-cloud, 278 DELETE /api/remove-target-cloud/{id}/{token}
- `OAuth/BrokerAuthorizeController.php`: 53 GET,POST /oauth/v2/auth
- `OAuth/BrokerTokenController.php`: 66 GET,POST /oauth/v2/token; 67 /api/{version}/oauth/v2/token; 68 /api/oauth/v2/token

Note on `@Security`: declared in the annotation block of most routes; where a route shows an empty security column,
the annotation was not within the 4-line window scanned, so the route may still be protected by a firewall rule
(`config/packages/security.yaml:65-67` requires `IS_AUTHENTICATED_FULLY` for every `/api` path not listed as PUBLIC).

---

## 6. Gaps (no evidence found)

- Exact FOSRestBundle header name for versioning: vendor not installed (see 1.2).
- Checksum computation for `/channels/states`: not traced (`src/Entity/Main/IODeviceChannel.php` not read).
- Full set of notification-feed `@Security` declarations for routes with empty windows: not traced.
- Whether the frontend uses the same endpoints as mobile clients: not checked (out of category).

---

## Declarative Conclusions

| # | Claim | Speaker | Timestamp | Supporting Reasons (quoted) | Unsupported? |
| --- | --- | --- | --- | --- | --- |
| 1 | `[DECLARATIVE: config/supla-api-docs.yaml:1-6]` The static file is the SUPLA Cloud API contract (`title: SUPLA Cloud API`, `version: '2.3.0'`) | Repo author (undated) | not stated (file in checkout 2026-11-11 mtime) | No justification in file. Code declares 151 routes (section 2.2). | Yes: incomplete as a contract (28 of many path items, no scenes, notifications, reactions, OAuth token endpoints). |
| 2 | `[DECLARATIVE: src/Model/ApiVersions.php:23]` Default API version is `2.1.0` | Repo author | not stated | `const DEFAULT = self::V2_1;`. Spec examples use 2.3.0 (`config/supla-api-docs.yaml:3`). | No (code is consistent with itself); can distort client assumptions if a client omits the version. |
| 3 | `[DECLARATIVE: src/Auth/OAuthScope.php:138]` `restapi` is "deprecated, remove in v3" | Repo author | not stated | Comment only. Still referenced: `config/packages/security.yaml:86-98` (`ROLE_RESTAPI`). | Partly: deprecation is stated, removal not yet done. |
| 4 | `[DECLARATIVE: src/Controller/Api/ScheduleController.php:267-270]` `next-run-dates` is `@deprecated` | Repo author | not stated | `@deprecated` tag, and the code rejects 2.4+ at `:276`. | No. |
| 5 | `[DECLARATIVE: README.md:78]` "Changes to public API endpoints must remain backward compatible whenever possible." | Repo author | not stated | Policy statement, no evidence either way. | Not a factual claim; noted for design-phase compatibility constraints. |

## Rejected Information

| # | Information | Source | Rejection Reason | Re-include If |
| --- | --- | --- | --- | --- |
| 1 | Integrations endpoints: Amazon Alexa, Google Home, OCR camera images, OpenWeather cities, energy-price forecast | `src/Controller/Api/IntegrationsController.php:46-170` | Third-party smart-home integrations, not mobile client core; v3-only | Scope includes third-party integrations or OCR |
| 2 | ESP firmware update endpoints and `SynchronizeEspUpdatesCommand` | `src/Command/Cyclic/SynchronizeEspUpdatesCommand.php:41` | Device firmware, not client API | Scope includes device OTA |
| 3 | Direct links execution (public URL executor) and its HTML response | `src/Controller/ExecuteDirectLinkController.php:100-350` | Public, non-app execution path; mobile only manages direct links | Direct-link parity required in the roadmap |
| 4 | Electricity-meter log types (`voltageAberrations`, `voltageHistory`, `currentHistory`, `powerActiveHistory`) and their retention settings | `ChannelMeasurementLogsController.php:428-445`, `config/packages/supla.yaml:41-44` | Specific channel types; the generic history shape is in scope | EM channels in mobile scope |
| 5 | Account-lifecycle e-mail and captcha details (`ResendActivationEmails`, recaptcha wiring) | `src/Controller/Api/UserController.php:365-569`, `config/services.yaml:17-20` | Only endpoint existence is needed; flow details belong to account design | Account registration designed in this feature |
| 6 | Push delivery internals (device-server push providers, FCM/APNs, push limits) | `src/Supla/SuplaServer.php:230-243`, `src/Message/PushMessageHandler.php:21-33` | Delivered by the device server; core-protocol category | Core-protocol findings are merged |
| 7 | State webhook delivery loop and retries | `src/Controller/Api/StateWebhookController.php:50-124` | Delivery not in this repo | Core-protocol findings are merged |
| 8 | Frontend-only and Cypress e2e specifics | `frontend/`, `frontend/cypress.config.js` | Web UI, not mobile API | Web UI parity is in scope |
| 9 | Admin CLI and cyclic maintenance commands (about 20 commands) | `src/Command/Cyclic/*`, `src/Command/Initialization/*` | Operator tooling | Operations design in scope |
| 10 | Broker-mode multi-cloud routing internals (Autodiscover `/users`, `/mapped-client*`, target-cloud registration) | `src/Supla/SuplaAutodiscover.php:96-300`, `AuthorizeOAuthController.php:106-248` | Summarised in the auth findings; full flow only needed for multi-cloud | Multi-cloud or broker support in scope |
| 11 | Stale doc `docs/agents/domain.md` pointers to `GLOSSARY.md` and `docs/adr/` (neither exists) | `docs/agents/domain.md` | Not a runtime fact | Glossary or ADR process adopted |

## Actor Relevance

Plan defines actors as the Supla ecosystem roles (`planning/research-plan.md`, Actors section): mobile client,
Supla Cloud (REST + server), device/gateway.

| Actor | Relevance | Key Takeaway |
| --- | --- | --- |
| Mobile client | High | Versioned REST: version must be sent (default 2.1.0); channel state via polling `GET /channels/states`; scenes/notifications need 2.4 |
| Supla Cloud (REST + server) | High | Live API is about 151 routes; static yaml covers 28 path items; state and connectivity come from the device server socket |
| Device/gateway | Medium | No direct REST path; REST only reflects device state through the device server (`SuplaServerReal.php:27-31`) |
