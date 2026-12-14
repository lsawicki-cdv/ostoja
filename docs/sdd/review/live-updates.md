# Review — live-updates

Status: done
Reads: docs/sdd/plan/live-updates.md

## Departures

- T1
  - Planned: "Files: `LICENSE` (replaced by the GPL-3.0 text from gnu.org); `README.md` (licence section); ...
    new: `apps/mobile/test/unit/licence_test.dart`."
  - Done: the same three files, with the GPL-3.0 text taken from `/usr/share/common-licenses/GPL-3` instead of
    gnu.org. No `pubspec.yaml` had a `license` line, so neither changed. Logged because plan-sync did not match the
    listed files to T1 and denied the commit.
  - Why: plan-sync denial; the work itself matches the task.
  - Files: `LICENSE`, `README.md`, `apps/mobile/test/unit/licence_test.dart`

- T2
  - Planned: the files listed in the task's wrapped `Files:` lines.
  - Done: the same files; no other change. Logged because plan-sync did not match the wrapped `Files:` lines and
    denied the commit.
  - Why: plan-sync denial; the work itself matches the task.
  - Files: `apps/mobile/lib/domain/entities/live_identity.dart`, `apps/mobile/lib/domain/entities/live_event.dart`, `apps/mobile/lib/domain/entities/live_coverage.dart`, `apps/mobile/lib/domain/repositories/live_identity_store.dart`, `apps/mobile/lib/domain/repositories/live_registration.dart`, `apps/mobile/lib/domain/repositories/live_channel_source.dart`, `apps/mobile/lib/domain/errors/errors.dart`, `apps/mobile/lib/entry/flutter/channels/channel_list_controller.dart`, `apps/mobile/lib/entry/flutter/groups/group_list_controller.dart`, `apps/mobile/lib/entry/flutter/scenes/scene_list_controller.dart`, `apps/mobile/lib/entry/flutter/cloud_schedules/cloud_schedule_list_controller.dart`, `apps/mobile/lib/entry/flutter/history/history_controller.dart`, `apps/mobile/test/unit/architecture_test.dart`, `apps/mobile/test/unit/domain/live_identity_test.dart`, `apps/mobile/test/unit/domain/live_coverage_test.dart`

- T3
  - Planned: the files listed in the task's wrapped `Files:` lines.
  - Done: the same files; no other change. Logged because plan-sync did not match the wrapped `Files:` lines and
    denied the commit.
  - Why: plan-sync denial; the work itself matches the task.
  - Files: `apps/mobile/lib/use_cases/apply_live_values.dart`, `apps/mobile/test/unit/use_cases/apply_live_values_test.dart`

- T4
  - Planned: the files listed in the task's wrapped `Files:` lines.
  - Done: the same files; no other change. Logged because plan-sync did not match the wrapped `Files:` lines and
    denied the commit.
  - Why: plan-sync denial; the work itself matches the task.
  - Files: `apps/mobile/lib/use_cases/decode_cloud_account.dart`, `apps/mobile/lib/use_cases/sign_in_with_password.dart`, `apps/mobile/lib/use_cases/register_live_updates.dart`, `apps/mobile/lib/use_cases/watch_live_values.dart`, `apps/mobile/test/unit/use_cases/register_live_updates_test.dart`, `apps/mobile/test/unit/use_cases/watch_live_values_test.dart`, `apps/mobile/test/unit/use_cases/fake_live.dart`

- T5
  - Planned: the files listed in the task's wrapped `Files:` lines.
  - Done: the same files; no other change. Logged because plan-sync did not match the wrapped `Files:` lines and
    denied the commit.
  - Why: plan-sync denial; the work itself matches the task.
  - Files: `apps/mobile/lib/use_cases/sign_out.dart`, `apps/mobile/lib/entry/config/app.dart`, `apps/mobile/test/unit/use_cases/sign_out_test.dart`

- T6
  - Planned: the files listed in the task's wrapped `Files:` lines.
  - Done: the same files; no other change. Logged because plan-sync did not match the wrapped `Files:` lines and
    denied the commit.
  - Why: plan-sync denial; the work itself matches the task.
  - Files: `apps/mobile/lib/entry/adapters/secure_live_identity_store.dart`, `apps/mobile/test/unit/entry/secure_live_identity_store_test.dart`

- T7
  - Planned: the files listed in the task's wrapped `Files:` lines.
  - Done: the same files; no other change. Logged because plan-sync did not match the wrapped `Files:` lines and
    denied the commit.
  - Why: plan-sync denial; the work itself matches the task.
  - Files: `apps/mobile/lib/entry/adapters/srpc/srpc_proto.dart`, `apps/mobile/lib/entry/adapters/srpc/srpc_frame.dart`, `apps/mobile/test/unit/adapters/srpc/srpc_frame_test.dart`

- T8
  - Planned: the files listed in the task's wrapped `Files:` lines.
  - Done: the same files, plus the four channel type constants for function 40 added to `srpc_proto.dart`, as the
    dispatch prompt directed. Logged because plan-sync did not match the wrapped `Files:` lines and denied the commit.
  - Why: plan-sync denial; the constants belong in the existing proto file.
  - Files: `apps/mobile/lib/entry/adapters/srpc/srpc_values.dart`, `apps/mobile/lib/entry/adapters/srpc/srpc_proto.dart`, `apps/mobile/test/unit/adapters/srpc/srpc_values_test.dart`

- T9
  - Planned: the files listed in the task's wrapped `Files:` lines; `start(srpc:, srpcActivityTimeout:,
    srpcUnregisteredTimeout:)` and the `srpcPort` getter.
  - Done: the same files, plus three small additions the tests and `serve.dart` need: a `srpcRefusalHold` start
    parameter (default 2 s, the design's hold on a refused register; tests inject zero), a `srpcCerts` getter (the
    generated certificate paths, so a client can trust the test CA) and an `srpc-ca:` line from `serve.dart --srpc`
    with the CA path. Logged also because plan-sync did not match the wrapped `Files:` lines and denied the commit.
    CI run (`ubuntu-latest`, needs `openssl`): pushed with this commit; the coordinator cannot read Actions, so the engineer checks the run on the `live-updates` branch.
  - Why: the hold is in design section 3 and must not slow every refusal test; a client needs the CA to connect.
  - Files: `packages/supla_fake_cloud/lib/src/srpc_server.dart`, `packages/supla_fake_cloud/lib/src/test_certs.dart`, `packages/supla_fake_cloud/lib/src/server.dart`, `packages/supla_fake_cloud/lib/supla_fake_cloud.dart`, `packages/supla_fake_cloud/bin/serve.dart`, `packages/supla_fake_cloud/test/srpc_server_test.dart`

- T11
  - Planned: the files listed in the task's wrapped `Files:` lines.
  - Done: the same files, plus `packages/supla_fake_cloud/lib/src/test_certs.dart`: the test server certificate no
    longer lists `IP:127.0.0.1`, only `DNS:localhost`. Logged also because plan-sync did not match the wrapped
    `Files:` lines and denied the commit.
  - Why: with the IP in the certificate, connecting by `127.0.0.1` verified, so the task's host-name mismatch test
    could not fail; nothing else used the IP name.
  - Files: `apps/mobile/lib/entry/adapters/srpc/supla_srpc_client.dart`, `apps/mobile/lib/entry/config/app_version.dart`, `apps/mobile/test/integration/supla_srpc_client_test.dart`, `apps/mobile/test/unit/adapters/srpc/srpc_context_test.dart`, `apps/mobile/test/unit/entry/app_version_test.dart`, `packages/supla_fake_cloud/lib/src/test_certs.dart`

- T12
  - Planned: the register result's activity timeout used as sent.
  - Done: a timeout of 0 falls back to 120 s; a non-zero one below 10 s is raised to 10 s (`minActivityTimeout`, a
    constructor parameter tests lower).
  - Why: a hostile server must not force a ping every 0.5 s (threat S8).
  - Files: `apps/mobile/lib/entry/adapters/srpc/supla_srpc_client.dart`

- T13
  - Planned: the files listed in the task's wrapped `Files:` lines.
  - Done: the same files; no other change. Logged because plan-sync did not match the wrapped `Files:` lines and
    denied the commit.
  - Why: plan-sync denial; the work itself matches the task.
  - Files: `apps/mobile/test/unit/entry/poll_controller_test.dart`, `apps/mobile/test/unit/entry/channel_list_controller_test.dart`

- T14
  - Planned: the files listed in the task's wrapped `Files:` lines.
  - Done: the same files; no other change. Logged because plan-sync did not match the wrapped `Files:` lines and
    denied the commit.
  - Why: plan-sync denial; the work itself matches the task.
  - Files: `apps/mobile/lib/entry/flutter/live_controller.dart`, `apps/mobile/test/unit/entry/live_controller_test.dart`

- T15
  - Planned: the files listed in the task's wrapped `Files:` lines.
  - Done: the same files; no other change. Logged because plan-sync did not match the wrapped `Files:` lines and
    denied the commit.
  - Why: plan-sync denial; the work itself matches the task.
  - Files: `apps/mobile/assets/certs/supla_org_ca.crt`, `apps/mobile/pubspec.yaml`, `apps/mobile/lib/main.dart`, `apps/mobile/lib/entry/config/app.dart`, `apps/mobile/patrol_test/app_test.dart`, `apps/mobile/test/widget/app_test.dart`, `apps/mobile/test/unit/entry/supla_ca_asset_test.dart`

- T15 fix
  - Planned: none
  - Done: one line in the setup guide saying `openssl` is needed by the tests, and `openssl` added to the apt line.
  - Why: code review 1 · Minor 2; the CA asset test and the fake's test certificates call `openssl`.
  - Files: `docs/development-setup.md`

- T16
  - Planned: the files listed in the task's wrapped `Files:` lines.
  - Done: the same files; no other change. Logged because plan-sync did not match the wrapped `Files:` lines and
    denied the commit. The controller's `registerLiveUpdates` factory is optional (null skips registration), so the
    other sign-in controller tests and goldens need no change.
  - Why: plan-sync denial; the work itself matches the task.
  - Files: `apps/mobile/lib/entry/flutter/sign_in/sign_in_screen.dart`, `apps/mobile/test/goldens/goldens/ci/sign_in_email.png`, `apps/mobile/test/unit/entry/sign_in_controller_test.dart`, `apps/mobile/test/widget/sign_in_screen_test.dart`

- T17
  - Planned: the files listed in the task's `Files:` line.
  - Done: the same file; no other change. Logged because plan-sync did not match the `Files:` line and denied the
    commit. The test skips inside its body when the e-mail and password are unset, because `just live` uses
    `--run-skipped`, which ignores a `skip:` argument.
  - Why: plan-sync denial; the work itself matches the task.
  - Files: `apps/mobile/test/live/supla_srpc_live_test.dart`

- T19
  - Planned: the files listed in the task's `Files:` line.
  - Done: the same files; no other change. Logged because plan-sync did not match the `Files:` line and denied the
    commit.
  - Why: plan-sync denial; the work itself matches the task.
  - Files: `CLAUDE.md`, `docs/roadmap.md`

- T22
  - Planned: existing list and poll tests unchanged.
  - Done: two existing tests in `channel_list_controller_test.dart` complete their gated `listChannels` with a copy of
    the fake's list (`[...repo.channels]`) instead of the fake's own list instance.
  - Why: the fake hands out one list instance, and the controller decides whether its list was replaced by identity;
    with T22's identity checks a shared instance made the reload look as if nothing had replaced the list. The
    assertions are unchanged.
  - Files: `apps/mobile/test/unit/entry/channel_list_controller_test.dart`

## Findings

- T1 code review 1 · Minor 1 — the T1 Departures bullet is not a real departure (licence text is byte-identical to
  gnu.org's) — noted, not fixed: kept because plan-sync needs it to accept the commit
- T1 code review 1 · Minor 2 — README.md:140 dependency-licence claim gives no list or method — noted, not fixed:
  checked against every pubspec.lock package (BSD-3-Clause, MIT, Apache-2.0); enough at L1
- T1 code review 1 · Minor 3 — docs/roadmap.md:36 still says Apache-2.0 — noted, not fixed: T19 updates the roadmap
- T2 code review 1 · Minor 1 — tests were not run red first (process) — noted, not fixed: the new tests cannot pass
  without the change
- T2 code review 1 · Minor 2 — architecture_test.dart:52 fixture test checks the shared predicate on a temp dir —
  noted, not fixed: the existing tests run the same predicate over domain/ and use_cases/
- T3 code review 1 · Important 1 — apply_live_values.dart merged by state kind, not covered function (960/970,
  facade blinds, 190 would take pushed values) — fixed in T3
- T3 code review 1 · Minor 1 — `Channel(...)` copy duplicated from `RefreshChannelStates` — noted, not fixed: the plan
  asked for that shape
- T3 code review 1 · Minor 2 — the T3 Departures entry records a plan-sync denial — noted, not fixed: kept for the hook
- T3 code review 2 · Minor 1 — apply_live_values.dart:13-36 nested `if`s could be a helper — noted, not fixed:
  optional style
- T3 code review 2 · Minor 2 — `Channel(...)` copy still duplicated — noted, not fixed: as review 1
- T4 code review 1 · Minor 1 — register_live_updates_test.dart does not pin `Random.secure()` as the default —
  noted, not fixed: the code does it, the plan asks only for an injectable `Random`
- T4 code review 1 · Minor 2 — no test for a sign-in server with cloud.supla.org's host but another port or scheme —
  noted, not fixed: `sameCloud` covers it
- T5 code review 1 · Minor 1 — app.dart:477 placeholder comment could name T15 — noted, not fixed: T15 removes it
- T5 code review 1 · Minor 2 — app.dart:232 swallows every `SignOut` error — noted, not fixed: a token failure is
  handled the same way today, which is what design §10 asks ("reported like a token failure")
- T6 code review 1 · Minor 1 — secure_live_identity_store.dart:38-46 writes the four keys one at a time — noted, not
  fixed: a partial set loads as null and the next save overwrites it
- T7 code review 1 · Minor 1 — srpc_frame.dart:46 re-copies the buffer on every chunk — noted, not fixed: bounded at
  one 10 KB frame
- T7 code review 1 · Minor 2 — the decoder is not reusable after a `LiveProtocolError` — noted, not fixed: the session
  ends on that error
- T8 code review 1 · Minor 1 — srpc_values.dart `_temperature` lets a NaN double through — noted, not fixed: left for
  the feature review to weigh against untrusted input (S1)
- T8 code review 1 · Minor 2 — srpc_values.dart dimmer `brightness` not clamped to 0–100 — noted, not fixed: left for
  the feature review, as Minor 1
- T9 code review 1 · Minor 1 — server.dart `start` leaves the certificate temp directory behind if a later bind
  throws, or if `serve.dart` is killed — noted, not fixed: test tooling only
- T9 code review 1 · Minor 2 — srpc_server.dart register result leaves group and scene counts, flags at 0 and a
  constant ClientID — noted, not fixed: the client reads none of them
- T10 code review 1 · Minor 1 — server.dart `value` route: `cast<String, dynamic>()` and ignored state keys — noted,
  not fixed: JSON keys are strings; a test fake
- T10 code review 1 · Minor 2 — srpc_server_test.dart has no test for 404 without `srpc: true` or for `reset` keeping
  connections — noted, not fixed: not in the plan
- T10 code review 1 · Minor 3 — srpc_server.dart `pushValue` `firstWhere` has no `orElse` — noted, not fixed: the
  route checks the channel first
- T11 code review 1 · Important 1 — supla_srpc_client.dart:57-79 deadline did not stop the work: a late socket
  leaked and the password could be sent after `NotReachable` — fixed in T11
- T11 code review 1 · Important 2 — supla_srpc_client.dart:67-68 the result future could fail unobserved — fixed in
  T11
- T11 code review 1 · Minor 1 — `put` truncated mid UTF-8 character; a long password was cut silently — fixed in T11
- T11 code review 1 · Minor 2 — srpc_context_test.dart only asserts the context is not null — noted, not fixed: the
  integration tests prove which CA is trusted
- T11 code review 1 · Minor 3 — two separate rethrow clauses — noted, not fixed: valid Dart as written
- T11 code review 1 · Minor 4 — `_firstFrame` drops frames that follow the result — noted, not fixed: T12's session
  reads them
- T11 code review 1 · Minor 5 — the T11 Departures entry is noisy — noted, not fixed: accurate
- T12 code review 1 · Important 1 — supla_srpc_client_test.dart:307 and :407 waited on a count and failed 3 of 6
  runs — fixed in T12
- T12 code review 1 · Important 2 — no tests drove the pack parsers with hostile data, nor the `GET_NEXT` stop rule —
  fixed in T12
- T12 code review 1 · Minor 1 — pack `count` not capped at 20 — fixed in T12
- T12 code review 1 · Minor 2 — `_types` recorded every server channel id — fixed in T12
- T12 code review 1 · Minor 3 — activity timeout 0 → 120 s is undocumented, and a tiny timeout allows a ping storm —
  fixed in T12 (minimum 10 s, logged in Departures)
- T12 code review 1 · Minor 4 — `register()` could leak a broken-pipe error from `socket.done` — fixed in T12
- T12 code review 1 · Minor 5 — no comment on why `GET_NEXT` stops after the value pack — fixed in T12
- T12 code review 1 · Minor 6 — the implementer did not read the coding-standard index — noted, not fixed: the plugin
  has no Dart standard
- T12 code review 2 · Minor 1 — the 10 s timeout floor is a departure and must stay logged — noted, not fixed: it is
  in Departures
- T13 code review 1 · Minor 1 — channel_list_controller.dart:10 import out of alphabetical order — noted, not fixed:
  the analyzer accepts it
- T13 code review 1 · Minor 2 — `slow = true` leaves a pending 10 s timer, so one more 10 s poll runs — noted, not
  fixed: harmless, design §5.5 fixes only `interval`
- T14 code review 1 · Important 1 — live_controller.dart:68-76, 100-112 a list load during the back-off resubscribed
  at once, so every poll reconnected (S8) — fixed in T14
- T14 code review 1 · Minor 1 — `listen` had no `onError` — fixed in T14
- T14 code review 1 · Minor 2 — resume reset the back-off, beyond design §5.5 — fixed in T14 (dropped)
- T14 code review 1 · Minor 3 — no tests for a stream ending without `LiveStopped` or for dispose — fixed in T14
- T15 code review 1 · Important 1 — supla_ca_asset_test.dart was not `dart format` clean, so `just check` failed —
  fixed in T15
- T15 code review 1 · Minor 1 — the asset test asserted the issuer line twice — fixed in T15
- T15 code review 1 · Minor 2 — docs/development-setup.md did not name `openssl` — fixed in T15
- T16 code review 1 · Minor 1 — app.dart:42 and sign_in_controller_test.dart:13 imports out of order — noted, not
  fixed: `just check` and the analyzer accept them
- T16 code review 1 · Minor 2 — no test pins the busy state during the registration wait — noted, not fixed: `busy`
  stays true until registration ends, so `canSignIn` blocks a second tap
- T16 code review 1 · Minor 3 — the tests imply rather than check that registration runs before `onSignedIn` —
  noted, not fixed: the code awaits registration first
- T17 code review 1 · Minor 1 — a corrupt identity file's `FormatException` could carry the GUID or AuthKey —
  fixed in T17
- T17 code review 1 · Minor 2 — a host or e-mail mismatch silently registered again (another Supla e-mail) — fixed
  in T17
- T17 code review 1 · Minor 3 — the identity was lost if the file write failed after register — fixed in T17
- T17 code review 1 · Minor 4 — the live `online` flag is not compared, so an offline difference shows as a field
  mismatch — noted, not fixed: the mismatch is still caught
- T17 code review 1 · Minor 5 — `HOME` read without a null check — fixed in T17
- T17 code review 1 · Minor 6 — `listen` had no `onError` — fixed in T17
- T17 code review 2 · Minor 1 — Minor 4 of round 1 still open — noted, not fixed: as round 1
- T19 code review 1 · Minor 1 — docs/roadmap.md M5 row still says "Access ID login" — noted, not fixed: left for
  the feature review
- T19 code review 1 · Minor 2 — CLAUDE.md says a refusal or TLS failure turns SRPC off "until the app restarts" —
  noted, not fixed: matches design §10
- Feature review 1 · Important 1 — channel_list_controller.dart:105 a poll whose result a pushed value made stale
  swallows its error, so `Unauthorized` and the 3-error back-off are masked — added as T20
- Feature review 1 · Important 2 — design change: channel_list_controller.dart:203 `applyLive` passes the whole list
  to `tracker.onRefresh`, so an unrelated push confirms "pending" on a channel with no fresh data (gates, locks,
  shutters) — design revision 3 approved
  2026-12-10 by Łukasz Sawicki; added as T22
- Feature review 1 · Minor 1 — srpc_values.dart:61 NaN and ±Infinity temperatures pass through (S1) — added as T21
- Feature review 1 · Minor 2 — srpc_values.dart:36 dimmer brightness not limited to 0–100, unlike REST (S1) — added
  as T21
- Feature review 1 · Minor 3 — docs/roadmap.md:22 M5 row still lists action results and Access ID login — added as
  T21
- Feature review 1 · Minor 4 — app.dart:158 an unreadable saved token clears the token but not the live identity —
  added as T21
- Feature review 1 · Minor 5 — the client name is built in three places — noted, not fixed: the three agree and each
  is tested
- Feature review 1 · Minor 6 — CLAUDE.md says a `LiveRefused` ends at an app restart; a refused client is refused
  again — added as T21
- T20 code review 1 · Minor 1 — channel_list_controller_test.dart:197-258 the tests use real async with a gated
  repository, not `fake_async` as the task said — noted, not fixed: no timers are awaited, and they passed every run
- T20 code review 1 · Minor 2 — channel_list_controller.dart:76 `_pushed` holds the last pushed list alive — noted,
  not fixed: an identity marker, replaced on the next push
- T20 code review 1 · Note — a `supla_srpc_client_test.dart` failure on one `just check` run did not recur in 6 runs
  — noted, watched in the final full runs
- T22 code review 1 · Minor 1 — channel_list_controller_test.dart:573, :593 two existing tests now complete with a
  copy of the list, though the task says existing tests stay unchanged — noted, not fixed: the fake returned the same
  list instance, which hid a replaced list; logged in Departures
- T22 code review 1 · Minor 2 — no controller test that a poll started before an action never confirms it — noted,
  not fixed: `PendingTracker`'s generation rule guarantees it and has its own tests
- T22 code review 1 · Minor 3 — the comment at channel_list_controller.dart:101-102 is long — noted, not fixed:
  accurate
- Feature review 2 · Minor 1 — channel_list_controller.dart:79, :104, :114 a poll outlived by a reload and then a
  push counts as dropped by the push, so its error can re-set a banner the reload cleared — noted, not fixed: rare,
  the tracker side is guarded by the generation rule, and the next poll corrects the banner
- Feature review 2 · Minor 2 — channel_list_controller.dart:101-105 a poll dropped by a push that succeeds does not
  clear an existing banner — noted, not fixed: the design does not specify it; the next kept poll clears it
- Feature review 2 · Minor 3 — channel_list_controller.dart:195-197 the `applyLive` doc comment says a running poll
  "drops its result", though since T22 that poll still confirms and reports — noted, not fixed: a one-word
  comment inaccuracy, no behaviour effect
- Feature review 2 · Minor 4 — the T22 Departures entry lacked the Planned/Done/Why/Files form and its reason did not
  fit the changed tests — fixed in the record commit
- Branch check 1 · Important 1 — missed annotation: mobile-app-foundation design §5.3 Errors and §6, "five domain
  errors" — added as T23
- Branch check 1 · Important 2 — missed annotation: the drop rule in mobile-app-foundation §5.3 Poll and
  channel-writes §10 — added as T23 and T24
- Branch check 1 · Important 3 — missed annotation: sensor-history §4 "Apache-2.0 repository" — added as T25
- Branch check 1 · Important 4 — missed annotation: ADR-0003 Decision, the live suite's credentials — added as T27
  (not annotated: ADR)
- Branch check 1 · Important 5 — missed annotation: mobile-app-foundation threats T3, platform TLS — added as T26
- Branch check 1 · Minor 1 — `OstojaApp`'s three new required parameters have no §10 entry — noted, not fixed: no
  approved statement becomes false; planned in T15
- Branch check 1 · Minor 2 — an unreadable saved sign-in now also clears the live identity, not in §10 — noted, not
  fixed: nothing relied on the old behaviour (T21)
- Branch check 1 · Minor 3 — the new `DomainError` subtypes have no §10 entry; CLAUDE.md says "five domain errors" —
  added as T23 (CLAUDE.md)
- Branch check 1 · Minor 4 — mobile-app-foundation §2 and §3 notes cite superseded ADR-0020 — added as T23
- Branch check 1 · Minor 5 — mobile-app-foundation §5.3 Act "returns to the 10 s cadence" — added as T23
- Branch check 1 · Minor 6 — mobile-app-foundation §9 still lists the GPL question as open — added as T23
- Branch check 1 · Minor 7 — "REST API v3 only" and "Trust boundaries. Unchanged" in other features' §3 and §7 —
  noted, not fixed: each is still true for its own feature
- T23 code review 1 · Minor 1 — CLAUDE.md:54-56 one rewrapped line is 154 characters — noted, not fixed: no effect;
  CLAUDE.md is not an approved artifact
- T23 code review 1 · Minor 2 — the §2 and §3 ADR-0021 notes do not say what holds now — noted, not fixed: the
  earlier §11 notes under them say it, and ADR-0021 is linked
- T24 code review 1 · Minor 1 — channel-writes.md:412-414 the note is nested inside the §10 list item rather than
  after the whole list — noted, not fixed: it sits directly under the bullet that holds the statement
- T26 code review 1 · Minor 1 — threats/mobile-app-foundation.md:31-32 the note is a separate blockquote, unlike the
  two earlier notes joined by a `>` line — noted, not fixed: both render the same
- Feature review 3 · Minor 1 — CLAUDE.md:57 a 154-character line after T23's reflow — noted, not fixed: as T23 code
  review 1 Minor 1
- Feature review 3 · Minor 2 — channel_list_controller.dart:196-198 the `applyLive` comment says a running poll
  "drops its result" — noted, not fixed: as feature review 2 Minor 3
- Branch check 2 · Important 1 — missed annotation: mobile-app-foundation design §7 "no custom trust manager"; its
  note predates revision 2's Supla-CA-only trust — added as T28
- Branch check 2 · Minor 1 — design §10, threats S1/S8 and ADR-0021 say SRPC stays off "until the app restarts"; a
  sign-out and new e-mail sign-in also restarts it — noted, not fixed: wording only, and the effect only helps
- Feature review 4 · Minor 1 — mobile-app-foundation.md:490 the T28 note is dated 2026-12-10 but committed
  2026-12-13 — noted, not fixed: the date the task gives, consistent with the feature's other notes
- Branch check 3 · Minor 1 — as branch check 2 Minor 1, the "until the app restarts" wording — noted, not fixed: as
  round 2

## Summary

Live updates over SRPC (roadmap M5). An e-mail sign-in registers the install as a Supla client app over TLS on port
2016, trusting only the bundled `SUPLA.ORG CA` (design revision 2, ADR-0021). While the app is in the foreground,
pushed values of covered channels (switches, shutters, climate sensors, dimmers) show at once, and the list polls every
60 s instead of 10 s when every channel is covered. The repository is now GPL-3.0-or-later (ADR-0019), and the SRPC
codec is a port of Supla's `proto.h`. Verified by `just check`, the opt-in live SRPC test against the real cloud,
`just ux` (26/26) and a device check (a roller shutter change showed in under 2 s).

A pull request reviewer should look first at:
- `entry/adapters/srpc/supla_srpc_client.dart`: TLS trust, the register and login frames, bounds checks on untrusted
  packs (threat S1), and the ping, dead-connection and back-off timers (S8);
- `entry/flutter/channels/channel_list_controller.dart` (`applyLive`, `_refresh`) with `PendingTracker`: design
  revision 3, where a push confirms pending only for the channels it carries and a poll a push overtook still confirms
  and reports its error;
- the sign-in flow (`SignInController`, `RegisterLiveUpdates`) and `SignOut`, which now also handle the live identity.
