# Plan — live-updates

Status: approved
Approved-by: Łukasz Sawicki · 2026-12-10
Reads: docs/sdd/design/live-updates.md, docs/sdd/threats/live-updates.md,
docs/sdd/spikes/live-updates-srpc-tls.md, docs/adr/0019-gpl-3-licence-and-ported-supla-protocol.md,
docs/adr/0021-live-values-over-srpc-trusting-supla-ca.md, docs/adr/0005-flutter-app-structure-and-rest-client.md,
docs/adr/0011-golden-tests-with-alchemist.md, docs/sdd/research/2026-12-10-live-updates/research.md,
docs/sdd/pipeline-review.md

## Summary

This plan builds live updates over SRPC (roadmap M5, design revision 2). Each e-mail sign-in registers the install
as a Supla client app over TLS on port 2016, trusting only Supla's CA. After that, while the app is in the
foreground, the values of covered channels (switches, roller shutters, climate sensors, dimmers; design §5.4) are
pushed and shown at once. The channel list polls every 60 s while every channel is covered, otherwise every 10 s as
today. The repository becomes GPL-3.0-or-later, and the SRPC codec is a close port of Supla's `proto.h`. The threat
model accepts S1 (revision 2), S2, S3, S6 and S7, and changes nothing in the design.

**Local checks** come from `docs/sdd/pipeline-review.md` §2. Every task runs `just check` before its commit: format,
`flutter analyze`, `just lint-ci`, the unit, widget, integration, golden and fake-cloud tests, and
`architecture_test.dart`. Beyond that:

- T17 runs `just live` with `OSTOJA_LIVE_EMAIL` and `OSTOJA_LIVE_PASSWORD`; its first run registers one client app
  on the test account, so Supla sends one e-mail;
- T18 runs `just ux`, and the engineer does the manual device check on the real account (design §8 Device row);
- gitleaks runs on every commit.

**Order:**

1. Licence first, because ported code must not land under Apache-2.0.
2. Then domain, use cases, the store, the codec and the fake's SRPC server.
3. Then the client against the fake.
4. Then polling and the list, `LiveController`, sign-in, wiring, the live test, the device check and docs.

**Sources for byte layouts:**

- `/home/lsawicki/Projects/CDV/supla/supla-core/supla-common/proto.h`, read-only, outside the repository;
- the research files `srpc-wire-core.md`, `srpc-login-registration.md`, `srpc-live-data-protocol.md` and
  `srpc-live-data-mapping.md`, in `docs/sdd/research/2026-12-10-live-updates/analysis/findings/`.

Sizes and offsets in tests come from `proto.h` by hand, never from the code under test.

**Conventions for every task:**

- **Fakes, not sockets, in widget tests.** Widget tests and goldens use in-memory fakes (a fake `LiveChannelSource`
  and `LiveIdentityStore`) with made-up captions and ids. Tests that open sockets (the fake SRPC server) use
  `test()`, not `testWidgets()`.
- **Codec independence (option B).** The fake cloud's SRPC encoder and decoder are written separately from the
  app's and never import `apps/mobile`. The app never imports the fake's codec.
- **Test certificates.** A test CA and a `localhost` certificate are made by `openssl` in a temporary directory at
  test setup, and nothing generated is committed. The only certificate committed is Supla's CA (T15).
- **Secrets in logs and errors.** No error, log, `toString` or test output carries:
  - the e-mail, password, GUID or AuthKey;
  - frame bytes;
  - the real host, captions or ids.
- **Safety.** No test sends an action or `SET_VALUE` over SRPC. The live test only reads.
- **Goldens.** A task that changes how a widget with a golden looks runs `just goldens` and commits the images
  (ADR-0011).
- **Commits** follow CLAUDE.md: the subject starts with `NO_TICKET` and has at most 72 characters, and
  `git commit` runs in its own shell call.

## Tasks

- [x] **T1: Relicense the repository to GPL-3.0-or-later**
  - Traces: design G6, §5.9 Licence and docs; ADR-0019
  - Files:
    - `LICENSE` (replaced by the GPL-3.0 text from gnu.org);
    - `README.md` (licence section);
    - `apps/mobile/pubspec.yaml` and `packages/supla_fake_cloud/pubspec.yaml` (a `license` comment only if one
      exists);
    - new: `apps/mobile/test/unit/licence_test.dart`.
  - Test first: `licence_test.dart` reads the repository's `LICENSE` and expects "GNU GENERAL PUBLIC LICENSE" and
    "Version 3, 29 June 2007". It also reads `README.md` and expects "GPL-3.0-or-later" and the credit "AC SOFTWARE
    SP. Z O.O.".
  - Steps:
    1. Write the test and see it fail.
    2. Replace `LICENSE` with the GPL-3.0 text.
    3. Write the README licence section: GPL-3.0-or-later; credit Supla (AC SOFTWARE SP. Z O.O.) for the ported
       protocol definitions (`supla-core`, GPL-2.0-or-later) and for `assets/certs/supla_org_ca.crt`, which comes
       from `supla-android`.
    4. List the direct and transitive dependencies' licences (`flutter pub deps --style=list` and each package's
       LICENSE in the pub cache), and add one README line: "All dependencies are under licences compatible with
       GPL-3.0". If one is not, stop and report it to the engineer.
  - Done when: the test passes, `just check` is green, and the README names the CA certificate's source.

- [x] **T2: Domain: live identity, events, errors, ports, coverage, `dart:io` rule**
  - Traces: design §5.1 Domain, §5.4 Covered kinds (the kind and function list), §6 Architecture (domain rows and the
    `dart:io` rule)
  - Files:
    - new: `apps/mobile/lib/domain/entities/live_identity.dart`, `live_event.dart`, `live_coverage.dart`
      (`bool isLiveCovered(ChannelFunction)`: 130, 140, 300, 110, 950, 40, 42, 45, 180);
    - new: `apps/mobile/lib/domain/repositories/live_identity_store.dart`, `live_registration.dart`,
      `live_channel_source.dart`;
    - change: `apps/mobile/lib/domain/errors/errors.dart` (`LiveRefused(int code)` and `LiveProtocolError`, both
      `DomainError`s; `DomainError` is sealed);
    - change: the exhaustive `_handle` switches in `entry/flutter/channels/channel_list_controller.dart`,
      `groups/group_list_controller.dart`, `scenes/scene_list_controller.dart`,
      `cloud_schedules/cloud_schedule_list_controller.dart` and `history/history_controller.dart`: the two new
      errors join the `ActionRejected() || Conflict()` case (they never reach these controllers; no behaviour
      change);
    - change: `apps/mobile/test/unit/architecture_test.dart`;
    - tests: new `apps/mobile/test/unit/domain/live_identity_test.dart` and `live_coverage_test.dart`.
  - Test first:
    - `LiveIdentity.toString()` contains none of host, e-mail, the GUID or the AuthKey (as hex or base64);
    - constructing it with a GUID or AuthKey that is not 16 bytes throws `ArgumentError`;
    - `isLiveCovered` is true for exactly the nine functions, and false for 960, 970, 420, 190, 900 and 20;
    - the architecture test fails on a fixture import of `dart:io` in `domain/` or `use_cases/`.
  - Steps:
    1. Entities: `LiveIdentity` (16-byte `Uint8List`s, copied in), sealed `LiveEvent` (`LiveConnected`,
       `LiveValues(Map<int, ({ChannelState state, bool online})>)`, `LiveStopped(Object error, {required bool
       retry})`).
    2. Errors, with `toString` texts that hold no data.
    3. The three ports, with the signatures of §5.1.
    4. `isLiveCovered`.
    5. Add the new errors to the five switches.
    6. Extend the architecture rule.
  - Done when: the tests pass, `flutter analyze` is clean and `just check` is green.

- [x] **T3: `ApplyLiveValues`**
  - Traces: design §5.2 Use cases (`ApplyLiveValues`), §5.4 Covered kinds (REST-kept fields)
  - Files: new `apps/mobile/lib/use_cases/apply_live_values.dart`; new
    `apps/mobile/test/unit/use_cases/apply_live_values_test.dart`.
  - Test first:
    - a `SwitchState` channel takes the pushed `on` and online flag but keeps its `batteryLevel`;
    - a `ShutterState` keeps `tiltPercent`, `notCalibrated` and the battery; a pushed `ShutterState` whose
      `shutPercent` is null (the decoder's "position out of range", T8) keeps the current `shutPercent` but still
      takes the online flag;
    - a `LightState` (180) keeps `whiteTemperature`, `hue`, `colorBrightness` and the battery, and takes `on` and
      `brightness`;
    - a `ClimateState` takes temperature and humidity (null stays null);
    - an uncovered channel (thermostat 420) given a value is returned unchanged;
    - a channel with no pushed value is unchanged;
    - the list order and the other fields (caption, location, `possibleActions`, `userIconId`) are kept.
  - Steps:
    1. Implement it, following `RefreshChannelStates`' merge shape (`use_cases/refresh_channel_states.dart`).
    2. Copy each REST-kept field from the current state when building the new one.
  - Done when: the tests pass.

- [x] **T4: `RegisterLiveUpdates` and `WatchLiveValues`**
  - Traces: design §5.2 Use cases; G3, G4; threats S3, S4, S5
  - Files:
    - new: `apps/mobile/lib/use_cases/register_live_updates.dart` and `watch_live_values.dart`;
    - change: `apps/mobile/lib/use_cases/decode_cloud_account.dart` (new `bool isSuplaOrgHost(String host)` next to
      `sameCloud`) and `apps/mobile/lib/use_cases/sign_in_with_password.dart` (its inline check calls it;
      behaviour unchanged, its tests untouched and green);
    - tests: new `apps/mobile/test/unit/use_cases/register_live_updates_test.dart`, `watch_live_values_test.dart`
      and `fake_live.dart` (fake `LiveRegistration`, `LiveChannelSource` and `LiveIdentityStore`).
  - Test first:
    - **Host rule.** The default server (`https://cloud.supla.org`) with account host `svrX.supla.org` registers.
      With account host `evil.example`, nothing is called and nothing is saved. An "Other server" `https://my.host`
      with account host `my.host` registers; with `other.host` it does not.
    - **Identity.** The identity has the account's host and the e-mail. Its GUID and AuthKey are 16 bytes each and
      differ between two calls; an injectable `Random` (default `Random.secure()`) makes this checkable.
    - **Client name.** It is `Ostoja · <installId>`.
    - **Saving.** The identity is saved only after `register` completes. A `LiveRefused` from `register` saves
      nothing and is rethrown. A failing save is rethrown after a successful register.
    - **`WatchLiveValues`.**
      - With no identity: an empty stream, and the source is not called.
      - With an identity whose host differs from the account's: `clearIdentity` is called and the stream is empty.
      - Otherwise: the source's stream, with the client name and the functions passed through.
  - Steps:
    1. Extract `isSuplaOrgHost` from `SignInWithPassword.call` (lines 25-30) and use it in both places.
    2. Implement both use cases.
    3. Write the fakes.
  - Done when: the tests pass, and `sign_in_with_password_test.dart` passes unchanged.

- [x] **T5: `SignOut` clears the live identity**
  - Traces: design §5.2 Use cases (`SignOut`); G4; threats S2, S4
  - Files: `apps/mobile/lib/use_cases/sign_out.dart`, `apps/mobile/lib/entry/config/app.dart` (constructor call
    only, with the store passed in from T15; until then a no-op `LiveIdentityStore` in `app.dart`), and
    `apps/mobile/test/unit/use_cases/sign_out_test.dart`.
  - Test first:
    - the order is token, identity, history;
    - when the token clear fails, the identity and history are still cleared and the token error is rethrown;
    - when the identity clear fails, history is still cleared and the identity error is rethrown;
    - when both fail, the token error is rethrown;
    - a failing history clear is swallowed.
  - Steps:
    1. Add the `LiveIdentityStore` parameter.
    2. Implement the order and rethrow rule.
    3. Update the callers.
  - Done when: the tests pass and `just check` is green.

- [x] **T6: `SecureLiveIdentityStore`**
  - Traces: design §5.6 Storage; G4; threat S2
  - Files: new `apps/mobile/lib/entry/adapters/secure_live_identity_store.dart`; new
    `apps/mobile/test/unit/entry/secure_live_identity_store_test.dart`.
  - Test first, against an in-memory `FlutterSecureStorage` mock, as in `secure_access_token_store_test.dart`:
    - save then load round-trips;
    - the keys are exactly `ostoja.live.host`, `ostoja.live.email`, `ostoja.live.guid` and
      `ostoja.live.authKey`, with the GUID and AuthKey in base64;
    - clear deletes all four;
    - load returns null when any key is missing, or when a GUID or AuthKey does not decode to 16 bytes;
    - `ostoja.installId` and the token keys are untouched.
  - Steps: implement it, writing and deleting the four keys together.
  - Done when: the tests pass.

- [x] **T7: SRPC protocol constants and frame codec**
  - Traces: design §5.3 Adapter (`srpc_frame.dart`, `srpc_proto.dart`, Errors: frame rules), §3 Constraints
    (Protocol), §8 first Unit row; G6; threat S1
  - Files:
    - new: `apps/mobile/lib/entry/adapters/srpc/srpc_proto.dart` and `srpc_frame.dart`;
    - tests: new `apps/mobile/test/unit/adapters/srpc/srpc_frame_test.dart`.
  - Test first: hand-made byte fixtures, written from `proto.h` in the test file:
    - an encoded `PING_SERVER` frame equals the fixture bytes (tag, version 23, `rr_id`, `call_id`, little-endian
      `data_size`, data, trailer);
    - the decoder yields one frame from the fixture split into 1-byte chunks, and two frames from two fixtures
      merged in one chunk;
    - a bad tag, a bad trailer, `data_size` over 10240, and a version outside the supported range each throw
      `LiveProtocolError` (the client sends 23 and the server answers at the lower of its and the client's version,
      so the decoder accepts versions 1–23 and refuses 0 and above 23);
    - a truncated frame yields nothing until more bytes arrive;
    - the decoder never buffers more than one maximum frame (an oversized `data_size` is refused before its data
      arrives).
  - Steps:
    1. In `srpc_proto.dart`, port only what this feature uses: the frame constants, call ids (register D and its
       result, `GET_NEXT`, ping, location, channel and value packs), result codes, the online values, and the struct
       sizes and offsets. Start the file with the ADR-0019 header naming `supla-core`
       `supla-common/proto.h`, its GPL-2.0-or-later grant, and its use under GPL-3.0-or-later.
    2. Frame encoder.
    3. Incremental decoder over a `BytesBuilder`.
  - Done when: the tests pass, and the header is present.

- [x] **T8: SRPC value decoders**
  - Traces: design §5.3 Adapter (`srpc_values.dart`, Online flag), §5.4 Covered kinds (the "Taken from SRPC, rule"
    column); §3 Constraints (Data: function 40 by channel type)
  - Files: new `apps/mobile/lib/entry/adapters/srpc/srpc_values.dart`; new
    `apps/mobile/test/unit/adapters/srpc/srpc_values_test.dart`.
  - Test first, with 8-byte fixtures per row of §5.4:
    - **Switch (130, 140, 300):** byte 0 = 1 gives on, 0 gives off.
    - **Shutter (110, 950):** position 0, 37 and 100 give that `shutPercent`; -1 and 110 give a `ShutterState`
      with `shutPercent` null, which `ApplyLiveValues` treats as "keep the current position" (T3). The channel is
      still in `LiveValues`, so its online flag is applied.
    - **Function 40:** the thermometer channel type's double, and the humidity-and-temperature type's two int32s
      (temperature / 1000, humidity / 1000).
    - **Functions 42 (humidity) and 45 (humidity and temperature):** two int32 little-endian, temperature × 1000
      then humidity × 1000; e.g. 21500 and 48250 give 21.5 °C and 48.25 %; 42 takes only the humidity.
    - **No reading:** -273 and -1 become null.
    - **Dimmer (180):** onOff and brightness bytes.
    - **Online flag:** only the plain online value counts; "online but not available" and the other values are
      offline.
    - **Uncovered:** a function outside coverage returns null.
  - Steps: implement it, choosing the decoder by function and, for 40, by channel type.
  - Done when: the tests pass.

- [x] **T9: Fake cloud: SRPC server, register, packs, ping**
  - Traces: design §5.8 Fake cloud and live suite (Fake cloud); §8 Fake cloud row; §3 Constraints (Session)
  - Files:
    - new: `packages/supla_fake_cloud/lib/src/srpc_server.dart` (its own encoder and decoder) and
      `packages/supla_fake_cloud/lib/src/test_certs.dart` (`generateTestCerts(Directory)` runs `openssl`: a CA, plus
      a `localhost` certificate it signs, plus a second, unrelated CA for refusal tests);
    - change: `lib/src/server.dart` (`start(srpc: true, srpcActivityTimeout:, srpcUnregisteredTimeout:)`, both
      defaulting to the real values, and the `srpcPort` getter), `lib/supla_fake_cloud.dart`
      (exports), `bin/serve.dart`;
    - tests: new `packages/supla_fake_cloud/test/srpc_server_test.dart`.
  - Test first, as a raw TLS client in the test with hand-written frames:
    - **Register.** Register D with the configured e-mail and password and a new GUID gives result TRUE and an
      activity timeout. A wrong password gives the bad-credentials code. A new GUID without a password is refused
      while registration is closed. A known GUID with its AuthKey succeeds without a password.
    - **Packs.** After register the server sends location, channel and value packs built from the fixture state the
      REST routes serve, and answers `GET_NEXT`.
    - **Ping.** A ping is answered.
    - **Unregistered connections** are closed after 10 s; the test injects a shorter time.
    - **Certificates.** `generateTestCerts` makes files that a `SecurityContext` loads.
  - Steps:
    1. Add the server: a `SecureServerSocket` on 127.0.0.1 with the generated certificate.
    2. Add the register rules and the pack building from the shared state.
    3. Print the `srpc: <port>` line from `serve.dart` when it starts with `--srpc`.
  - Done when: the tests pass. CI's `ubuntu-latest` has `openssl` and `just ci` passes there; the run's link goes
    in the task's review.md entry.

- [x] **T10: Fake cloud: SRPC test controls**
  - Traces: design §5.8 Fake cloud and live suite (Controls)
  - Files: `packages/supla_fake_cloud/lib/src/server.dart`, `lib/src/srpc_server.dart`,
    `test/srpc_server_test.dart`.
  - Test first:
    - `POST /_control/srpc/value` with `{channelId, state}` pushes a value-pack update to connected clients, and
      the REST state changes to match. `state` is REST-state JSON shaped like the fixture's (`{"on": true}`,
      `{"shut": 40}`, …); the fake encodes it into the 8-byte value;
    - `drop` closes every SRPC connection;
    - `refuse {code}` makes the next register answer that code;
    - `registration {open}` lets a new GUID register without a password;
    - `GET /_control/srpc/clients` lists the registered client names;
    - `reset` clears all of these.
  - Steps: implement the controls next to the existing `/_control/` routes.
  - Done when: the tests pass.

- [x] **T11: `SuplaSrpcClient`: connect, trust and register**
  - Traces: design §5.3 Adapter (Connect, Register, Errors); G5; threats S1, S3; §8 Integration row (trust part)
  - Files:
    - new: `apps/mobile/lib/entry/adapters/srpc/supla_srpc_client.dart` (`SuplaSrpcClient` implementing
      `LiveRegistration` and `LiveChannelSource`, taking a `SecurityContext?`; and the static
      `SuplaSrpcClient.suplaContext(Uint8List caPem, {SecurityContext Function({bool withTrustedRoots})
      contextFactory = SecurityContext.new}) -> SecurityContext?`, null when the bytes do not load);
    - tests: new `apps/mobile/test/integration/supla_srpc_client_test.dart` and
      `apps/mobile/test/unit/adapters/srpc/srpc_context_test.dart`;
    - new: `apps/mobile/lib/entry/config/app_version.dart` and `apps/mobile/test/unit/entry/app_version_test.dart`.
  - Test first:
    - **Integration, `test()`, against `FakeSuplaCloud.start(srpc: true)`.** The client is given a context
      trusting the test CA.
      - Register with the password succeeds, and the fake lists the client name.
      - The fake's `refuse` gives `LiveRefused(code)`.
      - A certificate from the second CA throws `LiveProtocolError`.
      - Connecting by `127.0.0.1` instead of `localhost` (host-name mismatch) throws `LiveProtocolError`.
      - A server that accepts the connection but never answers throws `NotReachable` after the deadline; the test
        injects a shorter deadline in place of 20 s.
      - A closed port throws `NotReachable`.
      - No thrown error's `toString` contains the e-mail, password, GUID or AuthKey.
    - **Unit, `srpc_context_test.dart`.**
      - `suplaContext` calls `contextFactory(withTrustedRoots: false)` and loads exactly the given PEM.
      - Garbage bytes make `suplaContext` return null without throwing, and a client with a null context ends
        `register` and `watch` with `LiveProtocolError` (`retry: false`) without opening a socket.
  - Steps:
    1. Implement connect with the given context, the 20 s deadline over connect, handshake and register result,
       and `SecureSocket.connect(..., onBadCertificate: (cert) { recorded = true; return false; })`, which keeps
       G5's "never unverified". A `HandshakeException` after that
       call becomes `LiveProtocolError`; other socket, TLS and timeout errors become `NotReachable`.
    2. Implement register D at protocol 23. The software version is `Ostoja/<version>` from a const in
       `entry/config/app_version.dart`; a unit test checks it equals `pubspec.yaml`'s version.
    3. Encode the password into a `Uint8List` and zero it after the write.
    4. Close the connection on every path.
  - Done when: the tests pass.

- [x] **T12: `SuplaSrpcClient`: live session (`watch`)**
  - Traces: design §5.3 Adapter (Session, Online flag, Errors), §5.4 Covered kinds; §8 Integration row (session
    part); threats S1, S8
  - Files: `apps/mobile/lib/entry/adapters/srpc/supla_srpc_client.dart`;
    `apps/mobile/test/integration/supla_srpc_client_test.dart`; `packages/supla_fake_cloud/lib/src/srpc_server.dart`,
    `lib/src/server.dart` and `test/srpc_server_test.dart` (two in-process test hooks on the `FakeSuplaCloud`
    object, not HTTP controls: `sendRawSrpc(int callId)` sends a frame with that call id and an empty body, and
    `srpcPingsReceived` counts pings; each with its own fake test). Short timeouts come from T9's `start`
    parameters.
  - Test first, as integration `test()`s against the fake, with an identity registered in setup:
    - **First events.** `watch` emits `LiveConnected`, then `LiveValues` holding only covered channel ids from
      the map; for each, the §5.4 SRPC fields (not battery or other REST-kept fields) equal the fake's fixture
      state.
    - **Pushes.** `/_control/srpc/value` for a covered switch gives a `LiveValues` with the new `on`. A push for
      an uncovered channel gives no event.
    - **Drop.** `drop` ends the stream with `LiveStopped(NotReachable, retry: true)`.
    - **Refusal.** A refused login ends with `LiveStopped(LiveRefused, retry: false)`.
    - **Certificate.** The second CA's certificate ends with `LiveStopped(LiveProtocolError, retry: false)`.
    - **Ping.** A ping is sent after half the activity timeout of silence (`srpcPingsReceived` rises).
    - **Dead connection.** Silence longer than 2 × the timeout ends with `LiveStopped(NotReachable, retry: true)`.
    - **Unknown call ids.** `sendRawSrpc` with an unknown call id is skipped; the session goes on.
    - **Cancel.** Cancelling the subscription closes the socket.
  - Steps:
    1. Implement the session: `GET_NEXT` until all packs are in, and the channel-type map from the channel pack.
    2. Decode with `srpc_values.dart`, filtered by `isLiveCovered`.
    3. Add the ping and dead-connection timers.
    4. End the stream after `LiveStopped`.
  - Done when: the tests pass.

- [x] **T13: `PollController.slow` and `ChannelListController.applyLive`**
  - Traces: design §5.5 Flutter (PollController, Values); G2
  - Files: `apps/mobile/lib/entry/flutter/poll_controller.dart`,
    `apps/mobile/lib/entry/flutter/channels/channel_list_controller.dart`,
    `apps/mobile/test/unit/entry/poll_controller_test.dart`, `channel_list_controller_test.dart`.
  - Test first, with `fake_async`:
    - **`slow`.** With `slow` true, `interval` is 60 s, and the 3-error back-off still gives 60 s. Setting `slow`
      false runs a refresh at once only while the poll is active (resumed, top route, shown); while paused, covered
      or hidden, setting it false sends no request.
    - **`applyLive` with no change** does not notify, and does not bump the generation.
    - **`applyLive` with a change** replaces `channels` and calls `tracker.onRefresh` with a new generation. The
      banner is unchanged.
    - **A poll that started before `applyLive`** drops its result.
    - **A pending action** is confirmed when a pushed state matches it.
  - Steps:
    1. Add `slow` to `PollController`.
    2. Add `applyLive(Map<int, ({ChannelState state, bool online})>)` to `ChannelListController`, which builds
       `const ApplyLiveValues()` itself (no constructor parameter, so the existing test constructors are
       unchanged).
  - Done when: the tests pass, and the existing poll and list tests are unchanged and green.

- [x] **T14: `LiveController`**
  - Traces: design §5.5 Flutter (`LiveController`: Start, Values, Cadence, Reconnect); G1, G2; threat S8
  - Files: new `apps/mobile/lib/entry/flutter/live_controller.dart`; new
    `apps/mobile/test/unit/entry/live_controller_test.dart`.
  - Test first, with `fake_async`, a fake `WatchLiveValues` stream source and a real list controller over the fake
    repository:
    - **Start.** No subscription before the first successful load, and one after it.
    - **Resubscribe.** A load that changes the ids or functions cancels and resubscribes. A load that changes
      neither does not.
    - **Values.** A `LiveValues` reaches `list.applyLive`.
    - **Cadence.**
      - `LiveConnected` sets `slow` true only when every channel `isLiveCovered`, and a later load with an
        uncovered channel sets it false.
      - `LiveStopped`, pause and dispose set `slow` false.
    - **Reconnect.**
      - After `LiveStopped(retry: true)` it resubscribes after 2, 4, 8, … s, capped at 60 s.
      - `LiveConnected` resets the back-off.
      - After `retry: false` it never resubscribes, not even on resume.
      - Pause cancels the subscription and the pending timer, and resume subscribes again unless stopped.
  - Steps: implement it with an injectable lifecycle, like `PollController` (`bindLifecycle`, and `on*` methods for
    tests).
  - Done when: the tests pass.

- [x] **T15: Wiring: Supla CA asset, factories, `OstojaApp`**
  - Traces: design §5.3 Adapter (Connect: asset, `rootBundle`), §5.5 (`LiveController` created by `OstojaApp`),
    §5.6, §5.9 (attribution); §8 Widget row "list shows a pushed value"
  - Files:
    - new: `apps/mobile/assets/certs/supla_org_ca.crt`. This is the PEM of
      `/home/lsawicki/Projects/CDV/supla/supla-android/app/src/main/assets/supla_org_cert.crt`, with one comment
      line before `-----BEGIN CERTIFICATE-----` naming its source and its GPL-2.0-or-later licence;
    - change: `apps/mobile/pubspec.yaml` (the asset), `apps/mobile/lib/main.dart`,
      `apps/mobile/lib/entry/config/app.dart`, `apps/mobile/patrol_test/app_test.dart`;
    - tests: `apps/mobile/test/widget/app_test.dart`, and new `apps/mobile/test/unit/entry/supla_ca_asset_test.dart`.
  - Test first:
    - **CA asset (unit).** `openssl x509 -noout -subject -issuer -enddate` run through `Process` on the asset shows
      subject and issuer CN `SUPLA.ORG CA` and an end date in 2042; the bytes load into
      `SecurityContext(withTrustedRoots: false)`. No ASN.1 dependency is added.
    - **Widget, with fakes.**
      - A signed-in app with a fake `LiveChannelSource` shows a pushed switch state on the list without a poll.
      - Sign-out calls `clearIdentity`.
      - An install with no identity never calls the source.
  - Steps:
    1. Add the asset.
    2. `OstojaApp` gains three required parameters: `LiveIdentityStore liveIdentityStore`,
       `LiveRegistration Function() liveRegistrationFactory` and `LiveChannelSource Function() liveSourceFactory`
       (domain types only). `main.dart` reads the asset with `rootBundle` and passes `SecureLiveIdentityStore(const
       FlutterSecureStorage())`, builds the Supla `SecurityContext` once (`SuplaSrpcClient.suplaContext(bytes)`,
       the same `withTrustedRoots: false` seam T11 tests), and passes `() => SuplaSrpcClient(context: ctx)` for
       both factories. Patrol's
       `app_test.dart` passes the same production values: `just ux` starts the fake without `--srpc`, so
       registration fails at connect (`NotReachable`), no identity is saved and the app polls (design §8).
       Widget tests pass fakes.
    3. `OstojaApp` creates the `LiveController` next to the `ChannelListController`, disposes it with it, and
       passes the store to `SignOut`. This replaces T5's no-op.
  - Done when: the tests pass and `just check` is green.

- [x] **T16: Sign-in registers live updates; the new sign-in line**
  - Traces: design §5.2 (`SignInController` calls `RegisterLiveUpdates`), §5.7 Sign-in screen; G3; threat S3; §8
    Widget row (sign-in)
  - Files: `apps/mobile/lib/entry/flutter/sign_in/sign_in_controller.dart`, `sign_in_screen.dart`,
    `apps/mobile/lib/entry/config/app.dart`, `apps/mobile/test/unit/entry/sign_in_controller_test.dart`,
    `apps/mobile/test/widget/sign_in_screen_test.dart`, goldens under `apps/mobile/test/goldens/`.
  - Test first:
    - **Registering.** After `SignInWithPassword` succeeds, the controller calls `RegisterLiveUpdates` with the
      account, server, e-mail and password, before it clears its password copy; then `onSignedIn` is called.
    - **Failures don't fail sign-in.** A `LiveRefused`, `NotReachable` or `LiveProtocolError` from it still signs
      in, with no error shown.
    - **Registering waits for sign-in.** A failed `SignInWithPassword` never calls it.
    - **Token sign-in never registers.** The pasted-token path (`confirm()`) never calls it (design non-goal).
    - **The new line.** The screen shows "Your e-mail and password will be sent to `<host>`. For live updates,
      your password is also sent once to your account's Supla server." The hidden cases are as today.
  - Steps:
    1. Inject a `RegisterLiveUpdates` factory into the controller (wired in `app.dart`).
    2. Call it and swallow its errors.
    3. Change the text.
    4. Run `just goldens` and commit the sign-in goldens.
  - Done when: the tests pass, and the golden diff shows only the line.

- [x] **T17: Opt-in live SRPC test**
  - Traces: design §5.8 Fake cloud and live suite (Live suite), §5.4 Covered kinds (each row checked against REST);
    §8 Live row; threats S7, S9
  - Files: new `apps/mobile/test/live/supla_srpc_live_test.dart` (tagged `live`).
  - Test first: the test itself; there is no failing unit test before it.
    - **Without the variables** (`OSTOJA_LIVE_EMAIL`, `OSTOJA_LIVE_PASSWORD` unset), it skips.
    - **First run.** It registers through `SuplaSrpcClient(context: SuplaSrpcClient.suplaContext(...))` with the
      bundled CA, read from the asset file, and writes `~/.config/ostoja-live-srpc.json` with mode 600 (host,
      e-mail, GUID, AuthKey).
    - **Later runs** reuse the file without the password.
    - **The comparison.** It watches until the first full set of `LiveValues`, reads `channels/states` over REST,
      and for each covered channel compares the §5.4 SRPC fields with REST.
    - **Failure output** names only the function and the field, never the id, caption or host.
    - It sends no action.
  - Steps:
    1. Write the test.
    2. Run `(source ~/.config/ostoja.env; just live)`.
    3. If a §5.4 row disagrees, stop and report it to the engineer. The design says that row is dropped from
       coverage; that change goes through a design revision, not a silent fix.
  - Done when: `just live` passes; the engineer is told that the first run sent one Supla e-mail.

- [x] **T18: Patrol run and manual device check**
  - Traces: design §8 Device row; G1
  - Files: none, unless `just ux` finds a regression; a fix goes in its own commit.
  - Test first: none, because this is verification.
  - Steps:
    1. Run `just ux` on the emulator. Patrol stays on the fake over REST, where SRPC does not connect.
    2. The engineer runs the app on the emulator against the real cloud, signs in with e-mail, changes a covered
       channel outside the app (wall switch or web UI), and checks it shows within 2 s.
    3. Write both results into the PR description.
  - Done when: `just ux` passes, and the engineer reports the device check passed.

- [x] **T19: Docs: CLAUDE.md and roadmap**
  - Traces: design §5.9 Licence and docs; §10 Behaviour changes
  - Files: `CLAUDE.md`, `docs/roadmap.md`.
  - Test first: none, because these are docs.
  - Steps:
    1. `CLAUDE.md`:
       - the SRPC adapter and `LiveController` in Architecture;
       - the fake's `srpc:` line and its controls;
       - `ostoja.live.*` keys;
       - the opt-in live SRPC test and its file;
       - "Supla Cloud facts" for SRPC: port 2016, Supla CA only, register D, one e-mail per new client;
       - the licence;
       - the safety rule that the live SRPC test only reads.
    2. Roadmap: mark M5 done, and answer the GPL question (ADR-0019).
  - Done when: `just check` is green, and the docs name no host, e-mail or id.

- [x] **T20: A poll dropped by a pushed value still counts its failure**
  - Traces: feature review
  - Files: `apps/mobile/lib/entry/flutter/channels/channel_list_controller.dart`,
    `apps/mobile/test/unit/entry/channel_list_controller_test.dart`.
  - Test first, with `fake_async`:
    - a poll that starts, then `applyLive` replaces the list, then the poll fails with `Unauthorized`: loss of
      access is handled as for any failed poll (the same callback and banner as today);
    - the same with `NotReachable`: the failure is counted, so three in a row still back off to 60 s;
    - in both cases the pushed list is kept, not overwritten.
  - Steps: in the poll's catch, when the result is dropped because `applyLive` replaced the list, still handle the
    error (or rethrow it so `PollController` counts it); keep `_channels` as `applyLive` left it.
  - Done when: the tests pass, and the existing list and poll tests are unchanged and green.

- [x] **T21: Untrusted live values, a stale identity, and doc wording**
  - Traces: feature review
  - Files: `apps/mobile/lib/entry/adapters/srpc/srpc_values.dart`,
    `apps/mobile/test/unit/adapters/srpc/srpc_values_test.dart`, `apps/mobile/lib/entry/config/app.dart`,
    `apps/mobile/test/widget/app_test.dart`, `docs/roadmap.md`, `CLAUDE.md`.
  - Test first:
    - a thermometer value of NaN, +Infinity or -Infinity decodes to a null temperature;
    - a dimmer brightness above 100 decodes to a null brightness, as the REST adapter does;
    - when the saved token is unreadable at start, the live identity is cleared too.
  - Steps:
    1. `_temperature`: `v.isFinite && v > -273 ? v : null`; brightness outside 0–100 becomes null.
    2. `app.dart` `_start`: clear the live identity with the token.
    3. Roadmap M5 row: "live channel values for covered kinds; registration at e-mail sign-in" in place of
       "action results, Access ID login".
    4. CLAUDE.md: a `LiveRefused` keeps SRPC off until sign-out and a new e-mail sign-in; only TLS and protocol
       failures retry after an app restart.
  - Done when: the tests pass and `just check` is green.

- [x] **T22: Pending is confirmed only by real data for its channel**
  - Traces: design §5.5 Values (revision 3), §8 Unit row, §10 "Pending confirmation (revision 3)"; feature review
  - Files: `apps/mobile/lib/entry/flutter/channels/channel_list_controller.dart`,
    `apps/mobile/test/unit/entry/channel_list_controller_test.dart`.
  - Test first, with `fake_async`:
    - a pending `Open` on a gate and a pending `Shut` on a shutter stay pending after a push that carries only a
      thermometer;
    - a push that carries the shutter confirms its pending `Shut`, and an unchanged channel in a pack where another
      channel changed confirms its own pending action;
    - a poll that started after an action, and was dropped because a push replaced the list, confirms that action
      from its fetched channels without overwriting the pushed list;
    - a poll dropped by `reload()` still leaves the tracker alone (channel-writes §5.4).
  - Steps:
    1. `applyLive` passes to `tracker.onRefresh` only the channels whose ids are in `values`.
    2. A poll dropped because `applyLive` replaced the list passes its fetched channels to `tracker.onRefresh` with
       its own `startedAt` (T20 already makes it handle its error); a poll dropped by a reload does neither.
  - Done when: the tests pass, and the existing list and poll tests are unchanged and green.

- [x] **T23: Notes in mobile-app-foundation design; CLAUDE.md error count**
  - Traces: consistency review
  - Files: `docs/sdd/design/mobile-app-foundation.md`, `CLAUDE.md`.
  - Steps (each note in the plan-task form of templates/common.md "Superseded statements", dated 2026-12-10, written
    with the Edit tool directly after the paragraph that holds the statement):
    1. §5.3 Flows (Errors) and §6 Architecture (Domain / Errors row), under the channel-writes notes "there are five
       domain errors: `Conflict` (409 on a write) is added…" and "`Conflict` is a fifth domain error": there are now
       seven; `LiveRefused` and `LiveProtocolError` extend `DomainError`, REST never raises them, and the exhaustive
       switches show no banner for them.
    2. §5.3 Flows (Poll), under the channel-writes note "a poll whose list was replaced while it ran drops its result":
       a poll whose list `applyLive` replaced keeps the pushed list but still passes its fetched channels to
       `tracker.onRefresh` and handles its error; only a poll dropped by `reload()` drops its result silently.
    3. §5.3 Act, "then returns to the 10 s cadence": 10 s, or 60 s while SRPC is connected and every channel is
       covered.
    4. §9 Open questions, the GPL-2.0 porting question: answered by ADR-0019 (GPL-3.0-or-later, ported `proto.h`).
    5. The live-updates notes under §2 and §3 that cite ADR-0020: add a note that ADR-0021 supersedes ADR-0020.
    6. CLAUDE.md: "the five domain errors" becomes the seven, naming `LiveRefused` and `LiveProtocolError`.
  - Done when: the notes are in place and `just check` is green.

- [x] **T24: Note in channel-writes design §10**
  - Traces: consistency review
  - Files: `docs/sdd/design/channel-writes.md`.
  - Steps: under §10 "Channel list loading", "a poll whose list was replaced while it ran drops its result": a poll
    whose list `applyLive` replaced keeps the pushed list but still passes its fetched channels to
    `tracker.onRefresh` and handles its error as any failed poll; a poll dropped by `reload()` is unchanged. Plan-task
    note form, 2026-12-10, Edit tool.
  - Done when: the note is in place.

- [x] **T25: Note in sensor-history design §4**
  - Traces: consistency review
  - Files: `docs/sdd/design/sensor-history.md`.
  - Steps: under §4 "Chart library", "a commercial or registered community licence for an Apache-2.0 repository":
    the repository is GPL-3.0-or-later (ADR-0019). Plan-task note form, 2026-12-10, Edit tool.
  - Done when: the note is in place.

- [x] **T26: Note in mobile-app-foundation threats T3**
  - Traces: consistency review
  - Files: `docs/sdd/threats/mobile-app-foundation.md`.
  - Steps: under T3, "man-in-the-middle on the phone ↔ cloud link, covered by platform TLS validation": a second
    link, TLS on port 2016, is verified against the bundled `SUPLA.ORG CA` only, with system roots not loaded
    (live-updates threats S1, ADR-0021); platform validation covers the HTTPS link only. Plan-task note form,
    2026-12-10, Edit tool.
  - Done when: the note is in place.

- [x] **T27: ADR-0003 Decision: the live suite's credentials** — not annotated: ADR
  - Traces: consistency review
  - Statement: "The same contract tests, tagged `live`, run on demand against the real cloud with a token and one
    designated safe channel taken from environment variables."
  - What holds now: the opt-in live SRPC test also takes `OSTOJA_LIVE_EMAIL` and `OSTOJA_LIVE_PASSWORD`; its first
    run registers one client app on the account (one Supla e-mail) and keeps an identity in
    `~/.config/ostoja-live-srpc.json` (mode 600).

- [x] **T28: Note in mobile-app-foundation design §7, port 2016 trust**
  - Traces: consistency review
  - Files: `docs/sdd/design/mobile-app-foundation.md`.
  - Steps: under §7 Trust boundaries, "phone ↔ Supla Cloud over HTTPS with the platform's default certificate and
    hostname validation (no custom trust manager, …)", after the live-updates note already there: the HTTPS link
    keeps platform validation; the SRPC link on port 2016 is verified against the bundled `SUPLA.ORG CA` only, with
    system roots not loaded and the host name checked (live-updates threats S1, ADR-0021). Plan-task note form,
    2026-12-10, Edit tool.
  - Done when: the note is in place.

Feature review: PASS — 9ea9e69
Consistency review: PASS — f46b097
