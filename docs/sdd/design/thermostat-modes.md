# Design — thermostat-modes

Status: approved
Approved-by: Łukasz Sawicki · 2026-11-30
Reads: docs/sdd/psp.md, docs/sdd/research/2026-11-30-control-breadth/research.md, docs/roadmap.md,
docs/sdd/design/mobile-app-foundation.md, docs/sdd/design/sensors-meters-icons.md, docs/sdd/design/ux-refresh.md,
docs/sdd/design/cover-controls.md, docs/sdd/design/lighting-controls.md,
docs/adr/0003-test-strategy-fake-cloud-live-suite-patrol.md, docs/adr/0005-flutter-app-structure-and-rest-client.md,
docs/adr/0007-channel-state-sealed-per-kind.md, docs/adr/0010-ostoja-ui-kit-and-theme.md,
docs/adr/0011-golden-tests-with-alchemist.md, docs/adr/0012-controls-offered-from-possible-actions.md

## 1. Problem

The thermostat (420) can only have its target temperature set. It cannot be switched on or off, it cannot be moved
between its weekly schedule and manual control, the app does not show which of these it is in, and the heat/cool
thermostat (422) is "unsupported in this version". The schedule itself cannot be seen. M2c deferred modes and on/off
to M3; this is the third of the five M3 features (research "Recommended split", row 3; engineer, 2026-11-30).

## 2. Goals and non-goals

Goals:

- G1 Switch a thermostat (420, 422) on and off, from its card and its screen.
- G2 Move a thermostat between its weekly schedule ("Schedule") and manual control ("Manual") on its screen.
- G3 Show the state: off, schedule, schedule with a temporary change, manual; and for 422 the mode (heat, cool, heat
  and cool).
- G4 Support the heat/cool thermostat (422): show both targets and set them together.
- G5 Show the weekly schedule, read-only, as time ranges per day.
- G6 "Pending" after each of these clears only when the thermostat reports the requested state.
- G7 Fake cloud, fixtures, Patrol, goldens and a read-only live check cover the above.

> Superseded by channel-writes design §11 · 2026-12-03: G5: the schedule is edited on a week grid and saved
> (channel-writes design §2 G2–G4).

Non-goals:

- Editing the schedule (channel-writes, needs `channels_rw`), `altWeeklySchedule`, and the cooling subfunction of
  420 (its target stays `temperatureHeat`, as today).
- Setting the 422 mode (heat, cool, heat and cool): it needs `HVAC_SET_PARAMETERS`, which the cloud does not list.
- `TOGGLE`, timed actions (`durationMs`, countdown timer), the other HVAC functions (400, 410, 423–426), error flags
  (`thermometerError`, `clockError`, …), and thermostat configuration.
- Any live action on a thermostat: the account's 20 thermostats heat a real home (research K13).

## 3. Constraints

- Supla Cloud REST API v3 only (ADR-0002), scope `channels_ea` (held). Actions are `PATCH /channels/{id}`: `TURN_ON`,
  `TURN_OFF`, `SWITCH_TO_PROGRAM_MODE`, `SWITCH_TO_MANUAL_MODE` take no parameters; `HVAC_SET_TEMPERATURE` takes only
  `temperature`; `HVAC_SET_TEMPERATURES` (422 only) takes `temperatureHeat` and/or `temperatureCool` within the room
  constraint, heat at most cool minus the offset (research K7, supla-source-hvac-rename §3).
- State (research K7, gaps-hvac-rename §2): `mode` is `OFF`, `HEAT`, `COOL`, `HEAT_COOL` or `NOT_SET` (strings);
  `manual` false means the schedule runs; `weeklyScheduleTemporalOverride` marks a temporary change; `temperatureHeat`
  and `temperatureCool` are the targets (null when not set). `TURN_ON` restores the mode used before off;
  `SWITCH_TO_MANUAL_MODE` restores the last manual targets.
- The schedule is `config.weeklySchedule` from `GET /channels`: `quarters`, 672 integers from Monday 00:00 in
  15-minute steps, 0 off, otherwise a key of `programSettings` (1–4), each program `{mode, setpointTemperatureHeat,
  setpointTemperatureCool}` in °C (research K8, gaps-hvac-rename §1.1). Reading needs only `channels_r`.
- The recorded fixtures hold 20 thermostats (420) whose state shows only `HEAT`; the sanitiser keeps no schedule; no
  422 exists on the account (research K12). The live account's thermostats control real heating (K13).
- Controls come from `possibleActions` (ADR-0012); sealed state per kind (ADR-0007); colours from the theme
  (ADR-0010); goldens from in-memory fakes (ADR-0011); the fake rejects what the cloud would reject (ADR-0003).
- Live tests send only `STOP` to the safe roller shutter (CLAUDE.md "Safety rules"). Supla code is GPL-2.0; nothing
  is copied. Tier L1.

## 4. Options considered

**Scope (engineer, 2026-11-30).** On/off and schedule/manual, the heat/cool thermostat 422, and a read-only schedule
view are all in.

> Superseded by channel-writes design §11 · 2026-12-03: the schedule is edited since channel-writes (channel-writes
> design §2 G2–G4).

**Schedule switch while off.** The selector is disabled while the thermostat is off: whether
`SWITCH_TO_PROGRAM_MODE` also turns it on is not known (§12), so the result would be a guess.

**Where the controls live (engineer, 2026-11-30).** (a) On/off as a `Switch` on the card and the screen, schedule/manual
on the screen (chosen); (b) everything on the screen only. (a) follows the card rule switches and lights already use
(a `Switch` when the channel offers `turnOn` and `turnOff`), with no exception for thermostats.

**Target while the schedule runs (engineer, 2026-11-30).** (a) The dial stays usable and the screen shows what the
device did (chosen); (b) the dial is disabled in schedule mode. Whether a change becomes a temporary override or
switches to manual is the device's setting (`temperatureSetpointChangeSwitchesToManualMode`); (a) shows the result on
the next refresh instead of guessing it.

**422 targets (engineer, 2026-11-30).** (a) Two rows, heat and cool, each with − and +, and one Confirm (chosen); (b)
one dial switched between heat and cool. (a) keeps both targets visible and checks their gap before sending.

**Schedule view (engineer, 2026-11-30).** (a) Per-day time ranges as text (chosen); (b) a coloured 7×96 grid. (a) is
readable on a phone, accessible and needs no colours outside the theme.

> Superseded by channel-writes design §11 · 2026-12-03: the schedule screen is a 7×96 week grid editor coloured by
> `programColour` in `ui/theme.dart`; chips are numbered, grid runs only from 16 logical pixels tall, and each day's
> ranges are named in its column's semantics value and in the program list (channel-writes design §4, §5.6).

**State model (engineer, 2026-11-30).**

| Option | For | Against |
| --- | --- | --- |
| **A. Extend `ThermostatState`; the schedule on `Channel` (chosen)** | 420 and 422 report one HVAC shape; one adapter branch, one card case, one screen | Fields that 420 never fills (`targetCool`) |
| B. A separate `HeatCoolState` for 422 | Stricter types | Two thermostat cases everywhere for one cloud shape |

ADR-0007 holds with A: the cloud returns the same keys for 420 and 422, so they are one kind. The schedule is
configuration, loaded with the channel list once per session as `temperatureRange` is, so it lives on `Channel`, not
in the polled state.

> Superseded by channel-writes design §11 · 2026-12-03: the list, schedules included, also reloads after each rename,
> schedule save and schedule conflict (channel-writes design §5.4).

## 5. Chosen design

![Switch a thermostat to its schedule](../diagrams/thermostat-modes/switch-to-schedule.svg)

Diagram source: [switch-to-schedule.puml](../diagrams/thermostat-modes/switch-to-schedule.puml).
ADRs: none (ADR-0007 and ADR-0012 cover the decisions).

### 5.1 Domain

```text
ActionKind       + switchToProgram, switchToManual, setTemperatures
ChannelAction    + SwitchToProgram | SwitchToManual
                 + SetTemperatures(heat: double?, cool: double?)   // at least one
ChannelFunction  + thermostatHeatCool(422): kind = thermostat
                 thermostat(420) supports turnOn, turnOff, switchToProgram, switchToManual, setTemperature
                 thermostatHeatCool(422) supports turnOn, turnOff, switchToProgram, switchToManual, setTemperatures
ThermostatMode   off | heat | cool | heatCool | notSet
ThermostatState  temperature, targetTemperature, batteryLevel (as today)
                 + mode: ThermostatMode?, scheduleRunning: bool?, temporaryChange: bool, targetCool: double?
                 + isOn: bool?   // null when mode is null; false for off and notSet
WeeklySchedule   quarters: List<int> (672, Monday 00:00 first), programs: Map<int, Program>
                 + day(int weekday) -> List<ScheduleRange>   // weekday 1–7 as DateTime.monday..sunday;
                                                             // merged runs of equal values
Program          mode: ThermostatMode, heat: double?, cool: double?
ScheduleRange    start, end (minutes of the day, end exclusive, 1440 at midnight), program: int (0 = off)
Channel          + schedule: WeeklySchedule?   // from config.weeklySchedule
                 + heatCoolOffset: double?      // from config.temperatureConstraints.heatCoolOffsetMin
```

- `SetTemperatures` throws `ArgumentError` when both values are null. The heat/cool gap is not checked in the domain;
  the screen checks it before enabling Confirm (§5.4), and the cloud checks it again.
- `TurnOn` and `TurnOff` are the existing actions; they now also apply to thermostats.

### 5.2 Adapter and use cases

- Names: `SWITCH_TO_PROGRAM_MODE` → `switchToProgram`, `SWITCH_TO_MANUAL_MODE` → `switchToManual`,
  `HVAC_SET_TEMPERATURES` → `setTemperatures`. `HVAC_SET_TEMPERATURE` already maps to `setTemperature`.
- `_state` for the thermostat kind also reads `mode` (one of the five strings; another string gives null; a non-string
  makes the reply a `ServerError`), `manual` (bool, `scheduleRunning` = not `manual`; missing gives null),
  `weeklyScheduleTemporalOverride` (bool, missing gives false) and, for 422, `temperatureCool` (number or null). A
  wrongly typed `manual`, `weeklyScheduleTemporalOverride` or `temperatureCool` makes the reply a `ServerError`, as for
  the existing keys.
- `_channel` reads `config.weeklySchedule` into `WeeklySchedule`, tolerantly as `possibleActions` is: a missing key,
  a wrong shape, a `quarters` list that is not 672 integers, or a quarter value that names no program gives null (no
  schedule shown), never a failed channel list. `programSettings` keys are JSON strings ("1"–"4") parsed to `int`; a
  key that is not an integer, or a program whose `mode` is not one of the five strings, also gives null. Program
  setpoints are read as numbers in °C; a missing one is null.
- `execute`: `SwitchToProgram` → `{"action": "SWITCH_TO_PROGRAM_MODE"}`, `SwitchToManual` →
  `{"action": "SWITCH_TO_MANUAL_MODE"}`, `SetTemperatures` → `{"action": "HVAC_SET_TEMPERATURES", "temperatureHeat": h,
  "temperatureCool": c}` without null values.
- `RefreshChannelStates` copies `schedule` and `heatCoolOffset` from the loaded channel, as it copies
  `temperatureRange`.
- The 422 heat/cool gap comes from `config.temperatureConstraints.heatCoolOffsetMin` (the key the recorded config
  carries); `Channel` gains `heatCoolOffset: double?`, read with `temperatureRange`, null when missing or not a
  number (as `temperatureRange` is).

### 5.3 Card and list

- A thermostat card shows the `Switch` when it offers `turnOn` and `turnOff`, its value from `ThermostatState.isOn`
  (false when unknown), as switches and lights do. It opens the thermostat screen on tap when it offers
  `setTemperature` or `setTemperatures`.
- Secondary line: "off" when `isOn` is false (mode off or not set); otherwise today's "target 21.0 °C" (or "no
  target set"), and for 422 the targets its mode uses, as on the screen: "heat 20.0 °C", "cool 24.0 °C" or "heat
  20.0 °C, cool 24.0 °C" (both when the mode is unknown; a missing one is left out; "no target set" when none is
  left). "schedule, " goes in front while the schedule runs.

### 5.4 Thermostat screen

- Under the title, a state line: "Off" when `isOn` is false (mode off or not set, as the official app treats not
  set), else "Schedule", "Schedule, temporary change" or "Manual"; "unknown" when the mode or `scheduleRunning` is
  null. For 422 it is followed by the mode: "heat", "cool", "heat and cool".
- An on/off `Switch` (key `thermostat-switch`) when the channel offers `turnOn` and `turnOff`.
- A two-choice selector "Schedule" | "Manual" (key `thermostat-mode`) when the channel offers `switchToProgram` and
  `switchToManual`; selecting the other choice sends `SwitchToProgram` or `SwitchToManual` at once. It is disabled
  while offline, while `isOn` is not true, and while `scheduleRunning` is null: whether a schedule switch also turns an
  off thermostat on is not known (§12), so the user turns it on first.
- Target controls (the 420 dial, stepper and Confirm; the 422 rows and Confirm) are disabled while offline and while
  `isOn` is not true: a target sent to an off thermostat may never be reported, so its pending could not clear.
- 420: the dial, stepper and Confirm as today otherwise; usable in schedule mode too (§4).
- 422: instead of the dial, a "Heat" row when the mode uses heat (`HEAT`, `HEAT_COOL`) and a "Cool" row when it uses
  cool (`COOL`, `HEAT_COOL`); both rows, disabled, while the thermostat is off, and both when the mode is unknown. Keys
  `heat-down`, `heat-up`, `cool-down`, `cool-up`. Each row steps 0.5 °C within `temperatureRange` (from the default
  constraint, `room`, which is also what `HVAC_SET_TEMPERATURES` checks); a row whose reported target is null shows "no
  target set" and cannot step, as the dial does today. One Confirm (key `targets-confirm`) sends one `SetTemperatures`
  with the changed values only. It is disabled as above, when nothing changed, and, when both rows have values, while
  heat is more than cool minus `heatCoolOffset` (0 when null); the screen then says "Heat must be at least N °C below
  cool". Each row drops the user's value when its reported target changes, as the dial does.
- A "Schedule" button (key `thermostat-schedule`) opens the schedule screen when `channel.schedule` is not null.
- Pending, "Not confirmed by the device", the action error and `ErrorBanner` as today.

> Superseded by thermostat-refinements design §11 · 2026-12-13: the state line also appends " · heating" or
> " · cooling" while `activity` is not null (thermostat-refinements design §5.4).
>
> Superseded by thermostat-refinements design §11 · 2026-12-13: each 422 row steps 0.1 °C (thermostat-refinements
> design §5.5).

### 5.5 Schedule screen

`ScheduleScreen` (`entry/flutter/thermostat/schedule_screen.dart`), read-only, from `channel.schedule`: one section per
day, Monday first, listing `WeeklySchedule.day` ranges as "06:00–08:00  Program 1 · 21.0 °C" (a heat program shows its
heat setpoint, a cool program its cool setpoint, a heat-and-cool program "heat 20.0 °C, cool 24.0 °C"; a missing
setpoint is left out) and "22:00–24:00  off". It shows no controls and does not refresh: it is the schedule as loaded at
sign-in or app start.

> Superseded by channel-writes design §11 · 2026-12-03: `ScheduleScreen` is the editor of channel-writes design §5.6:
> a week grid and a program list, no per-day range texts; it shows the schedule as last loaded, which includes
> reloads after saves and conflicts.

### 5.6 Pending

`PendingTracker._confirms`:

- `TurnOn` / `TurnOff` on a thermostat: confirmed when `ThermostatState.isOn` is true / false.
- `SwitchToProgram` / `SwitchToManual`: confirmed when `scheduleRunning` is true / false.
- `SetTemperatures`: confirmed when each sent value is within the existing thermostat tolerance of `targetTemperature`
  (heat) and `targetCool` (cool).
- Timings unchanged (30 s, then "Not confirmed by the device").

### 5.7 Fake cloud and fixtures

- The sanitiser keeps `weeklySchedule` only by replacing it: a recorded schedule (it shows when the household is home)
  becomes one fixed made-up schedule (weekdays 06:00–08:00 and 16:00–22:00 program 1 at 21 °C, otherwise program 2 at 17
  °C; weekends 08:00–23:00 program 1, otherwise program 2; no quarter is off). The state allow-list adds
  `weeklyScheduleTemporalOverride`; `mode`, `manual` and `temperatureCool` are kept already, and the config allow-list
  already keeps `heatCoolOffsetMin`.
- `addHandmade` appends a 422 (`HVAC_THERMOSTAT_HEAT_COOL`) after the lights, with `possibleActions` `TURN_ON` 60,
  `TURN_OFF` 70, `SWITCH_TO_PROGRAM_MODE` 231, `SWITCH_TO_MANUAL_MODE` 232, `HVAC_SET_TEMPERATURES` 233 (as research
  supla-api-spec §3 lists 422; `HVAC_SET_TEMPERATURE` is left out, and the app does not use it on 422); state mode
  `HEAT_COOL`, `manual` true, `temperatureHeat` 20, `temperatureCool` 24, `temperatureMain` 22; config
  `temperatureConstraints` (room 5–30, `heatCoolOffsetMin` 2) and the made-up schedule. The committed fixture files get
  the same entry by hand, as in cover-controls and lighting-controls. The recorded 420s get their schedule at the next
  `just record-fixtures`; until then they have none.
- `CloudState.apply` on a thermostat: `TURN_OFF` stores the mode and sets `mode` `OFF`; `TURN_ON` on an off thermostat
  restores the stored mode (`HEAT` when none) and leaves an on one unchanged; neither sets an `on` key on a thermostat;
  `SWITCH_TO_PROGRAM_MODE` sets `manual` false and `weeklyScheduleTemporalOverride` false; `SWITCH_TO_MANUAL_MODE` sets
  `manual` true and `weeklyScheduleTemporalOverride` false; `HVAC_SET_TEMPERATURE` and `HVAC_SET_TEMPERATURES` while
  `manual` is false also set `weeklyScheduleTemporalOverride` true; `HVAC_SET_TEMPERATURES` accepts 1 or 2 keys from
  `temperatureHeat`, `temperatureCool`, numbers within `roomMin`–`roomMax`, and heat at most cool minus
  `heatCoolOffsetMin` only when both are sent, as the cloud checks; anything else gets 400. All four new names are
  accepted only when the channel's `possibleActions` lists them, as today.

### 5.8 Errors

No new error type. A 400 shows as the action error on the card and the screen.

## 6. Architecture

Approach B (Clean Architecture), as in ADR-0005:

| Layer | Directory | Elements |
| --- | --- | --- |
| Domain | `lib/domain/entities/` | `action_kind.dart` (three kinds), `channel_action.dart` (`SwitchToProgram`, `SwitchToManual`, `SetTemperatures`), `channel_function.dart` (422, `supports`), `channel_state.dart` (`ThermostatState` fields, `ThermostatMode`), `weekly_schedule.dart` (new: `WeeklySchedule`, `Program`, `ScheduleRange`), `channel.dart` (`schedule`, `heatCoolOffset`) |
| Use cases | `lib/use_cases/` | `refresh_channel_states.dart` (copies `schedule`, `heatCoolOffset`) |
| Entry / Adapter | `lib/entry/adapters/supla_cloud_rest_client.dart` | action names, thermostat state keys, `weeklySchedule`, `heatCoolOffsetMin`, bodies |
| Entry / Framework | `lib/entry/flutter/` | `thermostat/thermostat_screen.dart` (state line, switch, selector, 422 rows, schedule button, target controls off while off), `thermostat/schedule_screen.dart` (new), `ui/channel_card.dart` (thermostat tap rule, `Switch` value from `isOn`), `channel_texts.dart` (secondary line, state line, schedule ranges), `pending_tracker.dart` |
| Entry / Config | `lib/entry/config/app.dart` | none: the schedule screen is pushed from the thermostat screen |
| Fake cloud | `packages/supla_fake_cloud/` | `lib/src/sanitiser.dart`, `lib/src/state.dart`, `fixtures/channels.json`, `fixtures/states.json` |
| Docs | `CLAUDE.md` | thermostat line in "Supla Cloud facts" |

> Superseded by channel-writes design §11 · 2026-12-03: `channel_texts.dart` also gives `programText`;
> `scheduleRangeText` now feeds the day columns' semantics values, and `ScheduleScreen` uses `schedule_grid.dart` and
> `set_hours_dialog.dart` (channel-writes design §5.6, §6).

`architecture_test.dart` still applies.

## 7. Security-relevant surface

- Inputs: new state keys and `config.weeklySchedule` from the cloud; state keys under the existing strict rules, the
  schedule tolerantly (a bad schedule hides the view, never fails the list).
- Physical effect: the app can now switch heating off and on and move it between schedule and manual (research K14:
  medium risk: comfort, frost or overheating if left off). One tap sends one action; no new safeguard beyond the
  cloud's.
- Privacy: a recorded schedule reveals when the household is home; the sanitiser replaces it with a made-up one, so no
  real schedule reaches the repository.
- No new endpoint, scope, secret or storage. PSP §3 data (the schedule is personal data of the account, shown only to
  the signed-in user) and the §2 security context are otherwise unchanged.

## 8. Testing approach

| Level | What | Where |
| --- | --- | --- |
| Unit | `fromId(422)`, `supports` for 420 and 422; `SetTemperatures` refuses no values; `ThermostatState.isOn` per mode; `WeeklySchedule.day` merges runs, ends at 1440, keeps off ranges; `PendingTracker` for on/off, program/manual and `SetTemperatures`; card secondary and screen state lines; schedule range text | `test/unit/` |
| Integration | `MockClient`: mode strings, an unknown mode gives null, a non-string `mode` / non-bool `manual` / non-bool `weeklyScheduleTemporalOverride` / string `temperatureCool` give `ServerError`; `weeklySchedule` parsed, and null for a missing key, 671 quarters, a quarter naming no program; the three action bodies. Adapter against the fake: the 422 loads with both targets, the offset and a schedule | `test/integration/` |
| Widget | Card `Switch` on a thermostat; screen state line, switch, selector (sends at once, disabled while off or offline), target controls (420 dial, stepper and Confirm; 422 rows and Confirm) disabled while off, 420 dial otherwise unchanged, 422 rows with Confirm and the gap rule, schedule button; schedule screen sections and lines | `test/widget/` |
| Golden | Thermostat screen for 420 in schedule mode and for 422, light and dark; schedule screen; list with thermostat cards now showing their `Switch` | `test/goldens/` |
| Fake cloud | `apply` for the four actions and `HVAC_SET_TEMPERATURES` limits; sanitiser replaces a recorded schedule with the made-up one; hand-made 422 matches the fixture files | `packages/supla_fake_cloud/test/` |
| Live | Read-only: a thermostat's state parses with a mode and `scheduleRunning`, and, when present, its schedule parses; prints no caption, id, host or schedule content; no action on any thermostat | `test/live/` |
| UX | Patrol: switch a 420 to schedule and back, see pending clear; set both 422 targets; open the 422 schedule; switch a thermostat off from its card | `patrol_test/` |

> Superseded by channel-writes design §11 · 2026-12-03: the schedule screen widget tests and golden are replaced by
> the editor's tests and goldens; the schedule range text unit tests stay (channel-writes design §8).

## 9. Open questions

None.

## 10. Behaviour changes and consequences

- Thermostat card: showed no control and opened the screen on tap when it offered `setTemperature`; now also shows a
  `Switch` (the recorded thermostats offer `TURN_ON` and `TURN_OFF`) and opens the screen for `setTemperatures` too.
  Relied on by the card tests, the list goldens and Patrol thermostat tests (they open the screen by tapping the
  card); consequence: list goldens change, and Patrol must tap the card body, not the `Switch`.
- Thermostat secondary line: "target T" or "no target set"; now "off" when off and "schedule, " in front while the
  schedule runs, and a 422 form. Relied on by `channel_texts_test`, goldens, the card's semantics label and Patrol's
  `', target '` finder (ux-refresh §5.7); consequence: tests and images change; the recorded 420s report `HEAT` and
  manual, so their line keeps ", target " and the finder still works.
- Thermostat target controls: were enabled whenever the channel was online; now also disabled while the thermostat is
  off (§5.4). Relied on by the thermostat screen tests and Patrol thermostat tests; consequence: none for the recorded
  thermostats, which report `HEAT`; a test with an off thermostat is added.
- Heat/cool thermostat icon and tint: a 422 showed the unsupported icon; now the thermostat icon and the temperature
  tint of other thermostat cards.
- Thermostat screen: showed the dial, stepper and Confirm only; now also a state line, an on/off switch, a
  schedule/manual selector and a schedule button, and for 422 two target rows instead of the dial. Relied on by the
  thermostat screen tests, goldens and Patrol "change a thermostat target" and "set a thermostat target on the dial";
  consequence: tests and images change; the 420 dial keys and behaviour stay.
- Heat/cool thermostat (422): was "unsupported in this version"; now a thermostat card and screen. No test relies on
  it being unsupported; consequence: one more card with the fake cloud.
- `ChannelFunction.supports` for 420: `setTemperature` only; now also `turnOn`, `turnOff`, `switchToProgram`,
  `switchToManual`. Relied on by `channel_function_test` and in-memory channels built with `actionsFor`; consequence:
  in-memory thermostats gain those actions and their cards a `Switch`.
- `PendingTracker`: `TurnOn`/`TurnOff` matched switch and light `on`; now also thermostat `isOn`, plus the three new
  actions. Relied on by the card and screen pending lines; consequence: tests added.
- Replies that fail: a wrongly typed `mode`, `manual`, `weeklyScheduleTemporalOverride` or `temperatureCool` on a
  thermostat now makes the reply a `ServerError`; these keys were not read before. A 422 was `UnsupportedState`, whose
  keys were never checked; now a wrongly typed `temperatureMain`, `temperature` or `temperatureHeat` on a 422 also does
  (the battery level stays the exception: an odd value gives null). Relied on by the first load and the
  poll backoff; consequence: such a reply shows the banner instead of a wrong state.

  > Superseded by management-read-views design §11 · 2026-12-23: the signal strength is an exception too: an odd value
  > gives null (management-read-views design §5.3).
- Sanitiser and fixtures: a recorded `weeklySchedule` was dropped; now replaced with a made-up schedule, and a
  hand-made 422 is appended (by hand in the fixture files, as before). Relied on by the fake-cloud tests and Patrol;
  consequence: the next recording adds the made-up schedule to the recorded thermostats.
- Fake cloud thermostat actions: `TURN_ON`/`TURN_OFF` on a thermostat set its state's `on` key and
  `SWITCH_TO_PROGRAM_MODE`/`SWITCH_TO_MANUAL_MODE` were accepted but changed nothing; now `TURN_OFF`/`TURN_ON` store and
  restore `mode`, the two `SWITCH_TO_*` set `manual` and clear `weeklyScheduleTemporalOverride`, and
  `HVAC_SET_TEMPERATURE` and `HVAC_SET_TEMPERATURES` while `manual` is false set it (§5.7). Relied on by the fake-cloud
  tests, the adapter integration tests and Patrol "change a thermostat target" and "set a thermostat target on the
  dial"; consequence: `HVAC_SET_TEMPERATURE` keeps its effect on `temperatureHeat`, so those tests keep passing, and the
  new tests cover the rest.
- Live suite: now also reads thermostat state and schedules, read-only; it still sends only `STOP` to the safe
  shutter.
- CLAUDE.md "Supla Cloud facts": the thermostat line gains the mode actions, `HVAC_SET_TEMPERATURES` and the schedule
  shape; updated in this feature (not an approved artifact).

## 11. Effect on existing specs

| Artifact | Section | Statement | Kind | What holds now |
| --- | --- | --- | --- | --- |
| docs/sdd/design/mobile-app-foundation.md | §2 Goals and non-goals | "heat/cool thermostat modes" (in the non-goals list) | stale | On/off, schedule and manual, and the heat/cool thermostat 422 are supported (thermostat-modes design §2) |
| docs/sdd/design/mobile-app-foundation.md | §5.2 Ports and domain types | "ChannelAction TurnOn \| TurnOff \| Reveal \| Shut \| Stop \| SetTemperature(celsius)" (code block, alignment spaces collapsed) | stale | `ChannelAction` also has `SwitchToProgram`, `SwitchToManual` and `SetTemperatures(heat, cool)` (thermostat-modes design §5.1) |
| docs/sdd/design/mobile-app-foundation.md | §5.3 Flows, Supported functions | "Controllable: `POWERSWITCH` (130), `LIGHTSWITCH` (140), `CONTROLLINGTHEROLLERSHUTTER` (110), `HVAC_THERMOSTAT` (420)" | stale | Also `HVAC_THERMOSTAT_HEAT_COOL` (422) (thermostat-modes design §5.1) |
| docs/sdd/design/sensors-meters-icons.md | §5.1 State kinds | "`ThermostatState` \| 420 \| `temperature` (`temperatureMain`), `targetTemperature` (`temperatureHeat`)" | stale | `ThermostatState` serves 420 and 422 and also carries `mode`, `scheduleRunning` (`manual`), `temporaryChange` (`weeklyScheduleTemporalOverride`) and `targetCool` (`temperatureCool`) (thermostat-modes design §5.1) |
| docs/sdd/design/sensors-meters-icons.md | §5.4 Pending, polling and actions | "`PendingTracker` matches on the state kind (`SwitchState.on`, `ThermostatState.targetTemperature`); its rules and timings are M1's." | stale | It also matches thermostat on/off, `scheduleRunning` and both targets of `SetTemperatures`; timings stay M1's (thermostat-modes design §5.6) |
| docs/sdd/design/ux-refresh.md | §5.4 Thermostat screen | "Below the dial: the − and + buttons (keys `target-down`, `target-up`, 48 dp) and the Confirm button (key `target-confirm`), unchanged in behaviour; then pending and error lines." | stale | Still for 420, except that −, + and Confirm are also disabled while the thermostat is off; the screen also has a state line, an on/off switch, a schedule/manual selector and a schedule button, and a 422 shows heat and cool rows instead of the dial (thermostat-modes design §5.4) |
| docs/sdd/design/cover-controls.md | §5.1 Domain | "`ChannelFunction.supports` lists what the app can draw per function: switches 130 and 140 `turnOn`/`turnOff`; the seven covers `reveal`, `shut`, `stop`, `shutPartially`; thermostat 420 `setTemperature`; nothing for every other function." | stale | Thermostat 420 also supports `turnOn`, `turnOff`, `switchToProgram`, `switchToManual`; 422 those four and `setTemperatures` (thermostat-modes design §5.1) |
| docs/sdd/design/cover-controls.md | §5.2 Adapter and use cases | "maps `possibleActions[].name` to `ActionKind`: `TURN_ON`, `TURN_OFF`, `REVEAL`, `SHUT`, `STOP`, `SHUT_PARTIALLY`, `HVAC_SET_TEMPERATURE`; every other name is ignored." | stale | `SWITCH_TO_PROGRAM_MODE`, `SWITCH_TO_MANUAL_MODE` and `HVAC_SET_TEMPERATURES` also map (thermostat-modes design §5.2) |
| docs/sdd/design/mobile-app-foundation.md | §5.4 Fake Supla Cloud | "Fixtures are recorded from the engineer's account by `just record-fixtures` (reads `OSTOJA_LIVE_TOKEN`), which replaces captions, e-mails, GUIDs, auth keys and any token with placeholders; the engineer reviews the diff before committing." | stale | The sanitiser also replaces a recorded weekly schedule with a made-up one, and the hand-made 422 is added to the fixture files by hand (thermostat-modes design §5.7) |
| docs/sdd/design/mobile-app-foundation.md | §5.2 Ports and domain types | "Channel { id, caption, location: Location, function: ChannelFunction, state: ChannelState, online: bool, temperatureRange: (min, max)? }" (code block, line break and alignment spaces collapsed) | stale | `Channel` also carries `schedule` (from `config.weeklySchedule`) and `heatCoolOffset` (thermostat-modes design §5.1) |
| docs/sdd/design/mobile-app-foundation.md | §5.3 Flows, Act | "where A is `TURN_ON` / `TURN_OFF` for switches and `REVEAL` / `SHUT` / `STOP` for roller shutters" | stale | Thermostats also take `TURN_ON` / `TURN_OFF`, `SWITCH_TO_PROGRAM_MODE` and `SWITCH_TO_MANUAL_MODE`, and 422 takes `HVAC_SET_TEMPERATURES` (thermostat-modes design §5.2) |
| docs/sdd/design/mobile-app-foundation.md | §5.3 Flows, Pending | "Pending clears at the first refresh whose state matches the request (switch `on`; thermostat `targetTemperature` within 0.05 °C, as the cloud rounds to 0.01 °C)" | stale | A thermostat also matches on/off, `scheduleRunning` and, for `SetTemperatures`, both targets within the same tolerance (thermostat-modes design §5.6) |
| docs/sdd/design/mobile-app-foundation.md | §12 Assumptions | "A2: Setting one target temperature is enough for the engineer's thermostats. They report heating and cooling as available but run in `HEAT`, and all offer `HVAC_SET_TEMPERATURE`; heat/cool use with `HVAC_SET_TEMPERATURES` is left to M3." | assumption | Still true for the engineer's 420s; the heat/cool thermostat 422 and `HVAC_SET_TEMPERATURES` are now supported (thermostat-modes design §5.1, §5.4) |
| docs/sdd/design/sensors-meters-icons.md | §5.5 Fixtures, fake cloud and live checks | "Fixtures are re-recorded with `just record-fixtures` and the diff reviewed before commit, as in M1." | stale | The hand-made 422 is added to the fixture files by hand, then regenerated by recording; the sanitiser replaces recorded schedules with a made-up one (thermostat-modes design §5.7) |
| docs/sdd/design/ux-refresh.md | §2 Goals and non-goals | "Any new data or action: thermostat heating state, mode, humidity, fault flags, on/off and schedules stay out (M3)" | stale | Thermostat mode, on/off and the schedule (read-only) are now shown and controlled (thermostat-modes design §2) |
| docs/sdd/design/ux-refresh.md | §5.3 Home screen, Controls | "Controls: a `Switch` at the card's top right for switches" | stale | Also for thermostats (420, 422) when they offer `turnOn` and `turnOff` (thermostat-modes design §5.3) |
| docs/sdd/design/ux-refresh.md | §5.3 Home screen, Controls | "every card that opens a screen on tap (thermostat, meter, and climate when `onOpenHistory` is set) shows a chevron" | stale | A thermostat card opens its screen, with the chevron, when it offers `setTemperature` or `setTemperatures` (thermostat-modes design §5.3) |
| docs/sdd/design/ux-refresh.md | §5.3 Home screen | "\| Thermostat \| measured temperature (`formatTemperature`) \| "target T" or "no target set" \|" (table row) | stale | The secondary line is "off" when off, has "schedule, " in front while the schedule runs, and for 422 shows the targets its mode uses ("heat T", "cool T" or "heat T, cool T") (thermostat-modes design §5.3) |
| docs/sdd/design/cover-controls.md | §5.1 Domain | "ActionKind turnOn \| turnOff \| reveal \| shut \| stop \| shutPartially \| setTemperature" (code block, alignment spaces collapsed) | stale | `ActionKind` also has `switchToProgram`, `switchToManual` and `setTemperatures` (thermostat-modes design §5.1) |
| docs/sdd/design/cover-controls.md | §5.1 Domain | "ChannelAction TurnOn \| TurnOff \| Reveal \| Shut \| Stop \| SetTemperature(celsius) \| ShutPartially(percent: int?, tilt: int?)" (code block, line break, comment and alignment spaces collapsed) | stale | `ChannelAction` also has `SwitchToProgram`, `SwitchToManual` and `SetTemperatures` (thermostat-modes design §5.1) |
| docs/adr/0003-test-strategy-fake-cloud-live-suite-patrol.md | Decision | "Fixtures are refreshed by a recording command that strips identifiers and secrets; changes are reviewed before commit." | stale | Recording stays the way fixtures are refreshed; thermostat-modes adds its hand-made 422 by hand once, and recording regenerates it (thermostat-modes design §5.7) (ADR, not annotated) |
| docs/sdd/design/ux-refresh.md | §5.4 Thermostat screen | "The dial is disabled (drawn with reduced contrast, no gestures) when the channel is offline or has no target." | stale | It is also disabled while the thermostat is off (`isOn` not true) (thermostat-modes design §5.4) |
| docs/sdd/design/mobile-app-foundation.md | §5.3 Flows, Act | "When the target is null the thermostat's list tile and detail screen show "no target set" and the stepper is disabled." | stale | Unless the thermostat is off, which shows "off" on the card and "Off" on the screen, with the stepper disabled (thermostat-modes design §5.3, §5.4) |
| docs/sdd/design/sensors-meters-icons.md | §5.2 Display | "M1's texts stay ("unknown" for a switch without `on`, "no target set" for a thermostat without a target)" | stale | A thermostat that is off shows "off" instead (thermostat-modes design §5.3) |
| docs/adr/0007-channel-state-sealed-per-kind.md | Decision | "A new state shape is a new subtype; code that handles states uses exhaustive `switch` over the sealed type." | assumption | Still holds: 422 reports the same HVAC shape as 420, so it shares `ThermostatState` (thermostat-modes design §4) (ADR, not annotated) |

## 12. Assumptions

- The cloud returns the heat/cool gap as `temperatureConstraints.heatCoolOffsetMin` (as the recorded config does) and
  checks `HVAC_SET_TEMPERATURES` against the same value; research names the executor's key `autoOffsetMin`. A mismatch
  shows as a 400 action error.
- After `TURN_OFF` the state reports `mode` `OFF` (research gaps-hvac-rename §2.2, server-side prediction), and
  `TURN_ON` reports the restored mode on a later refresh.
- `SWITCH_TO_PROGRAM_MODE` and `SWITCH_TO_MANUAL_MODE` are reported through `manual` within the 30 s pending window.
- The hand-made 422's `possibleActions` match a real 422's (research supla-source-hvac-rename §1; no such channel on
  the account).
- A thermostat whose `masterThermostatChannelId` is set shows the schedule it reports, even if it follows the master's.
- Whether `SWITCH_TO_PROGRAM_MODE` turns an off thermostat on is not known: the protocol comment says the command
  enables the weekly schedule (research gaps-hvac-rename §2.3), but no source shows its effect on an off device. The
  app does not send it while off (§5.4).
