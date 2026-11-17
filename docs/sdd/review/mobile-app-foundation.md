# Review — mobile-app-foundation

Status: done
Reads: docs/sdd/plan/mobile-app-foundation.md

## Departures

- Prerequisites
  - Planned: "Tokens never go into files or commits."
  - Done: the token and the safe-channel ID are kept in `~/.config/ostoja.env`, mode 600, outside the repository,
    and sourced into the shell; they never go into the repository, commits, chats or shared dotfiles. Documented in
    `docs/development-setup.md` §8 (small change document-development-setup).
  - Why: engineer's decision on 2026-11-11, so the token survives new shells without retyping.
  - Commit: c8b0e9c

- T2 — 486a960
  - Planned: Files list without `apps/mobile/lib/main.dart` ("delete the counter sample and its test").
  - Done: a minimal `apps/mobile/lib/main.dart` (`runApp(const SizedBox.shrink())`) stays so the app compiles; T15
    replaces it with the composition root.
  - Why: `flutter analyze` and `flutter build` need an entry point.
  - Files: `apps/mobile/lib/main.dart`

- T3 — baff6c2
  - Planned: "`just ci` calls it with `--file-reporter json:build/test-results/<suite>.json`"
  - Done: one shared argument `--file-reporter json:build/test-results/results.json`; each package writes its own
    `build/test-results/results.json`, converted to `junit.xml` there.
  - Why: `check` passes the same `*test_args` to both test commands, so a per-suite name cannot differ per package.
- T3 — 7ac1e6d
  - Planned: the implementer writes `.pre-commit-config.yaml`.
  - Done: the engineer created and committed it; the WizzDev bypass-guard hook lets only the engineer change gate
    configuration.
  - Why: hook rule, not a design choice.

- T4 — 570b93e
  - Planned: Files list without `apps/mobile/lib/domain/.gitkeep`.
  - Done: the placeholder `.gitkeep` is deleted now that `lib/domain/` holds code.
  - Why: the directory no longer needs a placeholder.
  - Files: `apps/mobile/lib/domain/.gitkeep`

- T5 — e21552d
  - Planned: Files list without `apps/mobile/lib/use_cases/.gitkeep`.
  - Done: the placeholder `.gitkeep` is deleted now that `lib/use_cases/` holds code.
  - Why: the directory no longer needs a placeholder.
  - Files: `apps/mobile/lib/use_cases/.gitkeep`

- T6 — dbb3427
  - Planned: Files list of four use cases and their four tests.
  - Done: an extra shared in-memory `ChannelRepository` fake used by the four test files.
  - Why: avoids duplicating the fake in each test.
  - Files: `apps/mobile/test/unit/use_cases/fake_channel_repository.dart`

- T7 — 2dc3a04
  - Planned: one commit holds the recorder, sanitiser, test, justfile recipe and the three fixture files.
  - Done: the code is in 2dc3a04 and 0ff8c19; the fixtures were committed separately in c67e741 after the engineer
    approved them.
  - Why: the fixtures derive from a real home, so the engineer reviews them before they are committed.

- T9 — ad1c58f
  - Planned: Files list without the fake cloud's `server.dart`.
  - Done: `FakeSuplaCloud.defaultFixturesDir` falls back to reading `.dart_tool/package_config.json` (searched upward
    from the working directory) when `Isolate.resolvePackageUri` is unsupported under `flutter test`.
  - Why: the default fixtures did not resolve under `flutter test` in `apps/mobile` (T8 code review 2 · Minor 2).
  - Files: `packages/supla_fake_cloud/lib/src/server.dart`

- T10 — e34dd6f (plan-sync workaround)
  - Planned: the task's `Files:` list is written as indented sub-bullets.
  - Done: the same files, named here with full paths so the plan-sync hook, which reads only one-line `Files:` values, can match them. No file outside the task's list.
  - Why: hook parsing limit, not a change to the work.
  - Files: `apps/mobile/lib/entry/adapters/secure_access_token_store.dart`, `apps/mobile/android/app/src/main/AndroidManifest.xml`, `apps/mobile/android/app/src/main/res/xml/data_extraction_rules.xml`, `apps/mobile/android/app/src/main/res/xml/backup_rules.xml`, `apps/mobile/android/app/src/main/res/xml/network_security_config.xml`, `apps/mobile/android/app/src/debug/res/xml/network_security_config.xml`, `apps/mobile/test/unit/entry/secure_access_token_store_test.dart`, `apps/mobile/test/unit/entry/android_config_test.dart`, `apps/mobile/pubspec.yaml`, `pubspec.lock`

- T11 — 78314f6 (plan-sync workaround)
  - Planned: the task's `Files:` list wraps over two lines.
  - Done: the same files, named here on one line so the plan-sync hook can match them. No file outside the task's list.
  - Why: hook parsing limit, not a change to the work.
  - Files: `apps/mobile/lib/entry/flutter/poll_controller.dart`, `apps/mobile/test/unit/entry/poll_controller_test.dart`, `apps/mobile/pubspec.yaml`

- T12 — 02fb29f (plan-sync workaround)
  - Planned: the task's `Files:` list wraps and names `sign_in_controller.dart` without its directory.
  - Done: the same files, named here with full paths on one line so the plan-sync hook can match them. No file outside the task's list.
  - Why: hook parsing limit, not a change to the work.
  - Files: `apps/mobile/lib/entry/flutter/sign_in/sign_in_screen.dart`, `apps/mobile/lib/entry/flutter/sign_in/sign_in_controller.dart`, `apps/mobile/test/widget/sign_in_screen_test.dart`

- T13 — 98267f7 (plan-sync workaround)
  - Planned: the task's `Files:` list is sub-bulleted and names some files without their directory.
  - Done: the same files, named here with full paths on one line so the plan-sync hook can match them. No file outside the task's list.
  - Why: hook parsing limit, not a change to the work.
  - Files: `apps/mobile/lib/entry/flutter/pending_tracker.dart`, `apps/mobile/lib/entry/flutter/channels/channel_list_screen.dart`, `apps/mobile/lib/entry/flutter/channels/channel_list_controller.dart`, `apps/mobile/lib/entry/flutter/channels/channel_tile.dart`, `apps/mobile/test/unit/entry/pending_tracker_test.dart`, `apps/mobile/test/widget/channel_list_screen_test.dart`

- T14 — 60a9d5a (plan-sync workaround)
  - Planned: the task's `Files:` list wraps over two lines.
  - Done: the same files, named here on one line so the plan-sync hook can match them. No file outside the task's list.
  - Why: hook parsing limit, not a change to the work.
  - Files: `apps/mobile/lib/entry/flutter/thermostat/thermostat_screen.dart`, `apps/mobile/test/widget/thermostat_screen_test.dart`

- T14 — 60a9d5a
  - Planned: Files list of the thermostat screen and its test; the temperature is sent by `SetThermostatTemperature`.
  - Done: `ChannelListController` takes a `SetThermostatTemperature` and `act` routes `SetTemperature` to it, so the screen reuses the pending, generation and error handling; the channel list test builds the controller with it.
  - Why: avoids duplicating `tracker.start` and the refresh logic in the screen.
  - Files: `apps/mobile/lib/entry/flutter/channels/channel_list_controller.dart`, `apps/mobile/test/widget/channel_list_screen_test.dart`

- T15 — f286dd9 (plan-sync workaround)
  - Planned: the task's `Files:` list wraps over two lines.
  - Done: the same files, named here on one line so the plan-sync hook can match them. No file outside the task's list.
  - Why: hook parsing limit, not a change to the work.
  - Files: `apps/mobile/lib/main.dart`, `apps/mobile/lib/entry/config/app.dart`, `apps/mobile/test/widget/app_test.dart`

- T15 — f286dd9
  - Planned: Files list of `main.dart`, `app.dart` and `app_test.dart`; no sign-out UI named.
  - Done: `ChannelListScreen` takes an optional `onSignOut` and shows a "Sign out" app-bar action when set.
  - Why: sign-out needs a control; the screen owns the app bar.
  - Files: `apps/mobile/lib/entry/flutter/channels/channel_list_screen.dart`

- T16 — 6e0564e
  - Planned: "the safe channel is toggled and restored"; design §8 Live: "`STOP` ... answered with 202"
  - Done: the live test sends only `STOP` to the safe roller shutter, after checking it is a roller shutter, and
    nothing is restored (design revision 2 §8 Live, engineer's decision). It asserts the cloud accepted it (any 2xx),
    not exactly 202, because the REST adapter exposes no status code.
  - Why: the account has no controllable switch; the engineer chose STOP-only so the shutter never moves. Exposing
    the status only for a manual test would add an adapter seam (`references/simplicity.md`).

- T16 — 6e0564e (plan-sync workaround)
  - Planned: the task's `Files:` list wraps over two lines.
  - Done: the same files, named here on one line so the plan-sync hook can match them. No file outside the task's list.
  - Why: hook parsing limit, not a change to the work.
  - Files: `apps/mobile/test/live/supla_cloud_live_test.dart`, `apps/mobile/dart_test.yaml`, `justfile`

- T17 — plan-sync workaround
  - Planned: the task's `Files:` list wraps and names "Patrol Android setup files in `apps/mobile/android/app/`" without paths.
  - Done: the files actually changed, named here with full paths on one line so the plan-sync hook can match them.
  - Why: hook parsing limit, not a change to the work.
  - Files: `apps/mobile/patrol_test/app_test.dart`, `apps/mobile/android/app/build.gradle.kts`, `apps/mobile/android/app/src/androidTest/java/org/ostoja/ostoja_mobile/MainActivityTest.java`, `apps/mobile/pubspec.yaml`, `pubspec.lock`, `justfile`, `.github/workflows/ux.yml`, `.gitignore`

- T17
  - Planned: Files list without `.gitignore`.
  - Done: `.gitignore` ignores `**/patrol_test/test_bundle.dart`, which `patrol test` generates; the `ux` recipe also deletes it on exit so `just check` (format, analyze) never sees it.
  - Why: the generated bundle is unformatted and would fail `dart format --set-exit-if-changed`.
  - Files: `.gitignore`

- T17 code review 1
  - Planned: Files list without the fake cloud sources.
  - Done: the fake cloud gains `GET /_control/actions` (accepted actions since the last reset) so the Patrol test can see a STOP, which changes no state.
  - Why: without it the "stop a shutter" test could not fail when the tap did nothing.
  - Files: `packages/supla_fake_cloud/lib/src/server.dart`, `packages/supla_fake_cloud/lib/src/state.dart`, `packages/supla_fake_cloud/test/server_test.dart`

- T20 — cda44a3
  - Planned: "`channel_list_controller.dart`" in Files; "make the first load show the banner on any domain error".
  - Done: the controller is unchanged; its `_handle` already shows the banner for every domain error, and the new
    widget test pins that behaviour.
  - Why: no code change was needed once the adapter maps every 2xx parse failure to `ServerError`.
  - Files: none beyond the plan's list.

- T26 — dde08b1
  - Planned: "`listChannels` ... with a malformed `Content-Type` ... give[s] `ServerError`".
  - Done: the test "listChannels ignores a malformed Content-Type" expects a normal (empty) result.
  - Why: the adapter now decodes `bodyBytes` as UTF-8 and never reads the header, so a malformed header cannot fail
    the call; the Done-when goal (no non-domain exception for any 2xx headers) holds.
  - Files: none beyond the plan's list.

- T28 — ff70286
  - Planned: "`app_test.dart` asserts ... that leaving sign-in closes the pending client".
  - Done: the test tears down the app while sign-in holds a pending client and asserts it is closed.
  - Why: no user action leaves the sign-in screen with a pending client (`_showSignIn` returns only via `_leave`
    from the list; success hands the client to the list), so app teardown is the one path that disposes it.
  - Files: none beyond the plan's list.

## Findings

- T1 code review 1 · Important 1 — design change: thermostat target is `state.temperatureHeat` (measured `state.temperatureMain`), design §5.2/§5.3 say `targetTemperature`; null on 2 of 20 thermostats (live-api-check.md:54-58) — accepted, design revision 2
- T1 code review 1 · Important 2 — design change: cloud reports `X-RateLimit-Limit: 2000`, design §3/§5.3 say 1000/h (live-api-check.md:71-77) — accepted, design revision 2
- T1 code review 1 · Minor 1 — all 20 thermostats report heating and cooling modes available, A2 assumes heating only (live-api-check.md:68-69) — accepted, design revision 2
- T1 code review 1 · Minor 2 — `temperatureHeat` null case not stated as a mapping rule (live-api-check.md:54-55) — accepted, design revision 2
- T2 code review 1 · Minor 1 — `apps/mobile/pubspec.yaml` keeps the `flutter create` template comments — noted, not fixed: cosmetic, trimmed when dependencies are added
- T2 code review 1 · Minor 2 — architecture test matches `/entry/` and `/use_cases/` by substring and single-line imports only (architecture_test.dart:29-37) — noted, not fixed: acceptable for current code, revisit if a false hit appears
- T2 code review 1 · Minor 3 — package smoke test is an empty body with an ignored unused import (package_smoke_test.dart:1) — noted, not fixed: placeholder until T7/T8 add real tests
- T2 code review 1 · Minor 4 — `apps/mobile/lib/main.dart` not in the task's Files list — noted, not fixed: recorded as a T2 departure
- T3 code review 1 · Minor 1 — JSON reporter file is `results.json`, not `<suite>.json` (justfile `ci`) — noted, not fixed: recorded as a T3 departure
- T3 code review 1 · Minor 2 — gitleaks-action v3 needs `GITLEAKS_LICENSE` for organization-owned repos (ci.yml:31-34) — noted, not fixed: repo is personal; revisit if the GitHub run fails
- T3 code review 1 · Minor 3 — `[ -f ... ] && tojunit` inside the `ci` loop is not `set -e` guarded (justfile `ci`) — noted, not fixed: behaviour is correct
- T3 code review 1 · Minor 4 — commit 7ac1e6d does not name T3 — noted, not fixed: recorded in the T3 departure
- T4 code review 1 · Important 1 — speculative, untested `Channel.copyWith` (channel.dart:23-31) — fixed in 90c2ff2
- T4 code review 1 · Minor 1 — T4 Departures bullet listed every file path to satisfy the plan-sync hook (review.md) — fixed in this record commit: cut to the `.gitkeep` deletion
- T4 code review 1 · Minor 2 — the four domain error types have no test (errors.dart) — noted, not fixed: they carry no logic
- T4 code review 2 · Minor 1 — T4 Departures bullet still long (review.md:34-40) — fixed in this record commit
- T4 code review 2 · Minor 2 — domain error types untested (errors.dart) — noted, not fixed: same as round 1
- T5 code review 1 · Minor 1 — `DecodeCloudAccount` is not in design §6's UseCases table (decode_cloud_account.dart:23) — noted, not fixed: the plan asks for the split (threats T2); add it to §6 if the design is revised again
- T5 code review 1 · Minor 2 — pasted token is not trimmed, only the URL is (decode_cloud_account.dart:33) — noted, not fixed: the sign-in screen (T12) trims input before calling the use case
- T5 code review 1 · Minor 3 — T5 Departures bullet carried per-file Files lines for the plan-sync hook (review.md) — fixed in this record commit
- T6 code review 1 · Minor 1 — doc comment "unknown ids are dropped" reads as dropping channels (refresh_channel_states.dart:10-11) — noted, not fixed: wording only, fix when the file is next touched
- T7 code review 1 · Minor 1 — recorder printed uncaught exception text that can include the host; no timeout; redirects followed with the bearer header (record.dart:78-103) — fixed in 0ff8c19
- T7 code review 1 · Minor 2 — sanitiser mapped every non-int id to -1 (sanitiser.dart:206-212) — fixed in 0ff8c19
- T7 code review 1 · Minor 3 — hand-made switches lacked the recorded `type` field (sanitiser.dart:62-87) — fixed in 0ff8c19
- T7 code review 1 · Minor 4 — all 43 recorded channels share one iodevice — noted, not fixed: expected, the AURATON Box registers as one device with sub-devices (research K12)
- T7 code review 1 · Minor 5 — one-line `if` followed by `throw` without braces (record.dart:23-24) — fixed in 0ff8c19
- T7 code review 1 · Minor 6 — Done-when unmet while fixtures are uncommitted — fixed in c67e741
- T7 code review 2 · Minor 1 — single recorded device limits offline tests to one device — noted, not fixed: same as round 1 Minor 4
- T7 code review 2 · Minor 2 — `catch Exception` and `catch Error` print the same message (record.dart) — noted, not fixed: cosmetic
- T8 code review 1 · Important 1 — default `fixturesDir` resolved against the cwd, so T9 and T17 would not find the fixtures (server.dart:27) — fixed in 25d13c4
- T8 code review 1 · Important 2 — wrongly typed request bodies threw unhandled TypeErrors and left responses open (server.dart:50-67) — fixed in 25d13c4
- T8 code review 1 · Minor 1 — no control endpoint or `serve.dart` option sets scopes — noted, not fixed: `start(scopes:)` covers T9/T12; add `--scopes` only if T17 needs it
- T8 code review 1 · Minor 2 — `/_control/*` is unauthenticated (server.dart) — noted, not fixed: loopback-only bind (threats T7)
- T8 code review 1 · Minor 3 — `HVAC_SET_TEMPERATURE` rejects bodies with extra keys (`body.length != 2`) (state.dart) — noted, not fixed: matches the cloud's single-parameter rule for M1
- T8 code review 1 · Minor 4 — one-shot `/_control/fail` can be consumed by an unauthenticated request (server.dart) — noted, not fixed: acceptable for tests
- T8 code review 2 · Minor 1 — `if` followed by `throw` without braces in `_json` (server.dart) — noted, not fixed: style only, analyze is clean
- T8 code review 2 · Minor 2 — cwd independence not yet shown from `apps/mobile` — fixed in ad1c58f
- T8 code review 2 · Minor 3 — explicit-fixtures-dir test passes the default dir (server_test.dart) — noted, not fixed: low value
- T9 code review 1 · Minor 1 — T9 Departures bullet carried plan-sync noise and no SHA (review.md) — fixed in this record commit
- T9 code review 1 · Minor 2 — a 2xx reply with an unparseable or wrongly shaped body escapes as FormatException/TypeError instead of a domain error (supla_cloud_rest_client.dart:~148) — noted, not fixed: outside the task; candidate for the feature review
- T9 code review 1 · Minor 3 — the package_config fallback still walks up from the working directory (server.dart `_fixturesFromPackageConfig`) — noted, not fixed: only used under `flutter test`; `bin/serve.dart` takes the primary path
- T9 code review 1 · Minor 4 — "4xx on a read → ServerError" is not stated in design §5.3 Errors — noted, not fixed: reasonable reading of the design; document if the design is revised
- T10 code review 1 · Minor 1 — debug network config test does not assert `includeSubdomains="false"` (android_config_test.dart, last test) — noted, not fixed: the XML sets it and Android's default is false; add with the next change to that test
- T10 code review 1 · Minor 2 — `save` writes two keys in sequence; a failed second write leaves a lone baseUrl (secure_access_token_store.dart:24-27) — noted, not fixed: `load()` returns null then, covered by a test
- T11 code review 1 · Important 1 — `refreshNow()` dropped while a refresh is in flight, so the refresh after a 202 could wait 10–60 s (poll_controller.dart:57,63-65) — fixed in bafb3ae
- T11 code review 1 · Minor 1 — `catch (_)` swallowed every error and kept none, so the UI could not tell NotReachable from Unauthorized (poll_controller.dart:70-71) — fixed in bafb3ae
- T11 code review 1 · Minor 2 — wiring contract (polls only after didPush/onTopRoute) not documented (poll_controller.dart:22) — fixed in bafb3ae
- T11 code review 1 · Minor 3 — no tests for dispose during a refresh, bindLifecycle, or pause during a refresh (poll_controller_test.dart) — noted, not fixed: covered by the screen wiring tests in T13–T15
- T11 code review 2 · Minor 1 — an `Error` thrown by the refresh callback stops the cadence and leaves `_queued` set until the next trigger (poll_controller.dart:80-90) — noted, not fixed: programming bugs should fail loudly
- T11 code review 2 · Minor 2 — `refreshNow` doc does not mention queueing (poll_controller.dart:62) — noted, not fixed: wording only
- T11 code review 2 · Minor 3 — dispose, bindLifecycle and pause-during-refresh still untested — noted, not fixed: same as round 1 Minor 3
- T12 code review 1 · Important 1 — `confirm()` left `busy` set and showed nothing on non-domain errors (sign_in_controller.dart:68-83) — fixed in f726fe9
- T12 code review 1 · Important 2 — no tests for the busy guard or for NotReachable/ServerError messages (sign_in_screen_test.dart) — fixed in f726fe9
- T12 code review 1 · Minor 1 — `_paste` had no `mounted` check after its awaits (sign_in_screen.dart:34-43) — fixed in f726fe9
- T12 code review 1 · Minor 2 — confirmation showed only the full URL, so a userinfo address could mislead (sign_in_screen.dart:78-82) — fixed in f726fe9: host shown as the title, userinfo addresses refused
- T12 code review 1 · Minor 3 — edits while `busy` are not ignored (sign_in_controller.dart:40-44, 81-85) — noted, not fixed: low impact
- T12 code review 2 · Minor 1 — userinfo rejection sits in the controller, better in `DecodeCloudAccount` (sign_in_controller.dart:50-53) — noted, not fixed: candidate for the feature review
- T12 code review 2 · Minor 2 — "This token's address looks suspicious" also shows for a typed URL (sign_in_controller.dart) — noted, not fixed: wording only
- T12 code review 2 · Minor 3 — edits while `busy` still not ignored — noted, not fixed: same as round 1 Minor 3
- T13 code review 1 · Important 1 — a poll started before the PATCH cleared a shutter's pending on pre-action state (channel_list_controller.dart:57-70) — fixed in b4c338f
- T13 code review 1 · Important 2 — Unauthorized during polling did not stop polling and re-fired `onUnauthorized` each interval (channel_list_controller.dart:50-53,77-80) — fixed in b4c338f
- T13 code review 1 · Minor 1 — unreachable `ActionRejected` branch in `_handle` (channel_list_controller.dart:84-85) — fixed in b4c338f: kept as a documented no-op because the sealed switch must be exhaustive
- T13 code review 1 · Minor 2 — nobody disposes the controller and its lifecycle listener (channel_list_screen.dart) — fixed in b4c338f: ownership documented; T15 disposes it
- T13 code review 1 · Minor 3 — `MaterialBanner` with a placeholder action (channel_list_screen.dart:~68) — noted, not fixed: works; simplify when the screen is next touched
- T13 code review 1 · Minor 4 — offline grey covers only the value line; pending on an offline channel untested (channel_tile.dart) — noted, not fixed: meets design §5.3 Offline
- T13 code review 1 · Minor 5 — test-first not followed in the first commit (pending_tracker_test.dart, channel_list_screen_test.dart) — noted, not fixed: the fix loop ran red-then-green for each change
- T13 code review 2 · Minor 1 — generation tests use hardcoded values; first-load generation 0 not covered (pending_tracker_test.dart) — noted, not fixed: trivial
- T13 code review 2 · Minor 2 — after Unauthorized only `didPopNext` restarts polling — noted, not fixed: T15 navigates to sign-in by replacing the route
- T14 code review 1 · Important 1 — no widget test of the polling hand-off with a real RouteObserver and Navigator (thermostat_screen_test.dart) — fixed in e3afb31: test added, the hand-off was already correct
- T14 code review 1 · Important 2 — no test shows SetTemperature routes through SetThermostatTemperature (channel_list_controller.dart:75-80) — fixed in e3afb31: spy test added
- T14 code review 1 · Minor 1 — stepper did not snap to the 0.5 °C grid and could not reach an off-grid range bound (thermostat_screen.dart:53-54, 86-93) — fixed in e3afb31
- T14 code review 1 · Minor 2 — chosen value kept after a remote target change (thermostat_screen.dart:35) — fixed in e3afb31
- T14 code review 1 · Minor 3 — Confirm enabled with an unchanged target (thermostat_screen.dart:103) — fixed in e3afb31
- T14 code review 1 · Minor 4 — null target with no range has no useful starting value (thermostat_screen.dart) — noted, not fixed: the stepper is disabled then
- T14 code review 2 · Minor 1 — chosen-value reset happens inside `build` (thermostat_screen.dart:~67-72) — noted, not fixed: works without setState
- T14 code review 2 · Minor 2 — Confirm is enabled for an off-grid target without a step — noted, not fixed: sends the snapped value, intended
- T15 code review 1 · Important 1 — a throwing `store.load()` left the app on the start-up spinner (app.dart:62-69) — fixed in 2392015
- T15 code review 1 · Important 2 — a throwing `SignOut` left the user on the list with a dead Sign out button (app.dart:108-113) — fixed in 2392015
- T15 code review 1 · Minor 1 — the RouteObserver test checks registration only, not that the same instance reaches ChannelListScreen (app_test.dart:151-155) — noted, not fixed: the push/pop hand-off is tested in thermostat_screen_test.dart
- T15 code review 1 · Minor 2 — `_PerAccountVerifier` plus the client record add some indirection (app.dart) — noted, not fixed: one client per account is the design
- T15 code review 1 · Minor 3 — relaunch with a stored account and a 401 not verified on the device — noted, not fixed: covered by widget tests; T17's Patrol suite runs them on the emulator
- T15 code review 2 · Minor 1 — if clearing fails on a user sign-out, the token stays and the next launch reopens the list (app.dart `_leave`) — noted, not fixed: accepted trade-off, no error text shown
- T15 code review 2 · Minor 2 — RouteObserver test still checks registration only — noted, not fixed: same as round 1 Minor 1
- T16 code review 1 · Minor 1 — the live test proves a 2xx, not exactly 202 (supla_cloud_live_test.dart:58) — noted, not fixed: recorded in the T16 departure
- T17 code review 1 · Important 1 — 'stop a shutter' could not fail because STOP was not observable (app_test.dart) — fixed in 7f8d011
- T17 code review 1 · Minor 1 — offline test took every device offline, so a disable-everything bug would pass (app_test.dart) — fixed in 7f8d011
- T17 code review 1 · Minor 2 — `ux` recipe did not wait for the killed fake cloud (justfile) — fixed in 7f8d011
- T17 code review 1 · Minor 3 — `ux` recipe did not print the fake cloud log when it failed to start (justfile) — fixed in 7f8d011
- T17 code review 1 · Minor 4 — CI uses Java 17, local builds Java 21 (ux.yml) — noted, not fixed: both build
- T17 CI run 43161035178 · Important 1 — emulator could not create its userdata partition on the hosted runner (5.4 GB free, 7.4 GB needed) (ux.yml) — fixed in 53f98c3
- T17 CI run 43162688005 · Important 1 — the hosted runner (2 cores, ~7 GB RAM) was shut down during the first Gradle build with the emulator running (ux.yml) — design change: run the emulator suite locally until a self-hosted runner exists (feature ci-aws-runner); `ux.yml` becomes manual-trigger only — accepted, design revision 3
- T17 CI fix review · Minor 1 — `$AGENT_TOOLSDIRECTORY` would expand to `/CodeQL` if unset (ux.yml:19) — noted, not fixed: always set on hosted runners
- T17 CI fix review 2 · Minor 1 — Kotlin compile daemon has no own memory cap (ux.yml:30-33) — noted, not fixed: it inherits the Gradle cap; run 43164468009 on b81075f passed 5/5 with it
- T17 code review 3 · Minor 1 — the top comment of ux.yml is 174 characters on one line (ux.yml:1) — noted, not fixed: accurate; shorten when the runner feature rewrites the workflow
- T18 code review 1 · Minor 1 — in ci.yml gitleaks and Trivy run after `just ci` without `if: ${{ !cancelled() }}`, so a failing test run skips both scans (ci.yml:32-41) — noted, not fixed: the job still fails; candidate for the feature review
- T18 code review 1 · Minor 2 — `Reviewed-at` names the commit before the review commit (pipeline-review.md:3) — noted, not fixed: a file cannot name its own commit
- feature review 1 · Critical 1 — release builds have no INTERNET permission in the main manifest (AndroidManifest.xml:1) — added as T19
- feature review 1 · Important 1 — an unparseable or wrongly shaped 2xx body escapes as FormatException/TypeError: endless spinner, polling stops (supla_cloud_rest_client.dart:153) — added as T20
- feature review 1 · Minor 1 — CI scans skipped after failing tests (ci.yml:32) — added as T24
- feature review 1 · Minor 2 — user-info rejection belongs in DecodeCloudAccount (sign_in_controller.dart:51) — added as T21
- feature review 1 · Minor 3 — Unauthorized text doubled on sign-in (sign_in_controller.dart:90) — added as T21
- feature review 1 · Minor 4 — ChannelFunction.isControllable/offers used only by tests; the tile repeats the mapping (channel_function.dart:24) — added as T22
- feature review 1 · Minor 5 — temperature formatting and pending texts duplicated (thermostat_screen.dart:136, channel_tile.dart:78) — added as T22
- feature review 1 · Minor 6 — no error banner on the thermostat screen (thermostat_screen.dart:50) — added as T22
- feature review 1 · Minor 7 — tile "Not confirmed" and 4xx-on-read mapping untested (channel_list_screen_test.dart, supla_cloud_rest_client_test.dart) — added as T20
- feature review 1 · Minor 8 — design change: design §6 omits DecodeCloudAccount and §5.3 omits "4xx on a read → ServerError" (design.md) — accepted, design revision 4 (approved 2026-11-12)
- feature review 1 · Minor 9 — two http.Clients per sign-in, never closed (app.dart:90) — added as T23
- feature review 1 · Minor 10 — empty token accepted on sign-in (sign_in_controller.dart:47) — added as T21
- feature review 1 · Minor 11 — leftover .gitkeep files, template comments and TODOs, app label (pubspec.yaml:3, build.gradle.kts:18) — added as T25
- feature review 1 · Minor 12 — Patrol test duplicates the composition-root client factory (app_test.dart:72) — added as T23
- feature review 1 · Minor 13 — misleading comment, long ux.yml comment, stale setup-guide notes (refresh_channel_states.dart:10, ux.yml:1, development-setup.md:7) — added as T25
- feature review 1 · Minor 14 — ci-aws-runner research brief committed on this branch (f9bef62) — noted, not fixed: engineer keeps it here
- T19 code review 1 — PASS, no findings (release APK built, 50.2 MB)
- T20 code review 1 · Minor 1 — the two catch clauses in `_read` throw the same `ServerError` (supla_cloud_rest_client.dart:128-132) — noted, not fixed: Dart has no multi-catch
- T20 code review 1 · Minor 2 — no tests for an empty 2xx body on a read or a non-string `scope` (supla_cloud_rest_client_test.dart:~290) — noted, not fixed: covered by the same `_read` mapping; candidate for the feature review
- T20 code review 1 · Minor 3 — the first-load widget test uses the fake repository, not the adapter path (channel_list_screen_test.dart) — noted, not fixed: the integration tests cover the adapter side
- T21 code review 1 · Minor 1 — the empty-token test matches `textContaining('Paste')` with `findsWidgets`, which a field hint could satisfy (sign_in_screen_test.dart:~295) — noted, not fixed: the `save.saved` check proves no request; candidate for the feature review
- T21 — implementer wrote code and tests together; the reviewer confirmed the new tests fail against the parent's `lib`
- T22 code review 1 · Minor 1 — the tile probes `offers` with sample actions (`Stop()`, `TurnOn()`, `SetTemperature(0)`) instead of a direct function check; `isControllable` unused, so feature review Minor 4 is only partly addressed (channel_tile.dart) — noted, not fixed: the task allows `offers`; 960/970 stay read-only
- T22 code review 1 · Minor 2 — the error `MaterialBanner` is duplicated between thermostat_screen.dart and channel_list_screen.dart — noted, not fixed: optional; candidate for the feature review
- T22 code review 1 · Minor 3 — humidity "unknown" and the tile's temperature strings stay inline in channel_tile.dart — noted, not fixed: outside the stated scope
- T23 code review 1 · Minor 1 — pending-client paths untested: failed sign-in then a different token, leaving sign-in with an unused client, stored-account start then sign-out (app_test.dart) — noted, not fixed: traced correct by the reviewer; candidate for the feature review
- T23 code review 1 · Minor 2 — no adapter-level test of `close()` (supla_cloud_rest_client.dart:29) — noted, not fixed: a closed client's `ClientException` already maps to `NotReachable`
- T23 code review 1 · Minor 3 — `_pendingAccount` and `_pending` could be one nullable record; reset duplicated in `_dropPending` (app.dart:59) — noted, not fixed: style
- T24 code review 1 — PASS, no findings (push CI run 43169744456 passed)
- T25 — the implementer stopped on a login error mid-task and was resumed; its uncommitted edits were checked and finished in the same run
- T25 code review 1 · Minor 1 — the setup guide still names plan tasks: "Once T2 has run", "(from T3)" (development-setup.md:45, 121, 136) — noted, not fixed: harmless history; candidate for the feature review
- T25 code review 1 · Minor 2 — the ux.yml part of feature review Minor 13 is outside T25's Files — noted, no change needed: T24 already shortened it
- feature review 2 · Important 1 — a 2xx body with invalid UTF-8 or a malformed Content-Type still throws FormatException from `response.body`, before `_read`'s try (supla_cloud_rest_client.dart:130-137, 179) — added as T26
- feature review 2 · Important 2 — design change: the `ServerError` doc says "5xx answer." but since revision 4 it also covers other 4xx on a read and an unparseable 2xx (errors.dart:25) — engineer chose to fix the comment only (revision 4 already declares the behaviour); folded into T26
- feature review 2 · Minor 1 — `ChannelFunction.isControllable` and `PollController.lastError`/notifications have no production user (channel_function.dart:24, poll_controller.dart:11, 27-33, 93) — added as T27
- feature review 2 · Minor 2 — the error `MaterialBanner` and "spinner unless banner" body are copied in both screens (thermostat_screen.dart:60-71, channel_list_screen.dart:74-92) — added as T27
- feature review 2 · Minor 3 — the empty-token test's `textContaining('Paste')` always matches (sign_in_screen_test.dart:~296) — added as T28
- feature review 2 · Minor 4 — the pending-client paths in app.dart are untested (app.dart:120-133) — added as T28
- feature review 2 · Minor 5 — the setup guide still says "Once T2 has run" and "(from T3)" (development-setup.md:45, 121, 136) — added as T29
- feature review 2 · Minor 6 — `just check`'s `dart format .` rewrites the generated Patrol bundle while `just ux` runs (justfile:105) — added as T29
- T26 code review 1 · Important 1 — a 2xx body with a non-finite number (`"shut": 1e999`) throws `UnsupportedError` from `.toInt()`, escaping `_read` (supla_cloud_rest_client.dart:99-107, 131-136) — fixed in dde08b1 (`on Object` scoped to decode and parse, plus a test)
- T26 code review 1 · Minor 1 — the malformed Content-Type test used `{}`, which fails via TypeError anyway — fixed in dde08b1 (body `[]`; see Departures)
- T26 code review 1 · Minor 2 — the undecodable-202 test asserted nothing — fixed in dde08b1 (`expectLater(..., completes)`)
- T26 code review 1 · Minor 3 — `_send` returns `List<int>`, `Uint8List` would be exact — noted, not fixed: trivial
- T26 code review 1 · Minor 4 — `CertificateException` is not mapped to `NotReachable` (not a 2xx case) — noted, not fixed: outside T26
- T26 code review 2 · Minor 1 — `on Object` also catches `Error`s such as OutOfMemoryError — noted, not fixed: intended and commented
- T26 code review 2 · Minor 2 — the original and fix commits have near-identical subjects — noted, not fixed: history
- T26 code review 2 · Minor 3 — no departure entry for the changed Content-Type test — fixed: Departures bullet added
- T27 code review 1 · Minor 1 — imports in thermostat_screen.dart are not alphabetical (thermostat_screen.dart:6-7) — noted, not fixed: the analyzer accepts it
- T27 code review 1 · Minor 2 — the `isControllable` guard in `_trailing` is redundant with `offers` (channel_tile.dart:82-84) — noted, not fixed: the task asked for it; it keeps `isControllable` in use
- T28 code review 1 — PASS, no findings (the teardown substitute checked against app.dart)
- T29 code review 1 · Minor 1 — an untracked, not-ignored Dart file escapes the format check until `git add` (justfile:3) — noted, not fixed: CI and commits see tracked files
- feature review 3 · Minor 1 — the ServerError banner says "had a server error" though ServerError now also covers 4xx reads and unparseable 2xx (channel_list_controller.dart:103) — noted, not fixed: close enough; candidate for a later wording pass
- feature review 3 · Minor 2 — `_send` treats a 3xx on a PATCH action as accepted (supla_cloud_rest_client.dart:169-178) — noted, not fixed: the cloud does not redirect today
- feature review 3 · Minor 3 — `analysis_options.yaml` still has the `flutter create` template comments (analysis_options.yaml:1-33) — noted, not fixed: harmless leftover
- branch check 1 · Critical 1 — design change: `just check` now format-checks tracked Dart files only (T29), with no §10 entry; an untracked, not-ignored Dart file is checked only once added (justfile:3) — accepted, design revision 5 (approved 2026-11-17)
- branch check 1 · Minor 1 — pipeline-review.md predates T24 and T29; its ci.yml line citations drifted (gitleaks 32-36, Trivy 37-43) — fixed: pipeline review refreshed (Reviewed-at 332afae)
- branch check 1 · Minor 2 — ADR-0005 says "`main.dart` is the composition root"; `OstojaApp` in entry/config/app.dart builds the use cases and controllers (design §6 table agrees with the code) — noted, not fixed: wording only; the decision (hand wiring, no DI library) holds; ADR not annotated
- branch check 2 · Minor 1 — same as branch check 1 Minor 2 (ADR-0005 "`main.dart` is the composition root" wording) — noted, not fixed: wording only; ADR not annotated

## Summary

Built M1 of Ostoja: a Flutter Android app that signs in to Supla Cloud with a personal access token (host shown for
confirmation before any request), lists channels by location, polls states every 10 s while visible (60 s backoff
after 3 errors), switches on/off, drives roller shutters (reveal/shut/stop) and sets thermostat targets, with
pending/"Not confirmed by the device" feedback. Clean Architecture approach B (`lib/domain`, `lib/use_cases`,
`lib/entry`), enforced by `architecture_test.dart`. Tests: unit, widget, integration against an in-process fake cloud
(`packages/supla_fake_cloud`, sanitised recorded fixtures), a manual live suite (`just live`, sends only STOP to the
safe shutter) and a Patrol emulator suite (`just ux`, local only per ADR-0006). CI on push: `just ci`, gitleaks,
Trivy, all actions SHA-pinned. Design went through five revisions; three feature-review rounds and two branch checks.

A pull request reviewer should look first at:
- `apps/mobile/lib/entry/adapters/supla_cloud_rest_client.dart` — error mapping (every 2xx parse failure becomes
  `ServerError`, transport errors `NotReachable`, 401/403 `Unauthorized`); token never logged.
- `apps/mobile/lib/use_cases/decode_cloud_account.dart` and the sign-in screen — host confirmation, user-info and
  cleartext refusal (threats T2), clipboard clearing (T1).
- `apps/mobile/lib/entry/config/app.dart` — composition, one HTTP client per account and its closing.
- Android config: `allowBackup="false"`, backup/extraction exclusions, cleartext only to 10.0.2.2 in debug, INTERNET
  permission.
- Departures above (STOP-only live test, fake-cloud `/_control/actions`, local-only `just ux`).
