# Findings summary — mobile-app-foundation

Research question: what do the official Supla apps do and how do they talk to the backend; what does a self-hosted
Supla Cloud need; how do Auraton and Mill devices integrate; which Flutter test strategy gives a fast, precise
feedback loop? (`../../planning/research-brief.md`)

Repositories read: supla-android `a206dd38` (2026-11-02), supla-ios `05bd9617` (2026-11-02), supla-cloud `099f50f73`
(2026-10-20), supla-core `8cd3bbff3` (2026-06-20), all in `/home/lsawicki/Projects/CDV/supla`. Web sources accessed
2026-11-11.

## Sources per category

| Category | Prefix | Kind | Findings files | Main sources |
| --- | --- | --- | --- | --- |
| android-app | `android-` | local | 1 (persisted from the agent's report) | `app/`, `shared-core/`, `.drone.yml` |
| ios-app | `ios-` | local | 3 | `SUPLA/`, `SUPLAWidgets/`, `SUPLATests/` |
| cloud-rest | `cloudrest-` | local | 3 | `src/Controller/Api/*`, `src/Auth/*`, `config/*`, `tests/` |
| core-protocol | `core-` | local | 4 | `supla-common/proto.{h,c}`, `srpc.c`, `supla-server/src/*`, `supla-dev/`, `sql/` |
| supla-external | `suplaext-` | web | 1 | supla-docker, SUPLA GitHub wiki, release pages, App Store; forum 403 |
| auraton-supla | `auraton-` | web + local grep | 1 | supla.org news and device list, Auraton manuals; forum 403 |
| mill | `mill-` | web | 1 | Mill Gen3 local API spec, pymill/pyMillLocal, Home Assistant, Homey |
| flutter-testing | `fluttertest-` | web + local probe | 1 | docs.flutter.dev, pub.dev, Patrol/Maestro docs, GitHub changelog |

## Key findings per question

### RQ1 — feature inventory of the official apps

- Android: 36 feature groups (`android-findings.md` §3), iOS: 36-row inventory (`ios-feature-inventory.md`). Common
  core: channel list with live state; detail screens per function family (switches, roller shutters and other
  windows, dimmers/RGB/CCT, HVAC thermostats incl. weekly schedule, electricity meters and impulse counters with
  history and OCR photo, thermometers/humidity with charts, general-purpose measurement, containers/tanks, valves,
  gates and locks, digiglass, sensor-only channels); scenes (execute/stop); channel groups; rename captions; locations
  ordering; multiple profiles/accounts; notifications log; PIN/biometric lock; add-device wizard (device AP
  `192.168.4.1`); Z-Wave wizard; device calibration; NFC tags; home-screen widgets.
- Platform extras: Android Auto (Android); WidgetKit incl. control widget, CarPlay, Face ID (iOS). Absent on iOS:
  Siri/App Shortcuts, Apple Watch, Live Activities.
- Scene and group creation, account registration and deletion are web views, not native screens.
- Android keys UI on channel function (`SuplaFunction`, 74 entries; 63 `SUPLA_CHANNELFNC_*` constants).
- Recent additions per release notes: smoke/CO/gas sensors, battery state, NFC, notification filtering,
  heating-cooling thermostat, CCT, list search (`suplaext-public-docs.md`).

### RQ2 — how the apps talk to the backend

- Both apps run one persistent **SRPC** session (native libsuplaclient) for login, channel/location/group/scene
  lists, live value updates, actions, configuration, rename and push-token registration
  (`android-findings.md` §1–2, `ios-transport-auth.md`).
- **REST** (`/api/3/`) only for measurement history, OCR photos, user icons, electricity-meter detail, and
  autodiscover. The apps get their REST bearer token **over SRPC** (`scOAuthTokenRequest`); the token encodes the
  cloud URL in its last segment. No OAuth/PKCE/PAT flow in the apps.
- Login: Access ID + password, or e-mail (+ AuthKey per installation), with the server found via
  `https://autodiscover.supla.org/users/{email}`.
- The cloud REST itself is much richer than what the apps use: API versions 2.1 (default) to 3; channel list and
  detail, actions via `PATCH`, bulk polling `GET /channels/states` with checksums, scenes (≥ 2.4), schedules,
  measurement logs, notifications, account (`cloudrest-api-surface.md`). The checked-in OpenAPI yaml (v2.3.0, 52
  operations) covers a fraction of the 151 routes; the v3 spec is generated at runtime.
- REST auth for third-party clients: OAuth authorization-code (3600 s access, 60-day rotating refresh, no PKCE),
  webapp password grant (1200 s, no refresh), personal access tokens (never expire; created with a webapp token)
  (`cloudrest-auth.md`).
- Realtime: no WebSocket/SSE anywhere. Live updates only over SRPC; for third parties an optional MQTT broker
  integration and state webhooks, both off by default.
- SRPC wire format: `TSuplaDataPacket` (tag "SUPLA", version, rr_id, call_id, size, data) plus a 5-byte trailer,
  host byte order, protocol version 28 (min 1); ports 2015 plain / 2016 TLS (`core-protocol-framing.md`).

### RQ3 — self-hosted Supla Cloud and switching gateways

- Official self-hosting: `supla-docker` (Docker CE 24+): supla-cloud, supla-db (MariaDB), supla-server on 2015/2016;
  `SUPLA_HOST_ADDRESS` set to own domain (`suplaext-public-docs.md`).
- Components in code: supla-cloud (PHP/Symfony), supla-server, supla-scheduler, MariaDB operational schema plus
  TimescaleDB for measurement logs; cloud ↔ server control via Unix socket
  `/var/run/supla/supla-server-ctrl.sock` with ~90 line commands; schema `DB_VERSION` must match at startup
  (`core-server-components.md`, `cloudrest-docker-tests.md`).
- A private cloud registers with Supla's Autodiscover (`register-cloud`); push delivery on self-hosted servers uses
  FCM/APNs tokens fetched from `autodiscover.supla.org/service-tokens` — push depends on Supla-run infrastructure.
- No protocol message moves a device to another server. A device/gateway switches only by changing its own server
  config and re-registering; device identity is unique per (user, GUID), so a new row is created on the new server.
  First registration of a GUID is authorised by e-mail alone (`core-device-registration-switchover.md`).
- All four repos are GPL-2.0.

### RQ4 — Auraton Smart

- Auraton devices reach Supla through the **AURATON Box** (AURSMC1101010V, Wi-Fi + 868 MHz, up to 50 devices),
  announced 2024-07-17; the Box registers as one Supla IO device with sub-devices (manufacturer id 18)
  (`auraton-supla.md`).
- Devices listed: Heat Monitor thermostat, Radiator Controller, Multizone Controller, Heater Controller, temperature
  sensors, Flood Sensor 2.0 and valve, door/window and PIR sensors, Switch ONE/TWO, Roller Shutter.
- No per-model channel table published; HVAC-thermostat mapping is inferred. No evidence either way that the Box
  accepts a custom server address.

### RQ5 — Mill Norway

- No official Mill cloud API docs. Unofficial cloud API (via pymill): `https://api.millnorwaycloud.com/`, sign-in with
  app credentials, JWT id/refresh tokens, house/room/device endpoints (`mill-devices-and-apis.md`).
- Official **Gen3 local REST API** (JSON over HTTP, optional API key → self-signed HTTPS) for Gen3 heaters and
  sockets; not for purifiers.
- Air purifiers (Silent Pro / Compact) appear cloud-only; their payloads are undocumented.

### RQ6 — Flutter test strategy

- Unit/widget tests with `flutter test`; `mocktail` for mocks; golden tests via `alchemist` (`golden_toolkit`
  discontinued) (`fluttertest-options.md`).
- Emulator UX: `integration_test` cannot reach native UI; Patrol 4.x adds native interactions and per-test isolation;
  Maestro runs YAML flows via the semantics tree with JUnit output.
- Headless emulator on Linux needs KVM; GitHub-hosted Linux runners support hardware-accelerated emulators
  (`android-emulator-runner`), which conflicts with Patrol's own CI advice.
- API clients: `swagger_parser` (pure Dart, OpenAPI 3.0–3.2) or `openapi_generator` (Java).
- Monorepo: Dart pub workspaces (Dart ≥ 3.6); Melos 8 builds on them.
- Integration target available: supla-cloud's `APP_ENV=e2e` backend with mocked supla-server and fixture users
  (`cloudrest-docker-tests.md`).
- Local machine: KVM present but user not in `kvm` group; Flutter, Android SDK, Rust not installed.
- The official apps have unit tests only (Android 1029 `@Test`, iOS 807 test functions), no UI or live-server tests.

## Gaps and uncertainties

- forum.supla.org returned 403: forum-sourced items (self-hosted MQTT, push via Autodiscover, Auraton Box on a local
  server) are Low confidence.
- AURATON Box server-address setting unverified; needs a look at its config page on the engineer's device.
- Mill purifier API payloads unknown; exact socket generation (Gen3 or not) unknown.
- supla-docker's current compose was read only via the web; whether it includes TimescaleDB, scheduler and an MQTT
  broker is unconfirmed (see `99-verification.md`).
- Native libsuplaclient TLS behaviour on Android/iOS not visible; core C client does no peer verification.
- Nothing was built or executed; no test suite was run.
