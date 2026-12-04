# Plan — channel-writes

Status: approved
Approved-by: Łukasz Sawicki · 2026-12-04
Reads: docs/sdd/design/channel-writes.md, docs/sdd/threats/channel-writes.md,
docs/adr/0014-token-requires-channels-rw-checked-each-session.md,
docs/adr/0005-flutter-app-structure-and-rest-client.md, docs/adr/0010-ostoja-ui-kit-and-theme.md,
docs/adr/0011-golden-tests-with-alchemist.md, docs/sdd/pipeline-review.md

Build the approved channel writes: `channels_rw` required at sign-in and checked at every session start (ADR-0014),
rename from a card's long press, and a weekly schedule editor (week grid, "Set hours…" dialog, program setpoints)
saved with `configBefore` so a schedule changed elsewhere is never overwritten; plus the list reload rules, the fake
cloud's `PUT`, goldens, Patrol and the live scope check. The threat model changes nothing in the design (W1, W2, W3,
W6, W8 accepted). Local checks come from `docs/sdd/pipeline-review.md` §2: every task runs `just check` (format,
`flutter analyze`, `just lint-ci`, unit, widget, integration, golden and fake-cloud tests, `architecture_test.dart`)
before its commit; T9 also runs `just ux` and `just live`; gitleaks runs on every commit. Order: the domain and
adapter write path first, then the use cases, then scopes and session start, then the list controller's reload, then
the fake cloud, then the rename UI, then the schedule editor in two tasks, and last goldens, Patrol, live and docs.
No UI reaches a write before its use case, adapter and controller exist.

Conventions for every task: widget tests and goldens use in-memory fakes with made-up captions and values, never HTTP
or fixtures; tests find channels by function, never by recorded id; adapter edge cases use `package:http/testing.dart`
`MockClient`; tests that open sockets use `test()`, not `testWidgets()`; a task that changes how a widget with a
golden looks runs `just goldens` and commits the images in `apps/mobile/test/goldens/goldens/ci/` with the code
(ADR-0011); colours and text styles come only from the theme (ADR-0010). Commits follow CLAUDE.md (subject starts
with `NO_TICKET`, at most 72 characters, `git commit` in its own shell call). The live suite never sends `PUT`.

- [x] **T1: Write port, `Conflict`, `WeeklySchedule.source` and the adapter's `PUT`**
  - Traces: design §5.2 Domain (`ChannelRepository`, `WeeklySchedule.source`/`copyWith`, `Conflict`); §5.3 Adapter;
    §10 `DomainError`; threats W4 (writes go only to the account's cloud)
  - Files: `apps/mobile/lib/domain/repositories/channel_repository.dart`,
    `apps/mobile/lib/domain/entities/weekly_schedule.dart`, `apps/mobile/lib/domain/errors/errors.dart`,
    `apps/mobile/lib/entry/adapters/supla_cloud_rest_client.dart`,
    `apps/mobile/lib/entry/flutter/channels/channel_list_controller.dart` (`_handle` case),
    `apps/mobile/lib/entry/flutter/history/history_controller.dart` (switch case),
    every in-memory `ChannelRepository` in tests, each gaining `rename`/`saveSchedule` that record or throw
    `UnimplementedError`: `apps/mobile/test/unit/use_cases/fake_channel_repository.dart`,
    `apps/mobile/test/widget/accessibility_test.dart`, `apps/mobile/test/widget/channel_screen_test.dart`,
    `apps/mobile/test/widget/channel_list_screen_test.dart`, `apps/mobile/test/widget/meter_screen_test.dart`,
    `apps/mobile/test/widget/history_screen_test.dart`, `apps/mobile/test/widget/cover_screen_test.dart`,
    `apps/mobile/test/widget/light_screen_test.dart`, `apps/mobile/test/widget/thermostat_screen_test.dart`,
    `apps/mobile/test/goldens/screens_golden_test.dart`, `apps/mobile/test/widget/app_test.dart` (`FakeClient`); and
    `apps/mobile/test/integration/supla_cloud_rest_client_test.dart`,
    `apps/mobile/test/unit/domain/weekly_schedule_test.dart`,
    `apps/mobile/test/unit/entry/channel_list_controller_test.dart`,
    `apps/mobile/test/unit/entry/history_controller_test.dart`
  - Test first: `MockClient` tests: `rename(7, 'Hall')` sends `PUT …/api/3/channels/7` with body exactly
    `{"caption":"Hall"}`; `saveSchedule` sends exactly
    `{"config":{"weeklySchedule":W},"configBefore":{"weeklySchedule":S}}` where S equals the loaded JSON in values and
    types (a loaded integer setpoint `21` stays `21`, an unknown key in the schedule and in a program is copied into W
    and S, the mode string is unchanged) and W has the edited quarters and setpoints; `PUT` 200 → ok, 400/422 →
    `ActionRejected('The cloud rejected the change.')`, 401/403 → `Unauthorized`, 409 → `Conflict`, 500 →
    `ServerError`, timeout → `NotReachable`; a `PATCH` answered 409 still gives `ActionRejected`; `saveSchedule` with
    a null `source` throws `StateError`; a parsed schedule's `source` is the decoded map. Unit: `copyWith` keeps
    `source`. Controllers: a `Conflict` reaching `ChannelListController._handle` (through `act`) and
    `HistoryController` sets no banner, as `ActionRejected` does.
  - Steps:
    1. Port methods; `Conflict` subtype; `WeeklySchedule.source` and `copyWith`.
    2. Adapter: `_send` takes `PUT` with its own status mapping; `rename`; `saveSchedule` building W from `source`;
       `_schedule` keeps `source`.
    3. `Conflict` case in `ChannelListController._handle` and `HistoryController`, handled like `ActionRejected`.
    4. Test fakes gain the two methods (all files listed above, `app_test.dart`'s `FakeClient` included).
  - Done when: `just check` passes; nothing in the UI calls the new methods yet.

- [x] **T2: `RenameChannel` and `SaveSchedule` use cases**
  - Traces: design §5.2 Domain (`RenameChannel`, `InvalidCaption`, `SaveSchedule`, `InvalidSchedule`); §12 caption
    counting; threats W2, W5
  - Files: `apps/mobile/lib/use_cases/rename_channel.dart` (new), `apps/mobile/lib/use_cases/save_schedule.dart` (new),
    `apps/mobile/test/unit/use_cases/rename_channel_test.dart` (new),
    `apps/mobile/test/unit/use_cases/save_schedule_test.dart` (new),
    `apps/mobile/test/unit/use_cases/fake_channel_repository.dart`
  - Test first: rename trims and sends; empty or blank, 101 code points → `InvalidCaption` and no call; 100 code
    points (incl. an emoji counted by code points) passes. SaveSchedule throws `InvalidSchedule` and calls nothing for:
    671 quarters; a quarter not 0 and not a key; a key added or removed; a mode changed; a changed HEAT heat outside
    the range; a changed COOL cool null; a changed HEAT_COOL with heat above cool minus offset. It passes and calls
    `saveSchedule(id, edited)` (edited carries the loaded `source`) for: NOT_SET and OFF programs with null setpoints;
    a HEAT program with a null cool; an unchanged program loaded outside the range; null `temperatureRange` (5–30 °C)
    and null `heatCoolOffset` (0).
  - Steps:
    1. `RenameChannel` with `InvalidCaption`.
    2. `SaveSchedule(channel loaded, edited)` with the rules of design §5.2 and `InvalidSchedule`.
  - Done when: `just check` passes; `architecture_test.dart` passes (no Flutter or `entry/` imports).

- [x] **T3: `channels_rw` required, checked at session start (ADR-0014)**
  - Traces: design §5.1 Scopes and session start; §5.7 (token-info scope); §5.8 Live check; §10 Sign-in, App start,
    Live suite; ADR-0014; threats W1, W6, W7, W9
  - Files: `apps/mobile/lib/use_cases/save_access_token.dart` (`requiredScopes`, `missingScopesText`),
    `apps/mobile/lib/use_cases/check_saved_token.dart` (new),
    `apps/mobile/lib/entry/flutter/sign_in/sign_in_controller.dart`,
    `apps/mobile/lib/entry/flutter/sign_in/sign_in_screen.dart` (hint), `apps/mobile/lib/entry/config/app.dart`
    (`_showList(account, checkToken:)`, `_SignedIn`/`_SignedInState` runs the check),
    `packages/supla_fake_cloud/lib/src/sanitiser.dart` (`_scope`),
    `packages/supla_fake_cloud/fixtures/token_info.json`,
    `apps/mobile/test/unit/use_cases/save_access_token_test.dart`,
    `apps/mobile/test/unit/use_cases/check_saved_token_test.dart` (new),
    `apps/mobile/test/widget/sign_in_screen_test.dart`, `apps/mobile/test/widget/app_test.dart`,
    `apps/mobile/test/integration/supla_cloud_rest_client_test.dart` (scope lists),
    `packages/supla_fake_cloud/test/sanitiser_test.dart` (the token-info scope test),
    `apps/mobile/test/goldens/screens_golden_test.dart` and `apps/mobile/test/goldens/goldens/ci/sign_in*.png` (the
    hint changes the sign-in golden), `apps/mobile/test/live/supla_cloud_live_test.dart` (only the test name becomes
    'token-info grants the four required scopes'; its `requiredScopes.difference` check covers four once
    `requiredScopes` does)
  - Test first: `SaveAccessToken` refuses a token lacking only `channels_rw`; `missingScopesText` gives "The token
    lacks required scopes: channels_rw. Make a new token in Supla Cloud and sign in with it."; `CheckSavedToken`
    returns on four scopes, throws `MissingScopes` when one lacks, passes `Unauthorized`/`NotReachable`/`ServerError`
    through and clears nothing. `app_test.dart`: app start with a saved token whose verifier lacks `channels_rw` ends
    on sign-in with that message and both the token store and the history store cleared; `Unauthorized` likewise with
    its message; `NotReachable` and `ServerError` leave the list shown and nothing cleared; the list's first load is
    not delayed by a slow check; a fresh sign-in does not run the check again; a check finishing after sign-out does
    not sign out a later session. Sign-in screen shows the hint "Make a token with Channels: Read, Modification,
    Action execution and Locations: Read".
  - Steps:
    1. `requiredScopes`, `missingScopesText`, `CheckSavedToken`.
    2. Sign-in controller uses `missingScopesText`; hint text.
    3. `app.dart`: `_showList(account, checkToken:)` passes the account and the flag to `_SignedIn`;
       `_SignedInState.initState` runs `CheckSavedToken(client.verifier)(account)` when the flag is set, ignores the
       result when unmounted, and calls `onUnauthorized(reason)` on `MissingScopes`/`Unauthorized`.
    4. Fake cloud scope in `_scope` and `token_info.json`.
    5. `just goldens` for the sign-in golden; images committed.
  - Done when: `just check` passes; sign-in images committed.

- [x] **T4: List controller writes and reload rules**
  - Traces: design §5.4 List controller; §10 Channel list loading; threats W3, W10
  - Files: `apps/mobile/lib/entry/flutter/channels/channel_list_controller.dart` (new `required` parameters
    `renameChannel` and `saveSchedule`), `apps/mobile/lib/entry/config/app.dart` (passes them), and every other place
    the controller is built, which passes fakes: `apps/mobile/test/unit/entry/channel_list_controller_test.dart`,
    `apps/mobile/test/goldens/screens_golden_test.dart`, `apps/mobile/test/widget/accessibility_test.dart`,
    `apps/mobile/test/widget/channel_list_screen_test.dart`, `apps/mobile/test/widget/channel_screen_test.dart`,
    `apps/mobile/test/widget/cover_screen_test.dart`, `apps/mobile/test/widget/history_screen_test.dart`,
    `apps/mobile/test/widget/light_screen_test.dart`, `apps/mobile/test/widget/meter_screen_test.dart`,
    `apps/mobile/test/widget/thermostat_screen_test.dart`
  - Test first: `rename` and `saveSchedule` call their use case then `reload()`, which replaces the list; a write whose
    reload fails returns normally, sets the banner and the next poll runs `listChannels` (pending flag) and clears it;
    a poll started before `reload()` and ending after it drops its result (no notify, tracker untouched); a poll
    started during `reload()` and ending after it drops its result; a poll ending before the reload is replaced by
    it; of two overlapping reloads only the later one's result is kept (`_reloads`); `Conflict` runs `reload()` and is
    rethrown; `Unauthorized` from a write calls `onUnauthorized`; `ActionRejected`, `NotReachable`, `ServerError`,
    `InvalidCaption`, `InvalidSchedule` are rethrown without setting the banner or `actionError`.
  - Steps:
    1. `reload()` with `++_generation` and `++_reloads`; pending reload flag.
    2. `_refresh` keeps its result only if `_channels` is identical to the list it read; runs `listChannels` while a
       reload is pending.
    3. `rename`, `saveSchedule`; wiring in `app.dart`.
  - Done when: `just check` passes; existing poll and pending tests still pass.

- [x] **T5: Fake cloud `PUT /channels/{id}`**
  - Traces: design §5.7 Fake cloud; §3 Constraints (cloud validation); §8 Integration, Fake cloud; §10 Fake cloud;
    ADR-0003; threats W4 (no fixture changes), W8
  - Files: `packages/supla_fake_cloud/lib/src/server.dart` (`PUT` route, `FakeSuplaCloud.setSchedule`),
    `packages/supla_fake_cloud/lib/src/state.dart` (caption, schedule write, validation, merge rule),
    `packages/supla_fake_cloud/test/server_test.dart`, `apps/mobile/test/integration/supla_cloud_rest_client_test.dart`
  - Test first: `server_test.dart` (channels found by function): caption `PUT` 200 and the next `GET /channels` shows
    it; 101 characters, a non-string, an extra key or an unknown id → 400/404; `config` with another key or on a
    channel without a schedule → 400; schedule with 671 quarters, a quarter not a key, a missing program key, a HEAT
    setpoint outside the named constraint (`defaultTemperatureConstraintName`, `room` fallback), HEAT_COOL gap below
    `heatCoolOffsetMin` → 400; valid save with matching `configBefore` → 200 and stored; after `setSchedule`, a save
    with the old `configBefore` → 409 and nothing changed; a save whose new value equals the stored one → 200 no-op;
    after `setSchedule`, a save whose new value equals `configBefore`'s → 200 and the stored one unchanged (no 409);
    started with scopes lacking `channels_rw` → 403; a caption and a schedule `PUT`, then `POST /_control/reset`,
    then `GET /channels` shows the fixture values again. Rest client against the fake: rename then `listChannels` shows
    the caption; load, edit, save, load again shows the edit with a new `source`; `setSchedule` then save →
    `Conflict`; invalid schedule → `ActionRejected`; scopes without `channels_rw` → `Unauthorized`.
  - Steps:
    1. `CloudState`: `rename`, `writeConfig(id, body)` with validation and the merge/409 rule; `setSchedule`.
    2. `server.dart`: `PUT` route with body-key rules and the 403 scope rule; public `setSchedule`.
  - Done when: `just check` passes; no fixture file changes.

- [x] **T6: Rename from a card's long press**
  - Traces: design §5.5 Rename UI; §10 Card long press; threats W5
  - Files: `apps/mobile/lib/entry/flutter/ui/channel_card.dart` (`onLongPress` on `InkWell` and `Semantics`),
    `apps/mobile/lib/entry/flutter/ui/rename_dialog.dart` (new),
    `apps/mobile/lib/entry/flutter/channels/channel_list_screen.dart` (sheet),
    `apps/mobile/test/widget/channel_card_test.dart`, `apps/mobile/test/widget/rename_dialog_test.dart` (new),
    `apps/mobile/test/widget/channel_list_screen_test.dart`
  - Test first: long press on any card (also offline) opens a sheet with "Rename"; the card's semantics offer a
    long-press action with hint "Rename"; the dialog is prefilled, Save disabled for blank, unchanged or over 100
    code points; Save calls `rename` with the trimmed text, shows progress with both buttons disabled, closes on
    success; `ActionRejected`, `NotReachable`, `ServerError`, `Conflict` ("The cloud rejected the change.") and
    `InvalidCaption` ("Use 1 to 100 characters.") show under the field with the dialog open; `Unauthorized` closes it.
  - Steps:
    1. Card `onLongPress` and semantics.
    2. `RenameDialog` calling the controller's `rename`.
    3. List screen sheet.
  - Done when: `just check` passes; `just goldens` run if a list golden changes.

- [x] **T7: Schedule editor: grid, palette, Save and conflicts**
  - Traces: design §5.6 Schedule editor (opening, loaded channel, colours, palette, grid, app bar, Save outcomes);
    §10 Schedule screen; threats W2, W3, W10
  - Files: `apps/mobile/lib/entry/flutter/ui/theme.dart` (`programColour` pairs),
    `apps/mobile/lib/entry/flutter/thermostat/schedule_grid.dart` (new),
    `apps/mobile/lib/entry/flutter/thermostat/schedule_screen.dart`,
    `apps/mobile/lib/entry/flutter/thermostat/thermostat_screen.dart` (opens the editor with the controller and id),
    `apps/mobile/test/unit/entry/theme_test.dart`, `apps/mobile/test/widget/schedule_screen_test.dart`,
    `apps/mobile/test/widget/thermostat_screen_test.dart`, `apps/mobile/test/goldens/screens_golden_test.dart` (the
    existing `schedule` scenario takes the new constructor), `apps/mobile/test/goldens/goldens/ci/schedule*.png`
  - Test first: `programColour` gives the five fill/text pairs and repeats from 1 above 4; the editor keeps the
    loaded channel; Off is the first brush; a tap paints one quarter, a drag across two days paints every quarter
    passed; a run of 16 logical pixels or more shows its number, a shorter one none; grid cells are excluded from
    semantics; the row height is the available height over 96 but at least 4 logical pixels, and the grid scrolls only
    when the screen is shorter than that; Save is disabled until a change; the app bar back and the system back
    (`PopScope`) with edits ask "Discard changes?" (Keep editing keeps, Discard pops); Save → `saveSchedule` with the
    edited schedule, and while it runs Save and the editor are disabled, so a second tap sends nothing; success pops
    with "Schedule saved"; `Conflict` with a new `source` object resets to it and shows the reloaded message;
    `Conflict` with the same object pops with "Open it again…";
    `ActionRejected`/`NotReachable`/`ServerError`/`InvalidSchedule` show a message and keep the edits; `Unauthorized`
    signs out; no Schedule button for a null schedule.
  - Steps:
    1. `programColour`.
    2. `ScheduleGrid` (columns, rows, hour labels, tap/drag paint, two-finger scroll, run numbers, `ExcludeSemantics`).
    3. `ScheduleScreen` editor state, palette, app bar Save, discard prompt, Save outcomes; thermostat screen wiring.
    4. Update the `schedule` golden scenario's constructor; `just goldens` (this updates `schedule*.png`; T8 and T9
       update it again as the screen grows).
  - Done when: `just check` passes; images committed. The Patrol test "open a thermostat's schedule" fails from here
    until T9 rewrites it; `just ux` is not run before T9.

- [x] **T8: Schedule editor: accessible path and program setpoints**
  - Traces: design §5.6 Schedule editor (day-column semantics, "Set hours…", `SetHoursDialog`, program list and
    setpoint dialog, `programText`, `scheduleRangeText`); §11 ux-refresh §3 exception; threats W2
  - Files: `apps/mobile/lib/entry/flutter/thermostat/set_hours_dialog.dart` (new),
    `apps/mobile/lib/entry/flutter/thermostat/schedule_grid.dart` (day-column semantics),
    `apps/mobile/lib/entry/flutter/thermostat/schedule_screen.dart` (button, program list, setpoint dialog),
    `apps/mobile/lib/entry/flutter/channel_texts.dart` (`programText`),
    `apps/mobile/test/unit/entry/channel_texts_test.dart`, `apps/mobile/test/widget/schedule_screen_test.dart`,
    `apps/mobile/test/widget/set_hours_dialog_test.dart` (new), `apps/mobile/test/widget/accessibility_test.dart`
    (schedule screen), `apps/mobile/test/goldens/goldens/ci/schedule*.png`
  - Test first: `programText` for HEAT, COOL, HEAT_COOL, NOT_SET, OFF; each day column's semantics label "<day>
    schedule", value the day's `scheduleRangeText` ranges joined by "; ", custom action "Set hours" opening the
    dialog with that day chip selected; the "Set hours…" button (key `schedule-set-hours`) opens it with no day
    selected, From 00:00, To 01:00 and the current brush; Apply disabled with no day or To not after From; Apply on
    two days paints those quarters; program rows tappable except NOT_SET and OFF; the setpoint dialog steps 0.5 °C
    inside the range, keeps HEAT_COOL heat at most cool minus offset, and a setpoint loaded outside the range moves
    inside on its first step; the schedule screen passes `androidTapTargetGuideline`, `labeledTapTargetGuideline` and
    `textContrastGuideline` at 360 dp width; the day chips wrap at 360 dp.
  - Steps:
    1. `programText`; program list and setpoint dialog.
    2. Day-column semantics with the custom action.
    3. `SetHoursDialog` and the "Set hours…" button.
  - Done when: `just check` passes; `just goldens` run and the `schedule` images (button and program list now shown)
    committed.

- [x] **T9: Goldens, Patrol, live check and docs**
  - Traces: design §2 G6; §5.8 Live check; §5.9 Docs; §8 Golden, UX, Live; threats W9
  - Files: `apps/mobile/test/goldens/screens_golden_test.dart`, `apps/mobile/test/goldens/goldens/ci/` (images),
    `apps/mobile/patrol_test/app_test.dart`, `CLAUDE.md`, `README.md`, `apps/mobile/README.md`,
    `docs/development-setup.md`, `docs/sdd/evidence/channel-writes/ux-live.md` (new)
  - Test first: goldens (made-up data), light and dark: new scenarios for the rename dialog, the program setpoint
    dialog and the set-hours dialog. The existing `schedule` scenario (light and dark in one image) is owned by T7
    and T8; T9 adds no schedule scenario. Patrol on the fake: "rename a channel" (long press, Rename, type, Save, the
    card shows the new caption); "edit a thermostat's schedule" (paint by drag and by "Set hours…", Save, reopen, the
    change is there). The existing "open a thermostat's schedule" test, which expects the read-only range text, is
    rewritten to open the editor and find the day column's semantics value ("00:00–06:00  Program 2 · 17.0 °C" in
    Monday's value).
  - Steps:
    1. Goldens; `just goldens`.
    2. Patrol tests; run `just ux`.
    3. Token instructions name the four scopes: `README.md` (its "Supla Cloud token" section),
       `apps/mobile/README.md` (the scopes the app checks) and `docs/development-setup.md` §8 (the live token, which
       needs Channels: Read, Modification and Action execution, and Locations: Read). This goes
       beyond design §5.9 at the engineer's request (2026-12-04) and is logged as a departure in review.md.
    4. The engineer regenerates the live token with `channels_rw` in `~/.config/ostoja.env`; run `just live` (the
       scope check; no `PUT`; `STOP` only on the safe shutter).
    5. CLAUDE.md: Architecture "four domain errors" becomes five with `Conflict`; "Supla Cloud facts": the four
       required scopes, `PUT /channels/{id}` for caption and `weeklySchedule` (200; 409 with `configBefore`), and the
       endpoint list gains the `PUT`.
    6. Evidence file: `just ux` and `just live` results (pass counts, no ids, captions or host).
  - Done when: `just check`, `just ux` and `just live` pass; evidence committed.

- [x] **T10: mobile-app-foundation design §8 Integration row names four error mappings**
  - Traces: consistency review
  - Files: `docs/sdd/design/mobile-app-foundation.md`
  - Test first: none (documentation only)
  - Steps: The §8 Testing approach Integration row says "`SuplaCloudRestClient` against the in-process fake cloud:
    every endpoint, action names per function, rejected action → `ActionRejected`, the four error mappings, timeout".
    What holds now: the adapter maps five domain errors; a `PUT` answered 409 gives `Conflict` and any other 4xx on a
    write gives `ActionRejected`, tested against the fake cloud and with `MockClient` (channel-writes design §5.3).
    Add the plan-task note under that table (`> Superseded by channel-writes plan T10 · <date>: <what holds now>.`,
    `references/templates/common.md` "Superseded statements"), written with the Edit or Write tool, never a shell
    command, so the claim guard sees it. If the guard refuses the write, stop and report it without retrying or
    getting around it. Do not change the row's text.
  - Done when: the note is committed; `just check` passes.

- [x] **T11: ADR-0010's list of `ui/` files** — not annotated: ADR
  - Traces: consistency review
  - Files: none
  - Test first: none
  - Steps: ADR-0010 Decision says "The app's look lives in `apps/mobile/lib/entry/flutter/ui/`: `theme.dart` (…),
    `temperature_tint.dart` (…), `channel_card.dart` (…), `temperature_dial.dart` (…) and `channel_screen.dart` (…)."
    What holds now: `ui/` also holds `rename_dialog.dart` (`RenameDialog`, T6), and `theme.dart` also gives
    `programColour`, the schedule programs' fill and text pairs (T7). An accepted ADR is not annotated; this task is
    the record.

Feature review: PASS — 2d64c9a5d25c97d2833caa86c08995be28a1a8bb
Consistency review: PASS — f04a0010f16c8ce2bccd28e150f3640bf1c1f8b8
