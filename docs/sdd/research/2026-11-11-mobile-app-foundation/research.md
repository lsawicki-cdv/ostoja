# Research — mobile-app-foundation

Status: draft
Feature: mobile-app-foundation · Tier: L1 (`docs/sdd/psp.md`) · Type: mixed · Date: 2026-11-11
Reads: `planning/research-brief.md`, `planning/research-plan.md`, `planning/sources.md`, `analysis/findings/*`

## Question

Ostoja is a personal Supla-compatible stack in one monorepo: a Flutter app first (talking to the engineer's Supla
Cloud), later a Supla Cloud in Rust, later Rust devices, with the app eventually at feature parity with the official
Supla apps. What do the official apps do and how do they talk to the backend; what does a self-hosted Supla Cloud
need and how do gateways switch to it; how do Auraton and Mill devices integrate; and which Flutter test strategy
gives unit, cloud-API integration and emulator UX tests with a fast, precise feedback loop?

## Scope

- In: supla-android, supla-ios, supla-cloud, supla-core (local checkouts in `/home/lsawicki/Projects/CDV/supla`);
  public Supla, Auraton and Mill sources; Flutter/Dart testing tools.
- Out: architecture and tool decisions (design phase); Rust firmware internals.
- Engineer-provided fact (2026-11-11): the engineer's Supla account and AURATON Box are on the public
  `cloud.supla.org`.

## Sources consulted

8 categories, 15 findings files (`analysis/findings/00-summary.md` lists them). Local repos at the commits named in
the summary; web sources accessed 2026-11-11. forum.supla.org returned HTTP 403, so forum-only claims are Low
confidence.

## Key findings

| # | Finding | Confidence | Evidence |
| --- | --- | --- | --- |
| K1 | The official apps run almost everything over one persistent **SRPC** (native protocol, TLS port 2016) session: login, lists, live values, actions, config, push-token registration. REST `/api/3/` is used only for history, OCR photos, icons, autodiscover. | High | `android-findings.md` §1–3; `ios-transport-auth.md`; `core-client-registration.md` |
| K2 | The apps get their REST bearer token **over SRPC**; they have no OAuth/PKCE/PAT login. | High | `android-findings.md` §2; `ios-transport-auth.md` |
| K3 | The cloud REST API alone offers a client surface: channel list/detail, `PATCH` actions, bulk polling `GET /channels/states` with checksums, scenes (API ≥ 2.4), schedules, measurement logs, notifications, account. Versions 2.1 (default) … 3; clients must pin one. | High (code), Medium (behaviour, not run) | `cloudrest-api-surface.md` |
| K4 | REST auth for a third-party client: OAuth authorization-code (3600 s, 60-day rotating refresh, no PKCE; client created in the web app), webapp password grant (1200 s, no refresh), personal access tokens (never expire). | High | `cloudrest-auth.md`; `suplaext-public-docs.md` |
| K5 | There is **no WebSocket/SSE** realtime path. Live updates exist only over SRPC; third parties can use an optional MQTT broker or state webhooks (off by default). | High | all categories (V5) |
| K6 | The checked-in OpenAPI yaml (v2.3.0, 52 operations) is far from the 151 routes in code; the v3 spec is generated at runtime by the cloud. | High | `cloudrest-api-surface.md` |
| K7 | Feature inventory: ~36 feature groups per app — channel list, per-function detail screens (switches, windows/shutters, dimmers/RGB/CCT, HVAC thermostats with schedules, meters with history/OCR, sensors with charts, containers, valves, gates, digiglass), scenes, groups, rename, profiles, notifications, PIN/biometric lock, add-device wizard, Z-Wave, calibration, NFC, widgets; Android Auto (Android), CarPlay/WidgetKit/Face ID (iOS). Scene/group creation and account sign-up/deletion are web views. | High | `android-findings.md` §3; `ios-feature-inventory.md` |
| K8 | SRPC wire format: `TSuplaDataPacket` + 5-byte trailer, host (little-endian) byte order, protocol version 28; the protocol doc omits the trailer. | High | `core-protocol-framing.md` |
| K9 | Self-hosting: `supla-docker` (cloud, MariaDB, supla-server on 2015/2016). In code the stack also needs supla-scheduler and TimescaleDB; cloud ↔ server talk over a Unix control socket; the DB schema version must match. | High (code), Medium (what supla-docker bundles) | `suplaext-public-docs.md`; `core-server-components.md`; `cloudrest-docker-tests.md` |
| K10 | Push on a self-hosted server still depends on Supla's Autodiscover service tokens (FCM/APNs). | High (mechanism) | `core-server-components.md` |
| K11 | No protocol message redirects a device to another server; a gateway switches only by changing its own server config and re-registering (new (user, GUID) row; first registration authorised by e-mail alone). | High | `core-device-registration-switchover.md` |
| K12 | Auraton devices reach Supla only via the **AURATON Box** (Wi-Fi + 868 MHz), registered as one device with sub-devices; whether the Box accepts a private server address is unknown. | High / Unknown | `auraton-supla.md` |
| K13 | Mill: no official cloud API docs (unofficial API via pymill, Medium); official **Gen3 local REST API** for heaters and sockets; the purifier looks cloud-only with undocumented payloads (Low). | High / Medium / Low | `mill-devices-and-apis.md` |
| K14 | Flutter testing: `integration_test` cannot drive native UI; Patrol 4.x and Maestro can. Golden tests via `alchemist`. `swagger_parser` generates Dart clients from OpenAPI 3.x. Pub workspaces / Melos 8 for the monorepo. Headless emulators need KVM; hosted GitHub Linux runners support it. | High (features), Low (speed claims) | `fluttertest-options.md` |
| K15 | A reusable integration backend exists: supla-cloud `APP_ENV=e2e` with mocked supla-server and fixture users. The official apps have unit tests only. | High (code), not run | `cloudrest-docker-tests.md`; `android-findings.md` §5; `ios-test-setup.md` |
| K16 | Security-relevant: the Android app disables cert/hostname checks for non-`.supla.org` REST hosts in some cases; the core C client does no TLS peer verification; first device/client registration is authorised by e-mail alone. | High | `android-findings.md` §2; `core-protocol-framing.md`; `core-client-registration.md` |
| K17 | All four Supla repositories are GPL-2.0. | High | `core-*`; `suplaext-public-docs.md` |
| K18 | Local machine: KVM present (user not in `kvm` group); Flutter, Android SDK and Rust not installed. | High | `fluttertest-options.md` |

## Contradictions

Full table in `analysis/findings/99-verification.md`. The ones that matter for the design:

- **REST role** (C1): READMEs say the apps use the REST API; the code uses SRPC for nearly everything.
- **Self-hosted stack contents** (C6): supla-docker lists 3 services; code needs a scheduler and TimescaleDB too.
  Unresolved until supla-docker is read for the cloud phase.
- **Token lifetimes** (C4, C5): docs vs code differ; code values hold at the checked-out commit, to be confirmed
  against the live instance.
- **Emulator on hosted CI** (C9): Patrol advises against it; GitHub supports it. No neutral benchmark.

## Open questions

1. Does the AURATON Box config page (AP mode, `192.168.4.1`) offer a server-address field? Needed before the
   self-hosted-cloud milestone.
2. Exact Mill models: is the socket a Gen3 device (local API) and which purifier (Silent Pro / Compact)? Would the
   engineer accept capturing the Mill app's traffic for the purifier?
3. Which auth path suits the first Flutter client against `cloud.supla.org`: a personal access token, the
   authorization-code flow (needs an OAuth client registered in the web app), or SRPC login like the official apps?
   (Design decision; evidence in K2–K4.)
4. Is polling (`GET /channels/states`) enough for the first milestone, or is live state (SRPC) needed early? (Design
   decision; evidence in K1, K3, K5.)
5. Integration tests: against `cloud.supla.org` with the engineer's real account and devices, a local supla-cloud in
   `e2e` mode, or both? (Design decision; evidence in K15.)
6. GPL-2.0: will Ostoja reuse Supla code (e.g. port protocol structs), which would make that code GPL-2.0? (Licence
   decision for the engineer.)

## Next

Research for one feature: hand over to wizzdev-brainstorming, which reads this file. The roadmap to full parity spans
several features; the design should cut it into milestones and name `mobile-app-foundation` as the first.
