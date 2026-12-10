# Design — live-updates

Status: draft
Reads: docs/sdd/psp.md, docs/roadmap.md, docs/sdd/research/2026-12-10-live-updates/research.md,
docs/sdd/research/2026-12-10-live-updates/analysis/findings/00-summary.md,
docs/sdd/research/2026-12-10-live-updates/analysis/findings/99-verification.md,
docs/sdd/design/mobile-app-foundation.md, docs/sdd/design/email-sign-in.md, docs/sdd/threats/email-sign-in.md,
docs/adr/0002-mobile-app-uses-supla-cloud-rest-with-pat.md, docs/adr/0003-test-strategy-fake-cloud-live-suite-patrol.md,
docs/adr/0005-flutter-app-structure-and-rest-client.md, docs/adr/0007-channel-state-sealed-per-kind.md,
docs/adr/0015-email-sign-in-creates-own-pat.md, docs/adr/0018-token-requires-schedule-scopes.md

## 1. Problem

Ostoja learns about changes only by polling `GET /api/3/channels/states` every 10 s while a screen is visible. A
light switched on the wall, a shutter that finished moving or a new temperature shows up to 10 s late, and the app
spends one request every 10 s whether anything changed or not. The official Supla apps get these changes pushed over
Supla's native client protocol (SRPC). Roadmap M5 brings that to Ostoja, with REST polling kept as the fallback.

## 2. Goals and non-goals

Goals:

- **G1: pushed values.** While the app is in the foreground and an e-mail sign-in registered this install, channel
  values arrive over SRPC and show on the list and on channel screens without waiting for a poll.
- **G2: polling stays the fallback.** When SRPC is not registered, not connected or fails, the app polls exactly as
  today. While SRPC is connected, value polling of the channel list and channel screens slows from 10 s to 60 s,
  unless a shown channel is of a kind SRPC does not cover (§5.4), in which case it stays at 10 s.
- **G3: registration at e-mail sign-in.** An e-mail sign-in registers this install as a Supla client app once, with
  the password the user just typed, so it works whether or not the account accepts new clients at that moment. A
  failure leaves sign-in successful and the app on polling.
- **G4: what the phone keeps.** A per-install client GUID and AuthKey (16 random bytes each, from a CSPRNG) and the
  account's e-mail, in secure storage, never logged. The password is never stored. Sign-out deletes all three.
- **G5: TLS like REST.** The SRPC connection verifies the server certificate against Android's trusted CAs and the
  host name; it never falls back to an unverified connection.
- **G6: licence.** The repository becomes GPL-3.0-or-later and the SRPC codec is a close port of Supla's protocol
  structures, with attribution (ADR-0019).

Non-goals:

- Actions, captions, lists, icons, `possibleActions`, history, schedules, scenes and groups over SRPC: they stay on
  REST.
- Background or kept-alive sessions, push notifications (M6), widgets (M7).
- Signing in or registering over SRPC for users who signed in with a pasted token: they keep polling.
- Deleting the client app from the account at sign-out (the ten-scope token cannot, ADR-0018).
- Access ID login, autodiscover, iOS.

## 3. Constraints

- **Protocol.** SRPC over TLS on port 2016 of the account's cloud host (research K1, K6). Frame: `SUPLA` tag,
  version byte, `rr_id`, `call_id`, `data_size` (little-endian u32), data, `SUPLA` trailer; data at most 10240 bytes.
  The client speaks protocol version 23: the lowest with register variant D (19), value pack B (15) and channel pack E
  (23). Unknown call ids are ignored.
- **Login.** A token cannot log in over SRPC (K4). Registration variant D with e-mail, AuthKey and the account
  password adds a client even when the account's registration window is closed; later logins use e-mail and AuthKey
  (variant C or D without password) (K5).
- **Account effects.** Each new GUID adds one client app to the account and makes Supla send one "new client app"
  e-mail; later logins update its name, IP and versions (K5).
- **Session.** An unregistered connection is dropped after 10 s; a registered one must ping (call 40) within the
  activity timeout from the register result (K3).
- **TLS.** Dart supports TLS 1.2 and 1.3; the server allows 1.0–1.3 (K2). Whether the hosted cloud's port-2016
  certificate passes system verification is not yet known (§9).
- **Results.** SRPC does not carry `possibleActions`, history, schedules or icons, and has no confirmed source for a
  thermostat's measured temperature or a light's hue (K7).
- **Licence.** Supla's code is GPL-2.0-or-later (K11); the engineer chose to port it and relicense (ADR-0019).
- **Tests.** Tests that open sockets use `test()`, never `testWidgets()` (CLAUDE.md). A live test that registers
  changes the account (K13).

## 4. Options considered

**Licence route** (engineer's choice, 2026-12-10): port `proto.h` closely and relicense the repository to GPL-3.0
(chosen); own code from observed behaviour under Apache-2.0 (risk: the engineer has read `proto.h`, and whether
layouts are protected is unsettled); strict clean-room (needs a second person); no SRPC.

**Where the codec lives** (chosen: B):

| Option | Trade-off |
| --- | --- |
| A. Shared package `packages/supla_srpc` used by the app and the fake | One copy of the port; a wrong offset is wrong in client and fake alike, so tests pass; needs hand-made byte fixtures |
| **B. Codec in the app's adapter; the fake encodes on its own** | Two independent views of the bytes (as supla-core tests do); the fake encodes only the few messages it sends; simplest |
| C. A plus a background isolate | Socket I/O is async and light; the research found no need (K10) |

**Login** (chosen: password at e-mail sign-in): e-mail and AuthKey only (fails when the registration window is
closed); Access ID and password (stores a password).

**Scope** (chosen: values only): values and actions (two action paths; SRPC results mean "dispatched", and
thermostat set-temperature looked like a no-op, K8); values and lists (SRPC omits hidden scenes and
`possibleActions`).

**TLS** (chosen: system CAs and host): pin a fingerprint (breaks on rotation); trust on first use (first connection
unprotected).

**Server** (chosen: the REST cloud host): Supla's autodiscover service (one more external call carrying the e-mail).

**Lifecycle** (chosen: foreground only, polling slowed): no polling while connected; keep the session 120 s in the
background as the official Android app does.

**Sign-out** (chosen: forget identity, client stays in the account): keep the GUID and AuthKey across sign-out.

## 5. Chosen design

Diagrams: [register-at-sign-in](../diagrams/live-updates/register-at-sign-in.puml),
[live-session](../diagrams/live-updates/live-session.puml).

ADRs: [ADR-0019](../../adr/0019-gpl-3-licence-and-ported-supla-protocol.md) (licence and port),
[ADR-0020](../../adr/0020-live-values-over-srpc.md) (live values over SRPC: login, trust, host, scope, fallback).

### 5.1 Domain

- `LiveIdentity` (`domain/entities/live_identity.dart`): `email` (String), `guid` and `authKey` (16 bytes each).
  `toString` shows neither the e-mail nor the bytes.
- `LiveEvent` (sealed, same file or `live_event.dart`): `LiveConnected`, `LiveValues(Map<int, ({ChannelState state,
  bool online})>)`, `LiveStopped(Object error, {bool retry})`.
- Errors: `LiveRefused(code)` (registration refused: bad credentials, AuthKey error, client disabled, client limit,
  access ID disabled or not assigned, inactive, registration disabled); `LiveProtocolError` (bad frame, wrong
  version, oversized packet). TLS and socket failures map to the existing `NotReachable`.
- Ports (`domain/repositories/`):
  - `LiveIdentityStore`: `load() -> LiveIdentity?`, `save(LiveIdentity)`, `clear()`.
  - `LiveRegistration`: `register(CloudAccount, LiveIdentity, String password, String clientName)`; completes on a
    successful register result, throws `LiveRefused`, `LiveProtocolError` or `NotReachable`; closes the connection
    either way.
  - `LiveChannelSource`: `watch(CloudAccount, LiveIdentity, String clientName, Map<int, ChannelFunction>) ->
    Stream<LiveEvent>`; one connection per subscription, closed when the subscription is cancelled.

### 5.2 Use cases

- `RegisterLiveUpdates(CloudAccount, email, password)`: creates a `LiveIdentity` with 16 + 16 bytes from
  `Random.secure()`, calls `LiveRegistration.register` with the client name `Ostoja · <install id>`, and on success
  saves the identity. On any failure it saves nothing and rethrows. Called by `SignInController` right after
  `SignInWithPassword` succeeds and before the password is cleared; its failure is swallowed there (sign-in stays
  successful, nothing is shown, the app polls).
- `WatchLiveValues(CloudAccount, Map<int, ChannelFunction>)`: loads the identity; with none, returns an empty stream;
  otherwise returns `LiveChannelSource.watch(...)`.
- `ApplyLiveValues(List<Channel>, Map<int, ({ChannelState state, bool online})>)`: like `RefreshChannelStates`, merges
  the states of covered kinds (§5.4) into the channels; channels without a value, and uncovered kinds, stay as they
  are.
- `SignOut` also clears `LiveIdentityStore` (best effort after the token, like the history).

### 5.3 Adapter `SuplaSrpcClient` (`entry/adapters/srpc/`)

Implements `LiveRegistration` and `LiveChannelSource`. Files: `srpc_frame.dart` (frame encode and an incremental
decoder over a byte buffer), `srpc_proto.dart` (ported constants, call ids and struct layouts used here, with the
attribution header of ADR-0019), `srpc_values.dart` (8-byte value decoders per function), `supla_srpc_client.dart`
(socket and session).

- **Connect.** `SecureSocket.connect(account.baseUrl.host, 2016, timeout: 5 s)` with the default context (system
  CAs), no `onBadCertificate`. The port and a `SecurityContext` are constructor parameters used only by tests.
- **Register.** Sends `REGISTER_CLIENT_D` (protocol 23) with e-mail, AuthKey, GUID, the client name, software
  version `Ostoja/<app version>` and, for `register`, the password. Waits up to 10 s for the register result. Result
  `TRUE` succeeds; other codes become `LiveRefused(code)`. The password buffer is zeroed after the frame is written.
- **Session (`watch`).** After a successful register: emits `LiveConnected`; answers each list push with `GET_NEXT`
  until the server has sent all packs; decodes channel packs and value packs (pack B and updates) into
  `LiveValues` for the channel ids in the given map (others ignored), using each channel's function to pick the
  decoder; sends `PING_SERVER` when nothing was sent for half the activity timeout; treats 2 × activity timeout of
  silence as a dead connection.
- **Errors.** A bad tag, trailer, size over 10240, unknown version or truncated struct ends the session with
  `LiveProtocolError`; socket and TLS errors and timeouts end it with `NotReachable`; a refused register ends it with
  `LiveRefused`. Each ends the stream with `LiveStopped(error, retry: <false for LiveRefused and LiveProtocolError,
  true otherwise>)`. No error carries frame bytes, the e-mail, the GUID or the AuthKey.

### 5.4 Covered kinds

SRPC values replace REST values only where the 8-byte value covers the whole `ChannelState` (research K7, mapping
file): `SwitchState` (130, 140, 300, 960, 970), `ShutterState` (roller shutter and roller garage door functions,
facade blinds), `ClimateState` (40, 45, 42), `ScalarState` and `BinaryState` functions, `ValveState` (500), and
`LightState` of dimmer-only and white-temperature lights (180, 185). Not covered, so they keep REST values and keep
the 10 s cadence when shown: thermostats (420, 422), colour lights (190, 200, 205), electricity meters, impulse
counters, tanks, and any other function. The plan pins the exact function list in `srpc_values.dart` with a test per
covered function against hand-made bytes.

### 5.5 Flutter: `LiveController` and polling

- `LiveController` (`entry/flutter/live_controller.dart`), one per signed-in session, created in `OstojaApp` with the
  channel list controller. It binds to the app lifecycle like `PollController`: on resume it subscribes to
  `WatchLiveValues`, on pause it cancels the subscription (closing the socket).
- On `LiveValues` it calls `ChannelListController.applyLive(values)`, which runs `ApplyLiveValues` and notifies; the
  channel screens read their channel from the list, so they update too. `PendingTracker` keeps working: it compares
  the refreshed state, whatever brought it.
- On `LiveConnected` it sets `slow = true` on the channel list's and channel screens' `PollController`s, which then
  poll every 60 s instead of 10 s, unless the list holds a shown channel of an uncovered kind. On `LiveStopped` or
  pause it sets `slow = false` and the poll refreshes at once.
- **Reconnect.** After `LiveStopped(retry: true)` it resubscribes after 2 s, doubling to at most 60 s, reset by a
  `LiveConnected`. After `retry: false` it stops until the next app start (cold start, not resume), and the app polls.
- The Groups, Scenes and Schedules tabs are unchanged.

### 5.6 Storage

`SecureAccessTokenStore` also implements `LiveIdentityStore`, under the keys `ostoja.live.email`, `ostoja.live.guid`
and `ostoja.live.authKey` (base64). `allowBackup="false"` already keeps them off backups. `clear()` of the token does
not touch them; `SignOut` clears both.

### 5.7 Fake cloud

`packages/supla_fake_cloud` gains an SRPC server (`lib/src/srpc_server.dart`) on a `SecureServerSocket` bound to
127.0.0.1, started by `start(srpc: true)`, with a test certificate generated by `openssl` into a temporary directory
during test setup (never committed). It has its own small encoder and decoder for the messages it handles: register C
and D (answers from the configured e-mail, password and known GUIDs; a new GUID needs the password or an open
registration flag), `GET_NEXT`, ping, and it sends the channel pack and value packs built from the same fixture state
the REST routes serve. Controls under `/_control/srpc/`: `value` (push a value change for a channel), `drop`
(close all SRPC connections), `refuse` with `{code}` (next register result), `registration` with `{open}`.
`GET /_control/srpc/clients` lists registered client names. `bin/serve.dart` prints a `srpc:` line with the port.

### 5.8 Live suite

One opt-in test, run only with `OSTOJA_LIVE_EMAIL` and `OSTOJA_LIVE_PASSWORD` set: on its first run it registers a
`LiveIdentity` with the password and saves it to `~/.config/ostoja-live-srpc.json` (mode 600); later runs reuse it
without the password. It connects, receives the channel and value packs, checks that each covered channel decodes,
and closes. It sends no action and no `SET_VALUE`.

### 5.9 Licence and docs

Per ADR-0019: `LICENSE` becomes the GPL-3.0 text; `README.md`'s licence section says GPL-3.0-or-later and credits
Supla (AC SOFTWARE SP. Z O.O.) for the ported protocol definitions; `srpc_proto.dart` carries a header naming
`supla-core` `supla-common/proto.h` as its source, its GPL-2.0-or-later grant, and its use under GPL-3.0. The plan
checks that every dependency's licence is compatible with GPL-3.0. `CLAUDE.md`, `docs/roadmap.md` (M5 done, the GPL
open question answered) and the architecture notes are updated.

## 6. Architecture

Approach B (clean architecture, ADR-0005), unchanged:

| Element | Layer | Directory |
| --- | --- | --- |
| `LiveIdentity`, `LiveEvent`, `LiveRefused`, `LiveProtocolError` | domain | `domain/entities/`, `domain/errors/` |
| `LiveIdentityStore`, `LiveRegistration`, `LiveChannelSource` | domain ports | `domain/repositories/` |
| `RegisterLiveUpdates`, `WatchLiveValues`, `ApplyLiveValues`, `SignOut` (changed) | use cases | `use_cases/` |
| `SuplaSrpcClient`, `srpc_frame`, `srpc_proto`, `srpc_values` | adapter | `entry/adapters/srpc/` |
| `SecureAccessTokenStore` (changed) | adapter | `entry/adapters/` |
| `LiveController`, `PollController` (`slow`), `ChannelListController.applyLive`, `SignInController` (changed) | Flutter | `entry/flutter/` |
| Wiring | config | `entry/config/app.dart`, `main.dart` |

`architecture_test.dart` keeps `dart:io` sockets out of `domain/` and `use_cases/`; `Random.secure()` is `dart:math`.

## 7. Security-relevant surface

- **New network interface.** A TLS connection from the phone to the account's cloud host on port 2016, opened only
  in the foreground and only for registered installs. Verified against system CAs and the host name (G5). Input from
  it is untrusted binary: every frame is bounded (10240 bytes) and length-checked before a struct is read; a bad frame
  ends the session.
- **Secrets.**
  - **AuthKey and GUID.** Together with the e-mail they log in as this client app: they give read access to channel
    values (and, in the protocol, actions this app never sends) until the client is disabled in the web UI. Secure
    storage, never logged, deleted at sign-out, off backups.
  - **The password.** Sent once more per e-mail sign-in, inside the TLS connection to the cloud host, then zeroed. It
    is never stored. A second destination for the password (port 2016 next to `webapp-auth` over 443).
  - **The e-mail.** Personal data, now stored in secure storage for registered installs (changes email-sign-in G3).
- **Account changes.** One client app per install and one Supla e-mail at first registration; sign-out does not remove
  the client app (the user can, in the web UI).
- **Licence.** The repository's licence changes (ADR-0019).
- **PSP.** §3 (data) is still unfilled; this feature adds the e-mail (personal, confidential) and the AuthKey (secret)
  to the data the app stores. No change to the PSP §2 context (tier L1).

## 8. Testing approach

| Level | What | Where |
| --- | --- | --- |
| Unit | Frame encoder and decoder: hand-made byte fixtures (sizes from `proto.h`), split and merged chunks, bad tag, bad trailer, oversized and truncated frames; value decoders per covered function | `apps/mobile/test/unit/adapters/srpc/` |
| Unit | `RegisterLiveUpdates` (CSPRNG bytes, save only on success, client name), `WatchLiveValues`, `ApplyLiveValues`, `SignOut` (clears identity), `LiveController` reconnect and back-off with `fake_async`, `PollController` `slow` | `test/unit/` |
| Integration | `SuplaSrpcClient` against the fake SRPC server over TLS: register with password, register refused, login, value pushes after `/_control/srpc/value`, drop and reconnect, ping, unknown call ids ignored; untrusted certificate refused | `test/integration/` (`test()`) |
| Fake cloud | SRPC server encoding independent of the app; register rules; controls | `packages/supla_fake_cloud/test/` |
| Widget | Sign-in still succeeds when registration fails; list shows a pushed value | `test/widget/` (in-memory fakes) |
| Live | Opt-in SRPC test (§5.8) | `just live` |
| Patrol | Unchanged: `just ux` runs against the fake cloud over REST; SRPC does not connect there (untrusted test certificate), so polling is exercised | `just ux` |

`just check` needs `openssl` on the CI runner for the test certificate.

## 9. Open questions

1. **Hosted certificate.** Does the hosted cloud's port-2016 certificate pass Android's system verification for the
   cloud host? A spike checks it before plan execution, with a TLS handshake only (no registration, no data). If it
   fails, the design is revised before the plan (G5 would leave SRPC unusable).

## 10. Behaviour changes and consequences

- **Licence.** Was Apache-2.0; now GPL-3.0-or-later (ADR-0019). Relied on by anyone reusing Ostoja's code;
  consequence: derived works must be GPL-3.0-compatible.
- **E-mail sign-in registers a client app.** Before: it created only a PAT. Now: it also registers `Ostoja · <install
  id>` as a Supla client app, and Supla sends the user one "new client app" e-mail. Relied on by the sign-in flow;
  consequence: sign-in may take up to ~15 s longer when port 2016 is slow; a failure does not fail sign-in.
- **E-mail stored.** Before: never stored (email-sign-in G3). Now: stored in secure storage while an install is
  registered. Relied on by the privacy statements in email-sign-in §2 and §7; consequence: those are superseded (§11).
- **Polling cadence.** Before: 10 s while visible. Now: 60 s for the channel list and channel screens while SRPC is
  connected and only covered kinds are shown. Relied on by `PollController` tests and the request-budget estimate;
  consequence: fewer REST requests; tests gain the `slow` case.
- **Freshness.** Before: values up to 10 s old. Now: covered values arrive as the cloud pushes them.
- **Sign-out.** Before: cleared token and history. Now: also the live identity; the client app stays in the account.
- **Network.** The app now also opens TCP 2016 to the cloud host in the foreground. A network that blocks it leaves
  the app polling, after the reconnect back-off.
- **Live suite.** Gains an opt-in SRPC test that keeps `~/.config/ostoja-live-srpc.json`; its first run registers a
  client app on the test account (one e-mail).
- **Fake cloud and CI.** The fake gains an SRPC server; `just check` needs `openssl`.

## 11. Effect on existing specs

| Artifact | Section | Statement | Kind | What holds now |
| --- | --- | --- | --- | --- |
| docs/sdd/design/mobile-app-foundation.md | 3 Constraints | "Licence: the repository is Apache-2.0; the Supla repositories are GPL-2.0 (K17). M1 copies no Supla code" | stale | The repository is GPL-3.0-or-later and live-updates ports Supla's protocol definitions (ADR-0019). |
| docs/sdd/design/mobile-app-foundation.md | 5.3 Flows | "A `PollController` runs it every 10 s while the app is in the foreground" | stale | Every 10 s, or 60 s while SRPC is connected and only covered kinds are shown (live-updates §5.5). |
| docs/sdd/design/email-sign-in.md | 2 Goals and non-goals | "G3: what the phone keeps. Neither the password nor the e-mail is stored or logged." | contradiction | The password is never stored; the e-mail is stored in secure storage while the install is registered for live updates, never logged (live-updates G4). |
| docs/sdd/design/email-sign-in.md | 5.5 Sign-in screen and controller | "The e-mail is not stored or pre-filled at the next sign-in." | contradiction | The e-mail is stored for SRPC login when registration succeeds; it is still not pre-filled. |
| docs/sdd/design/email-sign-in.md | 7 Security-relevant surface | "The e-mail. Personal data, held like the password and never stored." | contradiction | Stored in secure storage for registered installs, deleted at sign-out (live-updates §7). |
| docs/adr/0002-mobile-app-uses-supla-cloud-rest-with-pat.md | Decision | "State is kept fresh by polling `GET /api/3/channels/states` while a screen is visible." | stale | Also pushed over SRPC for registered installs, polling as fallback (ADR-0020) (ADR, not annotated). |
| docs/adr/0018-token-requires-schedule-scopes.md | Decision | "Polling and SRPC (unchanged). … native SRPC remains a later milestone (roadmap M5) that arrives as an additional adapter." | stale | SRPC arrives as the additional adapter of ADR-0020 (ADR, not annotated). |

## 12. Assumptions

- The engineer holds the rights to relicense every file in the repository.
- The cloud host in the PAT also serves SRPC on port 2016 (research K6, medium confidence); the spike (§9) confirms.
- Registration variant D with the account password succeeds when the registration window is closed and assigns an
  access ID (research K5, code reading).
- After registration the server pushes value changes for all the account's channels without further requests beyond
  `GET_NEXT` (research K3, medium confidence on `GET_NEXT`).
- The 8-byte value layouts of the covered functions match `proto.h` at protocol 23 (research K7).
