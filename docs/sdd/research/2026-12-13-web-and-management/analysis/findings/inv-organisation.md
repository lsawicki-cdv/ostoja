# Findings: inv-organisation (locations, access IDs, client apps, direct links, icons, notifications)

Category: `inv-organisation` (local only). Root: `/home/lsawicki/Projects/CDV/supla/supla-cloud/` (read-only).
No live probes were made by this category. Identifiers, hosts and secrets are not recorded here.

Evidence tags: **verified** = seen in code (file and line); **declarative** = stated without proof in code or docs.

## 1. Inventory

Columns: feature | method and path | scope needed | PAT or webapp-only | destructive effect | source

| Feature | Method and path | Scope needed | PAT or webapp-only | Destructive effect | Source |
| --- | --- | --- | --- | --- | --- |
| Locations: list | GET `/api/{version}/locations` | `locations_r` | PAT-capable | none | `src/Controller/Api/LocationController.php:111-114` |
| Locations: create | POST `/locations` | `locations_rw` | PAT-capable | none; limit check `getLimitLoc()` (`:135`) | `LocationController.php:128-135` |
| Locations: read one (`include=password` returns plain password) | GET `/locations/{location}` | `locations_r` + access-ID check | PAT-capable | none; password is returned in plain text on request (`LocationController.php:45, 65, 91`) | `LocationController.php:159-162` |
| Locations: update (PUT, full replace of caption, enabled, access-ID list; password only if sent) | PUT `/locations/{location}` | `locations_rw` | PAT-capable | replaces access-ID links: `getAccessIds()->clear()` then re-adds from body (`:237-240`); caption and enabled set from body without `!== null` checks (`:230-231`) | `LocationController.php:225-250` |
| Locations: delete | DELETE `/locations/{location}` | `locations_rw` | PAT-capable | refused while devices, channels, channel groups or scenes still reference it (`:177-194`); refused for the last location (`:197`); removes the location | `LocationController.php:172-205` |
| Access IDs: list | GET `/accessids` | `accessids_r` | PAT-capable | none | `src/Controller/Api/AccessIDController.php:122-125` |
| Access IDs: read one (`include=password` returns plain password) | GET `/accessids/{accessId}` | `accessids_r` | PAT-capable | none; plain password returned on `include=password` (`AccessIDController.php:80, 101`) | `AccessIDController.php:145-148` |
| Access IDs: create | POST `/accessids` | `accessids_rw` | PAT-capable | none; limit `getLimitAid()` (`:164`) | `AccessIDController.php:157-161` |
| Access IDs: delete | DELETE `/accessids/{accessId}` | `accessids_rw` | PAT-capable | removes the access ID; refused for the last one (`:188`) | `AccessIDController.php:183-197` |
| Access IDs: update (partial, each field guarded by `!== null`) | PUT `/accessids/{accessId}` | `accessIdContains`-style ownership only; no explicit `ROLE_*` in `@Security` (`:217`) | PAT-capable as far as the annotation goes; see note in section 4 | sets caption, enabled, active window, active hours, password (strength-checked, 4-32 chars, `:264-266`), location list (`:273-279`), client-app list (`:282-295`, detaches client apps from another AID) | `AccessIDController.php:216-297` |
| Client apps: list (`include=accessId,connected`) | GET `/client-apps` | `clientapps_r` | PAT-capable | none | `src/Controller/Api/ClientAppController.php:71-74` |
| Client apps: update | PUT `/client-apps/{clientApp}` | `clientapps_rw` | PAT-capable | full replace of caption (`:106`, reset to `''` if omitted) and `enabled` (`:109-110`, defaults to `false` if omitted); reconnects the client app (`:122`) | `ClientAppController.php:97-124` |
| Client apps: delete | DELETE `/client-apps/{clientApp}` | `clientapps_rw` | PAT-capable | removes the client app and reconnects it (`:141-142`) | `ClientAppController.php:135-143` |
| Client apps: create | no REST route (only GET, PUT, DELETE exist) | n/a | n/a | n/a | `ClientAppController.php` (routes at `:71, 97, 135`); creation happens over SRPC registration (see CLAUDE.md, Supla Cloud facts) |
| Direct links: list | GET `/direct-links` | `directlinks_r` | PAT-capable | none | `src/Controller/Api/DirectLinkController.php:106-109` |
| Direct links: list per subject | GET `/channels/{channel}/direct-links` (`channels_r`), `/channel-groups/{channelGroup}/direct-links` (`channelgroups_r`), `/scenes/{scene}/direct-links` (`scenes_r`) | per subject | PAT-capable | none | `DirectLinkController.php:133-134, 152-155, 171-174` |
| Direct links: read one | GET `/direct-links/{directLink}` | `directlinks_r` | PAT-capable | none | `DirectLinkController.php:190-193` |
| Direct links: create | POST `/direct-links` | `directlinks_rw` | PAT-capable | creates an enabled link with a generated slug; limit `isLimitDirectLinkExceeded()` (`:213`); the slug is returned once in the response context (`:219-224`) | `DirectLinkController.php:198-224` |
| Direct links: update (full replace of caption, allowed actions, active window, execution limit, enabled, disable-HTTP-GET) | PUT `/direct-links/{directLink}` | `directlinks_rw` | PAT-capable | every field is set from the body with no partial guard (`:232-238`) | `DirectLinkController.php:226-244` |
| Direct links: delete | DELETE `/direct-links/{directLink}` | `directlinks_rw` | PAT-capable | removes the link, so any external caller using its URL stops working | `DirectLinkController.php:246-255` |
| Direct links: audit log | GET `/direct-links/{directLink}/audit` (page, pageSize 5-100) | `directlinks_r` | PAT-capable | none | `DirectLinkController.php:258-265` |
| Direct links: execute (public, no token) | GET or PATCH `/direct/{directLinkId}/{slug}/{action}` and PATCH `/direct/{directLinkId}` with `code` and `action` in the body | none; the slug is the credential | public (`access_control` PUBLIC for `^/`, `config/packages/security.yaml:60-72`) | executes a channel or scene action; GET allowed unless `disableHttpGet` (`ExecuteDirectLinkController.php` `ensureLinkCanBeUsed`); a link is an active secret | `src/Controller/ExecuteDirectLinkController.php:86-100, 205-223`; slug generation `src/Entity/Main/DirectLink.php:45-47, 220-224` |
| User icons: list | GET `/user-icons?function=` | `channels_r` | PAT-capable | none | `src/Controller/Api/UserIconController.php:223-226` |
| User icons: read one | GET `/user-icons/{userIcon}` | `channels_r` | PAT-capable | none | `UserIconController.php:250-253` |
| User icons: image | GET `/user-icons/{userIcon}/{imageIndex}` | `channels_files` | PAT-capable; also reachable with `access_token` in the URL, but only for `channels_files` tokens (`src/Auth/SuplaOAuth2Authenticator.php:95-108`) | none | `UserIconController.php:265-269` |
| User icons: upload (multipart) | POST `/user-icons` | `channels_rw` | PAT-capable | creates an icon | `UserIconController.php:90-94` |
| User icons: upload (base64 JSON, can replace an existing icon via `sourceIcon`) | POST `/user-icons.base64` | `channels_rw` | PAT-capable | when `sourceIcon` is given, the old icon is removed and channels, groups and scenes are re-pointed (`:161-205`) | `UserIconController.php:126-130` |
| User icons: delete | DELETE `/user-icons/{userIcon}` | `channels_rw` | PAT-capable | removes the icon; every channel using it loses its icon and alternative icon index is reset (`:292-300`) | `UserIconController.php:288-303` |
| Notifications: list | GET `/notifications` | no `@Security` annotation on this method (`NotificationController.php:199-201`); only the global `IS_AUTHENTICATED_FULLY` rule applies | PAT-capable | none | `src/Controller/Api/NotificationController.php:199-206`, `config/packages/security.yaml:64-68` |
| Notifications: read one (`include=accessIds`) | GET `/notifications/{notification}` | `channels_r` and access-ID check | PAT-capable | none | `NotificationController.php:69-72` |
| Notifications: send (API version 2.4 or later; path `/api/3/` satisfies this, see note) | PATCH `/notifications` | `channels_ea` | PAT-capable | sends a push notification to the chosen access IDs | `NotificationController.php:88-106` |
| Notifications: update (device-managed notifications only; title and body fixed by device if set, recipients replaceable) | PUT `/notifications/{notification}` | `channels_rw` | PAT-capable | replaces title, body and recipients; refused for an empty recipient list (`:115-150`) | `NotificationController.php:112-150` |
| Notifications: per channel and per device | GET `/channels/{channel}/notifications` (`channels_r`), `/iodevices/{device}/notifications` (`iodevices_r`) | per scope | PAT-capable | none | `NotificationController.php:161-190` |

Web UI calls (frontend, read-only check of what the web app reaches for these features):

| Web UI module | Calls found | Source |
| --- | --- | --- |
| Locations | `GET locations`, `GET locations/{id}?include=password`, `POST locations`, `PUT locations/{id}`, `DELETE locations/{id}` | `frontend/src/api/locations-api.js:5-21`; delete confirmation in `frontend/src/locations/location-details.vue` |
| Access IDs | `GET accessids`, `POST accessids`; delete from `access-id-details.vue` | `frontend/src/api/access-ids-api.js:5-9` |
| Client apps | `GET client-apps?include=accessId,connected`; no write call found | `frontend/src/api/client-apps-api.js:5` |
| Direct links | `GET direct-links`, `POST direct-links`, `PUT direct-links/{id}`, `DELETE direct-links/{id}` | `frontend/src/api/direct-links-api.js:5-18` |
| Notifications | `GET notifications` only; no send or update call found in the notification modules | `frontend/src/api/notifications-api.js:5`; `frontend/src/notifications/*.vue` |
| User icons | `GET user-icons?function=`, icon preview via `/api/user-icons/{id}/{state}?access_token=...` | `frontend/src/channels/channel-alternative-icon-chooser.vue:89`; `frontend/src/channels/channel-user-icon-preview.vue:8`; `frontend/src/common/filters.js:13-16` |

Web sign-in and file token: the web app signs in with `POST webapp-auth` and stores `access_token` plus a separate `download_token` (the `channels_files` token) from the response (`frontend/src/stores/current-user-store.js:40-60`). `webapp-auth` is a public route (`config/packages/security.yaml:62-63`). This is the web app's own token flow, relevant to the auth category, not to these features.

Note on API version: the route prefix is `/api/{version}` (`config/routes.yaml:15`), and `ApiVersions::fromRequest` reads the `version` value (`src/Model/ApiVersions.php:34-35`). `isRequestedEqualOrGreaterThan` returns true for `3`, so notification send and update are available on `/api/3/`. (verified by reading the code; not probed)

## 2. Scope mapping for these features

- Scope list and `_r` and `_rw` pairs for `accessids`, `clientapps`, `directlinks`, `locations`, `channels`, `channelgroups`, `scenes`, `iodevices` are in `src/Auth/OAuthScope.php:145-170` (verified). `channels_files` is `:142`, and `channels_ea` is `:131` area (verified in the scope list).
- Role hierarchy: `ROLE_ACCESSIDS_RW`, `ROLE_CLIENTAPPS_RW`, `ROLE_LOCATIONS_RW` and `ROLE_CHANNELS_RW` each imply their `_R` (`config/packages/security.yaml:76-84`). `ROLE_CHANNELS_R` implies `ROLE_CHANNELS_FILES` (`:80`).
- `ROLE_RESTAPI` (`config/packages/security.yaml:86-98`) lists `ACCESSIDS_RW`, `CLIENTAPPS_RW`, `LOCATIONS_RW`, `CHANNELS_RW`, `CHANNELS_EA` and others. It does not list `DIRECTLINKS_*` or `USER-ICONS`-only roles. (verified; `restapi` is listed as deprecated in `OAuthScope.php:131`)
- Webapp-only scopes: `OAuthScope::getScopeForWebappToken()` removes only `offline_access`, `state_webhook` and `mqtt_broker` (`src/Auth/OAuthScope.php:101-118`). No route in this category checks `ROLE_WEBAPP` (grep of `src/Controller` for `ROLE_WEBAPP` and `isForWebapp` found hits only in OAuth, IO device password and rate limit). (verified)

## 3. Destructive or hard-to-undo effects (this category)

- Location delete: blocked while anything references the location; removes the location only (`LocationController.php:177-205`).
- Access ID delete: removes the AID; client apps that point to it are not explicitly handled here (`AccessIDController.php:187-197`). Declarative: not traced further.
- Client app delete: removes the app and reconnects it (`ClientAppController.php:139-142`). Client apps are not cleaned up automatically (CLAUDE.md, SRPC facts).
- Client app PUT without `enabled` disables the app, and without `caption` clears it (`ClientAppController.php:106-110`). Verified.
- Direct link PUT is a full replace of its settings (`DirectLinkController.php:232-238`). Delete breaks every external caller using the URL.
- User icon delete clears the icon from every channel that uses it (`UserIconController.php:292-300`).
- Notification send is a real push to recipients (`NotificationController.php:91-105`).
- Plain-text secrets on read: `include=password` on locations (`LocationController.php:65, 91`) and access IDs (`AccessIDController.php:80, 101`). Declarative: the scope check for these is the same as the plain read scope.

## 4. Points for the design

- PUT `/accessids/{id}` has `@Security("accessId.belongsToUser(user)")` with no `ROLE_*` check (`AccessIDController.php:217`). Verified. The annotation does not show a scope check, so a token could update an access ID without `accessids_rw`, unless the authenticator enforces scope for all write methods. Not verified: needs the auth-scopes category to confirm the authenticator behaviour.
- Client app PUT and location PUT are full-replace-like. An Ostoja client that sends a partial body would silently disable or clear fields. Verified from code.
- Direct links are a second auth mechanism: the slug is a bearer-like secret that needs no token (`config/packages/security.yaml:60-72`, `DirectLink.php:45-47`, slug length 10-16 drawn from the `SLUG_KEYSPACE` constant (`DirectLink.php:47`)). Declarative: the slug is stored hashed (`DirectLink.php:224`).
- No REST route creates client apps; the app connects over SRPC (verified by route list in section 1).

## 5. Web-UI-only checks

- The web app has no notification send or update call in the modules checked (verified by grep). Declarative: the send feature is not in the web UI.

## Actor Relevance

No actors are defined in `planning/research-plan.md`; section skipped.

## Rejected Information

| # | Information | Source | Rejection Reason | Re-include If |
| --- | --- | --- | --- | --- |
| 1 | Web app's `download_token` flow and `channels_files` URL token rules | `frontend/src/stores/current-user-store.js:40-60`; `src/Auth/SuplaOAuth2Authenticator.php:95-108` | Belongs to the auth and scopes category | Scope or token design is in scope (it is, for ADR input; cross-check in auth-scopes findings) |
| 2 | Rate-limit listener skips or changes behaviour for webapp requests | `src/EventListener/ApiRateLimit/ApiRateLimitListener.php:106` | Not a feature of these six groups | Token or rate-limit strategy enters scope |
| 3 | Device password can be changed only from the web UI | `src/Controller/Api/IODeviceController.php:398` | Devices category | Devices category or webapp-only list is merged |
| 4 | Webapp-only OAuth app management (`ROLE_WEBAPP`) | `src/Controller/Api/OAuthController.php:67-183` | Integrations category | Account and integrations category is merged |
| 5 | Notification sending is limited to API 2.4 | `NotificationController.php:90-92, 116-118` | Inventory detail only; `/api/3/` satisfies it (see section 1) | A client targets a version below 2.4 |
| 6 | Mobile gap (Android has or lacks location, AID, client-app, direct-link screens) | not gathered here | Mobile-gap category owns it | Mobile-gap category is merged into the synthesis |

## Confidence

High for the route, method, scope and destructive rows (direct code reads with line numbers). Medium for the access-ID PUT scope question (see section 4), because it depends on the authenticator, which this category did not trace.
