# Plan — cloud-schedules

Status: approved
Approved-by: Łukasz Sawicki · 2026-12-08
Reads: docs/sdd/design/cloud-schedules.md, docs/sdd/threats/cloud-schedules.md,
docs/adr/0018-token-requires-schedule-scopes.md, docs/adr/0005-flutter-app-structure-and-rest-client.md,
docs/adr/0010-ostoja-ui-kit-and-theme.md, docs/adr/0011-golden-tests-with-alchemist.md,
docs/adr/0017-confirm-scene-runs-and-group-actions.md, docs/sdd/pipeline-review.md

## Summary

This plan builds the approved cloud schedules (roadmap M4b). A fourth tab, Schedules, lists the account's cloud
schedules in sections per target (channel, group or scene). Each card shows the mode, the next run and a failed last
run, and has a switch. Turning a schedule on is confirmed and read back, because the cloud may leave it off. Turning
it off reads a fresh copy and sends it back with a PUT, so nothing but `enabled` changes. The token needs ten scopes
(ADR-0018), so every existing user signs in again once. The threat model changes nothing in the design (S1, S3, S4
and S9 accepted).

> Superseded by management-token design §11 · 2026-12-23: the token needs the fourteen scopes of ADR-0024.

**Local checks** come from `docs/sdd/pipeline-review.md` §2. Every task runs `just check` before its commit: format,
`flutter analyze`, `just lint-ci`, the unit, widget, integration, golden and fake-cloud tests, and
`architecture_test.dart`. Beyond that:

- T12 also runs `just ux`;
- T13 runs `just live`, after the engineer has regenerated the live token with the ten scopes;
- T14 is the engineer's manual check on the real account (design §5.8);
- gitleaks runs on every commit.

**Order:** domain and use cases, then the scope change (with the fake's scope names, so `just check` stays green),
then the adapter, the fake cloud's fixture and routes, and the end-to-end test; then the confirm message, the
controller, the tab and the home wiring; then Patrol, live, the manual check and docs.

**Conventions for every task:**

- **Names:** every new type, file and method says `CloudSchedule`; the thermostat's `WeeklySchedule`, `SaveSchedule`,
  `ScheduleScreen` and `saveSchedule` do not change (design §3 Names).
- **Fakes, not HTTP:** widget tests and goldens use in-memory fakes with made-up captions and ids, never HTTP or
  fixtures (`golden_fixture_guard_test.dart`). Adapter edge cases use `package:http/testing.dart` `MockClient`. Tests
  that open sockets use `test()`, not `testWidgets()`.
- **Fake-cloud lookups:** tests find hand-made schedules by their hand-made captions, and channels by function.
- **Goldens:** a task that changes how a widget with a golden looks runs `just goldens` and commits the images with
  the code (ADR-0011). Existing goldens change only where a task says so.
- **Theme:** colours and text styles come only from the theme (ADR-0010).
- **Safety:** no test turns a schedule on or off against the real cloud. No test, log or error message prints a
  token, host, caption or id of the real account.
- **Commits** follow CLAUDE.md: the subject starts with `NO_TICKET` and has at most 72 characters, and `git commit`
  runs in its own shell call.

## Tasks

- [x] **T1: Domain: `CloudSchedule`, target, mode, port**
  - Traces: design §5.1 Domain (entity, target, port); §6 Domain rows; §8 first Unit row
  - Files:
    - new: `apps/mobile/lib/domain/entities/cloud_schedule.dart` (`CloudSchedule`, `ScheduleTarget`,
      `ScheduleTargetKind`, `CloudScheduleMode`), `apps/mobile/lib/domain/repositories/cloud_schedule_repository.dart`;
    - tests: new `apps/mobile/test/unit/domain/cloud_schedule_test.dart`.
  - Test first:
    - `CloudSchedule` holds `id`, `caption?`, `target`, `mode`, `enabled`, `nextRun?`, `lastRunFailed` as given,
      and can be built with a `const` constructor (all fields final);
    - `ScheduleTarget.function` is null for a scene target;
    - `CloudScheduleMode` has `once`, `minutely`, `daily`, `crontab` and `unknown`.
  - Steps: 1. Test. 2. Entities and the port (`listSchedules`, `schedule(id)`, `enable(id)`, `disable(id)`), with no
    Flutter or `http` imports.
  - Done when: `just check` passes, `architecture_test.dart` included.

- [x] **T2: Use cases: list, enable with read-back, disable**
  - Traces: design §5.1 Use cases; §8 first Unit row; threats S5
  - Files:
    - new: `apps/mobile/lib/use_cases/list_cloud_schedules.dart`, `enable_cloud_schedule.dart`,
      `disable_cloud_schedule.dart`;
    - tests: new `apps/mobile/test/unit/use_cases/fake_cloud_schedule_repository.dart` (recording, scriptable), and
      one test file per use case under `apps/mobile/test/unit/use_cases/`.
  - Test first:
    - `ListCloudSchedules` returns the repository's list and lets domain errors through;
    - `EnableCloudSchedule` on a schedule already on throws `ActionRejected('The schedule is already on.')` and sends
      nothing; otherwise calls `enable(id)` then `schedule(id)`; when that answer is off it throws
      `ActionRejected('The cloud left it off: it has no future run.')`; when on, it returns normally; errors of
      either call pass through;
    - `DisableCloudSchedule` on a schedule already off throws `ActionRejected('The schedule is already off.')` and
      sends nothing; otherwise calls `disable(id)` once.
  - Steps: 1. Fake and tests. 2. The three use cases.
  - Done when: `just check` passes.

- [x] **T3: Ten required scopes, the sign-in hint and the fake's scope names**
  - Traces: design §5.1 Scopes; §5.5; §5.6 Scope checks (names, `token_info.json`) and Recorder; §5.9 `README.md`;
    §10 first, second and fifth entries; ADR-0018; threats S10
  - Files:
    - `apps/mobile/lib/use_cases/save_access_token.dart` (`requiredScopes`);
    - `apps/mobile/lib/entry/flutter/sign_in/sign_in_screen.dart` (the §5.5 hint);
    - `packages/supla_fake_cloud/lib/src/server.dart` (`_scopeNames` gains `schedules_r`, `schedules_rw`),
      `packages/supla_fake_cloud/lib/src/sanitiser.dart` (`_scope` lists the ten),
      `packages/supla_fake_cloud/fixtures/token_info.json` (the ten, as the sanitiser writes it);
    - tests that list scopes: `apps/mobile/test/unit/use_cases/save_access_token_test.dart`,
      `check_saved_token_test.dart`, `sign_in_with_password_test.dart`, `apps/mobile/test/widget/app_test.dart`,
      `apps/mobile/test/widget/sign_in_screen_test.dart`, `packages/supla_fake_cloud/test/server_test.dart`,
      `packages/supla_fake_cloud/test/sanitiser_test.dart`; the token-mode sign-in golden
      `apps/mobile/test/goldens/goldens/ci/sign_in.png`;
    - docs that name the scopes: `apps/mobile/README.md` and the token section of the root `README.md`.
  - Test first:
    - `requiredScopes` is exactly the ten of ADR-0018;
    - an eight-scope token gives `MissingScopes` naming `schedules_r` and `schedules_rw`, at sign-in and at the
      start check;
    - `SignInWithPassword` creates the PAT with exactly the ten;
    - the fake accepts a PAT `POST` with the ten names, and `start(token:)` reports the ten in `token-info`;
    - the sign-in screen shows the §5.5 hint;
    - tests that pass explicit shorter scope lists to check `MissingScopes` keep working.
  - Steps: 1. The constant, the hint, the fake's names, the sanitiser constant and the fixture. 2. Update the tests;
    `just goldens` for the token-mode sign-in images.
  - Done when: `just check` passes, with the regenerated goldens committed.

- [x] **T4: Adapter: `client.cloudSchedules`**
  - Traces: design §5.2; §7 Inputs, Data integrity; §8 Adapter row; ADR-0005; threats S3, S6, S7
  - Files: `apps/mobile/lib/entry/adapters/supla_cloud_rest_client.dart` (a `_CloudSchedules` view like `_Scenes`;
    `_send`, and `_read` through it, gain three optional arguments, each null by default so every existing call
    keeps today's mapping: an action 4xx message (for the enable `PATCH`), a not-found message (any method's 404
    becomes `ActionRejected` with it), and a PUT 4xx message (replaces the PUT branch's 4xx text, 409 included,
    so the schedule PUT never gives `Conflict`)), new
    `apps/mobile/test/integration/supla_cloud_schedules_test.dart` (`MockClient`)
  - Test first (`MockClient`):
    - **List:** `GET …/api/3/schedules?include=subject,closestExecutions`; `channel`, `channelGroup`, `scene` mapped,
      another `subjectType` dropped; target caption and function from `subject` (function null for scenes, both null
      without `subject`); `mode` mapped, another value `unknown`; non-bool `enabled` or non-int `id`/`subjectId`
      dropped; `nextRun` is the earliest future run at or after now, from an ISO-8601 string and from Unix seconds,
      skipping other values; `lastRunFailed` from the newest past row, false for `failed` null or missing; a body
      that is not a list, or undecodable, is `ServerError`.
    - **One:** `GET …/schedules/7?include=subject,closestExecutions` parses the same way; a non-object body, or an
      entry that would be dropped (a non-bool `enabled`), is `ServerError`; 404 gives
      `ActionRejected('This schedule no longer exists.')`.
    - **Enable:** `PATCH …/schedules` with exactly `{"enable":[7]}`; 204 returns; 400 gives
      `ActionRejected('The cloud refused to turn it on.')`.
    - **Disable:** first `GET …/schedules/7` (no query); `enabled` false sends nothing more; otherwise `PUT
      …/schedules/7` with exactly `subjectType`, `subjectId`, `mode`, `config`, `dateStart`, `dateEnd`, `caption`,
      `retry` copied unchanged (a non-null action param, a null `dateEnd`) plus `"enabled": false`; a copy without
      `config` sends no PUT and is `ServerError`; a missing optional key is sent as null; a PUT 400 gives
      `ActionRejected('The cloud refused to change this schedule. Turn it off in Supla Cloud.')`, and so does a PUT
      409; a 404 on the read, or on the PUT (deleted between the two), gives the no-longer-exists message: the
      not-found argument takes priority over the PUT 4xx message.
    - **Common:** 401 and 403 give `Unauthorized`; 503 gives `ServerError`; a timeout gives `NotReachable`.
    - **Unchanged:** the existing adapter tests pass, including the scene 409, the channel action messages, a GET
      404 elsewhere (`ServerError`), and the caption and weekly-schedule PUT answers (409 `Conflict`, other 4xx
      "The cloud rejected the change.").
  - Steps: 1. Tests. 2. The `_send` arguments. 3. The view and its four methods.
  - Done when: `just check` passes.

- [x] **T5: Fake cloud: hand-made schedules fixture**
  - Traces: design §5.6 Fixture; §4 Fixtures; threats S9
  - Files: `packages/supla_fake_cloud/lib/src/sanitiser.dart` (`addHandmade` gains `schedules`),
    `packages/supla_fake_cloud/bin/record.dart` (passes `schedules: []` and writes `schedules.json`, with no new
    request, so a re-recording keeps the schedules' target ids in step), new
    `packages/supla_fake_cloud/fixtures/schedules.json` (equal to what `addHandmade` produces),
    `packages/supla_fake_cloud/test/sanitiser_test.dart`
  - **Hand-made entries, fixed here so later tasks rely on them** (each `"_handmade": true`, with `subjectType`,
    `subjectId`, `mode`, `config`, `dateStart`, `dateEnd`, `caption`, `enabled`, `retry` and a `_past` list of
    `{plannedTimestamp, failed}` rows):
    - "Hand-made daily schedule": on, `daily`, target the first hand-made power switch, one `TURN_ON` action with a
      null param;
    - "Hand-made shutter schedule": on, `crontab`, target "Hand-made shutter group", two config entries, one a
      `SHUT_PARTIALLY`-style action with a non-null param, a non-null `dateEnd`, `retry` false, and a newest past run
      that failed;
    - "Hand-made off schedule": off, `once`, target "Hand-made idle scene";
    - "Hand-made expired schedule": off, target the first hand-made power switch, `_noFutureRun: true`;
    - "Hand-made blocked schedule": off, target the first hand-made power switch, `_deviceDisabled: true`;
    - "Hand-made rigid schedule": on, target the first hand-made power switch, `_putRejected: true`.
    - Calls without `schedules` (today's tests) keep working. `schedules` needs `scenes` and `groups` in the same
      call, because its targets are among them: passing `schedules` without both is an `ArgumentError`.
  - Test first (`sanitiser_test.dart`):
    - `addHandmade(..., schedules: [])` adds the six entries with `"_handmade": true`;
    - each `subjectId` is a hand-made channel, the hand-made shutter group or the hand-made idle scene of the same
      `addHandmade` call;
    - the committed `schedules.json` equals `addHandmade`'s output, as for the other fixtures.
  - Steps: 1. Tests. 2. The hand-made entries. 3. The fixture file.
  - Done when: `just check` passes.

- [x] **T6: Fake cloud: schedule routes, scope checks, reset**
  - Traces: design §5.6 Routes, Scope checks, Reset; §10 fake-cloud entry; threats S6, S9
  - Files: `packages/supla_fake_cloud/lib/src/server.dart`, `packages/supla_fake_cloud/lib/src/state.dart`
    (schedules loaded from `schedules.json`, restored by `reset`), `packages/supla_fake_cloud/test/server_test.dart`,
    `packages/supla_fake_cloud/README.md` (fixtures list, routes and keys)
  - Test first (`server_test.dart`):
    - **GET:** `/api/3/schedules` and `/schedules/{id}` with `include=subject,closestExecutions` give `subject` (the
      target's current object) and `closestExecutions` (`future` one run an hour after the server's clock for an
      enabled schedule without `_noFutureRun`, else empty; `past` from `_past`); without `include` neither key is
      present; an unknown id gives 404; no fake-only key (`_handmade`, `_past`, `_noFutureRun`, `_deviceDisabled`,
      `_putRejected`) is ever served.
    - **PATCH:** `{"enable":[ids]}` gives 204 and turns them on; `_noFutureRun` stays off; `_deviceDisabled` gives
      400 and nothing changes; unknown ids are ignored.
    - **PUT:** unknown id 404; a body without `subjectType`, `subjectId`, `mode` or `config`, an empty `config`, or
      `_putRejected` gives 400; otherwise `caption`, `mode`, `config`, `dateStart`, `dateEnd` and `retry` become the
      body's, omitted ones reset (`caption`/`dateEnd` null, `dateStart` now, `retry` true), `enabled: false` turns it
      off, and the answer is 200 with the schedule.
    - **Log:** each accepted change adds `{subject: 'schedule', id, action: 'ENABLE' | 'DISABLE'}` to
      `/_control/actions`; channel, scene and group entries are unchanged.
    - **Scopes:** a token with known scopes and no `schedules_r` gets 403 on the GETs; without `schedules_rw` 403 on
      PATCH and PUT.
    - **Reset:** `reset` restores every schedule's fixture state.
  - Steps: 1. State and routes. 2. The package README.
  - Done when: `just check` passes.

- [x] **T7: End-to-end against the fake cloud**
  - Traces: design §8 Integration row; §5.2; §5.6; threats S3, S5
  - Files: new `apps/mobile/test/integration/cloud_schedules_fake_cloud_test.dart`. A mismatch found here is fixed
    in this commit, only in `supla_cloud_rest_client.dart`, `server.dart` or `state.dart`, with a covering test added
    to that file's test.
  - Test first (`test()`, a real fake cloud, `SuplaCloudRestClient`):
    - list and find the hand-made schedules by caption, with their targets;
    - `EnableCloudSchedule` on "Hand-made off schedule", then the list shows it on with a next run;
      `DisableCloudSchedule` turns it off;
    - `DisableCloudSchedule` on "Hand-made shutter schedule": afterwards its caption, mode, config, `dateStart`,
      `dateEnd` and `retry`, read from the fake, equal those before;
    - "Hand-made expired schedule" stays off with the no-future-run message; "Hand-made blocked schedule" gives the
      refused-to-turn-on message; "Hand-made rigid schedule" gives the turn-off-in-Supla-Cloud message;
    - enabling or disabling an unknown id gives "This schedule no longer exists.";
    - a token minted with the eight scopes of before gets `Unauthorized` on the schedule routes; a PAT minted by
      e-mail sign-in with the ten works.
  - Steps: 1. Write the tests. 2. Fix any mismatch as Files says.
  - Done when: `just check` passes.

- [x] **T8: Confirm dialog with an optional message**
  - Traces: design §5.4 Turn on; §10 "The confirm dialog can show a message"; ADR-0017
  - Files: `apps/mobile/lib/entry/flutter/ui/confirm_action.dart`, `apps/mobile/test/widget/confirm_action_test.dart`
  - Test first:
    - `confirmSubject(..., message: 'm')` shows "`<verb>` `<caption>`?" and the line "m" under it;
    - without `message` the dialog has no extra line, and every existing confirm test passes unchanged;
    - existing goldens with a dialog do not change.
  - Steps: 1. Tests. 2. The optional parameter on `confirmSubject` and `ConfirmActionDialog`.
  - Done when: `just check` passes with no golden image changed.

- [x] **T9: `CloudScheduleListController`**
  - Traces: design §5.3 controller; §8 controller Unit row
  - Files: new `apps/mobile/lib/entry/flutter/cloud_schedules/cloud_schedule_list_controller.dart`, new
    `apps/mobile/test/unit/entry/cloud_schedule_list_controller_test.dart`
  - Test first (in-memory fakes from T2):
    - `poll` is created with `shown: false`; each poll is a full list load;
    - `banner` is set on `NotReachable` and `ServerError` and cleared by the next successful poll;
    - `Unauthorized` calls `onUnauthorized` with its message;
    - `enable(s)` and `disable(s)` set `busy(id)` while they run, call the use case, then `poll.refreshNow()` only on
      success;
    - an `ActionRejected` sets `actionError(id)` and does not refresh; a later successful change on that id clears
      it;
    - no user icons are loaded.
  - Steps: 1. Tests. 2. The controller, built like `SceneListController`.
  - Done when: `just check` passes.

- [x] **T10: Schedules tab: `CloudScheduleCard`, `CloudScheduleListScreen`**
  - Traces: design §5.4; §8 Widget, Accessibility and Golden rows (schedules); threats S2, S4, S5
  - Files:
    - new: `apps/mobile/lib/entry/flutter/ui/cloud_schedule_card.dart` (the card and its text functions: mode label,
      the `<when>` text against a given `now`),
      `apps/mobile/lib/entry/flutter/cloud_schedules/cloud_schedule_list_screen.dart`,
      `apps/mobile/test/widget/cloud_schedule_list_screen_test.dart`;
    - tests: `apps/mobile/test/widget/accessibility_test.dart` (the bare `CloudScheduleListScreen`, light and dark),
      `apps/mobile/test/goldens/screens_golden_test.dart`, the new golden images. Existing goldens must not change.
  - Goldens: `CloudScheduleCard` on with a next run, off, last run failed, and with an action error; the bare
    `CloudScheduleListScreen` (`schedules`, as `scenes` is for the bare scene list); each light and dark, with a fixed
    `now`. T11 adds the separate `home_schedules` image of `HomeScreen`.
  - Test first (widget, fake controller data):
    - sections per target with the built-in icon (`builtInIcon(function)` for channels and groups, the scene icon for
      scenes, and `Icons.schedule` for a channel or group whose function is null because the answer had no
      `subject`) and the shown name, "Unnamed channel/group/scene" for a null or blank caption; sections sorted by shown
      name, then kind and id; schedules by shown caption ("Untitled schedule" when none), then id;
    - card lines: "Daily · next today 07:30", "tomorrow 07:30", "Tue 15 Dec 07:30"; "no run in the next days" when on
      without one; "Off" when off; "Once", "Repeating", "Custom", "Schedule" labels; "Last run failed" in the error
      colour;
    - switch on opens "Turn on `<caption>`?" with "The cloud will then act on `<target>` by itself."; Cancel sends
      nothing; confirm calls `enable` once; a second tap while the dialog is open shows no second dialog;
    - switch off calls `disable` without a dialog;
    - the switch is disabled while `busy`; its semantics label is "Schedule: `<shown caption>`";
    - an action error shows with `ActionErrorLine`; the empty list shows "No schedules. Create them in Supla Cloud.";
      the banner shows with `ErrorBanner`.
  - Steps: 1. Widgets and screen. 2. Tests. 3. `just goldens`; review and commit the images.
  - Done when: `just check` passes, with the new goldens committed.

- [x] **T11: `HomeScreen` fourth tab and wiring**
  - Traces: design §5.3 `HomeScreen`, `_SignedInState`; §5.2 `CloudClient`; §6 Entry / Config row; §10 "four tabs"
  - Files: `apps/mobile/lib/entry/flutter/home/home_screen.dart`, `apps/mobile/lib/entry/config/app.dart`
    (`CloudClient.cloudSchedules`, `restClientFactory`; `_SignedInState` builds and disposes the controller and the
    tab), `apps/mobile/test/widget/home_screen_test.dart`, `apps/mobile/test/widget/app_test.dart` (its `CloudClient`
    fakes gain the field), `apps/mobile/patrol_test/app_test.dart` (compiles with the new field),
    `apps/mobile/test/widget/accessibility_test.dart` (`HomeScreen` with four destinations),
    `apps/mobile/test/goldens/screens_golden_test.dart` (the `home_*` goldens regenerated with four destinations,
    plus `home_schedules`), the golden images
  - Test first (widget):
    - the bar shows Channels, Groups, Scenes and Schedules; Channels is selected at start;
    - selecting Schedules starts its poll and stops the previous tab's; selecting back resumes it;
    - a pushed channel screen pauses all four tabs;
    - sign-out disposes the schedule controller with the others;
    - `Unauthorized` from the Schedules tab signs out like the channel list;
    - today's `app_test.dart` and `home_screen_test.dart` cases pass.
  - Steps: 1. `HomeScreen`. 2. Wiring. 3. Tests. 4. `just goldens`; review and commit the images.
  - Done when: `just check` passes, with the regenerated goldens committed.

- [x] **T12: Patrol: schedules on the fake cloud**
  - Traces: design §8 Patrol row
  - Files: `apps/mobile/patrol_test/app_test.dart`, new `docs/sdd/evidence/cloud-schedules/ux.md`
  - Test first:
    - Schedules tab: turn "Hand-made off schedule" on (confirm), see it on, turn it off, see "Off";
    - existing Patrol tests pass with four tabs.
  - Steps: 1. The tests. 2. Run `just ux` on the emulator and record in
    `docs/sdd/evidence/cloud-schedules/ux.md`: date, pass or fail, test count.
  - Done when: `just check` passes and `just ux` passes.

- [x] **T13: Live suite: ten scopes, schedules list, unknown id**
  - Traces: design §5.7; §12 assumptions (404, `plannedTimestamp` format, `token-info` reports both, web-app labels);
    threats S6, S8
  - Files: `apps/mobile/test/live/supla_cloud_live_test.dart`, `docs/development-setup.md` (§8: the live token needs
    the ten scopes), new `docs/sdd/evidence/cloud-schedules/live.md`
  - Test first (tagged `live`):
    - `token-info` grants the ten scopes (replaces the eight-scope test);
    - `listSchedules()` parses and every target kind is known; when a schedule is on with a future run, its
      `nextRun` is not null (shows the timestamp format parses);
    - `schedule(0)` throws `ActionRejected('This schedule no longer exists.')`, not `Unauthorized`.

    No schedule is turned on or off; nothing about the account is printed.
  - Steps:
    1. The tests and the docs.
    2. The engineer regenerates the live token with the ten scopes and confirms the web app's labels. If they differ
       from design §5.5, the hint text, its test and the token-mode goldens change in this commit, and the difference
       is recorded in review.md.
    3. Run `(source ~/.config/ostoja.env; just live)` and record in `docs/sdd/evidence/cloud-schedules/live.md` the
       date, pass or fail, the test count, whether the labels matched, and the timestamp format seen. If the unknown
       id answers 403, stop: the design is revised before going on.
  - Done when: `just check` passes and `just live` passes.

- [x] **T14: Manual check on the real account**
  - Traces: design §5.8; §12 assumptions (round trip, PUT validation); threats S3, S8
  - Files: new `docs/sdd/evidence/cloud-schedules/manual.md`
  - Test first: none (a manual check). The engineer runs design §5.8 steps 1–4 with the app built from this branch
    and signed in with a ten-scope token: a test schedule made off, on a harmless target (never the safe shutter, a
    gate, lock, valve or cover a person relies on), with a caption, a `dateEnd`, `retry` off, two config entries one
    with a param, and runs outside the next half hour; turned on and off in the app; compared in the web UI; deleted.
  - Steps: 1. Prepare the instructions in `manual.md`. 2. The engineer runs them. 3. Record the date, pass or fail,
    and what differed, without captions or ids. A difference is a defect: stop and report it.
  - Done when: `manual.md` records a pass, and the test schedule is deleted.

- [x] **T15: Docs: CLAUDE.md and roadmap**
  - Traces: design §5.9
  - Files: `CLAUDE.md`, `docs/roadmap.md`
  - Test first: none (docs only). The check is `just check` staying green, plus gitleaks.
  - Steps:
    1. CLAUDE.md:
       - required token scopes: the ten (ADR-0018);
       - endpoints used: `GET /schedules?include=subject,closestExecutions`, `GET /schedules/{id}`,
         `PATCH /schedules`, `PUT /schedules/{id}`;
       - Supla Cloud facts for schedules: PUT is a full replace (omitted fields reset), enabling can leave it off,
         400 for a disabled device, `closestExecutions` only 2–5 days ahead, an unknown id answers 404 (as T13
         found);
       - Architecture: the fourth tab, `CloudScheduleRepository`, the three use cases, `CloudScheduleListController`,
         `client.cloudSchedules`, the confirm `message`;
       - fake cloud: the schedule routes, the fake-only keys, the `schedule` entries in `/_control/actions`;
       - safety rules: the live suite never turns a schedule on or off;
       - `just record-fixtures` needs a ten-scope token.
    2. Roadmap: M4b done on branch `cloud-schedules`.
  - Done when: `just check` passes.

- [x] **T16: Live check that no real schedule is dropped**
  - Traces: feature review
  - Files: `apps/mobile/test/live/supla_cloud_live_test.dart`
  - Test first: in "schedules parse, every target kind is known", compare the parsed list with the raw
    `GET schedules?include=subject,closestExecutions` list the test already reads (`_enabledWithFutureRun`'s request):
    every raw entry's `subjectType` is `channel`, `channelGroup` or `scene`, and the set of raw integer ids equals the
    set of parsed ids, so a `subjectType` spelling the adapter does not know fails the test instead of passing. The
    raw read stays read-only and nothing about the account is printed (reasons name counts or kinds, never ids or
    captions).
  - Steps: 1. Share the raw read between the two checks. 2. The assertions. 3. Run
    `(source ~/.config/ostoja.env; just live)` and add the run to `docs/sdd/evidence/cloud-schedules/live.md`.
  - Done when: `just check` passes and `just live` passes.

- [x] **T17: Docs: schedule PATCH scope and the fake's include comment**
  - Traces: feature review
  - Files: `CLAUDE.md`, `packages/supla_fake_cloud/lib/src/server.dart`
  - Test first: none (docs and a comment). The check is `just check` staying green.
  - Steps: 1. CLAUDE.md's fake-cloud schedules sentence says `PATCH /api/3/schedules` needs `schedules_rw`, like the
    PUT, and its lines keep the 120-column wrap. 2. `_includesRuns`'s comment says what the code does: `closestExecutions`
    in `include` adds both `subject` and `closestExecutions`, and `include=subject` alone adds neither.
  - Done when: `just check` passes.

- [x] **T18: Note in mobile-app-foundation design: schedule 404 and PUT mapping**
  - Traces: consistency review
  - Files: `docs/sdd/design/mobile-app-foundation.md`
  - Test first: none (annotation only).
  - Statements and what holds now:
    - §5.3 Flows, Errors: "`ServerError` (5xx, any other 4xx on a read, or a 2xx answer whose body cannot be parsed
      → banner)", and §8 Integration row: "a 4xx on a read → `ServerError`". Now: a 404 on `GET schedules/{id}` (in
      `schedule(id)` and in disable's first read) gives `ActionRejected('This schedule no longer exists.')`; other
      reads keep `ServerError`.
    - The note under the §8 table (channel-writes plan T10): "A `PUT` answered 409 gives `Conflict` and any other 4xx
      on a write gives `ActionRejected`". Now: true for the channel PUTs; the schedule PUT gives `ActionRejected('The
      cloud refused to change this schedule. Turn it off in Supla Cloud.')` for every 4xx, 409 included (never
      `Conflict`), and "This schedule no longer exists." for a 404.
  - Steps: 1. Read the artifact and find each quoted statement. 2. Directly after the paragraph, list or table that
    holds it, add `> Superseded by cloud-schedules plan T18 · 2026-12-09: <what holds now>.`, written with the Edit
    tool, never a shell command. 3. Change nothing else in the artifact (text, `Status`, `Approved-by` stay). If the
    claim guard refuses the write, stop and report it; do not retry or get around it.
  - Done when: every quoted statement has its note and `just check` passes.

- [x] **T19: Note in channel-writes design: the schedule PUT mapping**
  - Traces: consistency review
  - Files: `docs/sdd/design/channel-writes.md`
  - Test first: none (annotation only).
  - Statements and what holds now:
    - §5.3 Adapter: "For `PUT` only: … 409 `Conflict`; any other 4xx `ActionRejected('The cloud rejected the
      change.')` … `PATCH` and `GET` keep their mapping". Now: true for the channel PUTs; the schedule PUT
      (`PUT schedules/{id}`) maps every 4xx, 409 included, to `ActionRejected('The cloud refused to change this
      schedule. Turn it off in Supla Cloud.')` and a 404 to "This schedule no longer exists."; the schedule
      `GET schedules/{id}` maps 404 to that message and the enable `PATCH schedules` maps 4xx to "The cloud refused to
      turn it on."
  - Steps: 1. Read the artifact and find each quoted statement. 2. Directly after the paragraph, list or table that
    holds it, add `> Superseded by cloud-schedules plan T19 · 2026-12-09: <what holds now>.`, written with the Edit
    tool, never a shell command. 3. Change nothing else in the artifact (text, `Status`, `Approved-by` stay). If the
    claim guard refuses the write, stop and report it; do not retry or get around it.
  - Done when: every quoted statement has its note and `just check` passes.

- [x] **T20: Notes in scenes-groups-schedules design: ten scopes, four tabs, recorder**
  - Traces: consistency review
  - Files: `docs/sdd/design/scenes-groups-schedules.md`
  - Test first: none (annotation only).
  - Statements and what holds now:
    - §10 "The recorder writes two more files": "Now: five, with the sanitiser functions of §5.9" and "Consequence: a
      recording needs a token with the eight scopes." Now: six; the recorder also writes `schedules.json`
      (hand-made entries only, no new GET), and a recording needs the ten scopes of ADR-0018.
    - §10: "Now: the start check needs eight scopes" and "the live test checks eight scopes"; "**E-mail sign-in
      creates a PAT with eight scopes.** … Now: eight, as `requiredScopes`"; "**The sign-in hint names eight
      scopes.**" Now: ten (ADR-0018), in `requiredScopes`, the e-mail PAT, the hint and the live `token-info` test.
    - §10: "Now: `HomeScreen` holds Channels, Groups and Scenes, with Channels first". Now: four tabs, Channels,
      Groups, Scenes and Schedules, Channels first.
    - §5.10: "The engineer's live token must be regenerated with the eight scopes before the next `just live`." and
      §5.11 Docs: "the scopes line (eight)", "**`README.md`.** The token section names the eight scopes." and
      "**`docs/development-setup.md`.** The §8 live token needs the eight scopes." Now: the live token, CLAUDE.md,
      README.md, apps/mobile/README.md and docs/development-setup.md §8 use the ten scopes.
  - Steps: 1. Read the artifact and find each quoted statement. 2. Directly after the paragraph, list or table that
    holds it, add `> Superseded by cloud-schedules plan T20 · 2026-12-09: <what holds now>.`, written with the Edit
    tool, never a shell command. 3. Change nothing else in the artifact (text, `Status`, `Approved-by` stay). If the
    claim guard refuses the write, stop and report it; do not retry or get around it.
  - Done when: every quoted statement has its note and `just check` passes.

Feature review: PASS — c126079
Consistency review: PASS — c126079
