# Findings: feature-fit (RQ5)

Category: `feature-fit` (local) · Layers: Big Picture, Modeling · Access date: 2026-11-22
Scope: which tado-like features have a Supla counterpart that the app already reads, and which need later milestones.
Evidence only; no design decision is made here.

Sources read:
- Ostoja: `docs/roadmap.md`, `docs/adr/0002`, `0005`, `0007`, `0008`, `0009`, `docs/sdd/design/sensors-meters-icons.md`,
  `docs/sdd/design/sensor-history.md`, `docs/sdd/review/sensor-history.md`, `apps/mobile/lib/domain/**`,
  `apps/mobile/lib/entry/adapters/supla_cloud_rest_client.dart`, `apps/mobile/lib/entry/flutter/**` (tile, thermostat,
  poll, pending), `packages/supla_fake_cloud/fixtures/{channels,states}.json`, `packages/supla_fake_cloud/lib/src/sanitiser.dart`.
- Prior research: `docs/sdd/research/2026-11-17-sensors-and-history/research.md` and its `analysis/findings/`.
- Supla Cloud checkout (read-only, local): `/home/lsawicki/Projects/CDV/supla/supla-cloud`, commit `099f50f73`
  (2026-10-20, same revision the prior research used). Used only to check what the cloud emits and logs. No live request.

Paths below are relative to the repository root `ostoja/` unless they start with `/`. Channel ids, captions and
location ids are not recorded; fixture facts are given as counts or as function ids.

---

## 1. What the app reads today for a thermostat (function 420)

| Cloud state key | App field | Where | Note |
| --- | --- | --- | --- |
| `temperatureMain` (fallback `temperature`) | `ThermostatState.temperature` | `apps/mobile/lib/entry/adapters/supla_cloud_rest_client.dart:266-268` | measured temperature |
| `temperatureHeat` | `ThermostatState.targetTemperature` | same, line 268 | target; null means "no target set" (`apps/mobile/lib/domain/entities/channel_state.dart:48-61`) |
| `extendedState.batteryLevel` | `ChannelState.batteryLevel` | `supla_cloud_rest_client.dart:330-334`, `channel_state.dart:6` | 0-100 or null |
| `connected` (state) and device `connected` | `Channel.online` | `supla_cloud_rest_client.dart:68-80`, `:237` | drives greying and disabled controls |
| `temperatureConstraints` in `config` | `Channel.temperatureRange` | `supla_cloud_rest_client.dart:243-253`, `apps/mobile/lib/domain/entities/channel.dart:23` | falls back to 5-30 °C in the screen: `apps/mobile/lib/entry/flutter/thermostat/thermostat_screen.dart:28,76` |

Not read for a thermostat: `heating`, `cooling`, `mode`, `manual`, `temperatureCool`, `humidityMain` and every device
error flag. The `thermostat` branch of `_state` builds `ThermostatState` from temperature and target only
(`supla_cloud_rest_client.dart:266-270`). `ThermostatState` has no field for them
(`channel_state.dart:48-61`).

Actions the app can send to a thermostat: `HVAC_SET_TEMPERATURE` only. `ChannelFunction.offers` returns
`SetTemperature` for `thermostat` and nothing else (`apps/mobile/lib/domain/entities/channel_function.dart:117`).
`ChannelAction` has six subtypes, none for mode, program or on/off (`channel_action.dart:1-25`). The execute mapping
covers the same six (`supla_cloud_rest_client.dart:89-96`).

The thermostat tile shows "current, target" or "current, no target set" (`apps/mobile/lib/entry/flutter/channels/channel_tile.dart:87-90`).
The thermostat screen shows "Current <temp>", an "offline" line, a target stepper with Confirm, and a pending label
(`apps/mobile/lib/entry/flutter/thermostat/thermostat_screen.dart:98,100,115-116,133`). A comment there says a target
set by the device or a schedule replaces the user's choice (`thermostat_screen.dart:79`); the app therefore already
handles schedule-driven target changes, but it does not show the schedule.

## 2. Cloud state for a thermostat that the app does not read

Source: `src/Model/ChannelStateGetter/HvacChannelStateGetter.php` (supla-cloud 099f50f73). The getter builds the
state from one IPC value per channel (`HvacChannelStateGetter.php:37-69`).

| Key | Cloud line | Meaning in the getter | App today |
| --- | --- | --- | --- |
| `heating` | 47 | heating flag from the value flags | not read |
| `cooling` | 48 | cooling flag | not read |
| `partially` | 49 | partial output level from the on-field | not read |
| `manual` | 50 | true when the weekly schedule flag is off | not read |
| `countdownTimer` | 51 | countdown timer flag | not read |
| `thermometerError` | 52 | thermometer error flag | not read |
| `clockError` | 53 | clock error flag | not read |
| `forcedOffBySensor` | 54 | forced off by sensor flag | not read |
| `weeklyScheduleTemporalOverride` | 55 | override flag | not read |
| `batteryCoverOpen` | 56 | battery cover flag | not read |
| `calibrationError` | 57 | calibration error flag | not read |
| `mode` | 58 | mode from `HvacIpcActionMode` | not read |
| `temperatureHeat` | 59 | target (null unless the flag is set) | read |
| `temperatureCool` | 62 | cool target (null unless the flag is set) | not read |
| `temperatureMain` | 65 | measured temperature (null when -273 or lower) | read |
| `humidityMain` | 68 | humidity (null when -1 or lower) | not read |

Mode values: `src/Enums/HvacIpcActionMode.php:23-32` lists NOT_SET, OFF, HEAT, COOL, HEAT_COOL, FAN_ONLY, DRY and command
values (TURN_ON, weekly schedule, switch to manual). The cloud's own command values are not the same as the state
values; only the state values are relevant here.

Fixture coverage of these keys (`packages/supla_fake_cloud/fixtures/states.json`):
- The sanitiser keeps `mode`, `manual`, `heating`, `cooling`, `temperatureHeat`, `temperatureCool`, `temperatureMain`
  and `humidityMain` (`packages/supla_fake_cloud/lib/src/sanitiser.dart:10-20`). It keeps none of `countdownTimer`,
  `thermometerError`, `clockError`, `forcedOffBySensor`, `weeklyScheduleTemporalOverride`, `batteryCoverOpen`,
  `calibrationError` or `partially` (`sanitiser.dart:10-45`).
- 18 recorded states carry the HVAC keys. In all 18: `mode` is `HEAT`, `manual` is true, `heating` is false,
  `cooling` is false, `temperatureCool` is null and `humidityMain` is null (`states.json`, first HVAC entry at line 9-11).
  No recorded sample has `heating` true, a cool target, or a humidity value.

## 3. Thermostat commands the cloud advertises

- In `channels.json`, `possibleActions` of every function-420 channel (20 of 20) lists `TURN_ON`, `TURN_OFF`,
  `SWITCH_TO_PROGRAM_MODE`, `SWITCH_TO_MANUAL_MODE` and `HVAC_SET_TEMPERATURE` (`channels.json`, first occurrence line 20).
- The app sends only `HVAC_SET_TEMPERATURE` (section 1).
- The `HVAC_THERMOSTAT` (420) family's cloud function list is in `src/Model/ChannelStateGetter/HvacChannelStateGetter.php:75-83`
  (`HVAC_THERMOSTAT_HEAT_COOL`, `HVAC_THERMOSTAT`, `HVAC_THERMOSTAT_DIFFERENTIAL`, `HVAC_DOMESTIC_HOT_WATER`, and
  `THERMOSTATHEATPOLHOMEPLUS`). The app's enum has only 420 (`channel_function.dart:35`).

## 4. History

App side:
- `ChannelFunction.historyKind`: thermometer (40) temperature, humidity (42) humidity, humidity-and-temperature (45)
  climate, electricity meter (310) energy, impulse counters (315, 320, 330, 340) counter
  (`channel_function.dart:105` default `null`, mapping at lines 98-104 of the switch). Thermostat 420 has no history
  (default branch).
- `measurementLogs` throws for a function without history (`supla_cloud_rest_client.dart:103-111`).
- Only `ClimateState` tiles open a history from the list (`channel_tile.dart:65`). Meter tiles open the meter screen,
  which links to history (`sensor-history.md:177-178`).
- Roadmap: M2b history for thermometers, humidity sensors and meters (`docs/roadmap.md:13`). Thermostat history is not
  in any milestone.

Cloud side (supla-cloud 099f50f73):
- `ChannelMeasurementLogsController.php:224-225` allow-list contains `THERMOSTAT` and `THERMOSTATHEATPOLHOMEPLUS`. The
  allow-list does not contain `HVAC_THERMOSTAT` (420), the function the app's thermostats use
  (`src/Enums/ChannelFunction.php:161-163`: THERMOSTAT 400, THERMOSTATHEATPOLHOMEPLUS 410, HVAC_THERMOSTAT 420).
- For 400 and 410 the controller returns rows with `on`, `measured_temperature` and `preset_temperature`
  (`ChannelMeasurementLogsController.php:316`, response shape `:605-612`).
- So: the cloud logs thermostats of function 400/410 but not 420. The app's thermostat is 420. The app's enum has no
  400 or 410 (`channel_function.dart:35-40` range; no entry).

## 5. Feature fit (RQ5 table)

Status key: **Present** = the app already reads and shows it; **Data, not read** = the cloud sends it for the same
channel and the app does not read it; **Needs M3/M4/M5/M6** = roadmap milestone; **No counterpart found** = nothing in
the checked sources.

| # | tado-like feature | Supla counterpart | App today | Status | Milestone (`docs/roadmap.md`) |
| --- | --- | --- | --- | --- | --- |
| 1 | Set room target (stepper) | `HVAC_SET_TEMPERATURE`, state `temperatureHeat` | `ThermostatState.targetTemperature`; stepper and Confirm (`thermostat_screen.dart:85-133`) | Present | M1 |
| 2 | Current room temperature | `temperatureMain` | `ThermostatState.temperature`; tile line and screen line | Present | M1 |
| 3 | Allowed target range | `config.temperatureConstraints` (room min/max) | `Channel.temperatureRange`, default 5-30 | Present | M1 |
| 4 | Humidity on the thermostat | `humidityMain` (`HvacChannelStateGetter.php:68`) | not parsed; `ThermostatState` has no humidity; 0 of 18 recorded samples carry a value | Data, not read | none named |
| 5 | Heating now (on/off) | `heating` (`:47`) | not parsed; 18 of 18 recorded samples false | Data, not read; fixture has no true case | none named (roadmap M3 names "modes, heat/cool") |
| 6 | Cooling / cool target | `cooling` (`:48`), `temperatureCool` (`:62`) | not parsed | Data, not read | M3 ("heat/cool") for control |
| 7 | Mode (off / heat / cool / auto / fan) | `mode` (`:58`), `HvacIpcActionMode` | not parsed; no mode action | Data, not read (state); Needs M3 (control) | M3 "thermostat modes" |
| 8 | Manual vs weekly program | `manual` (`:50`); `SWITCH_TO_PROGRAM_MODE` / `SWITCH_TO_MANUAL_MODE` in `possibleActions` (20 of 20) | not parsed; actions not offered | Data, not read; Needs M3 (control) | M3 "weekly schedule" |
| 9 | Weekly schedule list, enable/disable | schedules in REST (ADR-0002 line 10) | none | Needs M4 | M4 (API ≥ 2.4) |
| 10 | Thermostat on/off | `TURN_ON` / `TURN_OFF` in `possibleActions` (20 of 20) | not offered (`channel_function.dart:117`) | Needs M3 (control) | M3 |
| 11 | Online / offline | `connected` on state and device | `Channel.online`; greying; disabled stepper (`channel_tile.dart:39-42`, `thermostat_screen.dart:85`) | Present | M1 |
| 12 | Battery level | `extendedState.batteryLevel` (`batteryPowered` also sent, `sanitiser.dart:345`) | tile battery line (`channel_tile.dart:53,99-106`) | Present (level); `batteryPowered` not read | M2 (done) |
| 13 | Device fault flags (thermometer, clock, calibration, forced off by sensor, battery cover, countdown) | `HvacChannelStateGetter.php:51-57` | not parsed; not in sanitiser allow-list | Data, not read; no fixture case | none named |
| 14 | Open-window detection | no key in the HVAC getter; no "open window" / "window detection" term in supla-cloud `src/` | none. Window contact sensors are separate channels and show as binary tiles (`channel_function.dart:57-93` kind mapping) | No counterpart found for thermostat-side detection | none named |
| 15 | Away / home / geofencing | no key in the HVAC getter; no "geofenc", "away" or "holiday" term in supla-cloud `src/` | none | No counterpart found | roadmap silent; brief says "none" |
| 16 | Rooms or zones grouping channels | Supla locations (`supla_cloud_rest_client.dart:231-234`, `apps/mobile/lib/domain/entities/location.dart`) | channel list by location (`channels/channel_list_screen.dart`) | Present | M1 |
| 17 | Room card: temperature and humidity | thermometer (40), humidity (42), humidity-and-temperature (45) as separate channels | `ClimateState` tiles; no grouping of a thermostat with a sensor in one card | Present per channel; grouping is UI | M1 |
| 18 | Temperature and humidity history (lines) | `measurement-logs` for 40, 42, 45 | `historyKind` (`channel_function.dart:98-104`); M2b screen | Present after M2b | M2b (done) |
| 19 | Thermostat history (target, measured, on) | cloud logs 400/410 only (section 4) | 420 has no history | No counterpart for 420 | none named |
| 20 | Meter history (energy, consumption bars) | `measurement-logs` for 310, 315, 320, 330, 340 | `historyKind` energy / counter; M2b screen | Present after M2b | M2b (done) |
| 21 | Notifications (offline, alarm, temperature) | none in app; ADR-0002 line 28: no notifications until SRPC/push | none | Needs M6 | M6 (depends on M5, M8) |
| 22 | Live values without a 10 s wait | REST polling only; SRPC not in app | `PollController` 10 s, 60 s back-off (`poll_controller.dart:14-15`) | Needs M5 | M5 |
| 23 | Pending feedback after a change | app-side only | `PendingTracker` (`pending_tracker.dart:9,13-19`) | Present | M1 |
| 24 | Per-kind icons | user icons (`GET /user-icons`) and built-in icons | `ChannelIcon` (M2 done) | Present | M2 (done) |

Notes on the table:
- Rows 4-8 and 13 are the part of the thermostat state that tado-like screens usually show (heating now, mode,
  schedule, faults). The cloud sends them today. The app reads none of them; reading them needs no later milestone,
  but the roadmap places mode and schedule control in M3 and schedule listing in M4.
- Rows 14-15 are the only tado features with no Supla counterpart in the checked sources. The roadmap does not
  schedule them. Absence is from grep over the checked cloud revision and the Ostoja repo; no external Supla
  documentation was searched in this category.

## 6. Room grouping in the recorded fixture

`channels.json` (sanitised, function ids only, no captions or ids): 64 channels in 9 locations. Function ids per
location, as multisets (counts from the fixture, computed 2026-11-22):
- Location A: 9 thermostats (420), 2 thermometers (40), 2 roller shutters (110), 2 electricity meters (310), 1 pump switch (960), 1 heat-or-cold-source switch (970).
- Location B: 10 thermostats, 2 thermometers, 1 flood sensor (1000).
- Location C: 1 thermometer, 1 pump switch, 1 heat-or-cold-source switch.
- Location D: 1 thermometer, 1 thermostat, 1 heat-or-cold-source switch.
- Location E: 1 roller shutter, 1 electricity meter.
- Location F: 1 roller shutter, 1 electricity meter, 1 flood sensor.
- Location G: 1 valve (500) only.
- Location H: 1 flood sensor only.
- Location I: 21 channels of sensors, meters and switches (including humidity 42 and humidity-and-temperature 45), no thermostat.

Implication recorded as evidence only: the fixture already has rooms in which a thermostat and a thermometer share a
location, so a room-level grouping can be tested on the existing fixture (no new fixture needed for the grouping
itself). The fixture has no location that holds a humidity-only sensor with a thermostat.

## 7. Contradictions

1. **Thermostat history.** `docs/sdd/design/sensor-history.md:33-35` says the cloud does not log thermostats (420)
   and cites `cloudhist-measurement-logs.md` F6. Research K9 (`docs/sdd/research/2026-11-17-sensors-and-history/research.md:40`)
   says thermostats are loggable. Resolved by the code: the allow-list has 400 and 410, not 420
   (`ChannelMeasurementLogsController.php:224-225`; `ChannelFunction.php:161-163`). The design statement is correct for
   420; research K9 does not name the function ids. Confidence: high (code).
2. **Thermostat state versus roadmap.** The roadmap puts "thermostat modes, heat/cool" in M3 (`docs/roadmap.md:14`).
   The cloud sends `mode`, `heating`, `cooling` already (section 2). Not a contradiction: the roadmap's M3 is about
   control; the state is readable now. Recorded here because the two readings differ in effort.
3. **Fixture coverage.** The cloud can send `heating` true, `cooling`, `temperatureCool`, `humidityMain` values and
   the device fault flags (section 2). None of these is in the recorded fixture (`states.json`, sections 2 and 5).
   Any screen that shows them has no recorded sample to test against.
4. **Schedule-driven target.** `thermostat_screen.dart:79` treats a schedule-set target as a device change, while the
   roadmap puts schedules in M3/M4 (`docs/roadmap.md:14-15`). Not a contradiction in data (the target arrives through
   the same field); it shows the app already meets schedule effects without a schedule view.

## 8. Gaps and what was not checked

- No live request to any Supla cloud (scope). Field presence and values come from the checkout at `099f50f73` and the
  sanitised fixture; a live check could show more keys.
- Absence claims (rows 14-15, 19) rest on grep over `supla-cloud/src/` and the Ostoja repo, not on the external Supla
  documentation or the public Supla site. Confidence: medium.
- The sanitiser keeps only the listed state keys. Keys the cloud sends beyond those are not in any fixture, so they
  cannot be read from fixtures.
- No check of the Supla Android or iOS apps' thermostat screens in this category (they are in the prior research).

## 9. Open questions for the design

- Whether the read-only state keys in section 2 are in scope for the ux-refresh feature, or wait for M3 (design decides).
- Whether a thermostat history is wanted given function 420 is not logged by the cloud (row 19).
- Whether to add fixture cases for `heating` true and humidity values (section 7.3) before any screen depends on them.

## Confidence

- Ostoja code and fixture facts (sections 1, 3, 5 rows 1-3, 11-12, 16-18, 20-24): high.
- Cloud state keys and log allow-list (sections 2, 4): high for the checked revision; medium for the current cloud.
- Absence of geofencing, away, window detection (rows 14-15): medium (grep only).

## Rejected Information

| # | Information | Source | Rejection Reason | Re-include If |
| --- | --- | --- | --- | --- |
| 1 | Cloud `HVAC_DRYER` (423) and `HVAC_FAN` (424) functions | `src/Enums/ChannelFunction.php:165-166` | No app function, no roadmap milestone names them | Roadmap adds dryers or fans |
| 2 | `altIcon` and icon image variants | prior research K15-K16 | Icons are M2 and done; not an RQ5 feature | Icon redesign in scope (RQ3/RQ4 only) |
| 3 | Electricity meter reactive and apparent power, per-phase history | prior research K5, K10; sensor-history.md non-goals | Not tado-like; out of M2b scope | Meter screen redesign in scope |
| 4 | Supla SRPC protocol details | `docs/roadmap.md:16`; GPL-2.0 note `docs/roadmap.md:23` | Milestone M5 detail, not needed for RQ5 mapping | M5 design starts |
| 5 | Chart library licence comparison | ADR-0008; prior research K20 | Library choice, not feature fit | Chart design in scope (RQ4) |
