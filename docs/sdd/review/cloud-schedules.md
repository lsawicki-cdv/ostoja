# Review — cloud-schedules

Status: done
Reads: docs/sdd/plan/cloud-schedules.md

## Departures

- T1
  - Planned: Files: new `apps/mobile/lib/domain/entities/cloud_schedule.dart`,
    `apps/mobile/lib/domain/repositories/cloud_schedule_repository.dart`; tests: new
    `apps/mobile/test/unit/domain/cloud_schedule_test.dart`.
  - Done: the same three files, as planned; plan-sync did not match them to the task's wrapped Files line and asked
    for a log entry.
  - Why: plan-sync denied the commit.
  - Files: `apps/mobile/lib/domain/entities/cloud_schedule.dart`, `apps/mobile/lib/domain/repositories/cloud_schedule_repository.dart`, `apps/mobile/test/unit/domain/cloud_schedule_test.dart`
- T2
  - Planned: Files: new `apps/mobile/lib/use_cases/list_cloud_schedules.dart`, `enable_cloud_schedule.dart`,
    `disable_cloud_schedule.dart`; tests: new `apps/mobile/test/unit/use_cases/fake_cloud_schedule_repository.dart`
    and one test file per use case.
  - Done: the same seven files, as planned; plan-sync did not match them to the task's wrapped Files line and asked
    for a log entry.
  - Why: plan-sync denied the commit.
  - Files: `apps/mobile/lib/use_cases/list_cloud_schedules.dart`, `apps/mobile/lib/use_cases/enable_cloud_schedule.dart`, `apps/mobile/lib/use_cases/disable_cloud_schedule.dart`, `apps/mobile/test/unit/use_cases/fake_cloud_schedule_repository.dart`, `apps/mobile/test/unit/use_cases/list_cloud_schedules_test.dart`, `apps/mobile/test/unit/use_cases/enable_cloud_schedule_test.dart`, `apps/mobile/test/unit/use_cases/disable_cloud_schedule_test.dart`
- T3
  - Planned: Files: the scope constant, the sign-in hint, the fake's scope names, sanitiser and `token_info.json`, the
    tests that list scopes, the token-mode sign-in golden and the two READMEs.
  - Done: the same files, as planned; plan-sync did not match them to the task's wrapped Files line and asked for a
    log entry.
  - Why: plan-sync denied the commit.
  - Files: `apps/mobile/lib/use_cases/save_access_token.dart`, `apps/mobile/lib/entry/flutter/sign_in/sign_in_screen.dart`, `packages/supla_fake_cloud/lib/src/server.dart`, `packages/supla_fake_cloud/lib/src/sanitiser.dart`, `packages/supla_fake_cloud/fixtures/token_info.json`, `apps/mobile/test/unit/use_cases/save_access_token_test.dart`, `apps/mobile/test/unit/use_cases/check_saved_token_test.dart`, `apps/mobile/test/unit/use_cases/sign_in_with_password_test.dart`, `apps/mobile/test/widget/sign_in_screen_test.dart`, `packages/supla_fake_cloud/test/server_test.dart`, `packages/supla_fake_cloud/test/sanitiser_test.dart`, `apps/mobile/test/goldens/goldens/ci/sign_in.png`, `apps/mobile/README.md`, `README.md`
- T4
  - Planned: Files: `apps/mobile/lib/entry/adapters/supla_cloud_rest_client.dart` (the `_CloudSchedules` view and the
    three `_send` arguments), new `apps/mobile/test/integration/supla_cloud_schedules_test.dart`.
  - Done: the same two files, as planned; plan-sync did not match them to the task's wrapped Files line and asked for a
    log entry.
  - Why: plan-sync denied the commit.
  - Files: `apps/mobile/lib/entry/adapters/supla_cloud_rest_client.dart`, `apps/mobile/test/integration/supla_cloud_schedules_test.dart`
- T5
  - Planned: Files: `packages/supla_fake_cloud/lib/src/sanitiser.dart` (`addHandmade` gains `schedules`),
    `packages/supla_fake_cloud/bin/record.dart`, new `packages/supla_fake_cloud/fixtures/schedules.json`,
    `packages/supla_fake_cloud/test/sanitiser_test.dart`.
  - Done: the same four files, as planned; plan-sync did not match them to the task's wrapped Files line and asked for a
    log entry.
  - Why: plan-sync denied the commit.
  - Files: `packages/supla_fake_cloud/lib/src/sanitiser.dart`, `packages/supla_fake_cloud/bin/record.dart`, `packages/supla_fake_cloud/fixtures/schedules.json`, `packages/supla_fake_cloud/test/sanitiser_test.dart`
- T6
  - Planned: Files: `packages/supla_fake_cloud/lib/src/server.dart`, `packages/supla_fake_cloud/lib/src/state.dart`,
    `packages/supla_fake_cloud/test/server_test.dart`, `packages/supla_fake_cloud/README.md`.
  - Done: the same four files, as planned; plan-sync did not match them to the task's wrapped Files line and asked for a
    log entry.
  - Why: plan-sync denied the commit.
  - Files: `packages/supla_fake_cloud/lib/src/server.dart`, `packages/supla_fake_cloud/lib/src/state.dart`, `packages/supla_fake_cloud/test/server_test.dart`, `packages/supla_fake_cloud/README.md`
- T7
  - Planned: Files: new `apps/mobile/test/integration/cloud_schedules_fake_cloud_test.dart`.
  - Done: the same file, as planned; no mismatch found, so no fix in the adapter or the fake; plan-sync did not match
    it to the task's wrapped Files line and asked for a log entry.
  - Why: plan-sync denied the commit.
  - Files: `apps/mobile/test/integration/cloud_schedules_fake_cloud_test.dart`
- T9
  - Planned: Files: new `apps/mobile/lib/entry/flutter/cloud_schedules/cloud_schedule_list_controller.dart`, new
    `apps/mobile/test/unit/entry/cloud_schedule_list_controller_test.dart`.
  - Done: the same two files, as planned; plan-sync did not match them to the task's wrapped Files line and asked for a
    log entry.
  - Why: plan-sync denied the commit.
  - Files: `apps/mobile/lib/entry/flutter/cloud_schedules/cloud_schedule_list_controller.dart`, `apps/mobile/test/unit/entry/cloud_schedule_list_controller_test.dart`
- T10
  - Planned: Files: new `apps/mobile/lib/entry/flutter/ui/cloud_schedule_card.dart`,
    `apps/mobile/lib/entry/flutter/cloud_schedules/cloud_schedule_list_screen.dart`,
    `apps/mobile/test/widget/cloud_schedule_list_screen_test.dart`; tests: `accessibility_test.dart`,
    `screens_golden_test.dart`, the new golden images.
  - Done: the same files, as planned; plan-sync did not match them to the task's wrapped Files line and asked for a
    log entry.
  - Why: plan-sync denied the commit.
  - Files: `apps/mobile/lib/entry/flutter/ui/cloud_schedule_card.dart`, `apps/mobile/lib/entry/flutter/cloud_schedules/cloud_schedule_list_screen.dart`, `apps/mobile/test/widget/cloud_schedule_list_screen_test.dart`, `apps/mobile/test/widget/accessibility_test.dart`, `apps/mobile/test/goldens/screens_golden_test.dart`, `apps/mobile/test/goldens/goldens/ci/schedule_card.png`, `apps/mobile/test/goldens/goldens/ci/schedules.png`
- T11
  - Planned: Files: `apps/mobile/lib/entry/flutter/home/home_screen.dart`, `apps/mobile/lib/entry/config/app.dart`,
    `apps/mobile/test/widget/home_screen_test.dart`, `apps/mobile/test/widget/app_test.dart`,
    `apps/mobile/test/widget/accessibility_test.dart`, `apps/mobile/test/goldens/screens_golden_test.dart`, the golden
    images.
  - Done: the same files, as planned; `patrol_test/app_test.dart` needed no change, as it builds the client with
    `restClientFactory`; plan-sync did not match them to the task's wrapped Files line and asked for a log entry.
  - Why: plan-sync denied the commit.
  - Files: `apps/mobile/lib/entry/flutter/home/home_screen.dart`, `apps/mobile/lib/entry/config/app.dart`, `apps/mobile/test/widget/home_screen_test.dart`, `apps/mobile/test/widget/app_test.dart`, `apps/mobile/test/widget/accessibility_test.dart`, `apps/mobile/test/goldens/screens_golden_test.dart`, `apps/mobile/test/goldens/goldens/ci/home_channels.png`, `apps/mobile/test/goldens/goldens/ci/home_groups.png`, `apps/mobile/test/goldens/goldens/ci/home_scenes.png`, `apps/mobile/test/goldens/goldens/ci/home_schedules.png`
- T13
  - Planned: Files: `apps/mobile/test/live/supla_cloud_live_test.dart`, `docs/development-setup.md`, new
    `docs/sdd/evidence/cloud-schedules/live.md`.
  - Done: the first two files, as planned; `live.md` comes with the live run record, after the engineer's new token;
    plan-sync did not match them to the task's wrapped Files line and asked for a log entry.
  - Why: plan-sync denied the commit.
  - Files: `apps/mobile/test/live/supla_cloud_live_test.dart`, `docs/development-setup.md`
  - Also: the live test makes one raw read-only GET of the schedules list besides the adapter's, which design §10
    ("two more GETs") does not list; it is test-only and changes nothing the app sends.
- T14
  - Planned: design §5.8 step 1 and threats S8 say the manual check's target is harmless, never the safe shutter.
  - Done: the engineer used the live safe shutter as the target. Run times were outside the check, so the schedule
    never acted, and it was deleted afterwards. The check passed with nothing changed.
  - Why: the engineer's choice during the check.
  - Files: `docs/sdd/evidence/cloud-schedules/manual.md`

## Findings

- T1 code review 1 · Minor 1 — `ScheduleTargetKind` has no doc comment, cloud_schedule.dart:4 — noted, not fixed:
  harmless, style only
- T2 code review 1 · Minor 1 — the `schedule({required enabled})` helper is duplicated in the enable and disable tests,
  enable_cloud_schedule_test.dart:68 and disable_cloud_schedule_test.dart:9 — noted, not fixed: test-only, tolerable
- T2 code review 1 · Minor 2 — the read-back error test builds a `_FailingRead` subclass instead of a scriptable fake
  error, and does not assert `calls`, enable_cloud_schedule_test.dart:68 — noted, not fixed: small, test-only
- T3 code review 1 · Minor 1 — `apps/mobile/test/widget/app_test.dart` is in the plan's Files but unchanged —
  noted, not fixed: it names no scope list, so it needs no change
- T3 code review 1 · Minor 2 — the scope lines at README.md:119 and apps/mobile/README.md:10 run past 120 columns —
  noted, not fixed: style only; T15 touches docs again
- T3 code review 1 · Minor 3 — `_scopeNames` has no test of its own for the two new names beyond the ten-scope PAT
  POST — noted, not fixed: covered by server_test.dart
- T4 code review 1 · Minor 1 — `_send` applies `putMessage` without checking the method, supla_cloud_rest_client.dart
  — noted, not fixed: only the disable PUT passes it, and the name carries the method
- T4 code review 1 · Minor 2 — `_cloudSchedule` is about 50 lines and could split out the next-run and last-failed
  helpers — noted, not fixed: style only
- T5 code review 1 · Minor 1 — the hand-made schedules test runs only on an empty channel list, so the
  `power ??= iconSwitch` fallback (sanitiser.dart ~198) is not run by a unit test — noted, not fixed: the fixture
  equality test covers the real recording
- T5 code review 1 · Minor 2 — the `power` tracking in sanitiser.dart:190-198 could be simpler — noted, not fixed:
  simplification only
- T6 code review 1 · Minor 1 — the fake's PUT never turns a schedule on (`enabled: true` is ignored), while the real
  cloud does, state.dart `putSchedule` — noted, not fixed: the app enables only through PATCH, the design §5.6 text
  holds, and threats S9 accepts the PUT gap
- T6 code review 1 · Minor 2 — `enable.cast<int>()` and `int.parse(id)` throw on bad input instead of answering 400,
  server.dart PATCH /schedules — noted, not fixed: test-tool edge case, as the scene and group routes
- T6 code review 1 · Minor 3 — `_includesRuns` looks only for `closestExecutions`, so `include=subject` alone gives
  no `subject`, server.dart — noted, not fixed: the app always asks for both
- T7 code review 1 · Minor 1 — the shutter round-trip test asserts `dateEnd` is present but not `retry`, `dateStart`
  or the param, so a field missing on both reads would pass, cloud_schedules_fake_cloud_test.dart — noted, not
  fixed: the fixture is pinned by the fake's own tests
- T7 code review 1 · Minor 2 — the same test could also assert the group target and the non-null action param
  survive — noted, not fixed: covered by the adapter's MockClient tests
- T8 code review 1 · Minor 1 — the `message` doc comment says little beyond the field name, confirm_action.dart —
  noted, not fixed: short and acceptable
- T8 code review 1 · Minor 2 — the "no content line" test would pass without the change, confirm_action_test.dart —
  noted, not fixed: it guards that existing callers look the same; the message test fails without the change
- T9 code review 1 · Minor 1 — no test for `Unauthorized` or `NotReachable`/`ServerError` thrown by `enable` or
  `disable` (sign out, or banner, and no refresh), cloud_schedule_list_controller_test.dart — noted, not fixed: the
  shared `_handle` path is tested through `poll`
- T9 code review 1 · Minor 2 — `_handle`'s `ActionRejected() || Conflict()` branch is exhaustiveness filler copied
  from the scene controller, cloud_schedule_list_controller.dart:84-96 — noted, not fixed: acceptable
- T10 code review 1 · Minor 1 — the off line reads "<mode> · Off" (e.g. "Repeating · Off"), not a bare "Off",
  cloud_schedule_card.dart:~88 — noted, not fixed: it fits design §5.4 (mode label, then "Off"), and a test pins it
- T10 code review 1 · Minor 2 — `CloudScheduleListScreen` takes an optional `now` clock — noted, not fixed: a test
  seam with `DateTime.now` as default, no behaviour change
- T10 code review 1 · Minor 3 — new imports in a separate block, one out of alphabetical order,
  screens_golden_test.dart:64-72 — noted, not fixed: style only
- T10 code review 1 · Minor 4 — the section sort repeats `a.first.target` three times,
  cloud_schedule_list_screen.dart:~95-107 — noted, not fixed: style only
- T11 code review 1 · Minor 1 — the pause test pushes a plain route and checks only the Schedules tab, not all four,
  app_test.dart:406 — noted, not fixed: the existing test at :384 covers the shown tab and hidden tabs do not poll
- T11 code review 1 · Minor 2 — sign-out disposing the schedule controller is checked only through polling stopping and
  the client closing, app_test.dart:429 — noted, not fixed: same check as the other controllers; `dispose()` is
  called at app.dart:376
- T11 code review 1 · Minor 3 — new imports out of alphabetical order, app.dart:13-23, 49-50 — noted, not fixed:
  style only
- T11 code review 1 · Minor 4 — a doc comment line of about 87 characters, home_screen.dart:5 — noted, not fixed:
  style only
- T12 code review 1 · no findings
- T13 code review 1 · Important 1 — the live `nextRun` assertion could fail falsely for an enabled schedule whose
  `closestExecutions.future` is empty (no run within the cloud's window) — fixed in T13
- T13 code review 1 · Minor 1 — the test name ended in "; none changed", which the test does not check — fixed in
  T13
- T13 code review 1 · Minor 2 — `where(...).length` counts where `any`/`every` say the intent — fixed in T13
- T13 code review 2 · Minor 1 — a raw-enabled schedule that the adapter drops for an unknown `subjectType` would fail
  the `nextRun` check with a generic reason — noted, not fixed: negligible edge
- T14 · no code review (manual check; result in `docs/sdd/evidence/cloud-schedules/manual.md`)
- T15 code review 1 · Minor 1 — several new CLAUDE.md lines run past the file's 120-column wrap (the tabs line, the
  schedules endpoint line, the "Schedules:" fact bullet) — noted, not fixed: style only
- T15 code review 1 · Minor 2 — the `LoadUserIcons` sentence lists channels, groups and scenes without saying the
  schedule list loads no icons — noted, not fixed: the list is accurate as written
- Feature review 1 · Important 1 — the live check "every target kind is known" can never fail, because
  `listSchedules()` already drops unknown `subjectType`s; a real-cloud spelling the adapter does not know would hide
  those schedules and still pass — added as T16
- Feature review 1 · Minor 1 — CLAUDE.md's fake-cloud schedules sentence names `schedules_rw` only after the PUT, so
  PATCH reads as unscoped — added as T17
- Feature review 1 · Minor 2 — `_cloudSchedule` casts `caption` with `as String?`, so a non-string caption makes the
  whole list `ServerError` instead of dropping the entry — noted, not fixed: the cloud's caption is a string or null,
  and `ServerError` is the design's answer to an unreadable body
- Feature review 1 · Minor 3 — `CloudScheduleListController` copies `_act`, `_handle`, `_notify` and `dispose` from
  the scene and group controllers — noted, not fixed: the design asks for it to be built like `SceneListController`
- Feature review 1 · Minor 4 — the live test's `_enabledWithFutureRun` re-implements the adapter's URL, header and
  timestamp parsing — noted, not fixed: a deliberate raw check, recorded in the T13 departure
- Feature review 1 · Minor 5 — the fake's `_includesRuns` comment says subject and runs "come together", though
  `include=subject` alone gives neither (repeats T6 Minor 3) — added as T17
- Feature review 1 · Minor 6 — lines past the 120-column wrap in CLAUDE.md, README.md and apps/mobile/README.md
  (T3 Minor 2, T15 Minor 1) — noted, not fixed: style only; T17 rewraps the CLAUDE.md sentence it touches
- T16 code review 1 · Minor 1 — the id comparison counts only raw entries with an integer `id`, so a dropped entry
  with a non-int id goes unnoticed — noted, not fixed: as the task specifies, and the cloud's ids are integers
- T16 code review 1 · Minor 2 — the unknown-kind check overlaps the dropped-id check — noted, not fixed: it gives the
  clearer failure reason
- T17 code review 1 · no findings
- Feature review 2 · Minor 1 — `enable_cloud_schedule.dart:10-11` doc comment says the cloud "turns off" a schedule
  with no future run; it leaves it off — noted, not fixed: comment wording only
- Feature review 2 · Minor 2 — the live `_rawSchedules` casts entries to maps, so a non-object entry fails with a
  bare `TypeError` instead of a reason — noted, not fixed: negligible; the test still fails
- Feature review 2 · Minor 3 — earlier Minors remain as logged — no change
- Consistency review 1 · Important 1 — missed annotation, mobile-app-foundation design §5.3 Errors and §8: a 4xx on
  a read is `ServerError`; the schedule GET's 404 is now `ActionRejected` — added as T18
- Consistency review 1 · Important 2 — missed annotation, channel-writes design §5.3 Adapter and mobile-app-foundation
  §8 note: PUT 409 gives `Conflict`; the schedule PUT never does — added as T19 (channel-writes) and T18
  (mobile-app-foundation)
- Consistency review 1 · Important 3 — missed annotation, scenes-groups-schedules design §10 recorder entry: five
  files and eight scopes; now six files and ten scopes — added as T20
- Consistency review 1 · Important 4 — missed annotation, scenes-groups-schedules design §10: eight scopes in the
  start check, live test, e-mail PAT and hint, and three tabs — added as T20
- Consistency review 1 · Important 5 — missed annotation, scenes-groups-schedules design §5.10 and §5.11: the live
  token and docs name eight scopes — added as T20
- Consistency review 1 · Minor 1 — this design's §10 "The live suite reads schedules" says two more GETs; the live
  test makes a third, raw read — noted, not fixed: recorded as the T13 departure; the approved design is not edited
- T18 code review 1 · Important 1 — the §8 Integration row "a 4xx on a read → `ServerError`" had no note — fixed in
  T18
- T18 code review 1 · Minor 1 — the PUT note said "every 4xx", though 401 and 403 give `Unauthorized` — fixed in T18
- T18 code review 2 · Minor 1 — the row note sits after the two other §8 table notes, not first — noted, not fixed:
  all three notes follow the same table
- T19 code review 1 · Important 1 — the note said the enable PATCH "maps a 4xx" to the refused message, ignoring
  401/403 and silent on 404 (which gives the same refused message) — fixed in T19
- T19 code review 2 · no findings
- T20 code review 1 · Minor 1 — the §5.11 Docs note split the Docs bullet list before the `docs/roadmap.md` bullet —
  fixed in T20 (the note moved unchanged after the list; a one-line move, checked by diff)

- Feature review 3 · no findings
- Consistency review 2 · no findings

## Summary

The Schedules tab (roadmap M4b) lists the account's cloud schedules by target, with the mode, the next run and a
failed last run, and turns them on and off. Turning on is confirmed and read back, since the cloud leaves a schedule
with no future run off. Turning off reads a fresh copy and PUTs back exactly the eight keys the cloud reads, with
`enabled: false`. The token now needs ten scopes (ADR-0018), so every existing user signs in again once. The fake
cloud serves the schedule routes from a hand-made fixture. Evidence: Patrol 26/26, the live suite (an unknown id
answers 404; ISO-8601 run times), and a manual round trip on the real account with nothing changed (its target was
the safe shutter, a recorded departure).

A pull request reviewer should look first at `_disableSchedule` and the new `_send` arguments in
`supla_cloud_rest_client.dart` (the full-replace PUT and the error mapping), then `EnableCloudSchedule`'s read-back,
and the one-time sign-out that the ten scopes cause.
