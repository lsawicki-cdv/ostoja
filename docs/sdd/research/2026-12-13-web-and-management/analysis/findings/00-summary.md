# Summary of findings: web and management (M7b, issue #27)

Research question (from `planning/research-brief.md`): what does the Supla Cloud web UI let a user do, through which
REST API v3 calls and scopes, and what would a web build of Ostoja need (CORS, web-ready dependencies, token
scopes)?

## Sources per category

| Category | File | Sources | Live? |
| --- | --- | --- | --- |
| Devices, subdevices, channels, history | `inv-devices-channels.md` | `supla-cloud` controllers and frontend; Ostoja adapter | No |
| Schedules, scenes, groups, reactions | `inv-automation.md` | `supla-cloud` controllers, managers, frontend; Ostoja adapter | No |
| Locations, access IDs, client apps, direct links, icons, notifications | `inv-organisation.md` | `supla-cloud` controllers and frontend | No |
| Account and integrations | `inv-account-integrations.md` | `supla-cloud` user, OAuth, MQTT, webhook, integration controllers; frontend | No |
| Scopes and tokens | `auth-scopes.md` | `OAuthScope`, `SuplaOAuth2`, authenticator, `security.yaml`, `supla.yaml`; Ostoja ADRs | No |
| CORS | `cors-live.md` | `nelmio_cors.yaml`, `.env`, `security.yaml`; read-only probe (GET, OPTIONS) of the account's cloud and the public cloud host | Yes |
| Flutter web | `flutter-web.md` | `apps/mobile` code and pubspec; pub.dev; docs.flutter.dev | No (web pages only) |
| Mobile gap and public docs | `mobile-gap-and-docs.md` | `supla-android`, `supla-ios`; public API docs page, wiki index, releases | No (public pages only) |

## Key findings per category

- **Devices and channels.** About 35 routes. Device list, edit, delete and ten PATCH actions (OTA, factory reset,
  restart, identify, set time, pair subdevice, unlock) need `iodevices_r` or `iodevices_rw`; only the device
  configuration-mode password is webapp-only. Channel edit, settings actions (reset counters, recalibrate, mute alarm,
  OCR), delete, virtual-channel create and history delete need `channels_rw`. Unguarded destructive calls: history
  delete, voltage-aberration delete, counter reset, factory reset; device and channel delete and function change are
  guarded by `safe=1` (409 with a dependency list).
- **Automation.** 30 routes, all reachable by a PAT. Scene and group create, edit and delete need `scenes_rw` and
  `channelgroups_rw`, which the app's ten scopes lack. Schedules (`schedules_rw`) and reactions (`channels_rw`) are
  covered. Scene and group delete clear dependants unless `safe=1`; schedule and reaction delete have no guard; scene
  PUT replaces all operations.
- **Organisation.** All routes PAT-capable. Client apps have no create route (SRPC registers them). Location, client app
  and direct-link PUTs are full replacements. `include=password` returns location and access-ID passwords in plain
  text. Direct-link slugs are bearer secrets that run actions without a token. `PUT /accessids/{id}` has no scope check.
- **Account and integrations.** `account_r` / `account_rw` cover timezone, locale, password, opt-out, registration
  windows and MQTT toggles; account deletion is a two-step e-mail flow whose second step is public. PAT, OAuth-app,
  authorised-app, session and logout routes are webapp-only. `state_webhook` and `mqtt_broker` cannot be put in a PAT.
- **Scopes and tokens.** 24 scopes can go into a PAT or a webapp token. PATs never expire, their scopes are fixed at
  creation, there is no count limit in code, and they never get `ROLE_WEBAPP`. Webapp tokens live 1200-1320 s with no
  refresh; three wrong passwords lock sign-in for 1200 s.
- **CORS.** `/api/` sends `Access-Control-Allow-Origin` only to allow-listed origins; the production cloud allows
  `https://app.supla.org` and `https://cloud.supla.org`, and refuses a made-up origin, `localhost`, `127.0.0.1` and
  `null`, on the account's cloud and on the public host, for `/api/3/*` and the `webapp-auth` preflight. A browser
  build on its own origin cannot call the Supla-run cloud directly.
- **Flutter web.** `fl_chart` and `http` support web; `flutter_secure_storage` is experimental there (key next to the
  ciphertext in LocalStorage); `path_provider` has no web support. `dart:io` is used only in `entry/adapters/`: the
  file history store, the SRPC client, `http_errors.dart`, and `main.dart`. SRPC has no browser transport.
- **Mobile gap.** The official Android app uses REST only for reads (history, OCR, one channel, icons); it renames
  channels, groups, locations and scenes, changes channel functions, opens the registration window and calibrates
  devices over SRPC. Schedules, reactions, direct links, access IDs, client apps and integrations are web-only today.
  iOS adds nothing. The local OpenAPI file is stale (v2.3.0).

## Gaps and uncertainties

- No live write was made, so every 409/400 and every PAT-capability claim for writes comes from code.
- PAT facts (no client, no `ROLE_WEBAPP`, `expiresAt` 0, implicit `_r`) are from code; one read-only
  `GET /api/3/token-info` would confirm the scope expansion and expiry on the account's token.
- Whether a password change deletes PATs depends on how the PAT row stores `expiresAt` (NULL or 0).
- No `flutter build web` or Wasm build was run.
- Only tested origins are known for CORS; the production allow-list regex is not visible.
- Wiki page bodies and the rendered Swagger were not readable.
