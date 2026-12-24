# Design — mobile-app-foundation

Status: approved
Approved-by: Łukasz Sawicki · 2026-11-17
Revision: 5 (revision 4 approved 2026-11-12; revision 5 records the `just check` format scope from plan T29)
Reads: docs/sdd/psp.md, docs/sdd/pipeline-review.md, docs/sdd/research/2026-11-11-mobile-app-foundation/research.md,
docs/sdd/evidence/mobile-app-foundation/live-api-check.md, docs/sdd/review/mobile-app-foundation.md

## 1. Problem

The engineer wants their own Supla-compatible stack ("Ostoja") in one monorepo: a Flutter mobile app first, later a
Supla Cloud in Rust, later devices in Rust. The repository holds only a licence. The first step is a simple Android
app that talks to the engineer's Supla Cloud (today: public `cloud.supla.org`, with an AURATON Box and its devices)
and grows towards the official Supla apps' features. Unit tests, cloud-API integration tests and emulator UX tests
must exist from day one, with an efficient, precise feedback loop.

## 2. Goals and non-goals

Goals:

- G1 Monorepo skeleton that will also hold the Rust cloud and devices, with one root command runner.
- G2 Android app: sign in with a Supla personal access token (PAT), list channels by location with current state
  and online/offline status, keep state fresh by polling while a screen is visible. Read-only display for
  thermometers and humidity-and-temperature sensors.
- G3 Control: on/off for power and light switches, reveal/shut/stop for roller shutters, set the target temperature
  on HVAC thermostats. Read-only on/off display for heat-or-cold-source and pump switches (driven by thermostats).
- G4 Test pyramid from day one: unit, widget, integration against a fake Supla Cloud, an on-demand live suite against
  the real cloud, Patrol UX tests on an Android emulator.
- G5 Feedback loop: `just check` in under a minute locally; CI on every push; UX suite run locally with `just ux`
  (on CI only once a self-hosted runner exists, feature ci-aws-runner).
- G6 A roadmap to parity with the official apps, then self-hosting, the Rust cloud, Mill and Rust devices:
  [docs/roadmap.md][roadmap].

Non-goals (each is a later roadmap milestone): iOS build; native SRPC protocol and live push updates; e-mail/Access
ID or OAuth login; history charts, scenes, groups, schedules, notifications, widgets, add-device wizard; channel
functions beyond those in G2 and G3 (other sensors, dimmers, gates, …); heat/cool thermostat modes; self-hosted or
Rust cloud; Mill devices; release signing and store publishing.

> Superseded by thermostat-modes design §11 · 2026-11-30: on/off, schedule and manual, and the heat/cool thermostat
> 422 are supported (thermostat-modes design §2).
>
> Superseded by open-close-controls design §11 · 2026-12-03: gates, garage doors, locks, the open-close valve and the
> roller garage door are supported (open-close-controls design §2).
>
> Superseded by email-sign-in design §11 · 2026-12-06: e-mail sign-in is a goal of email-sign-in (G1); Access ID and
> OAuth login stay later milestones.
>
> Superseded by scenes-groups-schedules design §11 · 2026-12-06: scenes and channel groups are goals of
> scenes-groups-schedules; cloud schedules move to roadmap M4b.
>
> Superseded by live-updates design §11 · 2026-12-10: live-updates adds SRPC live values for e-mail sign-ins
> (ADR-0020).
>
> Superseded by live-updates plan T23 · 2026-12-10: ADR-0021 supersedes ADR-0020.

## 3. Constraints

- Supla Cloud REST API only, pinned to version 3 (`/api/3/...`, research K3; `ApiVersions.php` accepts `3` and
  `v3`). No WebSocket/SSE exists (K5).
- PAT scopes needed: `channels_r` (channel list and `/channels/states`), `channels_ea` (execute actions),
  `locations_r` (location captions). `/token-info` needs no extra scope (`TokenController.php:148`).
- Rate limits on the cloud: the public cloud reports `X-RateLimit-Limit: 2000` per window of about an hour (reset
  about 52 min ahead; plan T1 evidence; the supla-cloud default in `supla.yaml:25-28` is 1000); polling must stay
  well below.
- Development host: Linux with KVM (user not yet in the `kvm` group). Not installed yet (K18): Flutter SDK, Android
  SDK and emulator, `just`, `pre-commit`, gitleaks, Trivy, `patrol_cli`. Rust is not needed in M1. iOS cannot be
  built here.
- Licence: the repository is Apache-2.0; the Supla repositories are GPL-2.0 (K17). M1 copies no Supla code; it uses
  the public REST interface only.
- Tier L1: threat model is a short discussion; gates are secret scanning and dependency scanning (pipeline review).

> Superseded by channel-writes design §11 · 2026-12-03: `channels_rw` is also needed, for rename and schedule writes
> (ADR-0014; channel-writes design §5.1).
>
> Superseded by scenes-groups-schedules plan T21 · 2026-12-08: the token needs the eight scopes of ADR-0016:
> `channels_r`, `channels_rw`, `channels_ea`, `locations_r`, `scenes_r`, `scenes_ea`, `channelgroups_r`,
> `channelgroups_ea`; `scenes_r`/`scenes_ea` list and run or stop scenes, `channelgroups_r`/`channelgroups_ea` list
> groups and act on them.
>
> Superseded by cloud-schedules design §11 · 2026-12-08: the token needs the ten scopes of ADR-0018;
> `schedules_r`/`schedules_rw` list schedules and turn them on and off.
>
> Superseded by management-token design §11 · 2026-12-23: the token needs the fourteen scopes of ADR-0024; the four new
> ones read devices, client apps, access IDs and the account.
>
> Superseded by live-updates design §11 · 2026-12-10: REST v3, plus SRPC over TLS on port 2016 for live values
> (ADR-0020).
>
> Superseded by live-updates plan T23 · 2026-12-10: ADR-0021 supersedes ADR-0020.
>
> Superseded by live-updates design §11 · 2026-12-10: the repository is GPL-3.0-or-later; live-updates ports
> Supla's protocol definitions and also uses SRPC (ADR-0019).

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

Revision 3 options for the emulator suite after plan T17 showed it did not fit, without tuning (see A6), GitHub's
standard hosted runner for private repositories (2 cores, about 7 GB RAM): keep tuning the hosted runner (already
failed twice: disk, then memory), pay for a larger hosted runner (per-minute cost, KVM support unverified), run the
suite locally until a self-hosted runner exists (simplest; loses the automatic pull-request gate), or build that
runner now (delays M1).
The engineer chose to run it locally and to build an on-demand AWS runner as a separate feature (ci-aws-runner).

Revision 2 options for the T1 findings: keep the design and treat the field mapping as an adapter detail, or revise
the design so the mapping, the null target and the real rate limit are stated. The engineer chose to revise. The
account has no power or light switches but has heat-or-cold-source and pump switches; controlling them was
considered and is impossible (the cloud offers no actions for them: empty `possibleActions`, and no entry in
`ChannelFunction.php`'s action table), so they are shown read-only instead of being left unsupported until M3.

## 5. Chosen design

Diagrams, in [docs/sdd/diagrams/mobile-app-foundation/][diagrams] (`.puml` sources beside each SVG):

- Context: ![context][d-context]
- Containers: ![containers][d-containers]
- App components: ![components][d-components]
- Sign in and load: ![sign-in][d-sign-in]
- Poll and act: ![poll][d-poll]

ADRs:

- [ADR-0001][adr1] Monorepo layout with a root justfile
- [ADR-0002][adr2] Mobile app uses the Supla Cloud REST API with a personal access token
- [ADR-0003][adr3] Test strategy with a fake Supla Cloud, a live suite and Patrol
- [ADR-0004][adr4] GitHub Actions as CI (superseded by ADR-0006)
- [ADR-0005][adr5] Flutter app structure and hand-written REST client
- [ADR-0006][adr6] GitHub Actions as CI, emulator UX suite local-only (supersedes ADR-0004)

### 5.1 Repository layout

```text
ostoja/
├── justfile                     # check, ux, live, record-fixtures, setup-hooks
├── pubspec.yaml                 # Dart pub workspace: apps/mobile, packages/supla_fake_cloud
├── .flutter-version             # pinned Flutter SDK version, read by CI
├── .pre-commit-config.yaml      # gitleaks
├── .github/workflows/           # ci.yml (push), ux.yml (manual)
├── apps/mobile/                 # Flutter app (Android only in M1)
├── packages/supla_fake_cloud/   # fake Supla Cloud REST server + recorded fixtures
├── cloud/                       # reserved for the Rust cloud (M9), not created in M1
└── devices/                     # reserved for Rust devices (M11), not created in M1
```

> Superseded by cloud-proxy design §11 · 2026-12-13: the workspace also holds `apps/proxy`, and the tree has
> `apps/proxy/`.

> Superseded by cloud-proxy design §11 · 2026-12-13: the justfile also has `proxy` (and `goldens`, `lint-ci`, `ci`,
> `setup-patrol` from earlier features).

> Superseded by web-build design §11 · 2026-12-14: the tree also has `apps/mobile/web/`, and the justfile also has
> `web`, `check-web` and `web-fake` (web-build design §5.7, §5.9).

> Superseded by own-server-stack design §11 · 2026-12-24: the tree also has `server/stack/`; `server.yml` runs on
> pushes that change the server's files or the `justfile`; the `justfile` also has `server-check` and `server-test`.

### 5.2 Ports and domain types

```text
CloudAccount        { baseUrl: Uri, token: String }        // toString() never prints the token
ChannelAction       TurnOn | TurnOff | Reveal | Shut | Stop | SetTemperature(celsius)
Channel             { id, caption, location: Location, function: ChannelFunction,
                      state: ChannelState, online: bool, temperatureRange: (min, max)? }
ChannelState        { on?, shutPercent?, temperature?, humidity?, targetTemperature? }
                    // thermostats: temperature <- state.temperatureMain,
                    //              targetTemperature <- state.temperatureHeat (null = no target set)

AccessTokenStore    load() -> CloudAccount?;  save(CloudAccount);  clear()
CloudAccountVerifier verify(CloudAccount) -> Set<String> grantedScopes
ChannelRepository   listChannels() -> List<Channel>
                    channelStates() -> Map<channelId, (ChannelState, online)>
                    execute(channelId, ChannelAction)
```

> Superseded by sensors-meters-icons design §11 · 2026-11-17: `ChannelState` is sealed with one subtype per kind and
> a `batteryLevel` (sensors-meters-icons design §5.1).
>
> Superseded by sensors-meters-icons design §11 · 2026-11-17: `channelStates(functions)` takes the function of each
> loaded channel (sensors-meters-icons design §5.4).
>
> Superseded by cover-controls design §11 · 2026-11-30: `ChannelAction` also has `ShutPartially(percent, tilt)`
> (cover-controls design §5.1).
>
> Superseded by cover-controls design §11 · 2026-11-30: `Channel` also carries `actions` from `possibleActions`
> (cover-controls design §5.1, ADR-0012).
>
> Superseded by lighting-controls design §11 · 2026-11-30: `ChannelAction` also has `SetLight(brightness,
> whiteTemperature, hue, colorBrightness)` (lighting-controls design §5.1), besides `ShutPartially` from
> cover-controls.
>
> Superseded by thermostat-modes design §11 · 2026-11-30: `ChannelAction` also has `SwitchToProgram`,
> `SwitchToManual` and `SetTemperatures(heat, cool)` (thermostat-modes design §5.1).
>
> Superseded by thermostat-modes design §11 · 2026-11-30: `Channel` also carries `schedule` (from
> `config.weeklySchedule`) and `heatCoolOffset` (thermostat-modes design §5.1).
>
> Superseded by open-close-controls design §11 · 2026-12-03: `ChannelAction` also has `Open`, `Close` and
> `OpenClose` (open-close-controls design §5.1).
>
> Superseded by channel-writes design §11 · 2026-12-03: `ChannelRepository` also has `rename(channelId, caption)` and
> `saveSchedule(channelId, WeeklySchedule)` (channel-writes design §5.2).
>
> Superseded by email-sign-in design §11 · 2026-12-06: `AccessTokenStore` also has `installId()`; a new port
> `PasswordSignIn` signs in with e-mail and password and manages the account's PATs (email-sign-in design §5.1).
>
> Superseded by live-updates design §11 · 2026-12-10: also `LiveIdentityStore`, `LiveRegistration` and
> `LiveChannelSource` (live-updates design §5.1).

`SuplaCloudRestClient` implements `CloudAccountVerifier` and `ChannelRepository`. The composition root creates one
`SuplaCloudRestClient` per signed-in `CloudAccount` (at start-up from `AccessTokenStore.load()`, and after sign-in);
sign-out drops it. Each request sends `Authorization: Bearer <token>` to `<baseUrl>/api/3/...`.

### 5.3 Flows

- **Sign in.** The user pastes a PAT. `DecodeCloudAccount` decodes the cloud URL from the token's last `.`-separated
  segment: Supla generates every access token, PATs included, as `<random>.<base64(cloud address)>`
  (`SuplaOAuth2.php:65-67`, `:114-121`; research `cloudrest-auth.md` §3.4). If the segment does not decode to a URL,
  the sign-in screen asks for the cloud URL. This happens before any request, so the screen can show the host for
  confirmation (threats T2); `DecodeCloudAccount` refuses an address that carries user info (`user@host`), which
  could disguise the real host. Release builds accept only `https://`. An empty token is refused before any request.
  `CloudAccountVerifier.verify` calls `GET /api/3/token-info`; if any of `channels_r`, `channels_ea`, `locations_r`
  is missing from the returned scope, sign-in fails and names the missing scopes; an `Unauthorized` answer shows its
  message once. On success the account is saved; `SignOut` clears it.
- **Load.** `ListChannels` calls `GET /api/3/channels?include=location,state` and maps each item to a `Channel`.
  `online` comes from `state.connected`; `temperatureRange` from `config.temperatureConstraints`
  (`<name>Min`/`<name>Max`, where `<name>` is `config.defaultTemperatureConstraintName` or `room`, as
  `HvacSetTemperatureActionExecutor.php:42-45` reads them). For thermostats the measured temperature comes from
  `state.temperatureMain` and the target from `state.temperatureHeat`, which may be null (plan T1 evidence: null on
  2 of 20). Channels group by location in the UI.
- **Supported functions.** Controllable: `POWERSWITCH` (130), `LIGHTSWITCH` (140), `CONTROLLINGTHEROLLERSHUTTER`
  (110), `HVAC_THERMOSTAT` (420). Read-only: `THERMOMETER` (40), `HUMIDITYANDTEMPERATURE` (45), `PUMPSWITCH` (960)
  and `HEATORCOLDSOURCESWITCH` (970), the last two shown as on/off from `state.on` (a bool; "unknown" when absent,
  as on one heat-or-cold-source switch, live-api-check.md Addendum) with no control. Every other function shows its
  caption and an "unsupported in this version" label; it is listed, never hidden.
- **Poll.** `RefreshChannelStates` calls `GET /api/3/channels/states` and merges each channel's state and its
  device's `connected` flag into the loaded channels. A `PollController` runs it every 10 s while the app is in the
  foreground (`AppLifecycleState.resumed`) and a channel screen is the top route (detected with a `RouteObserver` and
  `RouteAware`); it stops on `paused` or when another route covers the screen, and refreshes at once when either
  condition returns. At 10 s polling uses at most 360 requests an hour, about 18% of the reported 2000 limit.
- **Act.** `ExecuteChannelAction` sends `PATCH /api/3/channels/{id}` with `{"action": A}`, where A is `TURN_ON` /
  `TURN_OFF` for switches and `REVEAL` / `SHUT` / `STOP` for roller shutters (the actions the cloud allows for these
  functions, `ChannelFunction.php:270-277` and `:310-320`). `SetThermostatTemperature` sends
  `{"action": "HVAC_SET_TEMPERATURE", "temperature": <°C>}` (`HvacSetTemperatureActionExecutor.php:36-47`); the UI
  offers 0.5 °C steps within `temperatureRange`, or 5–30 °C when the channel has no constraints. When the target is
  null the thermostat's list tile and detail screen show "no target set" and the stepper is disabled. The cloud
  answers 202. The app refreshes states at once after the 202, then returns to the 10 s cadence.
- **Pending.** After a 202 the control shows "pending". Pending clears at the first refresh whose state matches the
  request (switch `on`; thermostat `targetTemperature` within 0.05 °C, as the cloud rounds to 0.01 °C); for
  shutters it clears at the first refresh after the action, as the position keeps changing. If 30 s pass without a
  match, the control shows "Not confirmed by the device" until the next action or a matching refresh.
- **Offline.** A channel whose `online` is false shows "offline", its last known value greyed, and its controls
  disabled.
- **Errors.** The REST adapter maps failures to four domain errors: `Unauthorized` (401/403 → back to sign-in with
  the reason), `NotReachable` (network error or 10 s timeout → banner, keep last known state, retry on the next poll),
  `ActionRejected` (4xx on an action → message on the control), `ServerError` (5xx, any other 4xx on a read, or a
  2xx answer whose body cannot be parsed → banner). Use cases pass errors through; the UI decides how to show them:
  a failed first load shows the banner, never an endless spinner, and the thermostat screen shows the same banner as
  the list.

> Superseded by cloud-schedules plan T18 · 2026-12-09: a 404 on `GET schedules/{id}` (in `schedule(id)` and in
> disable's first read) gives `ActionRejected('This schedule no longer exists.')`; other reads keep `ServerError`.

> Superseded by sensors-meters-icons design §11 · 2026-11-17: the functions in sensors-meters-icons §2 G1/G2 are
> also supported, read-only; every remaining function shows the label (sensors-meters-icons design §5.1).
>
> Superseded by sensors-meters-icons design §11 · 2026-11-17: errors of the user-icon call are never shown and never
> send the user to sign-in; the next poll reports the problem by M1's rule (sensors-meters-icons design §5.3).
>
> Superseded by cover-controls design §11 · 2026-11-30: also controllable are 115, 900, 910, 920, 930 and 940; a
> control shows only when the channel's `possibleActions` lists it (cover-controls design §5.1, ADR-0012).
>
> Superseded by cover-controls design §11 · 2026-11-30: covers also take `SHUT_PARTIALLY` with `percentage` and, for
> 900/940, `tilt` (cover-controls design §5.2).
>
> Superseded by cover-controls design §11 · 2026-11-30: shutters still clear pending at the first refresh after
> Reveal/Shut/Stop and a tilt-only move; a `ShutPartially` with a position clears when the position is within 2 points
> (cover-controls design §5.5).
>
> Superseded by lighting-controls design §11 · 2026-11-30: also controllable are 180, 185, 190, 200, 205 and 300
> (lighting-controls design §5.1), besides the covers cover-controls added.
>
> Superseded by lighting-controls design §11 · 2026-11-30: lights also take `SET_RGBW_PARAMETERS` with `brightness`,
> `white_temperature`, `hue` and `color_brightness`, and the staircase timer takes `TURN_ON`/`TURN_OFF`
> (lighting-controls design §5.2).
>
> Superseded by thermostat-modes design §11 · 2026-11-30: also controllable is `HVAC_THERMOSTAT_HEAT_COOL` (422)
> (thermostat-modes design §5.1).
>
> Superseded by thermostat-modes design §11 · 2026-11-30: thermostats also take `TURN_ON` / `TURN_OFF`,
> `SWITCH_TO_PROGRAM_MODE` and `SWITCH_TO_MANUAL_MODE`, and 422 takes `HVAC_SET_TEMPERATURES` (thermostat-modes design
> §5.2).
>
> Superseded by thermostat-modes design §11 · 2026-11-30: "no target set" still shows for a null target unless the
> thermostat is off, which shows "off" on the card and "Off" on the screen, with the stepper disabled
> (thermostat-modes design §5.3, §5.4).
>
> Superseded by thermostat-modes design §11 · 2026-11-30: a thermostat's pending also matches on/off,
> `scheduleRunning` and, for `SetTemperatures`, both targets within the same tolerance (thermostat-modes design §5.6).
>
> Superseded by open-close-controls design §11 · 2026-12-03: also controllable are 10, 20, 30, 90, 500 and 950
> (open-close-controls design §5.1).
>
> Superseded by open-close-controls design §11 · 2026-12-03: A is also `OPEN`, `CLOSE` or `OPEN_CLOSE` for gates,
> garage doors, locks and the valve, and the cover actions for 950, each sent only after confirmation except `STOP`
> (open-close-controls design §5.2, §5.3, ADR-0013).
>
> Superseded by open-close-controls design §11 · 2026-12-03: gate, garage door and lock actions and `OPEN_CLOSE` also
> clear at the first refresh after the action; a valve's Open/Close clears when `closed` matches (open-close-controls
> design §5.5).
>
> Superseded by channel-writes design §11 · 2026-12-03: sign-in checks four scopes, `channels_rw` included, and the
> same check runs at every session start with a saved token (ADR-0014; channel-writes design §5.1).
>
> Superseded by channel-writes design §11 · 2026-12-03: there are five domain errors: `Conflict` (409 on a write) is
> added, and `ActionRejected` also covers any other 4xx on a write (channel-writes design §5.2, §5.3).
>
> Superseded by live-updates plan T23 · 2026-12-10: there are now seven domain errors; `LiveRefused` and
> `LiveProtocolError` extend `DomainError`, REST never raises them, and the exhaustive switches show no banner for them.
>
> Superseded by channel-writes design §11 · 2026-12-03: while a reload is pending the poll runs `listChannels`
> instead, and a poll whose list was replaced while it ran drops its result (channel-writes design §5.4).
>
> Superseded by live-updates plan T23 · 2026-12-10: a poll whose list `applyLive` replaced keeps the pushed list but
> still passes its fetched channels to `tracker.onRefresh` and handles its error; only a poll dropped by `reload()`
> drops its result silently.
>
> Superseded by email-sign-in design §11 · 2026-12-06: the user signs in with e-mail and password, from which the app
> creates its own PAT, or pastes a PAT. For e-mail sign-in the user confirms the sign-in server; the account's cloud
> comes from that server's answer and must be a `*.supla.org` host (when the sign-in server is `cloud.supla.org`) and
> equal the URL in the minted PAT (email-sign-in design §5.3, §7; ADR-0015).
>
> Superseded by scenes-groups-schedules design §11 · 2026-12-06: sign-in, and the check at every session start, need
> the eight scopes of ADR-0016.
>
> Superseded by cloud-schedules design §11 · 2026-12-08: sign-in, and the check at every session start, need the ten
> scopes of ADR-0018.
>
> Superseded by management-token design §11 · 2026-12-23: sign-in, and the check at every session start, need the
> fourteen scopes of ADR-0024.
>
> Superseded by scenes-groups-schedules design §11 · 2026-12-06: each tab of the home screen has its own
> `PollController`, which also needs its tab to be shown (scenes-groups-schedules design §5.3).
>
> Superseded by management-read-views design §11 · 2026-12-23: the Manage tab has no `PollController`; each management
> view it opens has its own, at 60 s (management-read-views design §5.4).
>
> Superseded by live-updates design §11 · 2026-12-10: the channel list polls every 10 s, or every 60 s while SRPC is
> connected and every listed channel is covered (live-updates design §5.5).
>
> Superseded by live-updates plan T23 · 2026-12-10: after an action the cadence returns to 10 s, or 60 s while SRPC is
> connected and every channel is covered.
>
> Superseded by thermostat-refinements design §11 · 2026-12-13: the − and + buttons step 0.1 °C and dragging the
> dial snaps to 0.5 °C, within the same range (thermostat-refinements design §5.5).

### 5.4 Fake Supla Cloud (`packages/supla_fake_cloud`)

A Dart `HttpServer` bound to `127.0.0.1` only (never `0.0.0.0`). It serves `/token-info`, `/channels`,
`/channels/states` and `PATCH /channels/{id}` from JSON fixtures; checks the bearer token; returns the scopes a test
sets; rejects any action not in the channel's `possibleActions` (taken from the recorded `/channels` reply) with 400,
as the real cloud does; applies accepted actions to its in-memory state, so a `TURN_ON` shows up in the next
`/channels/states`; can mark a device offline; and can be told to fail (401, 403, timeout, 500) per test. It runs
in-process for integration tests and as a standalone process (`dart run`) for Patrol tests, which reach the host's
loopback through the emulator's `10.0.2.2` alias. Fixtures are recorded from the engineer's account by
`just record-fixtures` (reads `OSTOJA_LIVE_TOKEN`), which replaces captions, e-mails, GUIDs, auth keys and any token
with placeholders; the engineer reviews the diff before committing.

> Superseded by sensors-meters-icons design §11 · 2026-11-17: it also serves `GET /user-icons` from hand-made icons
> (sensors-meters-icons design §5.5).
>
> Superseded by sensor-history design §11 · 2026-11-22: it also serves `GET /channels/{id}/measurement-logs` from
> synthetic rows, never recorded (sensor-history design §5.5).
>
> Superseded by cover-controls design §11 · 2026-11-30: the cover-controls hand-made entries are added to the fixture
> files by hand, marked `"_handmade": true`, and regenerated by the next recording; a sanitiser test keeps them equal
> to `addHandmade` (cover-controls design §5.6).
>
> Superseded by lighting-controls design §11 · 2026-11-30: the lighting-controls hand-made entries are also added to
> the fixture files by hand, marked `"_handmade": true`, and regenerated by the next recording (lighting-controls
> design §5.6).
>
> Superseded by thermostat-modes design §11 · 2026-11-30: the sanitiser also replaces a recorded weekly schedule with
> a made-up one, and the hand-made 422 is added to the fixture files by hand (thermostat-modes design §5.7).
>
> Superseded by open-close-controls design §11 · 2026-12-03: the open-close-controls hand-made entries, and three
> valve flags on the recorded valve, are added to the fixture files by hand and regenerated by the next recording
> (open-close-controls design §5.7).
>
> Superseded by channel-writes design §11 · 2026-12-03: it also serves `PUT /channels/{id}` for caption and
> `weeklySchedule` (channel-writes design §5.7).
>
> Superseded by email-sign-in design §11 · 2026-12-06: it also serves `POST /api/webapp-auth` and the
> `oauth-personal-tokens` routes, built in memory, and accepts the webapp tokens and PATs it mints (email-sign-in
> design §5.6).
>
> Superseded by scenes-groups-schedules design §11 · 2026-12-06: it also serves the scene and channel-group GET and
> PATCH routes and their controls (scenes-groups-schedules design §5.8).
>
> Superseded by scenes-groups-schedules plan T21 · 2026-12-08: `scenes.json` and `channel_groups.json`, and the
> hand-made group-member channels in `channels.json` and `states.json`, were written by hand once to equal
> `addHandmade` (scenes-groups-schedules T5); the next `just record-fixtures` regenerates them.
>
> Superseded by live-updates design §11 · 2026-12-10: it also runs an SRPC `SecureServerSocket` on 127.0.0.1
> (live-updates design §5.8).

### 5.5 Feedback loop

| Command | Runs | Target time |
| --- | --- | --- |
| `just check` | `dart format --set-exit-if-changed` on tracked Dart files, `flutter analyze`, unit + widget + fake-cloud integration tests | < 1 min |
| `just ux` | Patrol suite on a running emulator against the fake cloud | a few minutes |
| `just live` | Contract tests tagged `live` against the real cloud (`OSTOJA_LIVE_TOKEN`, `OSTOJA_LIVE_SAFE_CHANNEL_ID`, a roller shutter that only ever receives `STOP`) | < 1 min |
| `just record-fixtures` | Refresh fake-cloud fixtures from the real cloud | on demand |
| `just setup-hooks` | Install the gitleaks pre-commit hook | once |

> Superseded by email-sign-in design §11 · 2026-12-06: optional `OSTOJA_LIVE_EMAIL` and `OSTOJA_LIVE_PASSWORD`
> enable the e-mail sign-in live test (email-sign-in design §5.7).

> Superseded by cloud-proxy design §11 · 2026-12-13: `just check` also runs the proxy package's tests.

CI (`.github/workflows/`): on every push run `just check`, gitleaks and `trivy fs` (blocking on High/Critical). The
Patrol suite runs locally with `just ux` before a pull request is merged, and the engineer writes the result (pass
or fail, date) in the pull request description; no pull-request template is added. `ux.yml` stays as a manually
triggered workflow (`workflow_dispatch`) with the emulator, disk and Gradle settings found in plan T17; it is not
run on pull requests by the engineer's choice (A6: the hosted runner can run it only with a smaller data partition
and the Gradle memory cap). Test output uses the expanded reporter locally and JUnit in CI, so a failure names the
test and the Dart file and line. The CI job log shows the duration of `just check`, which is how G5's one-minute
target is checked. gitleaks and Trivy run even when the tests fail.

> Superseded by web-build plan T13 · 2026-12-14: CI also runs `just check-web` (the web build and the Chrome tests in
> `apps/mobile/test/web`, reported as `junit-web.xml`), as the cloud-proxy note on `just check` did.

`docs/sdd/pipeline-review.md` is refreshed once these files exist.

## 6. Architecture

Approach B (Clean Architecture), mapped onto the Flutter package `apps/mobile/lib/` (ADR-0005):

| Layer | Directory | Elements |
| --- | --- | --- |
| Domain / Entities | `lib/domain/entities/` | `CloudAccount`, `Channel`, `Location`, `ChannelState`, `ChannelFunction`, `ChannelAction` |
| Domain / Errors | `lib/domain/errors/` | `Unauthorized`, `NotReachable`, `ActionRejected`, `ServerError` |
| Domain / Repositories (ports) | `lib/domain/repositories/` | `ChannelRepository`, `CloudAccountVerifier`, `AccessTokenStore` |
| UseCases | `lib/use_cases/` | `DecodeCloudAccount`, `SaveAccessToken`, `SignOut`, `ListChannels`, `RefreshChannelStates`, `ExecuteChannelAction`, `SetThermostatTemperature` |
| Entry / Adapters | `lib/entry/adapters/` | `SuplaCloudRestClient` (implements `ChannelRepository`, `CloudAccountVerifier`), `SecureAccessTokenStore` (implements `AccessTokenStore`) |
| Entry / Framework | `lib/entry/flutter/` | screens (sign-in, channel list, thermostat detail), `ChangeNotifier` controllers, `PollController` |
| Entry / Config | `lib/entry/config/` | composition root (`main.dart` wiring); Android debug build type network security config allowing cleartext to `10.0.2.2` only; the main manifest declares `android.permission.INTERNET`; app label "Ostoja" |
| Tests | `apps/mobile/test/{unit,widget,integration,live}/`, `apps/mobile/patrol_test/` | see §8 |
| Test support | `packages/supla_fake_cloud/` | fake cloud server, fixtures, fixture recorder |
| Tooling | repo root: `justfile`, `pubspec.yaml`, `.pre-commit-config.yaml`, `.github/workflows/` | §5.5 |

> Superseded by channel-writes design §11 · 2026-12-03: `Conflict` is a fifth domain error; the use cases also
> include `CheckSavedToken`, `RenameChannel` and `SaveSchedule` (channel-writes design §6).
>
> Superseded by live-updates plan T23 · 2026-12-10: there are now seven domain errors; `LiveRefused` and
> `LiveProtocolError` extend `DomainError`, REST never raises them, and the exhaustive switches show no banner for them.
>
> Superseded by email-sign-in design §11 · 2026-12-06: also `PasswordSignIn` (port), `SignInWithPassword` (use case)
> and `SuplaPasswordSignInClient` (adapter) (email-sign-in design §6).
>
> Superseded by scenes-groups-schedules design §11 · 2026-12-06: also `SceneRepository` and `ChannelGroupRepository`,
> and the use cases `ListScenes`, `RunScene`, `InterruptScene`, `ListChannelGroups` and `ExecuteGroupAction`
> (scenes-groups-schedules design §6).
>
> Superseded by live-updates design §11 · 2026-12-10: also the ports `LiveIdentityStore`, `LiveRegistration` and
> `LiveChannelSource`, the use cases `RegisterLiveUpdates`, `WatchLiveValues` and `ApplyLiveValues`, and the
> adapters `SuplaSrpcClient` and `SecureLiveIdentityStore` (live-updates design §6).

Domain and use cases import no Flutter or HTTP packages. The project uses no dependency-injection or
state-management library: `main.dart` constructs the adapters and use cases and hands them to the controllers.

> Superseded by web-build design §11 · 2026-12-14: `main_web.dart` is a second composition root, for the web build;
> the Entry / Config row's "composition root (`main.dart` wiring)" covers both (web-build design §5.1).

## 7. Security-relevant surface

- **Inputs:** the pasted PAT and the cloud URL decoded from it (or typed); REST responses from the cloud (parsed
  defensively; unknown functions shown as unsupported); in tests, fake-cloud responses.
- **Trust boundaries:** phone ↔ Supla Cloud over HTTPS with the platform's default certificate and hostname
  validation (no custom trust manager, unlike the official Android app, K16); emulator ↔ test host (cleartext to the
  `10.0.2.2` alias, debug builds only); developer machine/CI ↔ real cloud in the live suite.
- **Secrets:** the PAT (control of the account's channels within its scopes; never expires). Stored only in
  Keystore-backed secure storage; never logged, never in fixtures; the live suite reads it from an environment
  variable. gitleaks runs in pre-commit and CI.
- **Least privilege:** the app requests and checks only `channels_r`, `channels_ea`, `locations_r`; it does not
  warn about extra scopes, and a token with broader scopes works.
- **Network exposure:** the app opens no ports; the fake cloud binds to `127.0.0.1` during test runs only and is not
  part of the release app.
- **PSP §3 data:** the PSP §3 table is still empty. Data this feature handles: the PAT (secret), channel captions,
  locations and states of the engineer's home (personal data, confidential). PSP §2 security context: unchanged
  (tier L1, personal use).

> Superseded by channel-writes design §11 · 2026-12-03: the app requests and checks `channels_r`, `channels_rw`,
> `channels_ea`, `locations_r` (ADR-0014).
>
> Superseded by email-sign-in design §11 · 2026-12-06: inputs also include the e-mail, the password, the sign-in
> server address and the `webapp-auth` answer (email-sign-in design §7).
>
> Superseded by email-sign-in design §11 · 2026-12-06: secrets also include the password, the e-mail and the
> short-lived webapp token, held in memory for one sign-in and never stored (email-sign-in design §7).
>
> Superseded by email-sign-in design §11 · 2026-12-06: during an e-mail sign-in the app holds the webapp token's
> broad scopes, uses them only for the PAT routes and keeps only the four-scope PAT (email-sign-in design §7).
>
> Superseded by scenes-groups-schedules design §11 · 2026-12-06: the app requires the eight scopes of ADR-0016.
>
> Superseded by cloud-schedules design §11 · 2026-12-08: the app requires the ten scopes of ADR-0018.
>
> Superseded by management-token design §11 · 2026-12-23: the app requires the fourteen scopes of ADR-0024; a management
> unlock also holds a webapp token in memory for up to about 20 minutes (management-token design §7).
>
> Superseded by live-updates design §11 · 2026-12-10: inputs also include SRPC frames; a second trust boundary is TLS
> to the account's cloud on port 2016; secrets also include the stored AuthKey, GUID and e-mail (live-updates design
> §7).
>
> Superseded by live-updates plan T28 · 2026-12-10: the HTTPS boundary keeps the platform's certificate and hostname
> validation; the SRPC boundary on port 2016 is verified against the bundled `SUPLA.ORG CA` only, with system roots
> not loaded and the host name still checked (live-updates threats S1, ADR-0021).
>
> Superseded by web-build design §11 · 2026-12-14: for the web build the boundaries are browser ↔ proxy over loopback
> HTTP on the same origin and proxy ↔ Supla Cloud over HTTPS (web-build design §7).

## 8. Testing approach

| Level | What | Where | Runs in |
| --- | --- | --- | --- |
| Unit | Entities; token URL decoding; scope check; each use case against in-memory ports; `PollController` with a fake clock (`fake_async`): 10 s cadence, stop on `paused` and on route covered, immediate refresh on resume and after an action; pending timeout at 30 s | `test/unit/` | `just check` |
| Widget | Screens with fake use cases: grouping by location, unsupported label, offline state, pending and "not confirmed", error banners, sign-in validation and missing-scope message, thermostat range limits; pump and heat-or-cold-source tiles show on/off (or "unknown") with no control; a thermostat with a null target shows "no target set" on its tile and detail screen with the stepper disabled | `test/widget/` | `just check` |
| Integration | `SuplaCloudRestClient` against the in-process fake cloud: every endpoint, action names per function, rejected action → `ActionRejected`, the four error mappings, timeout; with `package:http/testing.dart` `MockClient` instead of the fake cloud: an unparseable or wrongly shaped 2xx and a 4xx on a read → `ServerError`; thermostat `temperatureMain` → temperature and `temperatureHeat` → target, null `temperatureHeat` → null target; 960/970 `state.on` → on, absent → unknown | `test/integration/` | `just check` |
| Live | The integration contract, tagged `live`, against the real cloud: token-info scopes, list, states, `STOP` on the safe roller shutter answered with a 2xx (the cloud sends 202) (nothing to restore; no other action, no other channel) | `test/live/` | `just live` (manual) |
| UX | Patrol on the emulator against the standalone fake cloud: sign in, see list, toggle a switch, stop a shutter, change a thermostat target, offline device disables controls, revoked token returns to sign-in | `patrol_test/` | `just ux` (local; manual `ux` workflow) |

> Superseded by channel-writes plan T10 · 2026-12-04: the Integration row's "four error mappings" are now five: the
> adapter maps `Unauthorized`, `NotReachable`, `ServerError`, `ActionRejected` and `Conflict`. A `PUT` answered 409
> gives `Conflict` and any other 4xx on a write gives `ActionRejected`; both are tested against the fake cloud and with
> `MockClient` (channel-writes design §5.3).

> Superseded by cloud-schedules plan T18 · 2026-12-09: true for the channel `PUT`s; the schedule `PUT` gives
> `ActionRejected('The cloud refused to change this schedule. Turn it off in Supla Cloud.')` for every other 4xx (401
> and 403 stay `Unauthorized`), 409 included (never `Conflict`), and `ActionRejected('This schedule no longer
> exists.')` for a 404.

> Superseded by cloud-schedules plan T18 · 2026-12-09: the Integration row's "a 4xx on a read → `ServerError`" has one
> exception: a 404 on `GET schedules/{id}` gives `ActionRejected('This schedule no longer exists.')`. Any other 4xx on
> a read stays `ServerError`.

Each use case and each error mapping has at least one test. Test names state the behaviour, so a failing line in the
report reads as the broken behaviour.

## 9. Open questions

None block M1. Roadmap-level questions (AURATON Box server field, Mill models, porting GPL-2.0 protocol code) are
tracked in [docs/roadmap.md][roadmap].

> Superseded by live-updates plan T23 · 2026-12-10: the GPL-2.0 porting question is answered by ADR-0019
> (GPL-3.0-or-later, ported `proto.h`).

## 10. Behaviour changes and consequences

No code existed before this feature. The revision 2 entries are against revision 1, which plan T2–T18 were written
from; the revision 3 entry is against revision 2; the revision 4 entries are against revision 3; the revision 5 entry is
against revision 4:

- Pump and heat-or-cold-source switch channels: revision 1 listed them as "unsupported in this version"; revision 2
  shows their on/off state read-only ("unknown" when `state.on` is absent). Relied on by plan T4 (function mapping),
  T9 (adapter mapping) and T13 (list tiles); consequence: two more read-only functions to map and test, no action.
- Thermostat with a null target (`state.temperatureHeat` null): revision 1 did not specify it; revision 2 shows
  "no target set" on the tile and detail screen and disables the stepper. Relied on by plan T9 (mapping), T13
  (pending match on the target), T14 (thermostat screen) and T17 (Patrol "change a thermostat target", which needs a
  fixture thermostat with a non-null target); consequence: one more mapping case and two more widget cases.
- Thermostat field mapping: revision 1 named only the domain fields; revision 2 names the cloud fields
  (`temperatureMain`, `temperatureHeat`). Relied on by plan T7–T9; consequence: none beyond using the named fields.
- Rate limit: revision 1 assumed 1000 requests per hour; revision 2 uses the reported 2000. Relied on by plan T11
  (poll cadence and backoff, threats T8); consequence: none, polling stays at 10 s.
- Live action: revision 1 said "one action on the safe channel and back", which plan T16 and the plan prerequisites
  read as toggling a switch; the account has no controllable switch, and the engineer's safe channel is a roller
  shutter. Revision 2 sends only `STOP` to it and asserts a 2xx (the cloud sends 202). Relied on by plan T16,
  threats T5 ("safe channel whose state is restored") and `docs/development-setup.md` §8 (already STOP-only);
  consequence: the live suite proves the action path, not a state change; a `STOP` while the shutter moves leaves it
  where it stopped.
- Switch fixtures: the account has no power or light switches, so the fake-cloud fixtures need hand-made
  `POWERSWITCH`/`LIGHTSWITCH` entries for the switch tests and Patrol's "toggle a switch". Relied on by plan T7 and
  T17; consequence: none beyond which entries are hand-made.
- Emulator suite on pull requests (revision 3): revision 2 ran `just ux` in CI on every pull request; revision 3 runs it
  locally before merging, and `ux.yml` is triggered manually only. Relied on by plan T17 (title, Traces, step 3,
  Done when), ADR-0004 and G5; consequence: no automatic UX gate on pull requests until feature ci-aws-runner adds a
  self-hosted runner; the engineer runs `just ux` and writes the result in the pull request description.
- Unparseable 2xx answer (revision 4): revision 3 left it to a FormatException/TypeError that kept the list on an
  endless spinner, stopped polling and was unhandled in actions; revision 4 maps it to `ServerError` with the banner.
  Relied on by the poll backoff (plan T11, threats T8: such answers now count as errors and back off) and the list's
  first load (T13); consequence: polling continues and the user sees why.
- 4xx answer on a read (revision 4): newly specified as `ServerError` with the banner; the adapter already did this
  (plan T9). Relied on by plan T9 and T13; consequence: none in behaviour, only now stated and tested.
- User-info address check (revision 4): moves from the sign-in controller (plan T12) into `DecodeCloudAccount`
  (plan T5, which also validates the manual URL); the sign-in screen behaves the same. Relied on by plan T5 and T12;
  consequence: the rule sits with the other address checks and is unit-tested.
- Empty token and Unauthorized text on sign-in (revision 4): an empty token is refused before any request, and the
  Unauthorized message is shown once instead of doubled. Relied on by plan T12; consequence: clearer sign-in errors.
- Thermostat error banner (revision 4): the thermostat screen now shows the same banner as the list. Relied on by
  plan T14; consequence: errors stay visible while the detail screen is on top.
- INTERNET permission and app label (revision 4): release builds declare the permission they always needed (they
  could not reach the network before), and the app is labelled "Ostoja". Relied on by plan T10 (Android config and
  its test); consequence: release builds work.
- CI scans after failing tests (revision 4): gitleaks and Trivy run even when `just ci` fails (plan T24). Relied on by
  plan T3; consequence: a failing test run still reports secrets and vulnerable dependencies.
- Format scope (revision 5): `just check` checks the format of the Dart files tracked in git instead of every Dart
  file in the tree (plan T29), so the generated, ignored Patrol bundle is never rewritten while `just ux` runs.
  Relied on by plan T2 (the `check` recipe); consequence: a new Dart file is format-checked once it is staged with
  `git add`; CI and commits see only tracked files, so they are unaffected.

## 11. Effect on existing specs

| Artifact | Section | Statement | Kind | What holds now |
| --- | --- | --- | --- | --- |
| docs/sdd/plan/mobile-app-foundation.md | Prerequisites | "choose one channel safe to switch, exported as `OSTOJA_LIVE_SAFE_CHANNEL_ID`" | contradiction | The safe channel is a roller shutter that only receives `STOP` (design §8 Live, revision 2) |
| docs/sdd/plan/mobile-app-foundation.md | T4 Test first | "ids 40, 45, 110, 130, 140, 420 map to their functions, any other id maps to `unsupported`" | contradiction | Ids 960 and 970 also map to their functions, read-only (design §5.3 Supported functions, revision 2) |
| docs/sdd/plan/mobile-app-foundation.md | T7 Steps 3 | "only for supported functions the account lacks (for example a roller shutter)" | stale | The account lacks power and light switches; hand-made entries are `POWERSWITCH` and `LIGHTSWITCH` (design §10, revision 2) |
| docs/sdd/plan/mobile-app-foundation.md | T9 Test first | "`listChannels` maps functions, locations, `online`, `temperatureRange`" | stale | It also maps thermostat `temperatureMain`/`temperatureHeat` (null target) and 960/970 `state.on` (design §8 Integration, revision 2) |
| docs/sdd/plan/mobile-app-foundation.md | T13 Test first | "grouped by location; unsupported label;" | stale | Also: 960/970 tiles show on/off or "unknown" with no control; a null-target thermostat tile shows "no target set" (design §8 Widget, revision 2) |
| docs/sdd/plan/mobile-app-foundation.md | T14 Test first | "shows current and target temperature; the stepper moves by 0.5 °C within `temperatureRange`" | stale | A null target shows "no target set" and disables the stepper (design §5.3 Act, revision 2) |
| docs/sdd/plan/mobile-app-foundation.md | T16 Steps 2 | "the safe channel is toggled and restored" | contradiction | The live test sends only `STOP` to the safe roller shutter and asserts 202; nothing to restore (design §8 Live, revision 2) |
| docs/sdd/plan/mobile-app-foundation.md | T17 title | "Patrol UX suite and CI on pull requests" | contradiction | Patrol UX suite run locally; `ux.yml` on manual trigger only (design §5.5, revision 3) |
| docs/sdd/plan/mobile-app-foundation.md | T17 Traces | "ADR-0003, ADR-0004" | stale | ADR-0003 and ADR-0006, which supersedes ADR-0004 (design §5, revision 3) |
| docs/sdd/plan/mobile-app-foundation.md | T17 Steps 3 | "`ux.yml` on pull requests" | contradiction | `ux.yml` runs on manual trigger (`workflow_dispatch`) only (design §5.5, revision 3) |
| docs/sdd/plan/mobile-app-foundation.md | T17 Done when | "the `ux` workflow passes on a pull request" | contradiction | `just ux` passes locally; the `ux` workflow is not run on pull requests (design §5.5, revision 3) |
| docs/adr/0006-github-actions-ci-emulator-suite-local.md | Context | "Plan task T17 showed that GitHub's standard hosted runner for private repositories (2 cores, about 7 GB RAM) cannot run it" | stale | With the disk and Gradle memory settings the hosted runner ran it (run 43164468009); the local-only decision stands by the engineer's choice (design §12 A6, revision 4; ADR, not annotated) |
| docs/sdd/threats/mobile-app-foundation.md | Threat discussion, T5 | "limited to one designated safe channel whose state is restored and never run in CI" | stale | One designated safe channel (a roller shutter) that only receives `STOP`, never run in CI; nothing is restored (design §8 Live, revision 2) |
| docs/sdd/plan/mobile-app-foundation.md | T2 Steps 3 | "`justfile` recipe `check`: `dart format --set-exit-if-changed .`" | stale | `just check` format-checks the Dart files tracked in git (design §5.5 and §10, revision 5) |

## 12. Assumptions

A1, A3, A4 and A5 were verified against the engineer's account in plan T1
(`docs/sdd/evidence/mobile-app-foundation/live-api-check.md`); they stay listed with their outcome.

- A1 (verified): `cloud.supla.org` PATs carry the base64 cloud address (an https URL); the manual URL field stays for
  other clouds.
- A2: Setting one target temperature is enough for the engineer's thermostats. They report heating and cooling as
  available but run in `HEAT`, and all offer `HVAC_SET_TEMPERATURE`; heat/cool use with `HVAC_SET_TEMPERATURES` is
  left to M3.

> Superseded by thermostat-modes design §11 · 2026-11-30: still true for the engineer's 420s; the heat/cool
> thermostat 422 and `HVAC_SET_TEMPERATURES` are now supported (thermostat-modes design §5.1, §5.4).

- A3 (verified): the engineer's Auraton thermostats are `HVAC_THERMOSTAT` (420) channels (20 on the account).
- A4 (verified): `cloud.supla.org` accepts PATs on `/api/3` and reports a limit of 2000 requests per window.
- A5 (verified): `/api/3/channels` carries `state.connected`, `possibleActions[].name`,
  `config.temperatureConstraints.roomMin`/`roomMax`, `config.defaultTemperatureConstraintName` and, for thermostats,
  `state.temperatureMain` and `state.temperatureHeat`.
- A6 (holds only with tuning, plan T17): GitHub-hosted Linux runners run a hardware-accelerated Android emulator
  fast enough for the Patrol suite. The standard hosted runner for private repositories first lacked disk for the
  emulator's data partition (run 43161035178), then was shut down during the first Gradle build with the emulator
  running (run 43162688005). With a smaller data partition and Gradle capped at 2 GB it passed 5/5 in about
  19 minutes with little memory to spare (run 43164468009). The engineer keeps the suite local-only by choice
  (ADR-0006); see `docs/sdd/review/mobile-app-foundation.md`.

[roadmap]: ../../roadmap.md
[diagrams]: ../diagrams/mobile-app-foundation/
[d-context]: ../diagrams/mobile-app-foundation/context.svg
[d-containers]: ../diagrams/mobile-app-foundation/containers.svg
[d-components]: ../diagrams/mobile-app-foundation/components.svg
[d-sign-in]: ../diagrams/mobile-app-foundation/sign-in-and-load.svg
[d-poll]: ../diagrams/mobile-app-foundation/poll-and-act.svg
[adr1]: ../../adr/0001-monorepo-layout-with-root-justfile.md
[adr2]: ../../adr/0002-mobile-app-uses-supla-cloud-rest-with-pat.md
[adr3]: ../../adr/0003-test-strategy-fake-cloud-live-suite-patrol.md
[adr4]: ../../adr/0004-github-actions-as-ci.md
[adr5]: ../../adr/0005-flutter-app-structure-and-rest-client.md
[adr6]: ../../adr/0006-github-actions-ci-emulator-suite-local.md
