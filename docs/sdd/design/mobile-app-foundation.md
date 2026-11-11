# Design — mobile-app-foundation

Status: draft
Approved-by: —
Reads: docs/sdd/psp.md, docs/sdd/pipeline-review.md, docs/sdd/research/2026-11-11-mobile-app-foundation/research.md

## 1. Problem

The engineer wants their own Supla-compatible stack ("Ostoja") in one monorepo: a Flutter mobile app first, later a
Supla Cloud in Rust, later devices in Rust. The repository holds only a licence. The first step is a simple Android
app that talks to the engineer's Supla Cloud (today: public `cloud.supla.org`, with an AURATON Box and its devices)
and grows towards the official Supla apps' features. Unit tests, cloud-API integration tests and emulator UX tests
must exist from day one, with an efficient, precise feedback loop.

## 2. Goals and non-goals

Goals:

- G1 Monorepo skeleton that will also hold the Rust cloud and devices, with one root command runner.
- G2 Android app: sign in with a Supla personal access token (PAT), list channels by location with current state,
  keep state fresh by polling while visible.
- G3 Control: on/off for switches, open/close/stop for roller shutters, set target temperature on HVAC thermostats.
- G4 Test pyramid from day one: unit, widget, integration against a fake Supla Cloud, an on-demand live suite against
  the real cloud, Patrol UX tests on an Android emulator.
- G5 Feedback loop: `just check` in under a minute locally; CI on every push; UX suite on pull requests.
- G6 A roadmap to parity with the official apps, then self-hosting, the Rust cloud, Mill and Rust devices:
  [docs/roadmap.md](../../roadmap.md).

Non-goals (each is a later roadmap milestone): iOS build; native SRPC protocol and live push updates; e-mail/Access
ID or OAuth login; history charts, scenes, groups, schedules, notifications, widgets, add-device wizard; channel
functions beyond those in G3 and read-only sensors; self-hosted or Rust cloud; Mill devices; release signing and
store publishing.

## 3. Constraints

- Supla Cloud REST API only, pinned to version 3 (`/api/3/...`, research K3). No WebSocket/SSE exists (K5).
- PAT scopes needed: `channels_r`, `channels_ea`, `locations_r`, `iodevices_r` (supla-cloud `OAuthScope.php`).
- Rate limits on the cloud: 1000 requests per user per hour (`supla.yaml:25-28`); polling must stay well below.
- Development host: Linux with KVM; iOS cannot be built here. Flutter, Android SDK, Rust and `just` are not
  installed yet (K18).
- Licence: the repository is Apache-2.0; the Supla repositories are GPL-2.0 (K17). M1 copies no Supla code; it uses
  the public REST interface only.
- Tier L1: threat model is a short discussion; gates are secret scanning and dependency scanning (pipeline review).

## 4. Options considered

| Option | Summary | For | Against |
| --- | --- | --- | --- |
| **A. Hand-written client (chosen)** | One Flutter app package + one Dart package for the fake cloud; hand-written REST client for the few endpoints M1 uses; Flutter `ChangeNotifier` state; `package:http` | Fewest moving parts; client parses only the fields used; the fake cloud is the contract for later milestones and the Rust cloud | Each new endpoint is written by hand |
| B. Generated client | `swagger_parser` client from the cloud's runtime v3 OpenAPI spec | Whole API typed up front | Codegen step; spec must be exported from a running cloud and pinned; the checked-in yaml is incomplete (K6) |
| C. Multi-package split | Separate packages for domain, use cases, adapter and app | Hard boundaries, reusable outside Flutter | More packages and wiring than a first slice needs |

Earlier choices made in dialogue, each with its alternatives: sign-in with a PAT (vs OAuth authorization code or
native SRPC login); polling while visible (vs manual refresh or SRPC live); fake cloud plus live suite (vs local
supla-cloud in docker or live only); Patrol (vs `integration_test` or Maestro); Android only (vs an untested iOS
scaffold); root `just` + GitHub Actions (vs local only or Melos).

## 5. Chosen design

Diagrams ([sources](../diagrams/mobile-app-foundation/)):

- Context: ![context](../diagrams/mobile-app-foundation/context.svg) ([puml](../diagrams/mobile-app-foundation/context.puml))
- Containers: ![containers](../diagrams/mobile-app-foundation/containers.svg) ([puml](../diagrams/mobile-app-foundation/containers.puml))
- App components: ![components](../diagrams/mobile-app-foundation/components.svg) ([puml](../diagrams/mobile-app-foundation/components.puml))
- Sign in and load: ![sign-in](../diagrams/mobile-app-foundation/sign-in-and-load.svg) ([puml](../diagrams/mobile-app-foundation/sign-in-and-load.puml))
- Poll and act: ![poll](../diagrams/mobile-app-foundation/poll-and-act.svg) ([puml](../diagrams/mobile-app-foundation/poll-and-act.puml))

ADRs (proposed):

- [ADR-0001 Monorepo layout with a root justfile](../../adr/0001-monorepo-layout-with-root-justfile.md)
- [ADR-0002 Mobile app uses the Supla Cloud REST API with a personal access token](../../adr/0002-mobile-app-uses-supla-cloud-rest-with-pat.md)
- [ADR-0003 Test strategy with a fake Supla Cloud, a live suite and Patrol](../../adr/0003-test-strategy-fake-cloud-live-suite-patrol.md)
- [ADR-0004 GitHub Actions as CI](../../adr/0004-github-actions-as-ci.md)

### 5.1 Repository layout

```text
ostoja/
├── justfile                     # check, ux, live, record-fixtures, setup-hooks
├── pubspec.yaml                 # Dart pub workspace: apps/mobile, packages/supla_fake_cloud
├── .flutter-version             # pinned Flutter SDK version, read by CI
├── .pre-commit-config.yaml      # gitleaks
├── .github/workflows/           # ci.yml (push), ux.yml (pull request)
├── apps/mobile/                 # Flutter app (Android only in M1)
├── packages/supla_fake_cloud/   # fake Supla Cloud REST server + recorded fixtures
├── cloud/                       # reserved for the Rust cloud (M9), not created in M1
└── devices/                     # reserved for Rust devices (M11), not created in M1
```

### 5.2 Components and data flow

- **Sign in.** The user pastes a PAT. `SaveAccessToken` validates it: the token's last `.`-separated segment is the
  base64 cloud URL (research K2, assumption A1); the URL must be `https://` in release builds. If the segment does not
  decode, the user enters the cloud URL by hand. The token is checked with one `GET /api/3/users/current`, then
  stored in Android Keystore-backed secure storage. `SignOut` deletes it.
- **Load.** `ListChannels` fetches `GET /api/3/channels?include=location,state` and maps each channel to a domain
  `Channel` (id, caption, location, function, state). Channels group by location in the UI.
- **Supported functions.** Controllable: `POWERSWITCH` (130), `LIGHTSWITCH` (140), `CONTROLLINGTHEROLLERSHUTTER`
  (110), `HVAC_THERMOSTAT` (420). Read-only: `THERMOMETER` (40), `HUMIDITYANDTEMPERATURE` (45). Every other function
  shows its caption and an "unsupported in this version" label; it is listed, never hidden.
- **Poll.** `RefreshChannelStates` calls `GET /api/3/channels/states` and merges the states into the loaded
  channels. The list and detail screens poll every 10 s while the app is in the foreground and the screen is
  visible; polling stops on `AppLifecycleState.paused`. At 10 s polling uses at most 360 requests an hour, within the
  1000/h limit.
- **Act.** `ExecuteChannelAction` sends `PATCH /api/3/channels/{id}` with `{"action": "TURN_ON" | "TURN_OFF" |
  "OPEN" | "CLOSE" | "STOP"}` (the cloud answers 202). `SetThermostatTemperature` sends `{"action":
  "HVAC_SET_TEMPERATURE", "temperature": <°C>}`; the cloud requires exactly that one parameter and enforces the
  channel's `temperatureConstraints` (`HvacSetTemperatureActionExecutor.php:36-47`), so the UI limits the value to the
  constraints in the channel's config and shows `ActionRejected` otherwise. After each action the app refreshes states at once, then returns to the
  10 s cadence. The control shows a pending state until the next refresh confirms the change.
- **Errors.** The REST adapter maps failures to four domain errors: `Unauthorized` (401/403: token revoked or missing
  scope → back to sign-in with the reason), `NotReachable` (network/timeout → banner, keep last known state, retry on
  the next poll), `ActionRejected` (4xx on an action → message on the control), `ServerError` (5xx → banner).
  Use cases pass errors through; the UI decides how to show them. Requests time out after 10 s.

### 5.3 Fake Supla Cloud (`packages/supla_fake_cloud`)

A Dart `HttpServer` that serves the endpoints in 5.2 from JSON fixtures, checks the bearer token, applies actions to
its in-memory state (so a `TURN_ON` shows up in the next `/channels/states`), and can be told to fail (401, timeout,
500) per test. It runs in-process for integration tests and as a standalone process (`dart run`) on the host for
Patrol tests, reached from the emulator at `10.0.2.2`. Fixtures are recorded from the engineer's account by
`just record-fixtures` (reads `OSTOJA_LIVE_TOKEN`), which replaces captions, e-mails, GUIDs, auth keys and any token
with placeholders; the engineer reviews the diff before committing.

### 5.4 Feedback loop

| Command | Runs | Target time |
| --- | --- | --- |
| `just check` | `dart format --set-exit-if-changed`, `flutter analyze`, unit + widget + fake-cloud integration tests | < 1 min |
| `just ux` | Patrol suite on a running emulator against the fake cloud | a few minutes |
| `just live` | Contract tests tagged `live` against the real cloud (`OSTOJA_LIVE_TOKEN`, `OSTOJA_LIVE_SAFE_CHANNEL_ID`) | < 1 min |
| `just record-fixtures` | Refresh fake-cloud fixtures from the real cloud | on demand |
| `just setup-hooks` | Install the gitleaks pre-commit hook | once |

CI (`.github/workflows/`): on every push run `just check`, gitleaks and `trivy fs` (blocking on High/Critical); on
pull requests also run `just ux` on a hardware-accelerated emulator (`android-emulator-runner`). Test output uses
the expanded reporter locally and JUnit in CI, so a failure names the test and the Dart file and line.

`docs/sdd/pipeline-review.md` is refreshed once these files exist.

## 6. Architecture

Approach B (Clean Architecture), mapped onto the Flutter package `apps/mobile/lib/`:

| Layer | Directory | Elements |
| --- | --- | --- |
| Domain / Entities | `lib/domain/entities/` | `Channel`, `Location`, `ChannelState`, `ChannelFunction`, `CloudAccount` |
| Domain / Repositories (ports) | `lib/domain/repositories/` | `ChannelRepository`, `AccessTokenStore` |
| Domain / Errors | `lib/domain/errors/` | `Unauthorized`, `NotReachable`, `ActionRejected`, `ServerError` |
| UseCases | `lib/use_cases/` | `SaveAccessToken`, `SignOut`, `ListChannels`, `RefreshChannelStates`, `ExecuteChannelAction`, `SetThermostatTemperature` |
| Entry / Adapters | `lib/entry/adapters/` | `SuplaCloudRestClient` (implements `ChannelRepository`), `SecureAccessTokenStore` (implements `AccessTokenStore`) |
| Entry / Framework | `lib/entry/flutter/` | screens (sign-in, channel list, thermostat detail), `ChangeNotifier` controllers, poll timer |
| Entry / Config | `lib/entry/config/` | composition root (`main.dart` wiring), build flavours (debug allows cleartext to `10.0.2.2` only) |
| Tests | `apps/mobile/test/{unit,widget,integration,live}/`, `apps/mobile/patrol_test/` | see §8 |

Domain and use cases import no Flutter or HTTP packages. The project uses no dependency-injection or
state-management library: `main.dart` constructs the adapters and use cases and hands them to the controllers.

## 7. Security-relevant surface

- **Inputs:** the pasted PAT and the cloud URL decoded from it; REST responses from the cloud (parsed defensively,
  unknown functions shown as unsupported); in tests, fake-cloud responses.
- **Trust boundaries:** phone ↔ Supla Cloud over HTTPS with the platform's default certificate and hostname
  validation (no custom trust manager, unlike the official Android app, K16); test host ↔ emulator (cleartext to
  `10.0.2.2`, debug builds only); developer machine/CI ↔ real cloud in the live suite.
- **Secrets:** the PAT (full control of the account's channels within its scopes). Stored only in Keystore-backed
  secure storage; never logged, never in fixtures; the live suite reads it from an environment variable / CI
  secret. gitleaks runs in pre-commit and CI.
- **Network exposure:** the app opens no ports; the fake cloud binds to loopback (and the emulator bridge) in test
  runs only and is not part of the release app.
- **PSP §3 data:** the PSP §3 table is still empty. Data this feature handles: the PAT (secret), channel captions,
  locations and states of the engineer's home (personal data, confidential). PSP §2 security context: unchanged
  (tier L1, personal use).

## 8. Testing approach

| Level | What | Where | Runs in |
| --- | --- | --- | --- |
| Unit | Entities, token decoding, each use case against an in-memory `ChannelRepository` | `test/unit/` | `just check` |
| Widget | Screens with fake use cases: grouping by location, unsupported label, pending state, error banners, sign-in validation | `test/widget/` | `just check` |
| Integration | `SuplaCloudRestClient` against the in-process fake cloud: every endpoint, the four error mappings, timeouts | `test/integration/` | `just check` |
| Live | The integration contract, tagged `live`, against the real cloud: list, states, one action on the safe channel and back | `test/live/` | `just live` (manual) |
| UX | Patrol on the emulator against the standalone fake cloud: sign in, see list, toggle a switch, stop a shutter, change a thermostat target, revoked token returns to sign-in | `patrol_test/` | `just ux`, CI on PRs |

Each use case and each error mapping has at least one test. Test names state the behaviour, so a failing line in the
report reads as the broken behaviour.

## 9. Open questions

- None block M1. Roadmap-level questions (AURATON Box server field, Mill models, porting GPL-2.0 protocol code) are
  tracked in [docs/roadmap.md](../../roadmap.md).

## 10. Behaviour changes and consequences

Behaviour changes: none — the repository contains no behaviour yet.

## 11. Effect on existing specs

Effect on existing specs: none.

## 12. Assumptions

- A1: A Supla personal access token ends in `.<base64 cloud URL>` like the SRPC-issued tokens (research K2); if not,
  the manual URL field covers it. Verified in the first plan task against `cloud.supla.org`.
- A2: Setting one target temperature is enough for the engineer's thermostats (heating only); heat/cool
  thermostats needing `HVAC_SET_TEMPERATURES` are left to M3.
- A3: The engineer's Auraton thermostats and heads appear as `HVAC_THERMOSTAT` (420) channels (inferred, research
  K12); if they use another function, the live suite shows it and the supported list is adjusted.
- A4: `cloud.supla.org` accepts PATs on `/api/3` and does not block 10 s polling.
- A5: GitHub-hosted Linux runners run a hardware-accelerated Android emulator fast enough for the Patrol suite on
  pull requests.
