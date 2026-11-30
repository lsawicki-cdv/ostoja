# Findings: ostoja-fixtures-live (control-breadth, RQ2)

Scope: plan item 2 (`planning/research-plan.md`, "Per-gatherer scope"). Part A reads the fake-cloud fixtures; Part B
is a read-only live count (`GET /api/3/channels?include=state` only). No action, write or other request was sent.
No token, cloud host, caption, channel id, device id, location name or GUID appears in this file.

Access date for live data: 2026-11-30. Fixture citations are `packages/supla_fake_cloud/fixtures/channels.json` (CH)
and `states.json` (ST), relative to the repo root.

## Part A: fixtures

### A1. Channel function counts (CH, 64 entries)

Source: `channels.json` (top-level array, 64 entries, lines 1-2740). Counts from `jq` over `.functionId`. Hand-made
means the entry carries `"_handmade": true`. "First line" is the `functionId` line of the first entry with that id.

| Function id | Name | Count | Hand-made | Hand-made count | First line (CH) |
| --- | --- | --- | --- | --- | --- |
| 40 | THERMOMETER | 6 | no | 0 | 82 |
| 42 | HUMIDITY | 1 | yes | 1 | 2240 |
| 45 | HUMIDITYANDTEMPERATURE | 1 | yes | 1 | 2266 |
| 80 | NOLIQUIDSENSOR | 1 | yes | 1 | 2453 |
| 100 | OPENINGSENSOR_DOOR | 1 | yes | 1 | 2423 |
| 110 | CONTROLLINGTHEROLLERSHUTTER | 4 | no | 0 | 1548 |
| 130 | POWERSWITCH | 2 | yes | 2 | 2170 |
| 140 | LIGHTSWITCH | 1 | yes | 1 | 2205 |
| 210 | DEPTHSENSOR | 1 | yes | 1 | 2293 |
| 235 | HOTELCARDSENSOR | 1 | yes | 1 | 2479 |
| 236 | ALARMARMAMENTSENSOR | 1 | yes | 1 | 2505 |
| 240 | MAILSENSOR | 1 | yes | 1 | 2531 |
| 250 | WINDSENSOR | 1 | yes | 1 | 2319 |
| 260 | PRESSURESENSOR | 1 | yes | 1 | 2345 |
| 270 | RAINSENSOR | 1 | yes | 1 | 2371 |
| 280 | WEIGHTSENSOR | 1 | yes | 1 | 2397 |
| 290 | DIGIGLASS_HORIZONTAL | 1 | yes | 1 | 2696 |
| 310 | ELECTRICITYMETER | 4 | no | 0 | 1599 |
| 320 | IC_GASMETER | 1 | yes | 1 | 2664 |
| 420 | HVAC_THERMOSTAT | 20 | no | 0 | 11 |
| 500 | VALVEOPENCLOSE | 1 | no | 0 | 2044 |
| 960 | PUMPSWITCH | 2 | no | 0 | 674 |
| 970 | HEATORCOLDSOURCESWITCH | 3 | no | 0 | 700 |
| 980 | CONTAINER | 1 | yes | 1 | 2635 |
| 990 | CONTAINER_LEVEL_SENSOR | 1 | yes | 1 | 2557 |
| 1000 | FLOOD_SENSOR | 3 | no | 0 | 2082 |
| 1010 | MOTIONSENSOR | 1 | yes | 1 | 2583 |
| 1020 | BINARYSENSOR | 1 | yes | 1 | 2609 |

Totals: 64 entries, 21 hand-made (`_handmade` at CH lines 2161-2712, one per hand-made entry; array indexes 43-63).
43 recorded entries (not hand-made), 28 distinct function ids. Confidence: High (jq over the file, counts re-checked
by summing to 64).

### A2. M3 functions in the fixtures

No fixture entry and no hand-made entry carries any of the M3 function names: dimmer, RGB, dimmer-and-RGB, CCT, gate,
gateway, garage door, door lock, roof window, facade blind, terrace awning, projector screen, curtain, vertical
blind, roller garage door, staircase timer, or an HVAC variant other than `HVAC_THERMOSTAT`. Checked by grep of the
function names over both fixture files (no matches). Confidence: High.

Fixture coverage of the M3-adjacent functions that exist:

| Function | Fixture entries | Hand-made | Notes |
| --- | --- | --- | --- |
| 420 HVAC_THERMOSTAT | 20 | no | the only HVAC function in fixtures |
| 500 VALVEOPENCLOSE | 1 | no | only valve function in fixtures (no percentage valve) |
| 110 CONTROLLINGTHEROLLERSHUTTER | 4 | no | shutter, M1/M2 scope |
| 130 POWERSWITCH | 2 | yes | relay, on/off only |
| 140 LIGHTSWITCH | 1 | yes | relay, on/off only |
| 960 PUMPSWITCH, 970 HEATORCOLDSOURCESWITCH | 2 / 3 | no | read-only (empty `possibleActions`) |

### A3. Per-function details (possibleActions, state keys, config key names)

Key names only; values are given only where they are ranges, enums or booleans.

**420 HVAC_THERMOSTAT (20 entries, all recorded)**
- possibleActions: `TURN_ON`, `TURN_OFF`, `SWITCH_TO_PROGRAM_MODE`, `SWITCH_TO_MANUAL_MODE`, `HVAC_SET_TEMPERATURE`
  (CH:20-40, first entry).
- config keys: `temperatureConstraints` (with `roomMin`, `roomMax`, `auxMin`, `auxMax`, `histeresisMin`,
  `histeresisMax`, `heatCoolOffsetMin`, `heatCoolOffsetMax`), `defaultTemperatureConstraintName` (value `"room"`)
  (CH:42-54, first entry). Ranges seen: roomMin 0, roomMax 40, auxMin 5, auxMax 75, histeresis 0.2 to 2,
  heatCoolOffset 2 to 10 (CH:43-52). No `weeklySchedule` or other schedule key in fixtures.
- state keys in CH (`state` block, CH:56-69, first entry): `connected`, `connectedCode`, `mode` (enum; observed value
  `HEAT` only), `manual` (boolean), `heating` (boolean), `cooling` (boolean), `temperatureHeat` (nullable number),
  `temperatureCool` (nullable number), `temperatureMain`, `humidityMain` (nullable), `extendedState` with
  `batteryLevel`, `batteryPowered`.
- state keys in ST (`states.json`, first entry, lines 3-17): same key set as CH.
- Read-only cases: none in fixtures; `possibleActions` is non-empty for all 20 entries.
- Confidence: High (fixture, sanitised). Mode values not all observed; the enum range is not evidenced by fixtures.

**500 VALVEOPENCLOSE (1 entry, recorded)**
- possibleActions: `OPEN`, `CLOSE` (CH:2044-2064).
- state keys: `closed` (boolean), `connected`, `connectedCode`, `extendedState` (`batteryLevel`) (CH:2044-2064).
- config keys: none present in the fixture entry.
- Confidence: High (fixture). Only one valve, no percentage action or `flooding` state in fixtures.

**110 CONTROLLINGTHEROLLERSHUTTER (4 entries, recorded; reference for the shutter pattern)**
- possibleActions: `REVEAL`, `SHUT`, `REVEAL_PARTIALLY`, `SHUT_PARTIALLY`, `STOP`, `COPY` (CH:1548-1575).
- state keys: `connected`, `connectedCode`, `shut` (boolean), `extendedState`.
- config keys: none in fixtures.
- Confidence: High (fixture).

**130 POWERSWITCH (2 entries, hand-made), 140 LIGHTSWITCH (1 entry, hand-made)**
- possibleActions: `TURN_ON`, `TURN_OFF` (CH:2170-2200 and 2205-2235).
- state keys: `connected`, `connectedCode`, `on` (boolean).
- config keys: none.
- Confidence: High (fixture).

**960 PUMPSWITCH (2 entries), 970 HEATORCOLDSOURCESWITCH (3 entries) - read-only**
- possibleActions: empty `[]` (960 entries at CH:674 and CH:1387; 970 entries at CH:700, CH:1413 and CH:1523).
- state keys: 960 `connected`, `connectedCode`, `on` (CH:688, CH:1401); 970 `connected`, `connectedCode`, and `on`
  on 2 of 3 entries (CH:714, CH:1427); the entry at CH:1523 has no `on`. Matches CLAUDE.md ("state.on may be absent").
- config keys: none in fixtures.
- Confidence: High (fixture, consistent with CLAUDE.md).

**Other fixture functions (not M3; listed for completeness)**: 40, 42, 45, 80, 100, 210, 235, 236, 240, 250, 260,
270, 280, 290, 310, 320, 980, 990, 1000, 1010, 1020 are sensors, meters or containers with empty `possibleActions`
and no config keys. 310 ELECTRICITYMETER has no config keys in the fixtures. Confidence: High.

## Part B: live account (read-only)

Method: one `GET /api/3/channels?include=state` through the script in the scratchpad
(`/tmp/claude-1001/-home-lsawicki-Projects-CDV-ostoja/ead819a0-15a4-488c-9b07-26229c4e0b2f/scratchpad/live-counts.sh`).
The script ran with exit 0; no failure, no URL scheme problem. Stderr was sent to `/dev/null` in the invocation so
that a curl error text (which can echo a host) could not leak; this is the only deviation from the given script.
The output contains only function ids and names, counts, action names and key names.

### B1. Live counts per function (live GET /channels, 2026-11-30)

Total live channels: 43, across 8 function ids.

| Function id | Name | Count | possibleActions (union) |
| --- | --- | --- | --- |
| 40 | THERMOMETER | 6 | none |
| 110 | CONTROLLINGTHEROLLERSHUTTER | 4 | REVEAL, SHUT, REVEAL_PARTIALLY, SHUT_PARTIALLY, STOP, COPY |
| 310 | ELECTRICITYMETER | 4 | none |
| 420 | HVAC_THERMOSTAT | 20 | TURN_ON, TURN_OFF, SWITCH_TO_PROGRAM_MODE, SWITCH_TO_MANUAL_MODE, HVAC_SET_TEMPERATURE |
| 500 | VALVEOPENCLOSE | 1 | OPEN, CLOSE |
| 960 | PUMPSWITCH | 2 | none (read-only) |
| 970 | HEATORCOLDSOURCESWITCH | 3 | none (read-only) |
| 1000 | FLOOD_SENSOR | 3 | none |

Confidence: High (single live GET; counts are exact for that call).

### B2. Key names per live function (live GET /channels, 2026-11-30)

- 420 HVAC_THERMOSTAT state keys (union): `batteryCoverOpen`, `calibrationError`, `clockError`, `connected`,
  `connectedCode`, `cooling`, `countdownTimer`, `extendedState`, `forcedOffBySensor`, `heating`, `humidityMain`,
  `manual`, `mode`, `partially`, `temperatureCool`, `temperatureHeat`, `temperatureMain`, `thermometerError`,
  `weeklyScheduleTemporalOverride`.
- 420 config keys (union): `alexa`, `altWeeklySchedule`, `antiFreezeAndOverheatProtectionEnabled`,
  `auxMinMaxSetpointEnabled`, `auxThermometerChannelId`, `auxThermometerType`, `availableAlgorithms`,
  `binarySensorChannelId`, `coolingModeAvailable`, `defaultTemperatureConstraintName`, `googleHome`,
  `heatOrColdSourceSwitchAvailable`, `heatOrColdSourceSwitchChannelId`, `heatingModeAvailable`,
  `hiddenConfigFields`, `identifySubdeviceAvailable`, `isBatteryAvailable`, `localUILock`,
  `localUILockingCapabilities`, `mainThermometerChannelId`, `masterThermostatAvailable`,
  `masterThermostatChannelId`, `maxAllowedTemperatureSetpointFromLocalUI`,
  `minAllowedTemperatureSetpointFromLocalUI`, `minOffTimeS`, `minOnTimeS`, `outputValueOnError`,
  `pumpSwitchAvailable`, `pumpSwitchChannelId`, `readOnlyConfigFields`, `readOnlyTemperatureConfigFields`,
  `restartSubdeviceAvailable`, `subfunction`, `temperatureConstraints`,
  `temperatureSetpointChangeSwitchesToManualMode`, `temperatures`, `usedAlgorithm`, `weeklySchedule`.
- 110 CONTROLLINGTHEROLLERSHUTTER state keys: `calibrationError`, `calibrationLost`, `connected`,
  `connectedCode`, `extendedState`, `isCalibrating`, `motorProblem`, `notCalibrated`, `shut`.
  Config keys: `alexa`, `autoCalibrationAvailable`, `bottomPosition`, `buttonsUpsideDown`, `closingTimeS`,
  `googleHome`, `identifySubdeviceAvailable`, `isBatteryAvailable`, `motorUpsideDown`,
  `openingSensorChannelId`, `openingTimeS`, `recalibrateAvailable`, `restartSubdeviceAvailable`,
  `timeSettingAvailable`.
- 500 VALVEOPENCLOSE state keys: `closed`, `connected`, `connectedCode`, `extendedState`, `flooding`,
  `manuallyClosed`, `motorProblem`. Config keys: `closeValveOnFloodType`, `floodSensorChannelIds`,
  `identifySubdeviceAvailable`, `isBatteryAvailable`, `motorAlarmSupported`, `restartSubdeviceAvailable`.
- 960 PUMPSWITCH: state `connected`, `connectedCode`, `extendedState`, `on`. 970 HEATORCOLDSOURCESWITCH: state
  `connected`, `connectedCode`, `extendedState`, `on`.
- Config key names of the other live functions (310, 40, 1000) are sensor/meter settings and not M3; listed in the
  raw output only, not repeated here.

Confidence: High for key names (union over one call). Key names are the union over all entries of the function,
so a single entry may carry a subset.

### B3. M3 coverage of the live account (live GET /channels, 2026-11-30)

Present in the live account:
- HVAC_THERMOSTAT (420), 20 channels. Actions as listed in B1. This is the only M3-scope function present.
- VALVEOPENCLOSE (500), 1 channel, actions OPEN and CLOSE. No percentage valve in the account.
- HEATORCOLDSOURCESWITCH (970) and PUMPSWITCH (960): present, read-only; M3 scope only as "read-only cases".

Absent from the live account (no channel of these functions):
- dimmer, RGB, dimmer-and-RGB, CCT (no lighting functions of any kind)
- gate, gateway, garage door, door lock, roller garage door, gate-opener variants
- roof window, facade blind, terrace awning, curtain, vertical blind, projector screen
- staircase timer
- HVAC variants other than HVAC_THERMOSTAT (heat/cool, domestic hot water, differential)
- percentage valve (only VALVEOPENCLOSE is present)
- POWERSWITCH (130) and LIGHTSWITCH (140): in fixtures as hand-made entries only; not in the live account.

So every M3 function except HVAC_THERMOSTAT and VALVEOPENCLOSE must be supplied by hand-made fixtures if tests need
it. Confidence: High for presence/absence (live GET, one call). Absence is limited to the account at the time of the
call; it says nothing about other Supla accounts.

### B4. Fixtures versus live (differences that matter to fixture design)

- 420: the fixture entries carry a subset of the live state keys (fixture union: `connected`, `connectedCode`,
  `cooling`, `extendedState`, `heating`, `humidityMain`, `manual`, `mode`, `temperatureCool`, `temperatureHeat`,
  `temperatureMain`). Live adds `countdownTimer`, `weeklyScheduleTemporalOverride`, `forcedOffBySensor`, error flags
  and others. Config: fixtures have 2 keys, live has about 40 key names including `weeklySchedule`, `temperatures`,
  `usedAlgorithm`, `localUILock`.
- 110: live adds calibration and motor state keys and about 14 config keys; fixtures carry only `shut` plus
  `connected`/`connectedCode`/`extendedState`. Possible actions are identical.
- 500: live adds `flooding`, `manuallyClosed`, `motorProblem` state keys and 6 config keys; fixture has `closed` and
  `extendedState` only. Possible actions identical.
- 960/970: live `on` key union includes `on` for 970, fixtures show one entry without `on`. Consistent with
  CLAUDE.md, not a contradiction.
- Possible actions: identical between fixtures and live for 110, 420, 500, 960, 970 (no contradictions).

Confidence: High.

## Contradictions and open questions

1. None between fixtures and live on `possibleActions` for the functions present in both (110, 420, 500, 960, 970).
2. Fixture `HVAC_THERMOSTAT` state `mode` has only the value `HEAT` in fixtures; the live enum is not known from
   this gatherer (the live call returns the union of keys, not values, by design). Open: the mode enum needs the
   supla-api-spec / source gatherers.
3. Fixture `temperatureConstraints` ranges (CH:43-52) are from the recorded account; the live ranges were not read
   (values are not printed by this gatherer). Open: confirm the live ranges match before relying on them.
4. Whether a percentage valve or an HVAC `weeklySchedule` value shape exists in any account is not answered here.

## Rejected Information

| # | Information | Source | Rejection Reason | Re-include If |
| --- | --- | --- | --- | --- |
| 1 | Channel captions, channel ids, device ids, location names and the cloud host in the fixtures | CH (all) | Identifying data; not needed for function coverage and must not be recorded | Never (safety rule in CLAUDE.md) |
| 2 | Live config values (e.g. `temperatureConstraints` numbers, channel-id references such as `openingSensorChannelId`) | live GET /channels | Only key names were in scope; values would identify the account | Scope expanded to value ranges, with a sanitiser |
| 3 | Sensor and meter function details (30s-1000s functions, ELECTRICITYMETER config keys) | CH, live | Not M3 scope; M1/M2 features | Scope includes M2 meter or sensor changes |
| 4 | Sanitiser and fixture recording process | CH metadata, `_handmade` markers | Process detail, not control-breadth evidence | Scope includes fixture re-recording |
