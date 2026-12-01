# Plan — thermostat-modes

Status: approved
Approved-by: Łukasz Sawicki · 2026-11-30
Reads: docs/sdd/design/thermostat-modes.md, docs/sdd/threats/thermostat-modes.md,
docs/adr/0012-controls-offered-from-possible-actions.md, docs/adr/0007-channel-state-sealed-per-kind.md,
docs/adr/0010-ostoja-ui-kit-and-theme.md, docs/sdd/pipeline-review.md

Build the approved thermostat controls: on/off for 420 and 422 from the card and the screen, a schedule/manual selector,
the state line (off, schedule, temporary change, manual, and the 422 mode), the heat/cool thermostat 422 with heat and
cool rows, a read-only schedule screen, pending that matches each new action, and fake-cloud, fixture, golden, Patrol
and read-only live coverage. The threat model changes nothing in the design (M1, M2, M5, M7, M9 accepted). Local checks
come from `docs/sdd/pipeline-review.md` §2: every task runs `just check` (format, `flutter analyze`, `just lint-ci`,
unit, widget, integration, golden and fake-cloud tests, `architecture_test.dart`) before its commit; T4 and T8 also run
`just ux`, T8 `just live`; gitleaks runs on every commit. Order: the read side and on/off first (state fields, 422, card
`Switch`, secondary line), then the new actions and their pending, the schedule model, the fake cloud and fixtures, the
420 screen additions, the 422 screen, the schedule screen, and last goldens of the new screens, Patrol, live and docs.

Conventions for every task: widget tests and goldens use in-memory fakes with made-up captions and values, never HTTP or
fixtures; in-memory channels get their actions from `test/support/channel_actions.dart` (`actionsFor`); tests find
channels by function, never by recorded id; adapter edge cases use `package:http/testing.dart` `MockClient`; tests that
open sockets use `test()`, not `testWidgets()`; a task that changes how a widget with a golden looks runs `just goldens`
and commits the images in `apps/mobile/test/goldens/goldens/ci/` with the code (ADR-0011); colours and text styles come
only from the theme (ADR-0010). No test sends an action to a real thermostat. Commits follow CLAUDE.md (subject starts
with `NO_TICKET`, at most 72 characters, `git commit` in its own shell call).

- [x] **T1: Thermostat state, 422 and on/off on the list**
  - Traces: design §2 G1, G3, G4; §5.1 Domain (`ActionKind`, `ChannelFunction`, `ThermostatMode`, `ThermostatState`);
    §5.2 Adapter and use cases (names, `_state`); §5.3 Card and list (`Switch`, secondary line); §5.6 Pending (on/off);
    §10 Thermostat card, Thermostat secondary line, Heat/cool thermostat (422), Heat/cool thermostat icon and tint,
    `ChannelFunction.supports` for 420, Replies that fail; threats M1, M3
  - Files: `apps/mobile/lib/domain/entities/action_kind.dart`, `apps/mobile/lib/domain/entities/channel_function.dart`,
    `apps/mobile/lib/domain/entities/channel_state.dart`, `apps/mobile/lib/entry/adapters/supla_cloud_rest_client.dart`,
    `apps/mobile/lib/entry/flutter/channel_texts.dart`, `apps/mobile/lib/entry/flutter/ui/channel_card.dart`,
    `apps/mobile/lib/entry/flutter/pending_tracker.dart`, `apps/mobile/test/unit/domain/channel_function_test.dart`,
    `apps/mobile/test/unit/domain/channel_state_test.dart`,
    `apps/mobile/test/integration/supla_cloud_rest_client_test.dart`,
    `apps/mobile/test/unit/entry/channel_texts_test.dart`, `apps/mobile/test/unit/entry/pending_tracker_test.dart`,
    `apps/mobile/test/widget/channel_card_test.dart`, `apps/mobile/test/goldens/screens_golden_test.dart`,
    `apps/mobile/test/goldens/goldens/ci/` (images)
  - Test first: `channel_function_test.dart` (id/kind table, id count, the "actions supported per function" set):
    `fromId(422)` is `thermostatHeatCool` with kind thermostat; 420 supports exactly `turnOn`, `turnOff`,
    `switchToProgram`, `switchToManual`, `setTemperature`; 422 exactly `turnOn`, `turnOff`, `switchToProgram`,
    `switchToManual`, `setTemperatures`. `channel_state_test.dart`: two `ThermostatState`s differing only in `mode`,
    `scheduleRunning`, `temporaryChange` or `targetCool` are not equal; `isOn` is null for a null mode, false for off
    and notSet, true for heat, cool, heatCool. Rest client with `MockClient`: `SWITCH_TO_PROGRAM_MODE`,
    `SWITCH_TO_MANUAL_MODE`, `HVAC_SET_TEMPERATURES` map to the three kinds; a 420 state `{mode: "HEAT", manual: false,
    weeklyScheduleTemporalOverride: true, temperatureHeat: 21}` gives mode heat, `scheduleRunning` true,
    `temporaryChange` true; `mode` "FAN_ONLY" gives null; missing `manual` gives null and missing override false; a 422
    state gives `targetCool`; a numeric `mode`, a string `manual`, a string `weeklyScheduleTemporalOverride` and a
    string `temperatureCool` on a 422 each give `ServerError`; a 420's `temperatureCool` is not read (`targetCool`
    null); the existing test "a thermostat keeps only the actions the app knows" now expects {turnOn, turnOff,
    switchToProgram, switchToManual, setTemperature} and `offers(ActionKind.turnOn)` true, and "unknown names are
    ignored" uses `TOGGLE` instead of `SWITCH_TO_MANUAL_MODE`; a string `temperatureMain` on a 422 gives `ServerError`.
    `channel_texts_test.dart`: secondary line "off" (mode off and notSet), "target 21.0 °C", "schedule, target 21.0 °C",
    "no target set"; 422 "heat 20.0 °C" (HEAT), "cool 24.0 °C" (COOL), "heat 20.0 °C, cool 24.0 °C" (HEAT_COOL and
    unknown), "no target set" when its targets are null, "schedule, heat 20.0 °C" for a 422 in schedule mode;
    `builtInIcon` of 422 is the thermostat icon. `pending_tracker_test.dart`: `TurnOn` on a thermostat is confirmed by
    mode heat, not by off or null; `TurnOff` by off. `channel_card_test.dart`: a thermostat offering `turnOn` and
    `turnOff` shows a `Switch` whose value is `isOn` (false when null) and toggling it sends `TurnOff`/`TurnOn`; one
    without `turnOff` shows none; the existing tap and chevron rule for `setTemperature` is unchanged.
  - Steps:
    1. `ActionKind` gains `switchToProgram`, `switchToManual`, `setTemperatures` (no actions yet: T2).
    2. `ChannelFunction.thermostatHeatCool(422)`, kind thermostat; `supports` for 420 and 422 as design §5.1.
    3. `ThermostatMode`; `ThermostatState` gains `mode`, `scheduleRunning`, `temporaryChange` (default false),
       `targetCool`, in `_fields`, and `isOn`.
    4. Adapter: the three names; `_state` thermostat branch as design §5.2.
    5. `cardSecondary` per design §5.3; card `_control` reads `ThermostatState.isOn`; `PendingTracker._isOn` matches it.
    6. `screens_golden_test.dart`: the in-memory thermostats (`_listChannels` and `_thermostats`) get `mode:
       ThermostatMode.heat` and `scheduleRunning: false`, so their cards show an on `Switch`; `just goldens`; commit the
       images.
  - Done when: `just check` passes with the regenerated goldens committed.

- [x] **T2: Schedule/manual and heat/cool actions, their bodies and pending**
  - Traces: design §5.1 Domain (`SwitchToProgram`, `SwitchToManual`, `SetTemperatures`); §5.2 (`execute`); §5.6
    Pending; §10 `PendingTracker`; threats M2, M10
  - Files: `apps/mobile/lib/domain/entities/channel_action.dart`,
    `apps/mobile/lib/entry/adapters/supla_cloud_rest_client.dart`,
    `apps/mobile/lib/entry/flutter/pending_tracker.dart`, `apps/mobile/test/unit/domain/channel_action_test.dart`,
    `apps/mobile/test/integration/supla_cloud_rest_client_test.dart`,
    `apps/mobile/test/unit/entry/pending_tracker_test.dart`
  - Test first: `channel_action_test.dart`: the three `kind`s; `SetTemperatures()` with both values null throws
    `ArgumentError`, one value is accepted. `MockClient`: `SwitchToProgram()` sends
    `{"action":"SWITCH_TO_PROGRAM_MODE"}`, `SwitchToManual()` `{"action":"SWITCH_TO_MANUAL_MODE"}`,
    `SetTemperatures(heat: 20, cool: 24)` sends `"temperatureHeat":20.0,"temperatureCool":24.0` and
    `SetTemperatures(cool: 24)` only `temperatureCool`. `pending_tracker_test.dart`: `SwitchToProgram` confirmed by
    `scheduleRunning` true, not false or null; `SwitchToManual` by false; `SetTemperatures(heat: 20, cool: 24)`
    confirmed when both targets are within the thermostat tolerance, not when only one is; `SetTemperatures(cool: 24)`
    only checks `targetCool`.
  - Steps:
    1. The three actions; `SetTemperatures` validates at construction.
    2. `execute` bodies as design §5.2, leaving out nulls.
    3. `_confirms` cases as design §5.6, using the existing thermostat tolerance.
  - Done when: `just check` passes; no UI sends the new actions yet.

- [x] **T3: Weekly schedule and heat/cool offset on `Channel`**
  - Traces: design §5.1 Domain (`WeeklySchedule`, `Program`, `ScheduleRange`, `Channel`); §5.2 (`weeklySchedule`,
    `heatCoolOffsetMin`, `RefreshChannelStates`); threats M4, M7, M8
  - Files: `apps/mobile/lib/domain/entities/weekly_schedule.dart` (new), `apps/mobile/lib/domain/entities/channel.dart`,
    `apps/mobile/lib/entry/adapters/supla_cloud_rest_client.dart`,
    `apps/mobile/lib/use_cases/refresh_channel_states.dart`, `apps/mobile/test/unit/domain/weekly_schedule_test.dart`
    (new), `apps/mobile/test/integration/supla_cloud_rest_client_test.dart`,
    `apps/mobile/test/unit/use_cases/refresh_channel_states_test.dart`
  - Test first: `weekly_schedule_test.dart`: `day(DateTime.monday)` of a schedule with program 1 from 06:00 to 08:00 and
    off otherwise gives `[0–360 off, 360–480 program 1, 480–1440 off]`; adjacent equal quarters merge; the last range
    ends at 1440; `day(DateTime.sunday)` reads quarters 576–671. `MockClient`: a `config.weeklySchedule` with 672
    quarters and `programSettings` `{"1": {mode: "HEAT", setpointTemperatureHeat: 21, setpointTemperatureCool: null}}`
    parses; a missing key, a non-map, 671 quarters, a quarter 3 with no program 3, a key "x", and a program mode "DRY"
    each give a null schedule and no `ServerError`; `temperatureConstraints.heatCoolOffsetMin` 2 gives `heatCoolOffset`
    2.0, missing or a string gives null. `refresh_channel_states_test.dart`: the refreshed channel keeps `schedule` and
    `heatCoolOffset`.
  - Steps:
    1. `WeeklySchedule`, `Program`, `ScheduleRange` with `day` (domain, no Flutter imports).
    2. `Channel` gains optional `schedule` and `heatCoolOffset`.
    3. Adapter `_channel` parses both tolerantly (design §5.2).
    4. `RefreshChannelStates` copies both.
  - Done when: `just check` passes.

- [x] **T4: Fake cloud and fixtures for thermostats**
  - Traces: design §5.7 Fake cloud and fixtures; §8 (Fake cloud, Integration); §10 Sanitiser and fixtures, Fake cloud
    thermostat actions; §12; ADR-0003; threats M4, M5
  - Files: `packages/supla_fake_cloud/lib/src/sanitiser.dart`, `packages/supla_fake_cloud/lib/src/state.dart`,
    `packages/supla_fake_cloud/fixtures/channels.json`, `packages/supla_fake_cloud/fixtures/states.json`,
    `packages/supla_fake_cloud/test/sanitiser_test.dart`, `packages/supla_fake_cloud/test/server_test.dart`,
    `apps/mobile/test/integration/supla_cloud_rest_client_test.dart`
  - Test first: `sanitiser_test.dart`: a recorded config with any `weeklySchedule` map comes out with exactly the
    made-up schedule of design §5.7 (672 quarters, programs 1 and 2), and none when the recorded config has none; the
    state allow-list keeps `weeklyScheduleTemporalOverride`; `addHandmade` appends one 422 after the six lights (the ids
    of the earlier entries unchanged), with the `possibleActions` of design §5.7 (no `HVAC_SET_TEMPERATURE`), the state
    and the config; the position-based tests for covers and lights (`made.length - 13`, `- 6`, …) are re-sliced for the
    one extra entry; the fixture check requires the 422 entry in both files and also compares its `config` (constraints,
    `heatCoolOffsetMin`, the 672-quarter schedule). `server_test.dart` on the hand-made 422 and a recorded 420:
    `TURN_OFF` → mode `OFF`, then `TURN_ON` → the earlier mode; `TURN_ON` on an on thermostat leaves its mode; no `on`
    key appears; `SWITCH_TO_PROGRAM_MODE` → `manual` false and override false; `SWITCH_TO_MANUAL_MODE` → `manual` true
    and override false; `HVAC_SET_TEMPERATURE` with `manual` false → override true, and `temperatureHeat` set as today;
    `HVAC_SET_TEMPERATURES` `{temperatureHeat: 19}` → 202, `{temperatureHeat: 23, temperatureCool: 24}` → 400 (gap 2),
    `{temperatureHeat: 23}` alone → 202 (no gap check), `{temperatureHeat: 50}` → 400, `{mode: "HEAT"}` → 400, an empty
    body → 400, a string `temperatureHeat` → 400; an accepted `{temperatureHeat: 19}` makes the next states show
    `temperatureHeat` 19 and `temperatureCool` unchanged; with `manual` false it sets the override. `TURN_ON` on an off
    thermostat with no stored mode gives `HEAT` (a direct `CloudState` test with a thermostat whose state starts with
    mode `OFF`). Rest client against the fake: the 422 loads with mode heatCool, both targets, `heatCoolOffset` 2 and a
    schedule whose Monday has the made-up ranges.
  - Steps:
    1. Sanitiser: `_Handmade` and `add()` gain an optional `config`; `_stateKeys` adds `weeklyScheduleTemporalOverride`;
       `_config` replaces a recorded `weeklySchedule` map with the made-up schedule; a `_thermostats()` list appended
       after `_lights()`, unconditionally, with the 422 (`HVAC_THERMOSTAT_HEAT_COOL`, type `{'id': 6100, 'name':
       'HVAC'}` as the recorded 420s carry, the `possibleActions` ids of design §5.7, state with `connected` true and
       `connectedCode` `CONNECTED` and the keys and config of design §5.7).
    2. `CloudState.apply` thermostat rules from design §5.7; an accepted `HVAC_SET_TEMPERATURES` stores the sent
       `temperatureHeat`/`temperatureCool`; thermostats no longer get an `on` key from `_turn`; the stored modes are
       cleared by `CloudState.reset()`, as `_lastLevels` is.
    3. Add the 422 to `fixtures/channels.json` and `fixtures/states.json` by hand, `"_handmade": true`, in the hand-made
       location, channel 78 and device 36, caption "Channel 78".
    4. Run `just ux` (the existing thermostat Patrol tests must still pass).
  - Done when: `just check` and `just ux` pass; `git diff` of the fixtures shows only added entries.

- [x] **T5: 420 screen: state line, on/off, schedule/manual, off rules**
  - Traces: design §2 G1, G2, G3; §5.4 Thermostat screen (state line, `Switch`, selector, target controls while off,
    420); §10 Thermostat target controls, Thermostat screen; threats M1, M2, M9
  - Files: `apps/mobile/lib/entry/flutter/thermostat/thermostat_screen.dart`,
    `apps/mobile/lib/entry/flutter/channel_texts.dart`, `apps/mobile/test/widget/thermostat_screen_test.dart`,
    `apps/mobile/test/unit/entry/channel_texts_test.dart`, `apps/mobile/test/widget/accessibility_test.dart`,
    `apps/mobile/test/goldens/screens_golden_test.dart`, `apps/mobile/test/goldens/goldens/ci/` (images)
  - Test first: `channel_texts_test.dart`: the state line "Off" (off, notSet), "Schedule", "Schedule, temporary change",
    "Manual", "unknown" (null mode or null `scheduleRunning`); for a 422 followed by its mode: "Manual, heat",
    "Schedule, cool", "Manual, heat and cool"; an off or not-set 422 reads "Off" alone, and "unknown" is not followed by
    a mode. `thermostat_screen_test.dart`: the existing `thermostat()` helper builds its state with `mode:
    ThermostatMode.heat` and `scheduleRunning: false`, so the existing stepper, Confirm and dial tests keep testing an
    on thermostat; the state line shows; the `Switch` (key `thermostat-switch`) shows when `turnOn` and `turnOff` are
    offered and sends `TurnOff`/`TurnOn`; the selector (key `thermostat-mode`) shows "Schedule" and "Manual" with the
    reported one selected, sends `SwitchToProgram` or `SwitchToManual` at once on the other choice, and is disabled
    while offline, while off, while the mode is unknown (`isOn` null) and while `scheduleRunning` is null; the screen
    `Switch` and the selector are absent when their actions are not offered, and the `Switch` is disabled offline; while
    off or with an unknown mode the dial, −, + and Confirm are disabled; in schedule mode the dial still sends
    `SetTemperature`; pending and the action error show for the new actions.
  - Steps:
    1. State line text in `channel_texts.dart`.
    2. Screen: state line, `Switch`, selector (`SegmentedButton`), off rule for the target controls; the 420 dial
       otherwise unchanged.
    3. `accessibility_test.dart`'s thermostat gets an on mode, so it still checks enabled controls.
    4. `just goldens` for the thermostat screen goldens (their thermostats have a mode since T1); grow the 760 px
       thermostat canvas if the state line, `Switch` and selector push content past it.
  - Done when: `just check` passes with the regenerated goldens committed.

- [x] **T6: 422 screen: heat and cool rows, Confirm, card tap**
  - Traces: design §2 G4; §5.3 Card and list (tap for `setTemperatures`); §5.4 Thermostat screen (422 rows, gap rule);
    §10 Thermostat card; threats M10
  - Files: `apps/mobile/lib/entry/flutter/thermostat/thermostat_screen.dart`,
    `apps/mobile/lib/entry/flutter/ui/channel_card.dart`, `apps/mobile/test/widget/thermostat_screen_test.dart`,
    `apps/mobile/test/widget/channel_card_test.dart`
  - Test first: `thermostat_screen_test.dart` with a 422: the state line ends in its mode ("heat", "cool", "heat and
    cool"); the T5 `Switch` and selector also show on it; mode HEAT shows only the Heat row, COOL only Cool, HEAT_COOL
    and unknown both, off both disabled, and with an unknown mode (`isOn` null) both shown and disabled with Confirm; no
    dial; − and + step 0.5 °C within `temperatureRange`; a null target row shows "no target set" and cannot step;
    Confirm (key `targets-confirm`) sends one `SetTemperatures` with only the changed values; Confirm is disabled while
    offline, off, unchanged, and when heat is more than cool minus `heatCoolOffset` (0 when null), with the text "Heat
    must be at least 2.0 °C below cool" (N as `formatTemperature` writes it) (the gap rule applies only when both rows
    are shown and have values); row keys `heat-down`, `heat-up`, `cool-down`, `cool-up`; a new reported target resets
    its row only. `channel_card_test.dart`: a 422 offering `setTemperatures` opens the thermostat screen on tap and
    shows the chevron; without it there is no tap.
  - Steps:
    1. The 422 branch of the screen (rows, Confirm, gap text).
    2. Card `_onTap` for thermostats: `setTemperature` or `setTemperatures` offered.
  - Done when: `just check` passes.

- [x] **T7: Schedule screen**
  - Traces: design §2 G5; §5.4 (Schedule button); §5.5 Schedule screen; threats M4, M7, M8
  - Files: `apps/mobile/lib/entry/flutter/thermostat/schedule_screen.dart` (new),
    `apps/mobile/lib/entry/flutter/thermostat/thermostat_screen.dart`,
    `apps/mobile/lib/entry/flutter/channel_texts.dart`, `apps/mobile/test/widget/schedule_screen_test.dart` (new),
    `apps/mobile/test/widget/thermostat_screen_test.dart`, `apps/mobile/test/unit/entry/channel_texts_test.dart`
  - Test first: `channel_texts_test.dart`: range lines "06:00–08:00  Program 1 · 21.0 °C" (heat), a cool program's cool
    setpoint, a heat-and-cool program "heat 20.0 °C, cool 24.0 °C", a missing setpoint left out, "22:00–24:00  off".
    `schedule_screen_test.dart`: seven sections Monday to Sunday, each with its ranges; no controls.
    `thermostat_screen_test.dart`: the "Schedule" button (key `thermostat-schedule`) shows only when `schedule` is not
    null and opens `ScheduleScreen`.
  - Steps:
    1. Range text in `channel_texts.dart`.
    2. `ScheduleScreen` from `channel.schedule`.
    3. Button on the thermostat screen, pushing the schedule screen.
  - Done when: `just check` passes.

- [x] **T8: Goldens, Patrol, live check and docs**
  - Traces: design §2 G6, G7; §8 Testing approach (Golden, UX, Live); §10 Live suite, CLAUDE.md; threats M4, M6
  - Files: `apps/mobile/test/goldens/screens_golden_test.dart`, `apps/mobile/test/goldens/goldens/ci/` (images),
    `apps/mobile/patrol_test/app_test.dart`, `apps/mobile/test/live/supla_cloud_live_test.dart`, `CLAUDE.md`,
    `docs/sdd/evidence/thermostat-modes/ux-live.md` (new)
  - Test first: goldens (made-up data) of the thermostat screen for a 420 in schedule mode and for a 422, light and
    dark, and of the schedule screen (grow the thermostat canvas if the new lines do not fit). Patrol, with channels
    found by function through `/api/3/channels`: "switch a thermostat to schedule and back" on a recorded 420 whose
    state has `manual` true (selector, one `SWITCH_TO_PROGRAM_MODE` then one `SWITCH_TO_MANUAL_MODE` in
    `_control/actions`, pending clears); "set both heat/cool targets" on the hand-made 422 (found by function
    `HVAC_THERMOSTAT_HEAT_COOL` through `/api/3/channels`, revealed by key `channel-card-<id>`) (rows, Confirm, one
    `HVAC_SET_TEMPERATURES`, pending clears); "open a thermostat's schedule" on the 422, found the same way (Monday's
    first range shows); "switch a thermostat off from its card" on an online recorded 420 with mode `HEAT`, found by
    function through `/api/3/channels?include=state` and revealed by key `channel-card-<id>` (the card's `Switch`, one
    `TURN_OFF`, the card then reads "off"). Live: a read-only test that at least one thermostat's state parses with a
    mode and `scheduleRunning`, and that at least one live thermostat has a non-null `schedule` (the account's
    thermostats carry one); it sends no action and prints no caption, id, host or schedule; the `STOP` test is
    unchanged.
  - Steps:
    1. Goldens; `just goldens`.
    2. Patrol tests; run `just ux`.
    3. Live test; run `just live` (no action on any thermostat; `STOP` only on the safe shutter).
    4. CLAUDE.md "Supla Cloud facts": the thermostat line also names `TURN_ON`/`TURN_OFF`, `SWITCH_TO_PROGRAM_MODE`,
       `SWITCH_TO_MANUAL_MODE`, `HVAC_SET_TEMPERATURES` (422, heat at most cool minus `heatCoolOffsetMin`), the state
       keys `mode`, `manual`, `weeklyScheduleTemporalOverride`, `temperatureCool`, and `config.weeklySchedule` (672
       quarters from Monday, 0 off, else a `programSettings` key).
    5. Evidence file: `just ux` and `just live` results (pass counts, no ids, captions or schedule).
  - Done when: `just check`, `just ux` and `just live` pass; evidence committed.

- [x] **T9: Keep the thermostat screen doc and the CLAUDE.md line true**
  - Traces: feature review
  - Files: `apps/mobile/lib/entry/flutter/thermostat/thermostat_screen.dart`, `CLAUDE.md`
  - Test first: none (comment and documentation only); `just check` must still pass.
  - Steps:
    1. `thermostat_screen.dart` class doc: describe the screen as it is now, e.g. "State line, on/off switch,
       schedule/manual selector, target controls and schedule button for one thermostat. It shares the list's
       [controller] …", wrapped evenly.
    2. `CLAUDE.md` "Supla Cloud facts" thermostat line: the gap key is `config.temperatureConstraints.heatCoolOffsetMin`,
       and `HVAC_SET_TEMPERATURES` takes `temperatureHeat`/`temperatureCool`; the sanitiser line also says that a
       recorded `weeklySchedule` is replaced with a made-up one.
  - Done when: `just check` passes.

- [x] **T10: Annotate the sensors-meters-icons thermostat screen text**
  - Traces: consistency review
  - Files: `docs/sdd/design/sensors-meters-icons.md`
  - Test first: none (documentation); the note is the change.
  - Steps: in sensors-meters-icons design §5.2 Display, under the bullet that says "`ClimateState` and
    `ThermostatState`: as in M1, except that a missing temperature or humidity shows "—" (tile) and "Current —"
    (thermostat screen) (§10)", add with the Edit tool (never a shell command) the plan-task note
    `> Superseded by thermostat-modes plan T10 · 2026-12-01: the tile still shows "—" for a missing temperature on any
    thermostat; the thermostat screen shows "Current T" or "Current —" only for a 420, in the dial; a 422 screen shows
    the state line and the heat and cool rows, with no measured temperature (thermostat-modes design §5.4).`
    If the claim guard refuses the write, stop and report it without retrying or getting around it.
  - Done when: the note is committed.

Feature review: PASS — 0b2f305
Consistency review: PASS — ead144f
