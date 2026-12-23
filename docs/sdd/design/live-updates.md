# Design — live-updates

Status: approved
Approved-by: Łukasz Sawicki · 2026-12-10
Revision: 3 (revision 1 approved 2026-12-10; revision 2 trusts only Supla's CA on port 2016, after spike
live-updates-srpc-tls, approved 2026-12-10 by Łukasz Sawicki; revision 3 confirms pending actions only for the
channels a push carries, and a poll dropped by a push still confirms and reports, after the feature review)
Reads: docs/sdd/psp.md, docs/roadmap.md, docs/sdd/research/2026-12-10-live-updates/research.md,
docs/sdd/research/2026-12-10-live-updates/analysis/findings/00-summary.md,
docs/sdd/research/2026-12-10-live-updates/analysis/findings/99-verification.md,
docs/sdd/research/2026-12-10-live-updates/analysis/findings/srpc-live-data-mapping.md,
docs/sdd/spikes/live-updates-srpc-tls.md, docs/sdd/threats/live-updates.md,
docs/sdd/design/mobile-app-foundation.md, docs/sdd/design/email-sign-in.md, docs/sdd/threats/email-sign-in.md,
docs/sdd/design/sensors-meters-icons.md, docs/sdd/threats/scenes-groups-schedules.md,
docs/adr/0003-test-strategy-fake-cloud-live-suite-patrol.md, docs/adr/0005-flutter-app-structure-and-rest-client.md,
docs/adr/0007-channel-state-sealed-per-kind.md, docs/adr/0008-fl-chart-as-chart-library.md,
docs/adr/0018-token-requires-schedule-scopes.md, docs/sdd/design/channel-writes.md

## 1. Problem

Ostoja learns about changes only by polling `GET /api/3/channels/states` every 10 s while a screen is visible. A
light switched on the wall, a shutter that finished moving or a new temperature shows up to 10 s late, and the app
spends one request every 10 s whether anything changed or not. The official Supla apps get these changes pushed over
Supla's native client protocol (SRPC). Roadmap M5 brings that to Ostoja, with REST polling kept as the fallback.

## 2. Goals and non-goals

Goals:

- **G1: pushed values.** While the app is in the foreground and this install is registered (G3), the values of
  covered channels (§5.4) arrive over SRPC and show on the list and on channel screens without waiting for a poll.
- **G2: polling stays the fallback.** When SRPC is not registered, not connected or fails, the app polls exactly as
  today. While SRPC is connected and every channel in the list is of a covered kind, the channel list's poll slows
  from 10 s to 60 s.
- **G3: registration at e-mail sign-in.** Each e-mail sign-in registers the install as a new Supla client app, with
  the password the user just typed, so it works whether or not the account accepts new clients at that moment. A
  failure leaves sign-in successful and the app on polling.
- **G4: what the phone keeps.** A per-install client GUID and AuthKey (16 random bytes each, from a CSPRNG), the
  account's e-mail and the SRPC host, in secure storage, never logged. The password is never stored. Sign-out deletes
  them.
- **G5: verified TLS.** The SRPC connection verifies the server certificate against Supla's own CA (`SUPLA.ORG
  CA`, shipped with the app) and nothing else, checks the host name, and never falls back to an unverified
  connection.
- **G6: licence.** The repository becomes GPL-3.0-or-later and the SRPC codec is a close port of Supla's protocol
  structures, with attribution (ADR-0019).

> Superseded by web-build design §11 · 2026-12-14: G3 holds for the Android build; an e-mail sign-in in the web build
> does not register the install (web-build design §5.5).

Non-goals:

- Actions, captions, lists, icons, `possibleActions`, battery level, history, schedules, scenes and groups over SRPC:
  they stay on REST.
- Background or kept-alive sessions, push notifications (M6), widgets (M7).
- SRPC for installs signed in with a pasted token: they keep polling.
- Deleting the client app from the account at sign-out (the ten-scope token cannot).
- Access ID login, autodiscover, iOS.

> Superseded by management-token design §11 · 2026-12-23: the fourteen-scope token cannot delete the client app either;
> a management unlock's token could, but sign-out does not use it (ADR-0024).

## 3. Constraints

- **Protocol.** SRPC over TLS on port 2016 of the account's cloud host (research K1, K6). Frame: `SUPLA` tag,
  version byte, `rr_id`, `call_id`, `data_size` (little-endian u32), data, `SUPLA` trailer; data at most 10240 bytes.
  Register variant D needs protocol 19, value pack B 15, channel pack E 23 (K3, K7).
- **Login.** A token cannot log in over SRPC (K4). Register variant D with e-mail, AuthKey and the account password
  adds a client even when the account's registration window is closed; later logins use e-mail and AuthKey (K5).
- **Account effects.** Each new GUID adds one client app and makes Supla send one "new client app" e-mail; later
  logins update its name, IP and versions; the row stays even when the access ID check fails (K5).
- **Session.** An unregistered connection is dropped after 10 s; a registered one must ping (call 40) within the
  activity timeout given in the register result (K3). A refused register is answered after a 2 s hold.
- **TLS.** Dart supports TLS 1.2 and 1.3; the server allows 1.0–1.3 (K2). The hosted cloud's port-2016 certificate
  is issued by Supla's private CA `SUPLA.ORG CA` and sent without a chain, so Android's system trust store refuses
  it; against that CA it verifies, host name included, over TLS 1.3 (spike live-updates-srpc-tls). The CA
  certificate is self-signed, `CA:TRUE`, valid until 2042-07-31; the official Android app ships it.
- **Data.** SRPC carries no `possibleActions`, history, schedules or icons, and has no confirmed source for a
  thermostat's measured temperature or a light's hue; battery needs protocol 26 and a separate pack (K7). Function
  40's value is a double or two int32 depending on the channel type, not the function (K7).
- **Licence.** Supla's code is GPL-2.0-or-later (K11); the engineer chose to port it and relicense (ADR-0019).
- **Dart.** No method overloading: one class cannot implement two ports with the same method names (CLAUDE.md, the
  reason for `client.scenes`). A `String` cannot be wiped from memory.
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

**Scope** (chosen: values only): values and actions (two action paths; SRPC results mean "dispatched", thermostat
set-temperature looked like a no-op, K8); values and lists (SRPC omits hidden scenes and `possibleActions`).

**Protocol version** (chosen: 23): 26 or later would bring battery (pack 408) and white temperature (25), but adds
packs to decode for data REST already gives; the merge keeps those fields from REST instead (§5.2).

**TLS** (revision 2, chosen: Supla's CA only, with the host name): system CAs (refuses the hosted certificate, spike
live-updates-srpc-tls); system CAs plus Supla's CA (any public CA could then sign for port 2016, for no gain); pin the
server's certificate fingerprint (breaks on every certificate renewal); trust on first use (first connection
unprotected).

**Server** (chosen: the REST cloud host): Supla's autodiscover service (one more external call carrying the e-mail).

**Lifecycle** (chosen: foreground only, polling slowed): no polling while connected; keep the session 120 s in the
background as the official Android app does.

**Sign-out** (chosen: forget identity, client stays in the account): keep the GUID and AuthKey across sign-out.

**E-mail** (chosen: stored in secure storage): ask for it at each start; drop SRPC login.

## 5. Chosen design

Diagrams: components ([source](../diagrams/live-updates/components.puml)),
register at sign-in ([source](../diagrams/live-updates/register-at-sign-in.puml)),
live session ([source](../diagrams/live-updates/live-session.puml)).

![Components](../diagrams/live-updates/components.svg)

![Register at sign-in](../diagrams/live-updates/register-at-sign-in.svg)

![Live session](../diagrams/live-updates/live-session.svg)

ADRs: [ADR-0019](../../adr/0019-gpl-3-licence-and-ported-supla-protocol.md) (licence and port),
[ADR-0021](../../adr/0021-live-values-over-srpc-trusting-supla-ca.md) (supersedes ADR-0020, which superseded
ADR-0018: carries the token and sign-in decisions forward, adds SRPC registration, the second password destination
and live values, and trusts only Supla's CA on port 2016).

### 5.1 Domain

- `LiveIdentity` (`domain/entities/live_identity.dart`): `host` (the SRPC host it was registered on), `email`, `guid`
  and `authKey` (16 bytes each). `toString` shows none of them.
- `LiveEvent` (`domain/entities/live_event.dart`, sealed): `LiveConnected`, `LiveValues(Map<int, ({ChannelState
  state, bool online})>)`, `LiveStopped(Object error, {required bool retry})`.
- Errors (`domain/errors/errors.dart`): `LiveRefused(int code)` for a refused register (bad credentials, AuthKey
  error, client disabled, client limit, access ID disabled or not assigned, inactive, registration disabled) and
  `LiveProtocolError` (bad frame, wrong version, oversized or truncated packet, a server certificate that fails
  verification). Other TLS and socket failures, and
  timeouts, map to the existing `NotReachable`.
- Ports (`domain/repositories/`):
  - `LiveIdentityStore`: `loadIdentity() -> LiveIdentity?`, `saveIdentity(LiveIdentity)`, `clearIdentity()`.
  - `LiveRegistration`: `register(LiveIdentity, String password, String clientName)`; completes on a successful
    register result, throws `LiveRefused`, `LiveProtocolError` or `NotReachable`; closes the connection either way.
  - `LiveChannelSource`: `watch(LiveIdentity, String clientName, Map<int, ChannelFunction>) -> Stream<LiveEvent>`;
    one connection per subscription, closed when the subscription is cancelled; the stream ends after a
    `LiveStopped`.

### 5.2 Use cases

- `RegisterLiveUpdates(CloudAccount account, Uri signInServer, String email, String password)`:
  1. Registers only when the account's host passes the host rule: a `*.supla.org` host when the sign-in server is
     `cloud.supla.org` (the check `SignInWithPassword` already applies to the session), and, for an "Other server",
     exactly the typed server's host. The second half is new and stricter than sign-in, which accepts any account
     cloud for an "Other server": the password must not reach a host the user did not type. Else it returns without
     registering (the app polls).
  2. Creates a `LiveIdentity` with `host` = the account's host, the e-mail, and 16 + 16 bytes from `Random.secure()`.
  3. Calls `LiveRegistration.register` with the client name `Ostoja · <install id>` (`AccessTokenStore.installId()`).
  4. On success saves the identity. If saving fails, the client app and Supla's e-mail exist with no identity kept;
     the error is rethrown and the app polls; the next e-mail sign-in registers again.
  5. On any failure it saves nothing and rethrows.

  `SignInController` calls it right after `SignInWithPassword` succeeds and before it clears its password copy; it
  swallows the failure (sign-in stays successful, nothing is shown, the app polls).
- `WatchLiveValues(CloudAccount, Map<int, ChannelFunction>)`: loads the identity. With none, an empty stream. If the
  identity's `host` differs from the account's host, it clears the identity and returns an empty stream (a stale
  identity is never sent to another host). Otherwise it returns `LiveChannelSource.watch(identity, 'Ostoja ·
  <install id>', functions)`.
- `ApplyLiveValues(List<Channel>, Map<int, ({ChannelState state, bool online})>)`: like `RefreshChannelStates`, for
  each channel of a covered kind with a value it takes the pushed state and online flag, but keeps `batteryLevel` and
  any field §5.4 marks as REST-kept from the channel's current state; other channels stay as they are.
- `SignOut` also calls `clearIdentity()`. It tries all three, in order token, identity, history; one failing never
  stops the others (the history is cleared even when the token or identity fails, as today); afterwards the first
  failure of the token or the identity is rethrown (the history stays best effort), so an identity never outlives a
  sign-out silently.

> Superseded by web-build design §11 · 2026-12-14: `SignInController` calls `RegisterLiveUpdates` only when
> `OstojaApp` has the live factories; the web build has none (web-build design §5.5).
>
> Superseded by management-read-views design §11 · 2026-12-23: `ApplyLiveValues` also keeps `signalStrength`
> (management-read-views design §5.1).

### 5.3 Adapter `SuplaSrpcClient` (`entry/adapters/srpc/`)

Implements `LiveRegistration` and `LiveChannelSource` (their method names differ). Files: `srpc_frame.dart` (frame
encode and an incremental decoder over a byte buffer), `srpc_proto.dart` (ported constants, call ids and struct
layouts used here, with the attribution header of ADR-0019), `srpc_values.dart` (8-byte value decoders),
`supla_srpc_client.dart` (socket and session).

- **Connect.** `SecureSocket.connect(identity.host, 2016, context: supla)` where `supla` is a `SecurityContext(
  withTrustedRoots: false)` that trusts only the asset `apps/mobile/assets/certs/supla_org_ca.crt` (Supla's CA,
  taken from the official Android app, GPL-2.0-or-later, used under ADR-0019); the host name check stays on and there
  is no `onBadCertificate`. `apps/mobile/pubspec.yaml` declares the asset; `main.dart` reads it with `rootBundle`
  and passes the bytes to the client's factory, which builds the context once. If the bytes do not load into the
  context without error (a packaging fault), SRPC is off for the session: `LiveStopped(LiveProtocolError, retry:
  false)`, reusing `LiveProtocolError` rather than adding an error for a fault no user can fix. The port and the
  `SecurityContext` are constructor parameters that only tests override.
- **Register.** Sends `REGISTER_CLIENT_D` at protocol 23 with e-mail, AuthKey, GUID, the client name, software
  version `Ostoja/<app version>` and, for `register`, the password encoded into a byte buffer that is zeroed after
  the write (the password `String` itself stays in memory until garbage collection, as email-sign-in threat E1
  already accepts). Connect, TLS handshake and register result share one 20 s deadline. Result `TRUE` succeeds;
  other codes become `LiveRefused(code)`.
- **Session (`watch`).** After a successful register: emits `LiveConnected`; answers the list pushes with `GET_NEXT`
  until the server has sent them all; keeps each channel's type from the channel pack; decodes channel packs and value
  packs (pack B and its updates) into `LiveValues` for the ids in the given map whose function is covered (§5.4;
  others ignored, so a `LiveValues` never holds uncovered channels), choosing the
  decoder by function and, for function 40, by channel type; sends `PING_SERVER` when nothing was sent for half the
  activity timeout; treats 2 × activity timeout of silence as a dead connection. Call ids the client does not handle
  are skipped.
- **Online flag.** Only the protocol's plain "online" value counts as online; every other value, including "online
  but not available", is offline.
- **Errors.** A bad tag, trailer, size over 10240, unknown version or truncated struct ends the session with
  `LiveProtocolError`; a server certificate that fails verification (other CA, wrong host name, expired) also with
  `LiveProtocolError`, so a replaced CA or an intercepting network does not cause endless reconnects. The client
  tells it apart by a `badCertificateCallback` that records the call and always returns false: a
  `HandshakeException` after that call is a verification failure, any other is `NotReachable`; other socket
  and TLS errors and timeouts with `NotReachable`; a refused register with `LiveRefused`.
  Each ends the stream with `LiveStopped(error, retry: false for LiveRefused and LiveProtocolError, true otherwise)`.
  No error carries frame bytes, the e-mail, the GUID or the AuthKey.

### 5.4 Covered kinds

SRPC values replace REST values only for these kinds and fields; the rules are fixed here, and the confidence column
is the research's (mapping file). Every row is checked against REST by the live comparison test (§5.8) before merge;
a row that disagrees is dropped from the covered list, not adjusted to fit.

| Kind | Functions | Taken from SRPC, rule | Kept from REST | Confidence |
| --- | --- | --- | --- | --- |
| `SwitchState` | 130, 140, 300 | `on` = relay byte 0 ≠ 0 | `batteryLevel` | high |
| `ShutterState` | 110 (roller shutter), 950 (roller garage door) | `shutPercent` = position when 0–100, else unchanged | `batteryLevel`, `tiltPercent`, `notCalibrated` | medium (open/closed sense) |
| `ClimateState` | 40, 42, 45 | temperature and humidity by channel type; "no reading" values (-273, -1) become null | `batteryLevel` | high |
| `LightState` | 180 (dimmer) | `on` = onOff byte ≠ 0; `brightness` = brightness byte (0–100) | `batteryLevel`, `whiteTemperature`, `hue`, `colorBrightness` | medium (`on`) |

> Superseded by management-read-views design §11 · 2026-12-23: every covered kind also keeps `signalStrength` from REST
> (management-read-views design §5.1).

Everything else is not covered and keeps REST values: pump and heat-or-cold-source switches (960, 970: REST may
leave `on` unknown, SRPC cannot), thermostats, colour and white-temperature lights, facade blinds and other covers,
gates, garage doors, locks, valves, binary and scalar sensors, tanks, meters and impulse counters. A list whose
channels are all covered polls every 60 s; one uncovered channel anywhere in the list keeps it at 10 s.
The live test (§5.8) compares each covered channel's SRPC state with its REST state, so a wrong mapping shows there
before the list grows in later work.

### 5.5 Flutter: `LiveController` and polling

- `PollController` gains `slow` (default false): when true, `interval` is 60 s (the 3-error back-off still applies
  on top). Setting it to false refreshes at once.
- `LiveController` (`entry/flutter/live_controller.dart`): one per signed-in session, created by `OstojaApp` next to
  the `ChannelListController` and disposed with it. It listens to the list controller and to the app lifecycle
  (`AppLifecycleListener`, like `PollController`).
  - **Start.** On the list's first successful load, and on resume, it subscribes to `WatchLiveValues(account,
    functions)` with the functions of `list.channels`. When a later load changes the set of channel ids or functions,
    it cancels and resubscribes.
  - **Values.** On `LiveValues` it calls `list.applyLive(values)`. When no channel's state or online flag would
    change, `applyLive` does nothing. Otherwise it runs `ApplyLiveValues` on the current channels, replaces
    `_channels` (so a poll that started before it does not overwrite the list, as after a reload, and the next poll
    refreshes again; revision 3: a poll dropped because a push replaced the list still passes its fetched channels to
    `tracker.onRefresh` with its own `startedAt`, and still handles its error as any failed poll, so the refresh after
    an action's 202 still confirms or reports, and `Unauthorized` still signs out; a poll dropped by a reload is
    unchanged), and calls `tracker.onRefresh(pushed, startedAt: ++_generation)`, where `pushed` holds the channels
    whose ids are in `values` (revision 3; revision 2 passed the whole list, so the pre-action REST state of every
    other channel counted as fresh). Every channel in `values` counts, changed or not: a pushed value is real cloud
    data, like a poll, so an unchanged channel in the same pack (for example the first value pack after a reconnect)
    can still confirm its own pending action. A pack in which no channel changed is ignored as above, so it confirms
    nothing; that action waits for its own change or the next poll. It does not touch the banner. The channel screens
    read their channel from the list and share `list.poll`, so they update and slow with it.
  - **Cadence.** On `LiveConnected` it sets `list.poll.slow` to true when every channel in `list.channels` is of a
    covered kind, and re-evaluates after each load. On `LiveStopped`, on pause and on dispose it sets it to false.
  - **Reconnect.** After `LiveStopped(retry: true)` it resubscribes after 2 s, doubling to at most 60 s, reset by a
    `LiveConnected`. After `retry: false` it stays off until the app process starts again (resume does not retry).
    On pause it cancels the subscription and any pending reconnect timer.
- The Groups, Scenes and Schedules tabs and the history screen are unchanged.

> Superseded by web-build design §11 · 2026-12-14: `OstojaApp` creates the `LiveController` only when it has the live
> factories; the web build creates none and polls (web-build design §5.5).

### 5.6 Storage

A new adapter `SecureLiveIdentityStore` (`entry/adapters/secure_live_identity_store.dart`) implements
`LiveIdentityStore` on `flutter_secure_storage`, under the keys `ostoja.live.host`, `ostoja.live.email`,
`ostoja.live.guid` and `ostoja.live.authKey` (base64), written and deleted together. `allowBackup="false"` keeps them
off backups.

### 5.7 Sign-in screen

The line above the button changes from "Your e-mail and password will be sent to `<host>`." to "Your e-mail and
password will be sent to `<host>`. For live updates, your password is also sent once to your account's Supla server."
It is hidden under the same conditions as today. Goldens of the sign-in screen are regenerated.

### 5.8 Fake cloud and live suite

- **Fake cloud.** `packages/supla_fake_cloud` gains an SRPC server (`lib/src/srpc_server.dart`) on a
  `SecureServerSocket` bound to 127.0.0.1, started by `start(srpc: true)`, with a test CA and a `localhost`
  certificate it signs, generated by `openssl` into a temporary directory during test setup (never committed); tests
  give the client a context trusting only that test CA, as the app trusts only Supla's. It has its own encoder and
  decoder for the messages it handles: register D (answers from the configured e-mail, password and known GUIDs; a
  new GUID needs the password or an open registration flag), `GET_NEXT`, ping; and it sends the channel pack and value
  packs built from the fixture state the REST routes serve. Controls under `/_control/srpc/`: `value` (push a value
  change for a channel), `drop` (close all SRPC connections), `refuse` with `{code}` (next register result),
  `registration` with `{open}`; `GET /_control/srpc/clients` lists registered client names. `bin/serve.dart` prints
  an `srpc:` line with the port.
- **Live suite.** One opt-in test, run only with `OSTOJA_LIVE_EMAIL` and `OSTOJA_LIVE_PASSWORD` set: on its first run
  it registers a `LiveIdentity` with the password and saves it to `~/.config/ostoja-live-srpc.json` (mode 600); later
  runs reuse it without the password. It connects, receives the channel and value packs, and for each covered channel
  compares the SRPC state with the REST state from `channels/states` (fields of §5.4 that SRPC supplies). It sends no
  action and no `SET_VALUE`.

### 5.9 Licence and docs

Per ADR-0019: `LICENSE` becomes the GPL-3.0 text; `README.md`'s licence section says GPL-3.0-or-later and credits
Supla (AC SOFTWARE SP. Z O.O.) for the ported protocol definitions and for the bundled CA certificate
`assets/certs/supla_org_ca.crt` (from `supla-android`, GPL-2.0-or-later; a PEM file holds a comment line before the
certificate naming that source); `srpc_proto.dart` carries a header naming
`supla-core` `supla-common/proto.h` as its source, its GPL-2.0-or-later grant, and its use under GPL-3.0-or-later.
The plan checks that every dependency's licence is compatible with GPL-3.0. `CLAUDE.md` and `docs/roadmap.md` (M5,
the GPL open question answered) are updated.

## 6. Architecture

Approach B (clean architecture, ADR-0005), unchanged:

| Element | Layer | Directory |
| --- | --- | --- |
| `LiveIdentity`, `LiveEvent` | domain entities | `domain/entities/` |
| `LiveRefused`, `LiveProtocolError` | domain errors | `domain/errors/` |
| `LiveIdentityStore`, `LiveRegistration`, `LiveChannelSource` | domain ports | `domain/repositories/` |
| `RegisterLiveUpdates`, `WatchLiveValues`, `ApplyLiveValues`; `SignOut` (changed) | use cases | `use_cases/` |
| `SuplaSrpcClient`, `srpc_frame`, `srpc_proto`, `srpc_values` | adapter | `entry/adapters/srpc/` |
| `SecureLiveIdentityStore` | adapter | `entry/adapters/` |
| `LiveController`; `PollController` (`slow`), `ChannelListController.applyLive`, `SignInController`, sign-in screen (changed) | Flutter | `entry/flutter/` |
| Wiring | config | `entry/config/app.dart`, `main.dart` |

`architecture_test.dart` gains a rule: `domain/` and `use_cases/` may not import `dart:io` (today it forbids Flutter,
`package:http` and `entry/`). `Random.secure()` is `dart:math`.

## 7. Security-relevant surface

- **New network interface.** A TLS connection from the phone to the account's cloud host on port 2016, opened only
  in the foreground and only for registered installs, verified against Supla's CA only and the host name (G5); a
  certificate from any other CA, public ones included, is refused. Input from
  it is untrusted binary: every frame is bounded (10240 bytes) and length-checked before a struct is read; a bad frame
  ends the session.
- **Trust boundaries.** phone ↔ Supla Cloud over HTTPS (unchanged) and phone ↔ the cloud's SRPC server over TLS
  (new).
- **Secrets.**
  - **AuthKey and GUID.** With the e-mail they log in as this client app and read every channel value of the
    account (the protocol also lets a client send actions, which this app never does) until the client is disabled
    in the web UI. Secure storage, never logged, deleted at sign-out, off backups.
  - **The password.** Sent a second time per e-mail sign-in, to the account's cloud host on port 2016, only when that
    host passes the sign-in host rule (§5.2), inside verified TLS. Never stored; its encoded bytes are zeroed after
    sending, the `String` is left to garbage collection.
  - **The e-mail.** Personal data, now stored in secure storage for registered installs, with the SRPC host.
- **Account changes.** One client app per e-mail sign-in and one Supla e-mail each; sign-out does not remove the
  client app (the user can, in the web UI).
- **Licence.** The repository's licence changes (ADR-0019).
- **PSP.** §3 (data) is still unfilled; this feature adds the e-mail (personal, confidential) and the AuthKey
  (secret) to the data the app stores. No change to the PSP §2 context (tier L1).

## 8. Testing approach

| Level | What | Where |
| --- | --- | --- |
| Unit | Frame encoder and decoder: hand-made byte fixtures (sizes from `proto.h`), split and merged chunks, bad tag, bad trailer, oversized and truncated frames; value decoders per covered function (function 40 for both channel types), online flag values | `apps/mobile/test/unit/adapters/srpc/` |
| Unit | `RegisterLiveUpdates` (host rule, CSPRNG bytes, save only on success, save failure, client name); `WatchLiveValues` (no identity, host mismatch clears); `ApplyLiveValues` (REST-kept fields survive); `ChannelListController.applyLive` (a push confirms pending only on the channels it carries: a pending `Open` on a gate or `Shut` on a shutter not in the push stays pending; a poll dropped by a push still confirms from its channels and still reports `Unauthorized` and other errors); `SignOut` (clears identity, failure rethrown); `LiveController` (start after first load, resubscribe on changed functions, back-off, stop on refusal, pause cancels the timer, `slow` rule) with `fake_async`; `PollController` `slow`; architecture rule | `test/unit/` |
| Integration | `SuplaSrpcClient` against the fake SRPC server over TLS: register with password, register refused, login, value pushes after `/_control/srpc/value`, drop and reconnect, ping, unknown call ids skipped, 20 s deadline; refused, each asserting `LiveStopped(LiveProtocolError, retry: false)`: a certificate signed by a second test CA, a host-name mismatch; a unit test that the production factory builds its context with `withTrustedRoots: false` (through a seam taking the constructor) | `test/integration/` (`test()`) |
| Fake cloud | SRPC server encoding independent of the app; register rules; controls | `packages/supla_fake_cloud/test/` |
| Widget | Sign-in still succeeds when registration fails; the new sign-in line; list shows a pushed value | `test/widget/`, goldens |
| Live | Opt-in SRPC test comparing SRPC and REST states (§5.8) | `just live` |
| Device | Before merge: on the emulator against the real cloud, e-mail sign-in, then change a covered channel's value outside the app (wall switch or web UI) and see it within 2 s; result in the PR. Patrol (`just ux`) stays on the fake over REST, where SRPC does not connect (untrusted test certificate) | manual, PR |

`just check` needs `openssl` on the CI runner for the test certificate.

## 9. Open questions

Open questions: none. Revision 1's question (does the hosted certificate pass system verification?) was answered by
spike live-updates-srpc-tls: no; it chains to Supla's CA, which revision 2 trusts instead.

## 10. Behaviour changes and consequences

- **Licence.** Was Apache-2.0; now GPL-3.0-or-later (ADR-0019). Relied on by anyone reusing Ostoja's code;
  consequence: derived works must be GPL-3.0-compatible.
- **E-mail sign-in registers a client app.** Before: it created only a PAT. Now: it also registers `Ostoja · <install
  id>` as a Supla client app, and Supla sends the user one "new client app" e-mail per sign-in. Relied on by the
  sign-in flow and the user's client app list; consequence: sign-in can take up to 20 s longer when port 2016 is slow;
  a failure does not fail sign-in; client apps from earlier sign-ins accumulate in the account (unlike PATs, which
  email-sign-in G4 cleans up) until the user removes them in the web UI.
- **Password destination.** Before: sent once, to the server shown on screen. Now: also once to the account's cloud
  host on port 2016, and the screen says so (§5.7). Relied on by email-sign-in §5.5, §7, threat E2 and ADR-0018;
  consequence: those are superseded (§11, ADR-0021).
- **What the phone keeps.** Before: only the PAT (never the e-mail). Now: also the e-mail, SRPC host, GUID and AuthKey
  while registered. Relied on by email-sign-in G3 and §7; consequence: superseded (§11).
- **Polling cadence.** Before: 10 s while visible. Now: 60 s for the channel list and channel screens while SRPC is
  connected and every listed channel is covered. Relied on by `PollController` tests and the request-budget estimate;
  consequence: fewer REST requests; tests gain the `slow` case.
- **Freshness.** Before: values up to 10 s old. Now: covered values arrive as the cloud pushes them.
- **Sign-out.** Before: cleared token and history. Now: also the live identity, and a failure to clear it is
  reported like a token failure; the client app stays in the account.
- **"Other server" accounts.** With a typed sign-in server, an account whose cloud host differs from the typed host
  never registers for SRPC (the stricter host rule, §5.2) and keeps polling.
- **Disabled client.** A client app deleted or disabled in the web UI makes every later login fail with `LiveRefused`;
  SRPC stays off on every start until the user signs out and signs in with e-mail again.
- **Network.** The app now also opens TCP 2016 to the cloud host in the foreground. A network that blocks it leaves
  the app polling, after the reconnect back-off.
- **Live suite.** Gains an opt-in SRPC test that keeps `~/.config/ostoja-live-srpc.json`; its first run registers a
  client app on the test account (one e-mail).
- **Fake cloud and CI.** The fake gains an SRPC server; `just check` needs `openssl`.
- **Pending confirmation (revision 3).** Before (revision 2): a push confirmed "pending" on any channel, because the
  whole list went to `tracker.onRefresh`. A channel whose pending rule confirms on any refresh (`Reveal`, `Shut`,
  `Stop`, tilt-only `ShutPartially`, `OpenClose`, and `Open`/`Close` on a non-valve) lost "pending" after an unrelated
  push, with no fresh data about it. A poll dropped because a push replaced the list also skipped the tracker and
  swallowed its error. Now: a push confirms only the channels it carries, and a dropped poll still confirms from its
  fetched channels and still reports its error. So the refresh that follows an action's 202 (mobile-app-foundation
  §5.3 Act) still confirms within the 30 s `PendingTracker` timeout (§5.3 Pending) even when a push lands during it,
  and a revoked token still signs out at once. Relied on by `PendingTracker`, the "Not confirmed by the device"
  message, loss-of-access cleanup and channel-writes §5.4 (a dropped poll left the tracker alone; §11); consequence:
  "pending" clears only on real data for that channel, from a push or a poll.
- **App contents.** The app ships Supla's CA certificate as an asset (revision 2).
- **SRPC trust (revision 2).** Before (revision 1, ADR-0020): verified against Android's trusted CAs and the host
  name. Now (ADR-0021): verified against `SUPLA.ORG CA` only, system roots not loaded, host name still checked.
  Relied on by threats S1 and ADR-0020. Consequences: a certificate from any public CA is refused on port 2016; an
  "Other server" account whose host passes the exact-host rule still attempts registration, but a server certificate
  not signed by Supla's CA fails the handshake, so it never gets SRPC and keeps polling (the password is not sent:
  TLS fails first); if Supla replaces its CA, SRPC is off (`retry: false`, polling) until an app update ships the new
  one. The same stop follows an expired certificate or a network that intercepts TLS (captive portal, corporate
  proxy): one such connection turns SRPC off until the app process restarts, even on a clean network later.

## 11. Effect on existing specs

| Artifact | Section | Statement | Kind | What holds now |
| --- | --- | --- | --- | --- |
| docs/sdd/design/channel-writes.md | 5.4 List controller | "otherwise it drops the result and leaves the tracker alone. … A dropped poll result changes nothing else: no banner change, no notify." | contradiction | A poll dropped because `applyLive` replaced the list still does not overwrite `_channels`, but it passes its fetched channels to `tracker.onRefresh` with its own `startedAt` and handles its error as any failed poll (live-updates §5.5, revision 3). A poll dropped by a `reload()` stays as channel-writes says. |
| docs/sdd/design/mobile-app-foundation.md | 2 Goals and non-goals | "Non-goals (each is a later roadmap milestone): iOS build; native SRPC protocol and live push updates; …" | stale | live-updates adds SRPC live values for e-mail sign-ins (ADR-0021). |
| docs/sdd/design/mobile-app-foundation.md | 3 Constraints | "Supla Cloud REST API only, pinned to version 3 (`/api/3/...`, …). No WebSocket/SSE exists (K5)." | stale | REST v3, plus SRPC over TLS on port 2016 for live values (live-updates, ADR-0021). |
| docs/sdd/design/mobile-app-foundation.md | 3 Constraints | "Licence: the repository is Apache-2.0; the Supla repositories are GPL-2.0 (K17). M1 copies no Supla code; it uses the public REST interface only." | stale | The repository is GPL-3.0-or-later; live-updates ports Supla's protocol definitions and also uses SRPC (ADR-0019). |
| docs/sdd/design/mobile-app-foundation.md | 5.2 Ports and domain types | "AccessTokenStore    load() -> CloudAccount?;  save(CloudAccount);  clear()" | stale | Also `LiveIdentityStore`, `LiveRegistration` and `LiveChannelSource` (live-updates §5.1). |
| docs/sdd/design/mobile-app-foundation.md | 5.3 Flows | "A `PollController` runs it every 10 s while the app is in the foreground" | stale | Every 10 s, or 60 s while SRPC is connected and every listed channel is covered (live-updates §5.5). |
| docs/sdd/design/mobile-app-foundation.md | 5.4 Fake Supla Cloud | "A Dart `HttpServer` bound to `127.0.0.1` only (never `0.0.0.0`)." | stale | Also an SRPC `SecureServerSocket` on 127.0.0.1 (live-updates §5.8). |
| docs/sdd/design/mobile-app-foundation.md | 6 Architecture | "`ChannelRepository`, `CloudAccountVerifier`, `AccessTokenStore`"; "`DecodeCloudAccount`, `SaveAccessToken`, `SignOut`, …"; "`SuplaCloudRestClient` (implements `ChannelRepository`, `CloudAccountVerifier`), `SecureAccessTokenStore` (implements `AccessTokenStore`)" | stale | Also the live-updates ports, use cases and adapters `SuplaSrpcClient` and `SecureLiveIdentityStore` (live-updates §6). |
| docs/sdd/design/mobile-app-foundation.md | 7 Security-relevant surface | "**Inputs:** …REST responses from the cloud", "**Trust boundaries:** phone ↔ Supla Cloud over HTTPS …", "**Secrets:** the PAT …" | stale | Also SRPC frames as input, the TLS boundary to port 2016 (verified against Supla's CA only, a custom trust anchor unlike the HTTPS boundary), and the AuthKey, GUID and e-mail as stored secrets (live-updates §7). |
| docs/sdd/design/email-sign-in.md | 2 Goals and non-goals | "**G3: what the phone keeps.** Neither the password nor the e-mail is stored or logged. The phone keeps only a token …" | contradiction | The password is never stored; the phone also keeps the e-mail, SRPC host, GUID and AuthKey while registered (live-updates G4). |
| docs/sdd/design/email-sign-in.md | 2 Goals and non-goals | "**Other routes:** OAuth (authorization code or a public client) and SRPC, both left for later (research K5–K8)." | stale | E-mail sign-in also registers the install over SRPC (live-updates G3). |
| docs/sdd/design/email-sign-in.md | 5.5 Sign-in screen and controller | "above the button the screen states "Your e-mail and password will be sent to `<host>`."" | contradiction | The line also says the password is sent once to the account's Supla server (live-updates §5.7). |
| docs/sdd/design/email-sign-in.md | 5.5 Sign-in screen and controller | "The e-mail is not stored or pre-filled at the next sign-in." | contradiction | The e-mail is stored for SRPC login when registration succeeds; it is still not pre-filled. |
| docs/sdd/design/email-sign-in.md | 7 Security-relevant surface | "It is sent only in the body of one POST to the host shown on screen, and never stored, …" | contradiction | Also sent once in `REGISTER_CLIENT_D` to the account's cloud host on port 2016 when it passes the host rule; never stored (live-updates §7). |
| docs/sdd/design/email-sign-in.md | 7 Security-relevant surface | "**The e-mail.** Personal data, held like the password and never stored." | contradiction | Stored in secure storage for registered installs, deleted at sign-out (live-updates §7). |
| docs/sdd/design/email-sign-in.md | 7 Security-relevant surface | "it keeps only the four-scope PAT" | contradiction | It keeps the PAT and, when registered, the live identity (live-updates G4). |
| docs/sdd/threats/email-sign-in.md | (E2) | ""Your e-mail and password will be sent to `<host>`" is shown before sending." | stale | The line also names the account's Supla server as a destination of the password; that destination must pass the sign-in host rule (live-updates §5.2, §5.7). |
| docs/sdd/design/sensors-meters-icons.md | 3 Constraints | "Supla Cloud REST API v3 only (ADR-0002)." and "Polling stays at 10 s" | stale | REST v3 plus SRPC live values; polling 10 s or 60 s (live-updates). |
| docs/sdd/threats/scenes-groups-schedules.md | Threat discussion | "There is no new trust boundary. The app still talks only to the account's cloud over HTTPS." | stale | live-updates adds TLS to the account's cloud on port 2016. |
| docs/sdd/threats/live-updates.md | (S1) | "TLS is verified against Android's trusted CAs and the host name, never unverified (G5)" | contradiction | Verified against `SUPLA.ORG CA` only, system roots not loaded, host name checked (G5 revision 2, ADR-0021). Public CAs can no longer sign for port 2016; trust now rests on Supla's CA key, and a CA change turns SRPC off until an app update. S1 is revised and approved again after this design. |
| docs/adr/0003-test-strategy-fake-cloud-live-suite-patrol.md | Decision | "`packages/supla_fake_cloud`, a Dart HTTP server replaying sanitised fixtures recorded from the real cloud" | stale | The fake also serves SRPC (live-updates §5.8) (ADR, not annotated). |
| docs/adr/0008-fl-chart-as-chart-library.md | Context | "The repository is Apache-2.0 and the app has few dependencies." | stale | The repository is GPL-3.0-or-later (ADR-0019) (ADR, not annotated). |

ADR-0018's decisions on e-mail sign-in and polling changed with ADR-0020 (revision 1); revision 2 changes ADR-0020's
trust decision, so ADR-0021 supersedes ADR-0020 (§5).

## 12. Assumptions

- The engineer holds the rights to relicense every file in the repository.
- The cloud host in the PAT also serves SRPC on port 2016: the spike's TLS handshakes reached it and its certificate
  names that host; registration there is not yet tried.
- Supla keeps signing port-2016 certificates with `SUPLA.ORG CA` (valid until 2042); a new CA would need an app
  update, and SRPC stays off (polling) until then.
- Register variant D with the account password succeeds when the registration window is closed and assigns an
  access ID (research K5, code reading).
- After registration the server pushes value changes for all the account's channels with no requests beyond
  `GET_NEXT` and ping (research K3, medium confidence on `GET_NEXT`).
- The value layouts of the covered functions (§5.4) match `proto.h` at protocol 23 and the REST states; the live test
  checks this.
