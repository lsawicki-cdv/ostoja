# Findings: ostoja-today (Q3, what the Ostoja app does today)

Category: `ostoja-today` (local-only). Scope: Ostoja app, fake cloud, tests, approved designs, ADRs, roadmap.
Not read: live cloud, SRPC, GitHub issues via `gh` (the issue texts #25 and #26 are recorded in `docs/roadmap.md:36-37`
and were used from there). No secrets, hosts, captions or ids are recorded here. Paths are relative to the Ostoja repo
root unless absolute.

## Summary

- **Heating state (#25): not read by the app.** The REST adapter never reads `heating` or `cooling`. `ThermostatState`
  has no field for either. The card tint uses only the measured temperature. The fixtures for 420 do carry `heating` and
  `cooling` keys, but every recorded value is `false`; the hand-made 422 has neither key.
- **Step (#26): 0.5 °C is one constant, `temperatureStep`, used by the dial, the 420 stepper, the 422 rows and the
  schedule steppers.** No config field carries a step, and no use case or adapter validates one. The app sends the
  double it was given.
- **Fake cloud:** accepts any number inside `roomMin`..`roomMax` (no step check) and stores it unrounded.
- **Tests and goldens** pin 0.5 in unit, widget and golden tests (list below), and pin the tint stops and blend in unit
  and widget tests.
- **Approved statements** that fix today's behaviour: foundation §5.3 (0.5 °C), ux-refresh G3 and §5.2 (tint by
  measured temperature, target plays no part), ux-refresh §2 non-goal (heating state stays out, M3), thermostat-modes
  §5.x (422 rows step 0.5 °C).

Confidence: high for the code facts (direct reads and grep, file:line given); medium for the floating-point risk in
section 4, which is reasoning about IEEE doubles and not a run test.

## 1. State mapping (REST adapter and domain)

**Adapter, thermostat state.** `apps/mobile/lib/entry/adapters/supla_cloud_rest_client.dart:775-792` (`_thermostat`):

- `temperature` = `_temperature(s['temperatureMain'] ?? s['temperature'])` (line 782). `_temperature` (735-738) maps
  `-273` or lower to null.
- `targetTemperature` = `s['temperatureHeat']` as double (line 783). Null means no target.
- `mode` = `_modes[s['mode']]` (line 784); `_modes` at 767-773 maps `OFF`, `HEAT`, `COOL`, `HEAT_COOL`, `NOT_SET`.
- `scheduleRunning` = `!manual` (line 785); `temporaryChange` = `weeklyScheduleTemporalOverride` (line 786).
- `targetCool` = `s['temperatureCool']` only for function 422 (lines 787-789).
- `batteryLevel` from the battery extraction (line 790).

No line in `_thermostat` reads `heating`, `cooling` or any step key. Grep of `apps/mobile/lib` for `'heating'` and
`'cooling'` returns no match (confidence high).

**Domain entity.** `apps/mobile/lib/domain/entities/channel_state.dart:90` (`ThermostatMode` enum); `:94-103`
(`ThermostatState` constructor, fields `temperature`, `targetTemperature`, `mode`, `scheduleRunning`,
`temporaryChange`, `targetCool`, `batteryLevel`); `:105-111` (field declarations). `isOn` (113-117) is null for an
unknown mode and false for `off` and `notSet`. The class has no heating or cooling field, and its `_fields` equality
list has none either.

**Config.** `_range` (`supla_cloud_rest_client.dart:613-623`) reads `config.temperatureConstraints` and
`defaultTemperatureConstraintName` (default `room`), producing `temperatureRange` from `<name>Min` and `<name>Max`
(lines 615-622). `_heatCoolOffset` (625-629) reads `heatCoolOffsetMin`. No key of the form `*Step`, `*Resolution` or
`*Precision` is read anywhere in the adapter (grep confirmed, confidence high).

**Actions.** `SetTemperature` encodes `{"action":"HVAC_SET_TEMPERATURE","temperature": celsius}` (lines 113, 126).
`SetTemperatures` encodes `temperatureHeat` and/or `temperatureCool` (lines 116, 123-124). Neither rounds. Action names
are mapped at 572-573 and `possibleActions` decides what is offered (CLAUDE.md, ADR-0012).

**Dispatch.** `StateKind.thermostat` routes both 420 and 422 to `_thermostat` (line 679).

**Use case.** `apps/mobile/lib/use_cases/set_thermostat_temperature.dart:9-10`:
`Future<void> call(int channelId, double celsius) => _channels.execute(channelId, SetTemperature(celsius));`
No validation, rounding or clamping happens here (confidence high).

## 2. The 0.5 °C step (hard-coded)

Definition: `apps/mobile/lib/entry/flutter/ui/temperature_dial.dart:8`: `const temperatureStep = 0.5;`

Uses of the constant (all `temperatureStep`):

| Where | Lines | What it does |
| --- | --- | --- |
| `ui/temperature_dial.dart` | 15-20 | `snapTemperature`: `round(celsius / step) * step`, clamped to range |
| `ui/temperature_dial.dart` | 33-40 | `dialTemperature`: angle to temperature, then snap |
| `ui/temperature_dial.dart` | 65, 69 | drag or tap, then snap; nudge through `snapTemperature(target + delta)` |
| `ui/temperature_dial.dart` | 85-91 | semantics: "Target T" and the increase and decrease actions of one step |
| `thermostat/thermostat_screen.dart` | 88, 97 | initial value snapped to the grid (`snapTemperature`) for the 420 and the 422 rows |
| `thermostat/thermostat_screen.dart` | 237, 245 | 420 stepper `-` and `+` (`stepBy(±temperatureStep)`) |
| `thermostat/thermostat_screen.dart` | 346, 356 | 422 row `-` and `+` (`onChanged((v ± temperatureStep).clamp(range.min, range.max))`) |
| `thermostat/schedule_screen.dart` | 317, 430, 445 | schedule program setpoint steppers (same constant, so a change also changes these) |

Notes:

- `stepBy` in `thermostat_screen.dart` is not snapped: `_chosen = (target! + delta).clamp(range.min, range.max)`.
  The dial path (`temperature_dial.dart:69`) is snapped. The 420 stepper therefore relies on exact 0.5 arithmetic
  (see section 4).
- The default range when a channel has no constraints is 5 to 30 °C (test `thermostat_screen_test.dart:216`;
  design `mobile-app-foundation.md:238`).
- The label format is one decimal place (`Target 20.5 °C`, `Target 25.0 °C`; test `thermostat_screen_test.dart:199-209`
  and `test/widget/temperature_dial_test.dart:96`). A 0.1 step fits this format without a change (confidence high from the
  tests; formatter not read in full).

## 3. Tile tint (#25 is about the tile, so this matters)

- `apps/mobile/lib/entry/flutter/ui/temperature_tint.dart:3-6`: four stop colours (blue `0xFF1E88E5`, teal, amber, red).
- `:8-9`: strengths (light 0.22, dark 0.28).
- `:11-24` `temperatureTint(double? celsius)`: null or exactly 21 gives no tint; stops at 16, 19, 21, 24, 27.
  Signature takes only the temperature (no `ColorScheme`); see the design drift in section 5.
- `:26-31` `cardSurface(scheme, {online, celsius})`: offline gives `surfaceContainerLowest`; online gives `tintedSurface`.
- `:34-44` `tintedSurface`: blends the tint over `surfaceContainer` at strength.

Callers:

- `apps/mobile/lib/entry/flutter/ui/channel_card.dart:124-128` `_tintTemperature`: for `ThermostatState` it is
  `state.temperature` (measured); for `ClimateState` (not humidity) also `temperature`; otherwise null. Line 145 calls
  `cardSurface(scheme, online:, celsius: _tintTemperature)`. Attention states (alarm, warning) override the tint.
- `apps/mobile/lib/entry/flutter/thermostat/thermostat_screen.dart:180-183` the thermostat card calls `cardSurface` with
  `state.temperature` (measured), not the target.

So the tint today reads one field: the measured `temperatureMain`. It does not read the target, the mode, `isOn`, or any
heating flag. Design `ux-refresh.md:140` says so explicitly (see section 5).

## 4. Fake cloud and fixtures

**Fixtures** (`packages/supla_fake_cloud/fixtures/channels.json`, `states.json`). Key names and values only; no ids,
captions or host recorded.

- 420 entries in `channels.json`: `state` keys include `heating` and `cooling` in the recorded entries (booleans). Every
  recorded value is `false`; no `"heating": true` or `"cooling": true` appears in any fixture file (grep count 0 for all
  files). Offline entries have no `heating` or `cooling` key. Confidence high for the presence and values in the fixtures.
- 420 `config`: `defaultTemperatureConstraintName` = `room`; `temperatureConstraints` keys are `auxMax`, `auxMin`,
  `heatCoolOffsetMax`, `heatCoolOffsetMin`, `histeresisMax`, `histeresisMin`, `roomMax`, `roomMin`. No step or resolution
  key. `heatCoolOffsetMin` = 2. `roomMin`/`roomMax` are the room bounds (recorded values 0 or 4 to 40).
- 420 `possibleActions`: `TURN_ON`, `TURN_OFF`, `SWITCH_TO_PROGRAM_MODE`, `SWITCH_TO_MANUAL_MODE`, `HVAC_SET_TEMPERATURE`.
- 420 state (recorded, ~20 entries): `mode` `HEAT`, `manual` true, `temperatureHeat` 19 or 19.5 (both are multiples of 0.5),
  `temperatureMain` 19.1 or 20.2, `temperatureCool` null. This matches `thermostat-modes.md:57` ("state shows only HEAT").
- 422 (hand-made, `_handmade: true`): state keys `connected`, `connectedCode`, `manual`, `mode`, `temperatureCool`,
  `temperatureHeat`, `temperatureMain`. **No `heating` or `cooling` key.** Config `roomMin` 5, `roomMax` 30,
  `heatCoolOffsetMin` 2, `defaultTemperatureConstraintName` `room`. `possibleActions` includes `HVAC_SET_TEMPERATURES`.
- The sanitiser keeps `heating` and `cooling` in its state allow-list (`packages/supla_fake_cloud/lib/src/sanitiser.dart:17-18`),
  so a re-recorded 420 keeps them. The hand-made 422 is built at `sanitiser.dart:488-512` (state: `mode` `HEAT_COOL`,
  `temperatureHeat` 20, `temperatureCool` 24, `temperatureMain` 22, `manual` true; config: room 5 to 30, offset 2).
  It has no heating or cooling key.

**Fake behaviour** (`packages/supla_fake_cloud/lib/src/state.dart`):

- `HVAC_SET_TEMPERATURE` (lines 377-385): requires exactly two keys (`action`, `temperature`) and a numeric
  `temperature`; rejects with 400 when outside `roomMin`..`roomMax` (line 381); stores the value as given in
  `temperatureHeat` (line 384). **No step check and no rounding.** A 0.1 value is accepted and echoed.
- `HVAC_SET_TEMPERATURES` (`_setTemperatures`, lines 520-540): checks keys (`temperatureHeat` and/or `temperatureCool`),
  numeric values, the room range, and heat at most cool minus `heatCoolOffsetMin` when both are sent (lines 534-536);
  stores raw values. No rounding.
- The fake therefore cannot pin the step. Any step rule must come from the cloud side (other gatherers) or be added to the
  fake.

## 5. Approved statements that fix today's behaviour

Each statement is quoted (or paraphrased where marked) with file:line.

1. **0.5 °C steps.** `docs/sdd/design/mobile-app-foundation.md:238-239`: "the UI offers 0.5 °C steps within
   `temperatureRange`, or 5–30 °C when the channel has no constraints." Stands for the dial and stepper. Later
   superseded only for the null-target text (`:288-290`, pointing at thermostat-modes §5.3, §5.4); the step is not
   superseded.
2. **Errata on the 0.5 step.** `docs/sdd/design/mobile-app-foundation.md:591` (the design's own errata table) lists the plan
   task T14 "stepper moves by 0.5 °C" as stale only for the null target. The 0.5 value itself is not marked stale anywhere
   in the designs read.
3. **Dial steps.** `docs/sdd/design/ux-refresh.md:222-223`: "moves the chosen target to the nearest 0.5 °C inside the
   range, like the stepper"; `:227` "increase/decrease actions of 0.5 °C, so TalkBack users can set the target without
   dragging."
4. **Tint, G3.** `docs/sdd/design/ux-refresh.md:26`: "G3 Temperature tint: thermometer, humidity-and-temperature and
   thermostat cards tinted on an own cool-to-warm scale."
5. **Tint input, the approved rule.** `ux-refresh.md:91`: "Tint by measured temperature (chosen by the engineer)."
   `ux-refresh.md:139-140`: "Applied to `ClimateState` cards with a temperature (40, 45; not 42 humidity-only) and
   `ThermostatState` cards, from the measured temperature. The target plays no part (unlike tado, which colours by
   setting)."
6. **Tint scale (§5.2).** `ux-refresh.md:134-136`: five stops 16 °C or below blue, 19 teal, 21 neutral (no tint), 24 amber,
   27 or above red; "null gives no tint." Code matches (`temperature_tint.dart:11-24`).
7. **Heating state out of scope (M3).** `docs/sdd/design/ux-refresh.md:39`: "Any new data or action: thermostat heating
   state, mode, humidity, fault flags, on/off and schedules stay out (M3)". This is the approved statement that #25 would
   change. Its errata is `thermostat-modes.md:362` (stale: mode, on/off and schedule are now shown and controlled).
   The heating state is not mentioned as stale there, so it still stands.
8. **422 rows step 0.5 °C.** `docs/sdd/design/thermostat-modes.md:189-190`: "Each row steps 0.5 °C within `temperatureRange`
   (from the default constraint, `room`, which is also what `HVAC_SET_TEMPERATURES` checks)".
9. **Pending tolerance.** `docs/sdd/design/mobile-app-foundation.md:242`: "thermostat `targetTemperature` within 0.05 °C,
   as the cloud rounds to 0.01 °C". Code: `apps/mobile/lib/entry/flutter/pending_tracker.dart:17` (`_targetTolerance = 0.05`),
   used at `:87` and `:123`. The errata table (`thermostat-modes.md:359`) notes it is extended for `SetTemperatures`.
10. **Assumption A2.** `docs/sdd/design/mobile-app-foundation.md:608-610`: "They report heating and cooling as available but
    run in `HEAT`, and all offer `HVAC_SET_TEMPERATURE`" (assumption about the engineer's 420s; the errata in
    `thermostat-modes.md:360` says it is still true for the 420s).
11. **Heating state is not in the adapter's model.** No approved statement asks for it. `ThermostatState` (ADR-0007
    sealed per kind) has no heating field, so adding one would change the domain type (ADR-0007 `:19` lists
    `ThermostatState`).
12. **Roadmap (the issues as recorded locally).** `docs/roadmap.md:36`: "#25 Thermostat tiles change colour while the device
    is heating (needs the HVAC heating flag from the cloud state)." `docs/roadmap.md:37`: "#26 Thermostat target in 0.1 °C
    steps instead of 0.5 °C (`temperatureStep`; check what the cloud accepts)."

ADRs: `docs/adr/0010-ostoja-ui-kit-and-theme.md:11` and `:20` (own cool-to-warm temperature tint in `temperature_tint.dart`);
`docs/adr/0007-channel-state-sealed-per-kind.md:19` (`ThermostatState`); `docs/adr/0011-golden-tests-with-alchemist.md:11`
(goldens). No ADR fixes the 0.5 step or the heating field. ADR-0020 and ADR-0021 text has no thermostat mention; the
"thermostats are not covered" statement is in CLAUDE.md (live-updates section), not in the ADRs (confidence high).

## 6. Tests and goldens that pin the 0.5 step or the tint

Step (0.5 pinned):

- `apps/mobile/test/unit/entry/temperature_dial_test.dart:23` ("the value snaps to 0.5 degrees"), `:38` (range off the grid),
  `:44-47` (`snapTemperature` clamps; `20.26` gives `20.5`), `:57-60` (off-grid range snaps and clamps).
- `apps/mobile/test/widget/temperature_dial_test.dart:87-105` ("is a slider with value and 0.5 degree actions": expects
  `Target 20.5 °C` and `Target 21.5 °C`, calls `[21.5, 20.5]`).
- `apps/mobile/test/widget/thermostat_screen_test.dart:199-209` ("stepper moves by 0.5 within the range": 24.5 to 25.0 to
  24.5), `:301-303` ("snaps the starting value to the 0.5 grid": 21.3 to 21.5), `:306-326` (off-grid range ends),
  `:656` ("rows step by 0.5 within the range", 422 rows).
- `apps/mobile/test/widget/schedule_screen_test.dart:421` ("steps 0.5 inside the range and changes the program").
- Fake: `packages/supla_fake_cloud/test/` has no step test (grep for `0.5` finds only sanitiser prices).

Tint (pinned):

- `apps/mobile/test/unit/entry/temperature_tint_test.dart:26-54` (null and 21 give none; stop colours; interpolation; fade
  at 19-21 and 21-24), `:63-105` (`tintedSurface` blend at 22/28 %, contrast of `onSurface` at every stop 4.5:1, offline
  uses `surfaceContainerLowest`).
- `apps/mobile/test/widget/thermostat_screen_test.dart:377-381` ("the card is tinted by the measured temperature": 26.0).
- `apps/mobile/test/widget/channel_card_test.dart:13` imports `temperature_tint.dart`; the thermostat card test at `:86-104`.
- Goldens: `apps/mobile/test/goldens/screens_golden_test.dart:1115-1121` (`thermostat` group: target set, no target, offline,
  schedule mode, heat and cool) and `:1123` (schedule). Fixtures for those goldens are in-memory (`:204-222`, `:387-445`),
  with `temperature` 19.5, 5 and a 422 at heatCool. Image: `apps/mobile/test/goldens/goldens/ci/thermostat.png` (not
  inspected). A change of the tint strength or stops changes these images; a step change changes only the rows and dial
  positions where a 0.5 value is drawn.

## 7. Files a change would touch (inventory, not a recommendation)

- Step: `apps/mobile/lib/entry/flutter/ui/temperature_dial.dart` (constant, snap, nudge, semantics);
  `apps/mobile/lib/entry/flutter/thermostat/thermostat_screen.dart` (420 stepper, 422 rows, initial snap);
  `apps/mobile/lib/entry/flutter/thermostat/schedule_screen.dart` (program steppers, same constant).
- State and heating: `apps/mobile/lib/entry/adapters/supla_cloud_rest_client.dart` (`_thermostat`, `:775-792`);
  `apps/mobile/lib/domain/entities/channel_state.dart` (`ThermostatState`); `apps/mobile/lib/entry/flutter/ui/channel_card.dart`
  (`_tintTemperature`, `:124-128`); `apps/mobile/lib/entry/flutter/ui/temperature_tint.dart`.
- Fake and fixtures: `packages/supla_fake_cloud/lib/src/state.dart` (`:377-385`, `:520-540`), `sanitiser.dart` (`:17-18`, `:488-512`),
  `fixtures/channels.json`, `fixtures/states.json`.
- Tests and goldens: the files in section 6.
- Designs to amend or supersede (only if the engineer approves): `mobile-app-foundation.md` §5.3, `ux-refresh.md` G3, §2 and
  §5.2, `thermostat-modes.md` §3 and §5.x (422 rows).

## 8. Gaps and inconsistencies

- **Drift:** `ux-refresh.md:134` gives `temperatureTint(double? celsius, ColorScheme)`; the code (`temperature_tint.dart:12`)
  and the plan (`docs/sdd/plan/ux-refresh.md:78`) take only `celsius`. The design is stale on the signature (confidence high).
- **Heating flag not read, although present in fixtures.** The fixtures carry `heating`/`cooling` for 420 (all false), so the
  key is known to exist in recorded payloads. Whether it is present for every 420 when online, and whether a 422 carries it,
  is not shown by any local source (the 422 fixture is hand-made). Open question.
- **No recorded `true` value.** No fixture shows an actively heating device, so the true-value shape and the meaning of
  `heating` (relay on versus mode heat) cannot be checked against Ostoja data. Open question for the cloud-rest and
  official-apps gatherers.
- **Float arithmetic (step 0.1), reasoning only.** `snapTemperature` returns `round(x/step)*step` (`temperature_dial.dart:17`);
  with a 0.1 step, multiples can carry binary noise (for example values near `0.30000000000000004` in IEEE doubles). The
  `stepBy` path (`thermostat_screen.dart`, the `_chosen = target + delta` line) does not snap at all. Both would send the raw
  double (`supla_cloud_rest_client.dart:126`). A test would confirm; not run here.
- **Schedule steppers share the constant** (`schedule_screen.dart:317`, `:430`, `:445`). Any change of `temperatureStep` also changes
  the schedule editor; no approved statement covers the schedule step.
- **Tint strength for a non-tinted heating state:** not applicable today; the design says the target plays no part.
- **Live coverage:** thermostats are not in the SRPC covered list (CLAUDE.md, live-updates section); their values poll every
  10 s. This affects how quickly a heating flag would appear, not what the flag is. Not checked in the ADRs.

## Rejected Information

| # | Information | Source | Rejection reason | Re-include if |
| --- | --- | --- | --- | --- |
| 1 | tado colours the tile by its setting, not by measured temperature | `docs/sdd/design/ux-refresh.md:140` (quoted in §5 for the rule only) | Design comparison, not a fact about the cloud or Ostoja's code | Design phase asks for a comparison with other apps |
| 2 | Tint colour choice and strengths (22 % light, 28 % dark) as a design decision | `docs/sdd/design/ux-refresh.md:137`, `temperature_tint.dart:8-9` | Colours are design decisions, out of scope for the research | Design phase reopens colours |
| 3 | Card colour options (attention-only colour, dynamic colour from wallpaper) | `docs/sdd/design/ux-refresh.md:88-92` | Option comparison, not current behaviour | Design phase compares card-colour options for #25 |
| 4 | The live account's thermostats control real heating (K13) | `docs/sdd/design/thermostat-modes.md:58` | Safety note about a live account, outside the code scope; no live test is run | Live contract tests for thermostats are planned |
| 5 | Physical effect of switching heating off (medium risk: comfort, frost) | `docs/sdd/design/thermostat-modes.md:271-272` | Risk of the mode feature, not of #25 or #26 | Risk review of heating-state display or step change |
| 6 | `HVAC_SET_PARAMETERS` is not listed for 422 and the mode cannot be set | `docs/sdd/design/thermostat-modes.md:39` | Other HVAC functions and mode setting are out of scope | Scope includes setting the 422 mode |
| 7 | Scenes can move heating too (ADR-0017 note) | `docs/adr/0017-confirm-scene-runs-and-group-actions.md:13` | Scenes are out of scope | Scope includes scene effects on thermostats |
| 8 | Schedule program setpoints in °C (`setpointTemperatureHeat`), quarter-hour grid | `docs/sdd/design/thermostat-modes.md:55-56` | Schedule data format, out of scope for the step question unless the schedule step changes | Scope includes the schedule editor's step |
| 9 | Pump and heat-or-cold-source switch (960/970) are read-only | CLAUDE.md, Supla Cloud facts | Other functions, out of scope | Scope includes other heating sources |
| 10 | Old design text saying the thermostat list tile shows "no target set" | `docs/sdd/design/mobile-app-foundation.md:288-290` | Superseded by thermostat-modes §5.3 and §5.4; not about step or heating | A null-target or off-state change is researched |
