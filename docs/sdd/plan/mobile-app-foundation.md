# Plan — mobile-app-foundation

Status: approved
Approved-by: Łukasz Sawicki · 2026-11-11
Reads: docs/sdd/design/mobile-app-foundation.md, docs/sdd/threats/mobile-app-foundation.md, docs/adr/0001-0005,
docs/sdd/pipeline-review.md

Build the M1 Android app and its test pyramid in a new monorepo, following the approved design (sections cited per
task) and the four mitigations added by the threat notes (confirm decoded host; token hygiene; pinned CI actions and
committed `pubspec.lock`; poll error backoff). The project has no local checks yet (`docs/sdd/pipeline-review.md` §2:
"none locally"). T2 creates `just check` (format, analyze, app unit/widget/integration tests, fake-cloud package
tests), which every later task runs before committing; T3 adds `just lint-ci`, gitleaks and Trivy. Order: verify the
live API facts, skeleton and CI, domain and use cases, fixture recording, fake cloud, REST adapter, platform
adapters, poll controller, UI, wiring, live suite, UX suite, pipeline-review refresh.

Prerequisites (the engineer, before T1; not commits): install the Flutter SDK (current stable), Android SDK command
line tools, emulator and an API 34 x86_64 system image; `sudo usermod -aG kvm $USER` and log in again; install
`just`, `pre-commit`, `gitleaks`, `trivy` (`patrol_cli` is installed in T17). Create a personal access token on the
Supla Cloud web UI with scopes `channels_r`, `channels_ea`, `locations_r`, export it as `OSTOJA_LIVE_TOKEN`, and
choose one channel safe to switch, exported as `OSTOJA_LIVE_SAFE_CHANNEL_ID`. Tokens never go into files or commits.

> Superseded by mobile-app-foundation design §11 · 2026-11-11: the safe channel is a roller shutter that only
> receives `STOP` (design §8 Live, revision 2).

Conventions for every task: tests that use real sockets use `test()`, never `testWidgets()` (the widget binding
answers every HTTP request with 400); widget tests use fakes, not HTTP. A task that adds a dependency also changes
`apps/mobile/pubspec.yaml` or `packages/supla_fake_cloud/pubspec.yaml` and the root `pubspec.lock`.

- [x] **T1: Verify the live API facts behind A1, A3, A4, A5** — 62734a6
  - Traces: design.md §12 Assumptions (A1, A3, A4, A5), §5.3 Flows
  - Files: `docs/sdd/evidence/mobile-app-foundation/live-api-check.md`
  - Test first: none (no code); the check is the evidence file answering each assumption.
  - Steps:
    1. Decode the token's last `.`-segment locally (`cut -d. -f2 | base64 -d`) and record only the scheme and whether
       it is a URL — never the token or the host (A1).
    2. `curl` with the token from the environment: `GET /api/3/token-info`,
       `GET /api/3/channels?include=location,state`, `GET /api/3/channels/states`.
    3. Record, without captions, IDs, e-mails or GUIDs: the function names of the engineer's channels (A3); the exact
       field names for `state.connected`, `possibleActions`, `config.temperatureConstraints`,
       `config.defaultTemperatureConstraintName` and the thermostat target temperature in `state` (A5); the
       rate-limit response headers and the conclusion for 360 requests/hour against the limit they report (A4).
    4. If any assumption fails, stop and tell the engineer before T2 (it may need a design change).
  - Done when: the evidence file answers A1, A3, A4 and A5 and contains no token, host, caption or identifier.

- [x] **T2: Monorepo skeleton with `just check` and an architecture test** — 486a960
  - Traces: design.md §5.1 Repository layout, §5.5 Feedback loop, §6 Architecture; ADR-0001, ADR-0005; G1, G5;
    threats.md (commit `pubspec.lock`)
  - Files:
    - `pubspec.yaml` (workspace), `pubspec.lock`, `.flutter-version`, `.gitignore`, `justfile`
    - `apps/mobile/` (from `flutter create --platforms=android --org org.ostoja --project-name ostoja_mobile`),
      `apps/mobile/pubspec.yaml`, `apps/mobile/analysis_options.yaml`
    - `apps/mobile/lib/{domain,use_cases,entry}/.gitkeep`
    - `apps/mobile/test/unit/architecture_test.dart`, `apps/mobile/test/{widget,integration}/.gitkeep`
    - `packages/supla_fake_cloud/pubspec.yaml`, `packages/supla_fake_cloud/lib/supla_fake_cloud.dart`,
      `packages/supla_fake_cloud/test/package_smoke_test.dart`
  - Test first: `architecture_test.dart` scans `lib/domain/**` and `lib/use_cases/**` and fails on imports of
    `package:flutter/`, `package:http/`, `package:ostoja_mobile/entry/` or a relative `entry/` path, and on any
    import of `lib/use_cases/` (package or relative) from a file under `lib/domain/`; seed a deliberately bad
    file, see it fail, remove it.
  - Steps:
    1. Root workspace `pubspec.yaml` listing `apps/mobile` and `packages/supla_fake_cloud`; pin the installed Flutter
       version in `.flutter-version`.
    2. `flutter create` the app (Android only); delete the counter sample and its test.
    3. `justfile` recipe `check`: `dart format --set-exit-if-changed .`; `flutter analyze`;
       `cd apps/mobile && flutter test --reporter expanded` over every existing directory among `test/unit`,
       `test/widget`, `test/integration` (the recipe builds the list with a shell `for` loop over `[ -d ]` checks);
       `cd packages/supla_fake_cloud && dart test --reporter expanded`. The package smoke test (library imports)
       keeps `dart test` from failing with "no tests".
       > Superseded by mobile-app-foundation design §11 · 2026-11-17: `just check` format-checks the Dart files
       > tracked in git, not `.` (design §5.5 and §10, revision 5).
    4. Commit `pubspec.lock`.
  - Done when: `just check` passes in under a minute; the architecture test fails on a forbidden import.

- [x] **T3: CI on push, gitleaks hook, Trivy, pinned actions** — 7ac1e6d
  - Traces: design.md §5.5 Feedback loop; ADR-0004; G5; threats.md T4, T6 (pin actions to SHAs)
  - Files: `.github/workflows/ci.yml`, `.pre-commit-config.yaml`, `justfile` (recipes `setup-hooks`, `lint-ci`, `ci`)
  - Test first: `just lint-ci` fails when any `uses:` line in `.github/workflows/*.yml` is not pinned to a 40-character
    commit SHA (write the recipe first, run it against a draft workflow using `@v4`, see it fail).
  - Steps:
    1. `.pre-commit-config.yaml` with the gitleaks hook at a pinned `rev`; `just setup-hooks` runs `pre-commit install`.
    2. `just lint-ci` is part of `just check`. `check` takes a parameter `*test_args=""` passed to both the
       `flutter test` and `dart test` lines; `just ci` calls it with
       `--file-reporter json:build/test-results/<suite>.json` and converts the files to JUnit with `tojunit`
       (`junitreport`, pinned version, `dart pub global activate`).
    3. `ci.yml` on push: checkout with `fetch-depth: 0` (needed by gitleaks); read `.flutter-version` into a step
       output and pass it as `flutter-version` to
       `subosito/flutter-action`; install pinned `just`; `just ci`; publish the JUnit files; gitleaks via the pinned
       `gitleaks/gitleaks-action`; Trivy via the pinned `aquasecurity/trivy-action` with `exit-code: 1`,
       `severity: HIGH,CRITICAL`, `scan-type: fs`. Every action pinned by SHA with the version in a comment.
  - Done when: the workflow passes on GitHub for this commit; its log shows the `just check` duration; `just lint-ci`
    fails on an unpinned action.

- [x] **T4: Domain entities, actions, errors and ports** — 90c2ff2
  - Traces: design.md §5.2 Ports and domain types, §6 Architecture
  - Files:
    - `apps/mobile/lib/domain/entities/cloud_account.dart`, `channel.dart`, `location.dart`, `channel_state.dart`,
      `channel_function.dart`, `channel_action.dart`
    - `apps/mobile/lib/domain/errors/errors.dart`
    - `apps/mobile/lib/domain/repositories/channel_repository.dart`, `cloud_account_verifier.dart`,
      `access_token_store.dart`
    - `apps/mobile/test/unit/domain/cloud_account_test.dart`, `channel_function_test.dart`
  - Test first: `cloud_account_test.dart` (`toString()` never contains the token); `channel_function_test.dart`
    (ids 40, 45, 110, 130, 140, 420 map to their functions, any other id maps to `unsupported`; which are
    controllable and which read-only; which `ChannelAction`s each controllable function offers in the UI).

    > Superseded by mobile-app-foundation design §11 · 2026-11-11: ids 960 and 970 also map to their functions,
    > read-only (design §5.3 Supported functions, revision 2).
    >
    > Superseded by sensors-meters-icons design §11 · 2026-11-18: the ids of sensors-meters-icons design §2 G1 and G2
    > also map to their functions, read-only; the "any other id" case includes 290 now that 100 is supported.
  - Steps:
    1. Immutable entities exactly as §5.2 lists them; `ChannelAction` as a sealed class with `TurnOn`, `TurnOff`,
       `Reveal`, `Shut`, `Stop`, `SetTemperature(celsius)`.
    2. The four error types; the three ports as abstract interfaces with the §5.2 methods.
  - Done when: domain tests and the architecture test pass.

- [x] **T5: Sign-in use cases with host confirmation** — e21552d
  - Traces: design.md §5.3 Flows (Sign in), §7 Security-relevant surface; threats.md T2 (confirm decoded host)
  - Files:
    - `apps/mobile/lib/use_cases/decode_cloud_account.dart`, `save_access_token.dart`, `sign_out.dart`
    - `apps/mobile/test/unit/use_cases/decode_cloud_account_test.dart`, `save_access_token_test.dart`,
      `sign_out_test.dart`
  - Test first: `decode_cloud_account_test.dart`: a token ending in `.<base64 https URL>` decodes to that URL; a
    non-decodable suffix yields "URL needed"; an `http://` URL is rejected when `allowCleartext` is false.
    `save_access_token_test.dart` with in-memory verifier and store: missing scopes are named and nothing is saved;
    `Unauthorized` passes through; all three scopes present → saved.
  - Steps:
    1. `DecodeCloudAccount` is split out of `SaveAccessToken` (design §6) for the threats.md T2 confirmation step:
       it returns the `CloudAccount` (or "URL needed") so the UI can show the host before any request; manual URL
       input goes through the same validation.
    2. `SaveAccessToken` runs after confirmation: verify, check `channels_r`, `channels_ea`, `locations_r`, save.
    3. `SignOut` clears the store.
  - Done when: the three test files pass.

- [x] **T6: Channel use cases** — dbb3427
  - Traces: design.md §5.3 Flows (Load, Poll, Act), §5.2 Ports and domain types
  - Files:
    - `apps/mobile/lib/use_cases/list_channels.dart`, `refresh_channel_states.dart`, `execute_channel_action.dart`,
      `set_thermostat_temperature.dart`
    - `apps/mobile/test/unit/use_cases/list_channels_test.dart`, `refresh_channel_states_test.dart`,
      `execute_channel_action_test.dart`, `set_thermostat_temperature_test.dart`
  - Test first: `refresh_channel_states_test.dart` (states and online flags merge into loaded channels by id; unknown
    ids ignored); the other three assert the repository call and that errors pass through unchanged.
  - Steps: implement each use case over `ChannelRepository`. No client-side re-validation of actions or ranges: the
    cloud rejects invalid actions (`ActionRejected`) and the thermostat stepper (T14) limits the range.
  - Done when: all four test files pass.

- [x] **T7: Fixture recorder and sanitiser** — c67e741
  - Traces: design.md §5.4 Fake Supla Cloud (recording), §5.5 Feedback loop (`just record-fixtures`); ADR-0003;
    threats.md T4; A5
  - Files:
    - `packages/supla_fake_cloud/lib/src/sanitiser.dart`, `packages/supla_fake_cloud/bin/record.dart`
    - `packages/supla_fake_cloud/test/sanitiser_test.dart`
    - `packages/supla_fake_cloud/fixtures/channels.json`, `states.json`, `token_info.json`
    - `justfile` (recipe `record-fixtures`)
  - Test first: `sanitiser_test.dart`: captions, e-mails, GUIDs, auth keys, short unique IDs and token-like strings
    become placeholders; each original channel/iodevice/location id maps to the same placeholder id in every file, so
    `channels.json` and `states.json` still match; structure, `function`, `possibleActions`, `config` and `state`
    field names are kept.
  - Steps:
    1. `bin/record.dart` reads `OSTOJA_LIVE_TOKEN`, fetches `/token-info`, `/channels?include=location,state` and
       `/channels/states`, sanitises, writes the three fixture files.
    2. Run `just record-fixtures`; the engineer reviews the diff before commit.
    3. Append hand-made entries, marked `"_handmade": true`, only for supported functions the account lacks (for
       example a roller shutter) and one unsupported function, copying the recorded field layout.

       > Superseded by mobile-app-foundation design §11 · 2026-11-11: the account lacks power and light switches;
       > the hand-made entries are `POWERSWITCH` and `LIGHTSWITCH`.
       >
       > Superseded by sensors-meters-icons design §11 · 2026-11-18: `addHandmade` adds one entry per state kind and
       > function group the recording lacks, one unsupported function (290), and a hand-made `POWERSWITCH` with
       > `userIconId` 1.
  - Done when: the sanitiser test passes; the committed fixtures contain no real caption, id, e-mail or token
    (checked by the engineer and gitleaks).

- [x] **T8: Fake Supla Cloud server with control endpoints** — 25d13c4
  - Traces: design.md §5.4 Fake Supla Cloud; ADR-0003; threats.md T7
  - Files:
    - `packages/supla_fake_cloud/lib/supla_fake_cloud.dart`, `lib/src/server.dart`, `lib/src/state.dart`
    - `packages/supla_fake_cloud/bin/serve.dart`
    - `packages/supla_fake_cloud/test/server_test.dart`
  - Test first: `server_test.dart` (`test()` with real sockets): binds to 127.0.0.1 only; 401 without the configured
    bearer token; `/token-info` returns the configured scopes; `PATCH` with an action not in the channel's
    `possibleActions` → 400; `TURN_ON` shows in the next `/channels/states`; `POST /_control/devices/<id>/offline`
    sets `connected` false; `POST /_control/revoke-token` makes the next request 401; `POST /_control/fail` with
    `{status}` or `{delayMs}` affects the next request; `POST /_control/reset` restores the fixtures.
  - Steps:
    1. Server over the T7 fixtures with an in-memory state, serving the Supla endpoints under `/api/3/`; an accepted
       action updates the state served by both `/channels?include=state` and `/channels/states`; `/_control/*`
       endpoints for tests on the same loopback server. Tests find channels by function (or `_handmade` entries),
       never by recorded ids.
    2. `bin/serve.dart --port <p> --advertise-url <url>` prints a test token `<random>.<base64(advertise-url)>`
       (for Patrol: `http://10.0.2.2:<p>`), which is the only token it accepts.
  - Done when: the package tests pass under `just check` in a few seconds.

> Superseded by email-sign-in design §11 · 2026-12-06: `serve.dart` also prints an e-mail and password, and the fake
> accepts the webapp tokens and PATs minted through them (email-sign-in design §5.6).

- [x] **T9: Supla Cloud REST adapter** — ad1c58f
  - Traces: design.md §5.2 Ports and domain types, §5.3 Flows (Load, Poll, Act, Errors), §8 Testing approach
    (Integration); ADR-0002
  - Files: `apps/mobile/lib/entry/adapters/supla_cloud_rest_client.dart`,
    `apps/mobile/test/integration/supla_cloud_rest_client_test.dart`, `apps/mobile/pubspec.yaml` (`http`;
    dev: `supla_fake_cloud`)
  - Test first: integration test (`test()`) against the in-process fake cloud, finding channels by function:
    `verify` returns the scopes;
    `listChannels` maps functions, locations, `online`, `temperatureRange`; `channelStates` merges device `connected`;
    each `ChannelAction` sends the right action (`TURN_ON`, `TURN_OFF`, `REVEAL`, `SHUT`, `STOP`,
    `HVAC_SET_TEMPERATURE` with `temperature`); 401/403 → `Unauthorized`; 400 on action → `ActionRejected`; 500 →
    `ServerError`; client constructed with `timeout: 200 ms` and fake delay 500 ms → `NotReachable`; connection
    refused → `NotReachable`.

    > Superseded by mobile-app-foundation design §11 · 2026-11-11: `listChannels` also maps thermostat
    > `temperatureMain` → temperature and `temperatureHeat` → target (null → no target), and 960/970 `state.on`
    > (absent → unknown) (design §8 Integration, revision 2).
  - Steps: implement with `package:http`, `Authorization: Bearer`, base `<baseUrl>/api/3/`, a `timeout` constructor
    parameter (default 10 s, used by the app), parse only the fields the domain uses, never log the token.
  - Done when: the integration test passes; `just check` stays under a minute.

- [x] **T10: Secure token store, backup exclusion, network security config** — e34dd6f
  - Traces: design.md §5.2 Ports and domain types (AccessTokenStore), §6 Architecture (Entry/Config), §7
    Security-relevant surface; threats.md T1 (exclude from auto-backup), T3
  - Files:
    - `apps/mobile/lib/entry/adapters/secure_access_token_store.dart`
    - `apps/mobile/android/app/src/main/AndroidManifest.xml`
    - `apps/mobile/android/app/src/main/res/xml/data_extraction_rules.xml`, `backup_rules.xml`,
      `network_security_config.xml`
    - `apps/mobile/android/app/src/debug/res/xml/network_security_config.xml`
    - `apps/mobile/test/unit/entry/secure_access_token_store_test.dart`, `android_config_test.dart`
    - `apps/mobile/pubspec.yaml` (`flutter_secure_storage`; dev: `xml`)
  - Test first: `android_config_test.dart` parses the manifest and XML: `allowBackup="false"`, extraction and backup
    rules exclude everything; main network config forbids cleartext; debug config permits cleartext only to
    `10.0.2.2`. `secure_access_token_store_test.dart`: save/load/clear round trip through a fake of the
    secure-storage plugin.
  - Steps: implement the store; write the Android XML files.
  - Done when: both tests pass; `flutter build apk --debug` succeeds.

- [x] **T11: Poll controller with backoff** — bafb3ae
  - Traces: design.md §5.3 Flows (Poll), §8 Testing approach (Unit); threats.md T8 (back off to 60 s)
  - Files: `apps/mobile/lib/entry/flutter/poll_controller.dart`,
    `apps/mobile/test/unit/entry/poll_controller_test.dart`, `apps/mobile/pubspec.yaml` (dev: `fake_async`)
  - Test first: with `fake_async`: refresh every 10 s while resumed and top route; none while paused or covered;
    immediate refresh on resume, on becoming top route, and on `refreshNow()`; after 3 consecutive errors the
    interval becomes 60 s until a success restores 10 s.
  - Steps: implement as a `ChangeNotifier` driven by `AppLifecycleListener` and `RouteAware` callbacks.
  - Done when: the test passes.

- [x] **T12: Sign-in screen with host confirmation and token hygiene** — f726fe9
  - Traces: design.md §5.3 Flows (Sign in), §8 Testing approach (Widget); threats.md T1 (clear clipboard, revoke
    hint), T2 (confirm host)
  - Files: `apps/mobile/lib/entry/flutter/sign_in/sign_in_screen.dart`, `sign_in_controller.dart`,
    `apps/mobile/test/widget/sign_in_screen_test.dart`
  - Test first: widget test: the "Paste token" button reads `Clipboard.getData`, fills the obscured field and clears
    the clipboard (`SystemChannels.platform` clipboard calls mocked, clear asserted); the decoded host is shown with
    a confirm button and no verification happens before confirming; a non-decodable token shows the URL field;
    missing scopes are named; `Unauthorized` shows the reason; the screen shows how to revoke a token in the cloud
    web UI.
  - Steps: implement the screen and controller over `DecodeCloudAccount` and `SaveAccessToken`. Typing or
    keyboard-pasting into the field stays possible; only the button clears the clipboard.
  - Done when: the widget test passes.

- [x] **T13: Pending tracker and channel list screen** — b4c338f
  - Traces: design.md §5.3 Flows (Supported functions, Act, Pending, Offline, Errors), §8 Testing approach (Unit,
    Widget); G2, G3
  - Files:
    - `apps/mobile/lib/entry/flutter/pending_tracker.dart`
    - `apps/mobile/lib/entry/flutter/channels/channel_list_screen.dart`, `channel_list_controller.dart`,
      `channel_tile.dart`
    - `apps/mobile/test/unit/entry/pending_tracker_test.dart`, `apps/mobile/test/widget/channel_list_screen_test.dart`
  - Test first: `pending_tracker_test.dart` (fake clock): switch pending clears on a refresh with matching `on`;
    thermostat pending clears when the target matches within 0.05 °C; shutter pending clears at the first refresh
    after the action; after 30 s without a match the entry becomes "not confirmed" until the next action or a
    matching refresh. Widget test with fake use cases: grouped by location; unsupported label; switch toggle and
    shutter reveal/shut/stop call `ExecuteChannelAction`; a 202 triggers `PollController.refreshNow()`; offline
    greys the value and disables controls; `NotReachable`/`ServerError` banners keep the last state;
    `ActionRejected` shows on the control; `Unauthorized` navigates to sign-in.

    > Superseded by mobile-app-foundation design §11 · 2026-11-11: also, 960/970 tiles show on/off or "unknown" with
    > no control, and a null-target thermostat tile shows "no target set" (design §8 Widget, revision 2).
  - Steps: `PendingTracker` is one app-wide `ChangeNotifier` keyed by channel id, used by the list and (T14) the
    thermostat screen; implement the controller and screen with the `PollController`.
  - Done when: both tests pass.

- [x] **T14: Thermostat detail screen** — e3afb31
  - Traces: design.md §5.3 Flows (Act, Pending), §8 Testing approach (Widget); G3; A2
  - Files: `apps/mobile/lib/entry/flutter/thermostat/thermostat_screen.dart`,
    `apps/mobile/test/widget/thermostat_screen_test.dart`
  - Test first: shows current and target temperature; the stepper moves by 0.5 °C within `temperatureRange` (or
    5–30 °C); confirming calls `SetThermostatTemperature` and marks the channel pending in the shared
    `PendingTracker`; "Not confirmed by the device" after 30 s without a match; offline disables the stepper.

    > Superseded by mobile-app-foundation design §11 · 2026-11-11: a null target shows "no target set" and
    > disables the stepper (design §5.3 Act, revision 2).
  - Steps: implement the screen, reached by tapping a thermostat tile; it uses the shared `PollController` and
    `PendingTracker`.
  - Done when: the widget test passes.

- [x] **T15: Composition root and start-up flow** — 2392015
  - Traces: design.md §5.2 Ports and domain types (client per account), §6 Architecture (Entry/Config)
  - Files: `apps/mobile/lib/main.dart`, `apps/mobile/lib/entry/config/app.dart`,
    `apps/mobile/test/widget/app_test.dart`
  - Test first: `app_test.dart` with a fake client factory and in-memory store (no HTTP): empty store opens sign-in;
    stored account opens the channel list; signing in creates a repository for that account; sign-out returns to
    sign-in and clears the store; the `RouteObserver` is registered in `MaterialApp.navigatorObservers`.
  - Steps: build the composition root (no DI library); register the `RouteObserver`; release builds pass
    `allowCleartext: false`, debug builds `true`.
  - Done when: the test passes; the debug APK starts on the emulator against `bin/serve.dart` with its test token.

- [x] **T16: Live suite** — 6e0564e
  - Traces: design.md §5.5 Feedback loop (`just live`), §8 Testing approach (Live); ADR-0003; threats.md T5
  - Files: `apps/mobile/test/live/supla_cloud_live_test.dart`, `apps/mobile/dart_test.yaml`, `justfile` (recipe
    `live`)
  - Test first: the live test itself, which fails before the recipe and tag exist.
  - Steps:
    1. `dart_test.yaml`: `tags: {live: {skip: "run with just live"}}`.
    2. Live test (tag `live`): token-info has the three scopes; list and states parse with the adapter; the safe
       channel is toggled and restored; skipped with a message if `OSTOJA_LIVE_SAFE_CHANNEL_ID` is unset.

       > Superseded by mobile-app-foundation design §11 · 2026-11-11: the live test sends only `STOP` to the safe
       > roller shutter and asserts 202; nothing is restored (design §8 Live, revision 2).
    3. `just live` fails fast without `OSTOJA_LIVE_TOKEN`, then runs `cd apps/mobile && flutter test test/live
       --run-skipped`.
  - Done when: `just live` passes against the engineer's account (run by the engineer); `just check` and CI never run
    it.

- [x] **T17: Patrol UX suite and CI on pull requests** — fc47365
  - Traces: design.md §5.5 Feedback loop (`just ux`, CI), §8 Testing approach (UX); ADR-0003, ADR-0004; G4; A6;
    threats.md T6 (pinned actions)
  - Files: `apps/mobile/patrol_test/app_test.dart`, Patrol Android setup files in `apps/mobile/android/app/`,
    `apps/mobile/pubspec.yaml` (dev: `patrol`), `justfile` (recipe `ux`), `.github/workflows/ux.yml`
  - Test first: the Patrol test "sign in, see list, toggle a switch" fails before the Patrol setup is complete.
  - Steps:
    1. Pin a `patrol_cli` version in the `justfile` (recipe `setup-patrol` runs `dart pub global activate
       patrol_cli <version>`; CI uses the same version). Patrol native setup. `just ux` starts
       `bin/serve.dart --port <p> --advertise-url http://10.0.2.2:<p>`,
       passes the printed test token and `--dart-define=FAKE_CLOUD_CONTROL_URL=http://10.0.2.2:<p>` to
       `patrol test`, runs against the running emulator, stops the server.
    2. Tests call `/_control/*` over `10.0.2.2` to set state: sign in (confirm host), list, toggle a switch, stop a
       shutter, change a thermostat target, offline device disables controls, `revoke-token` returns to sign-in;
       `reset` before each test.
    3. `ux.yml` on pull requests: pinned `reactivecircus/android-emulator-runner` with the KVM udev rule and API 34;
       pinned `patrol_cli` version; actions pinned by SHA.
  - Done when: `just ux` passes locally; the `ux` workflow passes on a pull request.

    > Superseded by mobile-app-foundation design §11 · 2026-11-12: the title's "CI on pull requests", step 3's
    > "`ux.yml` on pull requests" and the Done when's "the `ux` workflow passes on a pull request" no longer hold —
    > the Patrol UX suite runs locally with `just ux`, and `ux.yml` runs on manual trigger (`workflow_dispatch`)
    > only; Done when is `just ux` passes locally (design §5.5, revision 3). Traces: ADR-0003 and ADR-0006, which
    > supersedes ADR-0004.

- [x] **T18: Refresh the pipeline review** — e76a82a
  - Traces: design.md §5.5 Feedback loop (pipeline-review refresh)
  - Files: `docs/sdd/pipeline-review.md`
  - Test first: none (artifact); the refreshed file lists `justfile`, workflows and pre-commit config under
    "Pipeline files" and the real commands under "Local checks".
  - Steps: run wizzdev-pipeline-review against the new files.
  - Done when: `Reviewed-at` is the current commit and the L1 gates show secret and dependency scanning as blocking.

- [x] **T19: INTERNET permission for release builds** — c251da2
  - Traces: feature review (Critical 1); design.md §5.3 Flows, §7 Security-relevant surface
  - Files: `apps/mobile/android/app/src/main/AndroidManifest.xml`, `apps/mobile/test/unit/entry/android_config_test.dart`
  - Test first: `android_config_test.dart` asserts the main manifest declares `android.permission.INTERNET`; it fails
    before the manifest change.
  - Steps: add `<uses-permission android:name="android.permission.INTERNET"/>` to the main manifest; build
    `flutter build apk --release` once and record the result.
  - Done when: the test passes; the release APK builds.

- [x] **T20: Unparseable cloud answers become ServerError** — cda44a3
  - Traces: feature review (Important 1, Minor 7); design.md §5.3 Flows (Errors), §7, §8 Testing approach; threats.md
    T9
  - Files: `apps/mobile/lib/entry/adapters/supla_cloud_rest_client.dart`, `apps/mobile/test/integration/supla_cloud_rest_client_test.dart`, `apps/mobile/lib/entry/flutter/channels/channel_list_controller.dart`, `apps/mobile/test/widget/channel_list_screen_test.dart`
  - Test first: integration tests with `package:http/testing.dart` `MockClient`: a 200 HTML body and a 200 `{}` for
    `listChannels`, `channelStates` and `verify` each give `ServerError`; a 404 on a read gives `ServerError`. Widget
    test: a first load that fails with `ServerError` shows the error banner, not an endless spinner.
  - Steps: map `FormatException` and `TypeError` from decoding and field casts to
    `ServerError('Unexpected answer from the cloud.')` in one place in the adapter; make the first load show the
    banner on any domain error.
  - Done when: the tests pass; no non-domain exception can leave the adapter for a 2xx answer.

- [x] **T21: Sign-in fixes** — 753f6b0
  - Traces: feature review (Minor 2, 3, 10); design.md §5.3 Flows (Sign in), §7; threats.md T2
  - Files: `apps/mobile/lib/use_cases/decode_cloud_account.dart`, `apps/mobile/test/unit/use_cases/decode_cloud_account_test.dart`, `apps/mobile/lib/entry/flutter/sign_in/sign_in_controller.dart`, `apps/mobile/test/widget/sign_in_screen_test.dart`
  - Test first: `DecodeCloudAccount` throws a `SuspiciousAddress` for a URL with user info; the sign-in screen shows
    the adapter's Unauthorized message once (not prefixed); Continue with an empty token shows an error and makes no
    request.
  - Steps: move the user-info rejection into `DecodeCloudAccount`; the controller maps `SuspiciousAddress` to its text,
    shows `Unauthorized.message` as is, and refuses an empty token.
  - Done when: the tests pass.

- [x] **T22: Channel UI consistency** — 373dba0
  - Traces: feature review (Minor 4, 5, 6, 7); design.md §5.3 Flows (Supported functions, Pending, Errors), §8
  - Files: `apps/mobile/lib/entry/flutter/channels/channel_tile.dart`, `apps/mobile/lib/entry/flutter/thermostat/thermostat_screen.dart`, `apps/mobile/lib/entry/flutter/channel_texts.dart`, `apps/mobile/test/widget/channel_list_screen_test.dart`, `apps/mobile/test/widget/thermostat_screen_test.dart`
  - Test first: the thermostat screen shows the controller's error banner on `NotReachable`; a list tile shows
    "Not confirmed by the device" after 30 s without a match.
  - Steps: one small shared helper `channel_texts.dart` for temperature formatting and the pending texts; the tile
    decides its controls with `ChannelFunction.isControllable` / `offers` instead of its own mapping; the thermostat
    screen shows `banner`.
  - Done when: the tests pass and the tile and thermostat screen share the helper.

- [x] **T23: One HTTP client per account, closed on sign-out** — 912056c
  - Traces: feature review (Minor 9, 12); design.md §5.2 Ports and domain types (client per account), §6
  - Files: `apps/mobile/lib/entry/adapters/supla_cloud_rest_client.dart`, `apps/mobile/lib/entry/config/app.dart`, `apps/mobile/lib/main.dart`, `apps/mobile/patrol_test/app_test.dart`, `apps/mobile/test/widget/app_test.dart`
  - Test first: `app_test.dart` asserts that verify and the channel list use the same client for one account and that
    the client is closed on sign-out.
  - Steps: build one client per decoded account and reuse it for verification and the repository; add `close()` to
    `SuplaCloudRestClient`; close it when the signed-in part is disposed; export one `restClientFactory` from
    `entry/config` and use it in `main.dart` and the Patrol test.
  - Done when: the tests pass; `just ux` passes locally.

- [x] **T24: CI scans run even when tests fail** — a890778
  - Traces: feature review (Minor 1, 13); design.md §5.5 Feedback loop; ADR-0006
  - Files: `.github/workflows/ci.yml`, `.github/workflows/ux.yml`
  - Test first: none (CI configuration); the check is that gitleaks and Trivy carry `if: ${{ !cancelled() }}` and
    `just lint-ci` passes.
  - Steps: add `if: ${{ !cancelled() }}` to the gitleaks and Trivy steps; shorten the `ux.yml` top comment.
  - Done when: `just lint-ci` passes; the push CI run passes.

- [x] **T25: Leftovers and setup guide** — d75af87
  - Traces: feature review (Minor 11, 13)
  - Files: `apps/mobile/lib/entry/.gitkeep`, `apps/mobile/test/widget/.gitkeep`, `apps/mobile/test/integration/.gitkeep`, `apps/mobile/pubspec.yaml`, `apps/mobile/android/app/build.gradle.kts`, `apps/mobile/android/app/src/main/AndroidManifest.xml`, `apps/mobile/lib/use_cases/refresh_channel_states.dart`, `docs/development-setup.md`
  - Test first: none (cleanup); `just check` passes and `flutter build apk --debug` builds.
  - Steps: remove the three `.gitkeep` files; drop the template comments from `pubspec.yaml` and the template TODOs
    from `build.gradle.kts`; set the app label to "Ostoja"; reword the `refresh_channel_states.dart` doc comment; in
    the setup guide drop the "arrives with T…" notes and say `just ux` is run before merging with its result in the
    pull request.
  - Done when: `just check` passes; the debug APK builds.

- [x] **T26: Undecodable 2xx bodies become ServerError** — dde08b1
  - Traces: feature review (round 2, Important 1, 2); design.md §5.3 Flows (Errors); threats.md T9
  - Files: `apps/mobile/lib/entry/adapters/supla_cloud_rest_client.dart`, `apps/mobile/test/integration/supla_cloud_rest_client_test.dart`, `apps/mobile/lib/domain/errors/errors.dart`
  - Test first: `MockClient` tests: `listChannels` with a 200 `application/json` body of invalid UTF-8 bytes, and with a
    malformed `Content-Type`, each give `ServerError`; `execute(Stop())` with a 202 body of invalid UTF-8 bytes
    completes without an exception.
  - Steps: `_send` returns `bodyBytes` (actions ignore them); `_read` runs `jsonDecode(utf8.decode(bytes))` inside its
    existing try, so every decode failure maps to `ServerError('Unexpected answer from the cloud.')`. Update the
    `ServerError` doc comment to design §5.3 Errors: a 5xx, any other 4xx on a read, or a 2xx that cannot be parsed.
  - Done when: the tests pass; no non-domain exception can leave the adapter for a 2xx answer, whatever its bytes or
    headers.

- [x] **T27: Remove dead code and share the error banner** — 7fa45ad
  - Traces: feature review (round 2, Minor 1, 2); design.md §5.3 Flows (Supported functions, Errors)
  - Files: `apps/mobile/lib/domain/entities/channel_function.dart`, `apps/mobile/test/unit/domain/channel_function_test.dart`, `apps/mobile/lib/entry/flutter/poll_controller.dart`, `apps/mobile/test/unit/entry/poll_controller_test.dart`, `apps/mobile/lib/entry/flutter/channels/channel_tile.dart`, `apps/mobile/lib/entry/flutter/channels/channel_list_screen.dart`, `apps/mobile/lib/entry/flutter/thermostat/thermostat_screen.dart`, `apps/mobile/lib/entry/flutter/error_banner.dart`
  - Test first: none new (refactor); the existing widget tests for the list and thermostat banners and the poll
    controller tests keep passing.
  - Steps: the tile decides "has controls" with `ChannelFunction.isControllable` and the specific buttons with
    `offers`; remove `PollController.lastError` and its unused notifications (and the tests of them only); move the
    error `MaterialBanner` and the "spinner unless banner" body into one small widget in `error_banner.dart`, used by
    both screens.
  - Done when: `just check` passes; no production code is unused; the banner exists once.

- [x] **T28: Close test gaps in sign-in and the client lifecycle** — ff70286
  - Traces: feature review (round 2, Minor 3, 4); design.md §5.2 Ports and domain types (client per account),
    §5.3 Flows (Sign in)
  - Files: `apps/mobile/test/widget/sign_in_screen_test.dart`, `apps/mobile/test/widget/app_test.dart`
  - Test first: the tests are the task: the empty-token test asserts `find.text('Paste your access token first.')`;
    `app_test.dart` asserts that a failed sign-in followed by a different token closes the first client, and that
    leaving sign-in closes the pending client.
  - Steps: change only tests; if a new test exposes a bug, stop and report it.
  - Done when: the tests pass.

- [x] **T29: Setup guide wording and format scope** — b67850a
  - Traces: feature review (round 2, Minor 5, 6); design.md §5.5 Feedback loop
  - Files: `docs/development-setup.md`, `justfile`
  - Test first: none (docs and tooling); `just check` passes while the generated
    `apps/mobile/patrol_test/test_bundle.dart` is present and unformatted.
  - Steps: drop "Once T2 has run" and "(from T3)" from the guide; make the `just check` format step skip the generated
    Patrol bundle (format tracked Dart files only, or exclude the file).
  - Done when: `just check` passes with an unformatted bundle present and leaves it untouched.

Feature review: PASS — 4593ea6
Consistency review: PASS — a907289
