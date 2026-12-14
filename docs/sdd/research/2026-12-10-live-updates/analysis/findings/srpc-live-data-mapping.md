# SRPC live data to Ostoja ChannelState (srpc-live-data, mapping)

Companion to `srpc-live-data-protocol.md` (messages, encodings, actions; same folder). This file maps those encodings to
the app's sealed `ChannelState` kinds (ADR-0007) and lists what must stay on REST.

Ostoja sources (read-only):
- `apps/mobile/lib/domain/entities/channel_state.dart`: `SwitchState` (line ~30), `LightState` (~42), `ShutterState` (~69),
  `ThermostatState` (~94), `ClimateState` (~131), `ScalarState` (~141), `BinaryState` (~150), `ValveState` (~160),
  `TankState` (~188), `ElectricityMeterState` (~246), `ImpulseCounterState` (~283), `UnsupportedState` (~314)
- `apps/mobile/lib/domain/entities/state_kind.dart` (12 kinds), `channel_function.dart:6-130` (function ids and
  `kind` getter at :76-130; `historyKind` at :133; `supports` at :146)
- `apps/mobile/lib/entry/adapters/supla_cloud_rest_client.dart`: `_state` (~:666-735), `_temperature` (-273 = no reading),
  `_humidity` (< 0 = none), `_light`, `_thermostat`, `_shutter`, `_phases` (kW to W with `support & 0x100000`)
- `docs/adr/0007-channel-state-sealed-per-kind.md`, `docs/adr/0012-controls-offered-from-possible-actions.md`
- CLAUDE.md "Supla Cloud facts" (REST field facts)

## 1. Function to ChannelState kind, with the SRPC source

Function ids from `channel_function.dart`; encodings from the protocol findings (section 3 there). "SRPC value" is the
8-byte channel value (`TSC_SuplaChannelValue*` / value packs, 400/401). "SRPC ext" is the extended value (405).

| ChannelState (Ostoja) | Functions (Ostoja ids) | SRPC value (8 bytes) | SRPC ext value (EV type) | Ostoja field | SRPC source field | Confidence |
| --- | --- | --- | --- | --- | --- | --- |
| `SwitchState` | powerSwitch 130, lightSwitch 140, staircaseTimer 300, pumpSwitch 960, heatOrColdSourceSwitch 970 | `TRelayChannel_Value` | none | `on` | [0] `hi` > 0 | high |
| `SwitchState` | same | | | `batteryLevel` | TDSC_ChannelState.BatteryLevel (channel state pack 408, v26+) | medium (see 3) |
| `LightState` | dimmer 180, dimmerCct 185, rgbLighting 190, dimmerAndRgb 200, dimmerCctAndRgb 205 | `TRGBW_Value` | none | `on` | [5] `onOff` | medium (the REST `on` is read from `s['on']`, so `onOff` must be checked against it) |
| | | | | `brightness` | [0] brightness 0-100 | high |
| | | | | `whiteTemperature` | [7] whiteTemperature 0-100 (v25+) | high for layout; medium for when it is set |
| | | | | `hue` 0-359, `colorBrightness` 0-100 | [4] R, [3] G, [2] B (bytes), [1] colorBrightness | low: hue must be computed from RGB; REST gives it directly |
| `ShutterState` | rollerShutter 110, roofWindow 115, facadeBlind 900, terraceAwning 910, projectorScreen 920, curtain 930, verticalBlind 940, rollerGarageDoor 950 | `TDSC_RollerShutterValue` (110-950); `TDSC_FacadeBlindValue` (900, 940) | none | `shutPercent` | [0] position, 0-100 | high for 0-100; medium for the open/closed sense (REST `shut`) |
| | | | | `notCalibrated` | position == -1 (inferred from proto.h comment), flags RS_VALUE_FLAG_CALIBRATION_* | medium |
| | | | | `tiltPercent` | facade 900/940: [1] tilt | medium |
| `ThermostatState` | thermostat 420, thermostatHeatCool 422 | `THVACValue` (channel type 6100) | none | `temperature` | channel-level measured temperature is not in THVACValue; the HVAC value holds setpoints only | low: source of measured temperature not found in the HVAC value; see section 4 |
| | | | | `targetTemperature` | [2-3] SetpointTemperatureHeat int16 x 0.01 C, only when Flags bit0 (SETPOINT_HEAT_SET) | high for layout |
| | | | | `targetCool` | [4-5] SetpointTemperatureCool x 0.01 C, only when Flags bit1 | high |
| | | | | `mode` | [1] Mode: 1 OFF, 2 HEAT, 3 COOL, 4 HEAT_COOL, 0 NOT_SET; 6 FAN_ONLY and 7 DRY have no `ThermostatMode` | high for values; the 6/7 gap is a design question |
| | | | | `scheduleRunning` | Flags bit4 WEEKLY_SCHEDULE (REST: `!manual`) | medium (REST and SRPC meanings are not confirmed equal) |
| | | | | `temporaryChange` | Flags bit11 WEEKLY_SCHEDULE_TEMPORAL_OVERRIDE | high for bit; medium for equivalence with REST flag |
| | | | | `isOn` (derived) | [0] IsOn 0/1 or 2..102 % | high |
| `ClimateState` | thermometer 40, humidity 42, humidityAndTemperature 45 | double (type thermometer) or int32 x 1000 pairs (others) | none | `temperature` | 40: double, or [0-3] int32/1000; -273 = no reading | high (encoding depends on channel type) |
| | | | | `humidity` | [4-7] int32/1000; -1 = no reading; absent on thermometer types | high |
| `ScalarState` | depthSensor 210, distanceSensor 220, windSensor 250, pressureSensor 260, rainSensor 270, weightSensor 280 | 8-byte double | none | `value` (distance uses `distance`, depth uses `depth` in REST) | double | high |
| `BinaryState` | openingSensor* 50-125, gatewayLock 10 (openclosed), gate 20, garageDoor 30 (sub sensor), doorLock 90 (openclosed), mail 240, noLiquid 80, hotelCard 235, alarmArmament 236, containerLevel 990, flood 1000, motion 1010, binary 1020 | [0] `hi` (binary) or [0] `closed` (lock 10, 90) | none | `hi` | [0] | high (lock: `closed` = 1 is the inverse of REST `hi`? not verified) |
| `ValveState` | valve 500 (open/close), 510 (percentage) listed in the Ostoja enum only as 500 | `TValve_Value` | none | `closed`, `manuallyClosed`, `flooding`, `motorProblem` | [0] closed (500) / closed_percent (510); [1] bits: FLOODING 0x1, MANUALLY_CLOSED 0x2, MOTOR_PROBLEM 0x4 | high |
| `TankState` | container 980, septicTank 981, waterTank 982 | `channel_container_value.cpp` (not read) | none | `fillLevel`, `warning`, `alarm`, `invalidSensor` | not read | low |
| `ElectricityMeterState` | electricityMeter 310 | `TElectricityMeter_Value` (flags + total forward energy, value bytes [1-4]) | EV 14 `TElectricityMeter_ExtendedValue_V3` | `phases[].voltage` | `voltage[n]` x 0.01 V | high for unit; per-phase index 0-2 |
| | | | | `phases[].current` | `current[n]` x 0.001 A (x 0.01 when EM_VAR_CURRENT_OVER_65A) | high |
| | | | | `phases[].powerActive` (W) | `power_active[n]` x 0.00001 W, or kW when EM_VAR_POWER_ACTIVE_KW (0x100000) | medium: sample index not verified (`m[]`) |
| | | | | `phases[].totalForwardActiveEnergy` (kWh) | `total_forward_active_energy[n]` x 0.00001 kWh | high for unit; the REST unit is inferred from the Dart doc comment |
| | | | | `totalCost`, `pricePerUnit`, `currency` | `total_cost` x 0.01, `price_per_unit` x 0.0001, `currency[3]` | high |
| `ImpulseCounterState` | icElectricityMeter 315, icGasMeter 320, icWaterMeter 330, icHeatMeter 340 | `TDS_ImpulseCounter_Value` (counter uint64) | EV 20 `TSC_ImpulseCounter_ExtendedValue` | `counter` | value [0-7] uint64 | high |
| | | | | `calculatedValue` | ext `calculated_value` x 0.001 | high |
| | | | | `unit` | ext `custom_unit[9]` (UTF-8 bytes) | high |
| | | | | `totalCost`, `pricePerUnit`, `currency` | ext `total_cost` x 0.01, `price_per_unit` x 0.0001, `currency[3]` | high |
| `UnsupportedState` | any function not listed | raw bytes | | `batteryLevel` only | | high |

Battery: `batteryLevel` comes from `extendedState.batteryLevel` in REST (CLAUDE.md). In SRPC it is
`TDSC_ChannelState.BatteryLevel` (0-100, PROTO:2693-2728) in the channel state pack (408, v26+), and it is only sent
when the channel reports state. The app's `_battery` rule (0-100 int, else null) matches. Confidence medium: the
state-pack gating was not traced in this category.

Online: the channel list and value packs carry `online` (SUPLA_CHANNEL_ONLINE_FLAG_ONLINE 1, OFFLINE 0,
ONLINE_BUT_NOT_AVAILABLE, PROTO:963-969). REST carries `state.connected` (CLAUDE.md). Confidence high on the flag values;
the mapping to REST's "connected" is an inference.

## 2. Channel list, scene and group fields (not ChannelState)

| Ostoja entity | REST source | SRPC source | Comment | Confidence |
| --- | --- | --- | --- | --- |
| `Channel` id, function, location, caption | `GET /channels?include=location,state` | `TSC_SuplaChannel_E` (ver 23+): Id, LocationID, Func, Type, Caption, ProtocolVersion, DeviceID | Covers the list; caption in the same message | high |
| `Channel` icon | `userIconId` and `GET /user-icons` (base64 PNG) | `AltIcon`, `UserIcon` ids (PROTO:1420-1444) | Image bytes are REST-only | high |
| `Channel` possibleActions | `GET /channels` `possibleActions[]` (ADR-0012) | none | No field in SRPC. Derivable from Func, Type and Flags only if the cloud's rule is known. Open | high (absence) |
| `Channel` online/connected | REST `state.connected` | `online` byte | | high |
| Scene list | `GET /scenes?include=location,state` (includes hidden and disabled) | `TSC_SuplaScene` (900) | SRPC list filters `enabled = 1 AND hidden = 0` (`client_scene_dao.cpp:66`), so a disabled or hidden scene is not in SRPC but is in REST | high (code) |
| Scene state | `state {executing, millisecondsFromStart, millisecondsToEnd}` | `TSC_SuplaSceneState` (910): MillisecondsFromStart, MillisecondsLeft, InitiatorId, InitiatorName | Field names differ; "to end" is `MillisecondsLeft` | high |
| Group list | `GET /channel-groups?include=location,state` | `TSC_SuplaChannelGroup` (380/381) | Group function from members (CLAUDE.md) | high |
| Group member states | `state` map member id to state | channel value packs (400/401) with member channel ids (`clientchannelgroupvalue.cpp`) | Matches the REST per-member map; the app still computes the aggregate | high |
| Group membership | REST in group `state` keys | `TSC_SuplaChannelGroupRelation` (390) | | high |
| Channel-to-meter relation | REST not used for this by the app | `TSC_SuplaChannelRelation` (395, v21+) with `Type` METER 3, OPENING_SENSOR 1, MASTER_THERMOSTAT 20 | The cloud's sub-value rule (`user.cpp:393-420`) combines them on the server; a client can read them | medium (client use not verified) |

## 3. Data that must stay on REST

Based on the absence of call ids (protocol findings section 2c) and on the Ostoja REST adapter.

| Data | Why it stays on REST | Source |
| --- | --- | --- |
| Measurement logs (history charts, 30 days) | No history call in the client protocol | protocol findings 2c; `measurement-logs` in CLAUDE.md |
| Schedules (list, enable and disable, PUT) | No schedule call ids; SRPC has only channel config (1200/1210/1220, v21+) | protocol findings 2c |
| Weekly schedule of a channel (`config.weeklySchedule`, PUT with 409 `configBefore`) | SRPC has channel config get and set (1200, 1220; config update 1210), but the app's optimistic concurrency and the 672-quarter format are REST-side today; not verified against the SRPC config struct | `TCS_GetChannelConfigRequest` PROTO:3085-3090; `TSCS_ChannelConfig` PROTO:3093-3101 |
| Icon images | No icon bytes in SRPC | protocol findings 2c |
| possibleActions | Not in SRPC | protocol findings 2c; ADR-0012 |
| Caption writes | SRPC has caption write calls for groups, locations and scenes (642, 645, 1045); channel caption writes are REST PUT (CLAUDE.md). No SRPC channel caption write call was found in the call table | CLAUDE.md "PUT /channels/{id} for the caption"; protocol findings 2b |
| Sign-in, PAT creation, webapp auth | Not a live data path | ADR-0015, srpc-login |
| Recorded fixtures, sanitiser, fake cloud | Test infrastructure; SRPC would need a separate fake (testing-dart category) | CLAUDE.md |

## 4. Gaps that block a full mapping

1. Thermostat measured temperature. `THVACValue` (HVAC, 420/422) holds only setpoints, flags and mode. Where the
   measured temperature for HVAC comes from in SRPC was not found in this category. Candidates: a related thermometer
   channel (channel relation `CHANNEL_RELATION_TYPE_MAIN_TERMOMETER` 4, PROTO:1541-1545), or the channel state pack. Not
   verified. This is the largest mapping gap for `ThermostatState.temperature`.
2. Hue and colour brightness for lights: SRPC gives RGB bytes, REST gives hue and colour brightness. The conversion
   is not in the server code read here (`channel_rgbw_value.cpp` returns RGB through `get_rgbw`). Check supla-cloud or
   the client libraries (srpc-live-data owns this; official-apps may show the app's own conversion).
3. HVAC mode 6 (FAN_ONLY) and 7 (DRY) have no `ThermostatMode`. Ostoja's enum has off, heat, cool, heatCool and notSet
   only; a design decision is needed (map to notSet, add a kind, or treat as unsupported).
4. `possibleActions`: no SRPC source. Either keep REST for the list of allowed actions (one call per session, ADR-0012
   allows that), or derive controls from Func and Flags (not decided by the cloud's rules, which were not read).
5. Electricity meter sample order (`m[]`, `m_count`) and the `TElectricityMeter_Value` unit comment.
6. Battery gating in the state pack (only sent when the channel reports state; not traced).
7. Scene filter: SRPC omits disabled and hidden scenes; REST includes them. The app's scene list would differ unless a
   REST scene list is kept for those.

## 5. Open design questions (for the design phase)

1. Does M5 use SRPC for channel values only, or also for channel list, scenes and groups? The mapping above is complete
   for channel values and the channel list except possibleActions, icons and the measured HVAC temperature.
2. Which of the items in section 3 keep REST, and is a second connection (REST and SRPC) acceptable for the same account?
3. Should SRPC EXECUTE_ACTION be used at all for HVAC temperature changes, given the no-op found for 233 and 234 (protocol
   findings 4c)? SET_PARAMETERS (230) is the only parsed HVAC write.
4. Which SRPC action set (the 20 ids in section 4b of the protocol findings) is the app's ChannelAction set? The app's
   `ChannelAction` and `ActionKind` (`action_kind.dart`) were not compared line by line in this category.
5. Where do hue and colour brightness come from for lights (gap 2)?
6. How does the app detect a value is "pending" (PendingTracker) when the update arrives as a value pack instead of a
   REST poll? The pack gives an `online` flag and the full 8-byte value on every change; this affects the matching rule.

## Rejected Information

| # | Information | Source | Rejection Reason | Re-include If |
| --- | --- | --- | --- | --- |
| 1 | REST `phases` power conversion rule (`_inKilowatts`) | `supla_cloud_rest_client.dart` `_phases` | Already equal to the SRPC EM_VAR_POWER_ACTIVE_KW rule; recorded in section 1, not a finding of its own | Design needs REST-side parsing details |
| 2 | Ostoja function ids not in the SRPC value list (e.g. 10 lock, 20 gate) | `channel_function.dart` | Covered in section 1 where they map; the rest are out of scope | Function list is reviewed |
| 3 | Measured HVAC temperature via thermostat relations | `PROTO:1541-1545` relation types | Only a candidate; not verified | Gap 1 is resolved |
| 4 | `TThermostat_ExtendedValue` (Heatpol, EV 30) | PROTO:2623-2631 | Ostoja does not map function 410 | Heatpol thermostat support |

## Actor Relevance

None. The research plan states the research is actor-agnostic.
