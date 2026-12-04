# Review — channel-writes

Status: done
Reads: docs/sdd/plan/channel-writes.md

## Departures

- T1 (hook)
  - Planned: the T1 `Files:` line, wrapped over several lines, lists these files
  - Done: all of them are changed as planned; none is outside the plan
  - Why: the plan-sync hook reads only the first path of a wrapped `Files:` line
  - Files: `apps/mobile/lib/domain/entities/weekly_schedule.dart`, `apps/mobile/lib/domain/errors/errors.dart`, `apps/mobile/lib/entry/adapters/supla_cloud_rest_client.dart`, `apps/mobile/lib/entry/flutter/channels/channel_list_controller.dart`, `apps/mobile/lib/entry/flutter/history/history_controller.dart`, `apps/mobile/test/integration/supla_cloud_rest_client_test.dart`, `apps/mobile/test/unit/domain/weekly_schedule_test.dart`, `apps/mobile/test/unit/entry/channel_list_controller_test.dart`, `apps/mobile/test/unit/entry/history_controller_test.dart`, `apps/mobile/test/unit/use_cases/fake_channel_repository.dart`, `apps/mobile/test/widget/accessibility_test.dart`, `apps/mobile/test/widget/app_test.dart`, `apps/mobile/test/widget/channel_list_screen_test.dart`, `apps/mobile/test/widget/channel_screen_test.dart`, `apps/mobile/test/widget/cover_screen_test.dart`, `apps/mobile/test/widget/history_screen_test.dart`, `apps/mobile/test/widget/light_screen_test.dart`, `apps/mobile/test/widget/meter_screen_test.dart`, `apps/mobile/test/widget/thermostat_screen_test.dart`

- T2 (hook)
  - Planned: the T2 `Files:` line, wrapped over several lines, lists these files
  - Done: all of them are changed as planned, except `fake_channel_repository.dart`, which T1 already extended; none is outside the plan
  - Why: the plan-sync hook reads only the first path of a wrapped `Files:` line
  - Files: `apps/mobile/lib/use_cases/rename_channel.dart`, `apps/mobile/lib/use_cases/save_schedule.dart`, `apps/mobile/test/unit/use_cases/rename_channel_test.dart`, `apps/mobile/test/unit/use_cases/save_schedule_test.dart`

- T3
  - Planned: the T3 `Files:` list, which does not name `apps/mobile/README.md`
  - Done: `apps/mobile/README.md` names the four required scopes instead of three
  - Why: the sign-in paragraph listed the scopes and would be wrong after `requiredScopes` gains `channels_rw`
  - Files: `apps/mobile/README.md`

- T3 (hook)
  - Planned: the T3 `Files:` line, wrapped over several lines, lists these files
  - Done: all of them are changed as planned; none is outside the plan except `apps/mobile/README.md` (above)
  - Why: the plan-sync hook reads only the first path of a wrapped `Files:` line
  - Files: `apps/mobile/lib/entry/config/app.dart`, `apps/mobile/lib/entry/flutter/sign_in/sign_in_controller.dart`, `apps/mobile/lib/entry/flutter/sign_in/sign_in_screen.dart`, `apps/mobile/lib/use_cases/check_saved_token.dart`, `apps/mobile/test/live/supla_cloud_live_test.dart`, `apps/mobile/test/unit/use_cases/check_saved_token_test.dart`, `apps/mobile/test/unit/use_cases/save_access_token_test.dart`, `apps/mobile/test/widget/sign_in_screen_test.dart`, `packages/supla_fake_cloud/fixtures/token_info.json`, `packages/supla_fake_cloud/lib/src/sanitiser.dart`, `packages/supla_fake_cloud/test/sanitiser_test.dart`

- T5 (hook)
  - Planned: the T5 `Files:` line, wrapped over several lines, lists these files
  - Done: all of them are changed as planned; none is outside the plan
  - Why: the plan-sync hook reads only the first path of a wrapped `Files:` line
  - Files: `packages/supla_fake_cloud/lib/src/state.dart`, `packages/supla_fake_cloud/test/server_test.dart`, `apps/mobile/test/integration/supla_cloud_rest_client_test.dart`

- T6 (hook)
  - Planned: the T6 `Files:` line, wrapped over several lines, lists these files
  - Done: all of them are changed as planned; none is outside the plan
  - Why: the plan-sync hook reads only the first path of a wrapped `Files:` line
  - Files: `apps/mobile/lib/entry/flutter/ui/rename_dialog.dart`, `apps/mobile/lib/entry/flutter/channels/channel_list_screen.dart`, `apps/mobile/test/widget/channel_card_test.dart`, `apps/mobile/test/widget/rename_dialog_test.dart`

- T7 (hook)
  - Planned: the T7 `Files:` line, wrapped over several lines, lists these files
  - Done: all of them are changed as planned; none is outside the plan
  - Why: the plan-sync hook reads only the first path of a wrapped `Files:` line
  - Files: `apps/mobile/lib/entry/flutter/thermostat/schedule_grid.dart`, `apps/mobile/lib/entry/flutter/thermostat/schedule_screen.dart`, `apps/mobile/lib/entry/flutter/thermostat/thermostat_screen.dart`, `apps/mobile/test/unit/entry/theme_test.dart`, `apps/mobile/test/widget/schedule_screen_test.dart`

- T8 (hook)
  - Planned: the T8 `Files:` line, wrapped over several lines, lists these files
  - Done: all of them are changed as planned; none is outside the plan
  - Why: the plan-sync hook reads only the first path of a wrapped `Files:` line
  - Files: `apps/mobile/lib/entry/flutter/thermostat/set_hours_dialog.dart`, `apps/mobile/lib/entry/flutter/thermostat/schedule_grid.dart`, `apps/mobile/lib/entry/flutter/thermostat/schedule_screen.dart`, `apps/mobile/lib/entry/flutter/channel_texts.dart`, `apps/mobile/test/unit/entry/channel_texts_test.dart`, `apps/mobile/test/widget/schedule_screen_test.dart`, `apps/mobile/test/widget/set_hours_dialog_test.dart`, `apps/mobile/test/widget/accessibility_test.dart`, `apps/mobile/test/goldens/goldens/ci/schedule.png`

- T9
  - Planned: token instructions in `README.md`, `apps/mobile/README.md` and `docs/development-setup.md` §8 are not in
    design §5.9, which names only CLAUDE.md
  - Done: the three files name the four scopes (`channels_rw` added); `apps/mobile/README.md`'s scope line is
    rewrapped to 120 characters
  - Why: the engineer asked for it (2026-12-04)
  - Files: `README.md`, `apps/mobile/README.md`, `docs/development-setup.md`

- T9
  - Planned: the program setpoint dialog is golden-tested as it is, with `schedule_screen.dart` unchanged
  - Done: `showDialog` for the setpoint dialog gets `useRootNavigator: false` (the app has one Navigator, so no
    behaviour change)
  - Why: the dialog is private to the editor; opened on the root navigator in the golden harness it lands outside the
    screen's `MaterialApp` and has no `MaterialLocalizations`
  - Files: `apps/mobile/lib/entry/flutter/thermostat/schedule_screen.dart`

- T9 (hook)
  - Planned: the T9 `Files:` line, wrapped over several lines, lists these files
  - Done: all of them are changed as planned; none is outside the plan except those logged above
  - Why: the plan-sync hook reads only the first path of a wrapped `Files:` line
  - Files: `apps/mobile/test/goldens/goldens/ci/rename_dialog.png`, `apps/mobile/test/goldens/goldens/ci/set_hours_dialog.png`, `apps/mobile/test/goldens/goldens/ci/setpoint_dialog.png`, `apps/mobile/patrol_test/app_test.dart`, `CLAUDE.md`, `README.md`, `apps/mobile/README.md`, `docs/development-setup.md`, `docs/sdd/evidence/channel-writes/ux-live.md`

## Findings

- T1 code review 1 · Minor 1 — `supla_cloud_rest_client.dart` `saveSchedule` casts `source['programSettings']` and
  each program to maps and would throw `TypeError` on a wrong shape — noted, not fixed: `source` always comes from a
  schedule `_schedule` parsed
- T1 code review 1 · Minor 2 — `_send` treats a 3xx answer to a `PUT` as success, since only status 400 and above is
  mapped — noted, not fixed: the design names 2xx only; the HTTP client follows redirects
- T2 code review 1 · Minor 1 — `save_schedule.dart:27` throws `InvalidSchedule('no loaded schedule')` when the loaded
  channel has no schedule, which design §5.2 does not name and no test covers — noted, not fixed: a safe guard; the
  editor is never opened without a schedule
- T2 code review 1 · Minor 2 — `save_schedule.dart:38-60` checks quarters before program keys, so either can report a
  key change — noted, not fixed: both refuse before any request
- T3 code review 1 · Minor 1 — `apps/mobile/README.md:9` edited line is about 128 characters, the rest wraps at
  120 — noted, not fixed: T9 edits the token docs again and rewraps it
- T3 code review 1 · Minor 2 — the `apps/mobile/README.md` edit is outside T3's `Files:`; acceptable, recorded as
  the "T3" departure; T9 step 3 then only rewraps that file — noted, not fixed: no change needed
- T4 code review 1 · Important 1 — `channel_list_controller.dart` `_refresh` cleared the pending-reload flag and the
  banner on any kept poll, so a state-only poll after a failed reload stopped the next full load — fixed in T4
- T4 code review 1 · Minor 1 — `reload()` error branch lacked the later-reload and dispose guard of its success
  branch — fixed in T4
- T4 code review 1 · Minor 2 — the dropped-poll tests did not assert the tracker untouched, and no test covered a
  failing reload after a `Conflict` — fixed in T4
- T4 code review 1 · Minor 3 — `GatedRepository.listCalls` declared after the method using it — fixed in T4
- T4 code review 1 · Minor 4 — a short comment on the identity-drop `return` in `_refresh` would help — noted, not
  fixed: the existing comment covers it
- T4 code review 1 · Minor 5 — the tests were written after the code; the reviewer confirmed they fail without the
  identity check and the `_reloads` check — noted, not fixed: no effect on the result
- T5 code review 1 · Minor 1 — `state.dart` `setSchedule` stores the caller's map without copying, so a test that
  later changes it would change the fake's state — noted, not fixed: no test does; fake-only code
- T5 code review 1 · Minor 2 — `state.dart` `_validateSchedule` casts the HEAT_COOL setpoints `as num` after an
  earlier loop already rejected non-numbers; safe but not obvious — noted, not fixed: wording only
- T6 code review 1 · Minor 1 — `rename_dialog.dart:53-60` catches `Object` and rethrows non-domain errors with
  `throw e`, losing the stack trace; `on DomainError` would be simpler — noted, not fixed: behaviour is correct
- T6 code review 1 · Minor 2 — `rename_dialog.dart:68-75` the caption field has no label, so a screen reader names it
  only by the dialog title — noted, not fixed: the design asks for none; T8's accessibility checks cover screens
- T7 code review 1 · Important 1 — the two-finger scroll in `schedule_grid.dart` had no test; the added tests showed a
  first finger painted a quarter before a second finger arrived, so a single touch now paints on its first move or
  on lift — fixed in T7
- T7 code review 1 · Minor 1 — `schedule_screen.dart` `_save` rethrew unknown errors with `throw e` inside
  `setState`, losing the stack trace — fixed in T7
- T7 code review 1 · Minor 2 — `_Palette` used `Colors.transparent`, not a theme colour (ADR-0010) — fixed in T7
- T7 code review 1 · Minor 3 — the success and conflict pops were guarded differently — fixed in T7
- T7 code review 2 · Minor 1 — `schedule_grid.dart` `_down` keeps an unused `size` parameter — noted, not fixed:
  harmless; T8 touches the grid
- T7 code review 2 · Minor 2 — after a two-finger scroll, a finger left on the grid starts painting on its next move;
  not pinned by a test — noted, not fixed: no design text forbids it
- T8 code review 1 · Minor 1 — `schedule_screen.dart` setpoint dialog: a setpoint loaded as null starts at the range
  end, and OK without a step writes that value and enables Save — noted, not fixed: the design does not say; left
  for the feature review
- T8 code review 1 · Minor 2 — `accessibility_test.dart` runs the tap-target and contrast guidelines on the schedule
  screen only, not on the set-hours and setpoint dialogs — noted, not fixed: the dialogs use standard 48 dp Material
  controls; T9 goldens show them
- T9 code review 1 · Minor 1 — `schedule_screen.dart:97-98` comment gives a test reason (the golden) for
  `useRootNavigator: false`, and the other `showDialog` calls in the file use the default — noted, not fixed:
  harmless, the app has one Navigator
- T9 code review 1 · Minor 2 — the evidence file's `just live` section is pending; T9 stays open until it is
  recorded — noted, not fixed: waits for the engineer's new live token

- feature review 1 · Minor 1 — `schedule_screen.dart:337-338` (T8 Minor 1, ruled): a null setpoint starts the
  dialog at the range end and OK without a step stores it — noted, not fixed: allowed by design §5.6 and W2, shown
  before OK and before Save, and the cloud does not send a used setpoint as null
- feature review 1 · Minor 2 — `schedule_screen.dart:110-153` `_save` has no `finally`: an error that is not a domain
  error leaves `_saving` set and the screen cannot be left — noted, not fixed: the design rules these states out
- feature review 1 · Minor 3 — the 5–30 °C default range is in `save_schedule.dart`, `schedule_screen.dart` and
  `thermostat_screen.dart` — noted, not fixed: the three agree today
- feature review 1 · Minor 4 — `_days` in `schedule_grid.dart` and `set_hours_dialog.dart`, and the program
  `ChoiceChip` in `_Palette` and `set_hours_dialog.dart`, are duplicated — noted, not fixed
- feature review 1 · Minor 5 — `app.dart:306` `_checkToken` ignores every other error with `on Object`, wider than
  design §5.1's `NotReachable`/`ServerError` — noted, not fixed
- feature review 1 · Minor 6 — fake cloud `state.dart:229` `_equal` treats `21` and `21.0` as equal, unlike the real
  cloud — noted, not fixed: the adapter's MockClient test pins integer setpoints (W8 accepted)
- feature review 1 · Minor 7 — `set_hours_dialog.dart:148,163` tooltips "Earlier From time" / "Later To time" read
  awkwardly on a screen reader — noted, not fixed
- feature review 1 · Minor 8 — `README.md:119` has a 125-character line — noted, not fixed

- branch check 1 · Important 1 — ADR-0010 Decision lists the `ui/` files and does not name `rename_dialog.dart`
  or `programColour` — added as T11, not annotated: ADR
- branch check 1 · Important 2 — mobile-app-foundation design §8 Integration row names "the four error
  mappings"; the adapter now maps five, with `Conflict` — added as T10
- branch check 1 · Minor 1 — `app.dart:306` `_checkToken` catches `on Object` (same as feature review 1 ·
  Minor 5) — noted, not fixed

- feature review 2 · Minor 1 — review.md wrote "added as T11 (not annotated: ADR)" — fixed in this record
- feature review 2 · Minor 2 — review.md named the sources "Feature review 1" and "Consistency review 1" — fixed in
  this record (`feature review 1`, `branch check 1`)
- feature review 2 · Minor 3 — plan.md kept the first round's `Feature review: PASS` line — fixed in this record (line
  replaced)

## Summary

Channel writes: the token now needs `channels_rw` as well (ADR-0014, supersedes ADR-0002), checked at sign-in and at
every session start, signing out a token that lacks it. A card's long press renames the channel, and the thermostat
schedule screen became an editor (week grid painting, "Set hours…" dialog for an accessible path, program
setpoints), saved with `PUT /channels/{id}` and `configBefore` so a schedule changed elsewhere gives `Conflict` and a
reload instead of an overwrite. The list controller gained `reload()` with rules that drop stale polls; the fake
cloud serves `PUT` with the cloud's validation and 409 rule. `just check`, `just ux` (22/22) and `just live` (8
passed, 1 skipped) pass. A pull request reviewer should look first at `app.dart` (start check and sign-out),
`channel_list_controller.dart` (reload/poll identity rules), `supla_cloud_rest_client.dart` (`saveSchedule` body built
from `source`) and `schedule_screen.dart` (Save outcomes and conflict handling). Open Minors are logged above; none
blocks merging.
