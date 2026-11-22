# Cloud state findings: function ids, state getters, connected (category cloud-state)

Source root: `/home/lsawicki/Projects/CDV/supla/supla-cloud` (paths below are relative to it, `file:line`).
Research question coverage: RQ1 (read-only sensors), RQ2 (state side of meters, see companion file).
Evidence only; no design choices. No live requests; no channel/device ids, captions, host or token recorded.

## 1. Function registry

- `src/Enums/ChannelFunction.php:124-200` holds the integer ids as `const NAME = id`. 75 constants in total
  (including `UNSUPPORTED = -1`, `NONE = 0`, `SCENE`, `SCHEDULE`, `NOTIFICATION`).
- `getName()` returns the constant key (`src/Enums/ChannelFunction.php:207-210`). `getCaption()` reads the English
  caption table at `src/Enums/ChannelFunction.php:451-530`.
- Deprecated name aliases accepted on input: `GASMETER`→`IC_GASMETER`, `WATERMETER`→`IC_WATERMETER`,
  `HEATMETER`→`IC_HEATMETER`, `HVAC_THERMOSTAT_AUTO`→`HVAC_THERMOSTAT_HEAT_COOL`
  (`src/Enums/ChannelFunction.php:192-197`, lookup at `:660-676`).
- `possibleVisualStates()` (`src/Enums/ChannelFunction.php:559-636`) gives the ordered visual states per function.
- `isOutput()` is true when the function key exists in `actions()` (`src/Enums/ChannelFunction.php:640-643`,
  `:645-650`). `actions()` starts at `:254`. Note: a key with an empty action list still counts as output
  (`VALVEPERCENTAGE`, `src/Enums/ChannelFunction.php:423-425`).
- Confidence: High (direct reading).

### 1.1 OpenAPI enum is incomplete (cross-check)

- `config/supla-api-docs.yaml:1999-2032` (`ChannelFunctionEnumNames`) lists **30** names. The code has **75**
  constants. 45 constants are absent from the OpenAPI enum, among them: `ELECTRICITYMETER`, `IC_ELECTRICITYMETER`,
  `IC_GASMETER`, `IC_WATERMETER`, `IC_HEATMETER`, `MOTION_SENSOR`, `FLOOD_SENSOR`, `BINARY_SENSOR`,
  `ALARM_ARMAMENT_SENSOR`, `HOTELCARDSENSOR`, `CONTAINER`, `SEPTIC_TANK`, `WATER_TANK`, `CONTAINER_LEVEL_SENSOR`,
  `VALVEOPENCLOSE`, `VALVEPERCENTAGE`, `GENERAL_PURPOSE_METER`, `GENERAL_PURPOSE_MEASUREMENT`,
  `OPENINGSENSOR_ROOFWINDOW`, `ACTION_TRIGGER`.
- Names present in the OpenAPI enum: `CONTROLLINGTHEDOORLOCK`, `CONTROLLINGTHEGARAGEDOOR`, `CONTROLLINGTHEGATE`,
  `CONTROLLINGTHEGATEWAYLOCK`, `CONTROLLINGTHEROLLERSHUTTER`, `DEPTHSENSOR`, `DIMMER`, `DIMMERANDRGBLIGHTING`,
  `DISTANCESENSOR`, `HUMIDITY`, `HUMIDITYANDTEMPERATURE`, `LIGHTSWITCH`, `MAILSENSOR`, `NOLIQUIDSENSOR`, `NONE`,
  `OPENINGSENSOR_DOOR`, `OPENINGSENSOR_GARAGEDOOR`, `OPENINGSENSOR_GATE`, `OPENINGSENSOR_GATEWAY`,
  `OPENINGSENSOR_ROLLERSHUTTER`, `OPENINGSENSOR_WINDOW`, `POWERSWITCH`, `PRESSURESENSOR`, `RAINSENSOR`,
  `RGBLIGHTING`, `STAIRCASETIMER`, `THERMOMETER`, `WEATHER_STATION`, `WEIGHTSENSOR`, `WINDSENSOR`.
- Also: `config/supla-api-docs.yaml` has no path entry for `/channels/states` (grep returned no match).
- Confidence: High that the enum block is incomplete. Medium on the reason (not verified whether the YAML is
  generated or hand-kept).

## 2. Function ids of the M2 sensor functions

| Function (name) | id | Caption (code) | Possible visual states | Output? (in `actions()`) | State getter(s) |
| --- | --- | --- | --- | --- | --- |
| `THERMOMETER` | 40 | Thermometer | default | no | `TemperatureChannelStateGetter` |
| `HUMIDITY` | 42 | Humidity sensor | default | no | `HumidityChannelStateGetter` |
| `HUMIDITYANDTEMPERATURE` | 45 | Temperature and humidity sensor | humidity, temperature | no | Temperature + Humidity getters |
| `OPENINGSENSOR_GATEWAY` | 50 | Gateway opening sensor | opened, closed | no | `HiLowChannelStateGetter` |
| `OPENINGSENSOR_GATE` | 60 | Gate opening sensor | opened, closed | no | `HiLowChannelStateGetter` |
| `OPENINGSENSOR_GARAGEDOOR` | 70 | Garage door opening sensor | opened, closed | no | `HiLowChannelStateGetter` |
| `NOLIQUIDSENSOR` | 80 | No liquid sensor | empty, full | no | `HiLowChannelStateGetter` |
| `OPENINGSENSOR_DOOR` | 100 | Door opening sensor | opened, closed | no | `HiLowChannelStateGetter` |
| `OPENINGSENSOR_ROLLERSHUTTER` | 120 | Roller shutter opening sensor | revealed, shut | no | `HiLowChannelStateGetter` |
| `OPENINGSENSOR_ROOFWINDOW` | 125 | Roof window opening sensor | revealed, shut | no | `HiLowChannelStateGetter` |
| `OPENINGSENSOR_WINDOW` | 230 | Window opening sensor | opened, closed | no | `HiLowChannelStateGetter` |
| `HOTELCARDSENSOR` | 235 | Hotel card sensor | empty, full | no | `HiLowChannelStateGetter` |
| `ALARM_ARMAMENT_SENSOR` | 236 | Alarm armament sensor | empty, full | no | `HiLowChannelStateGetter` |
| `MAILSENSOR` | 240 | Mail sensor | empty, full | no | `HiLowChannelStateGetter` |
| `DISTANCESENSOR` | 220 | Distance sensor | default | no | `DistanceChannelStateGetter` |
| `DEPTHSENSOR` | 210 | Depth sensor | default | no | `DistanceChannelStateGetter` |
| `WINDSENSOR` | 250 | Wind sensor | default | no | `DoubleChannelStateGetter` |
| `PRESSURESENSOR` | 260 | Pressure sensor | default | no | `DoubleChannelStateGetter` |
| `RAINSENSOR` | 270 | Rain sensor | empty, full | no | `RainChannelStateGetter` (extends Double) |
| `WEIGHTSENSOR` | 280 | Weight sensor | default | no | `DoubleChannelStateGetter` |
| `WEATHER_STATION` | 290 | Weather Station | default | no | none (only `connected`) |
| `CONTAINER` | 980 | Container | empty, half, full | no | `TankChannelStateGetter` |
| `SEPTIC_TANK` | 981 | Septic tank | empty, half, full | no | `TankChannelStateGetter` |
| `WATER_TANK` | 982 | Water tank | empty, half, full | no | `TankChannelStateGetter` |
| `CONTAINER_LEVEL_SENSOR` | 990 | Container level sensor | low, hi | no | `HiLowChannelStateGetter` |
| `FLOOD_SENSOR` | 1000 | Flood sensor | low, hi | no | `HiLowChannelStateGetter` |
| `MOTION_SENSOR` | 1010 | Motion sensor | low, hi | no | `HiLowChannelStateGetter` |
| `BINARY_SENSOR` | 1020 | Binary sensor | low, hi | no | `HiLowChannelStateGetter` |
| `VALVEOPENCLOSE` | 500 | (valve) | opened, closed | **yes** (OPEN, CLOSE) | `ValveChannelStateGetter` |
| `VALVEPERCENTAGE` | 510 | (valve) | opened, closed | yes, key present with **empty** action list | `ValveChannelStateGetter` |

Sources: ids `src/Enums/ChannelFunction.php:124-200`; captions `:451-530`; visual states `:559-636`;
actions `:254-449` (`VALVEOPENCLOSE` `:419-422`, `VALVEPERCENTAGE` `:423-425`).
Captions for valves: both valve functions are captioned "Valve" (`src/Enums/ChannelFunction.php:507-508`).

Confidence: High for ids, visual states and output flags. Medium for the getter column (see section 4 on getter
ordering).

Read-only check: none of the sensor functions above is a key in `actions()`. Valves are controllable
(`VALVEOPENCLOSE` has OPEN and CLOSE). The research brief lists "valve" among read-only sensors; this is a
mismatch to carry into design. Confidence: High.

Smoke, CO and gas-alarm functions: no constant, caption or getter for smoke, carbon monoxide or gas alarm exists in
the cloud (`grep -rIl "SMOKE\|CARBON_MONOXIDE\|GAS_SENSOR" src config` returned nothing). The closest entry is
`ALARM_ARMAMENT_SENSOR` (236). Core protocol has the same absence (`supla-core/supla-common/proto.h`, grep for
SMOKE/CO_SENSOR/GASSENSOR/CARBON returned nothing). Confidence: High for "no evidence in cloud or core proto".

## 3. State fields per function (`/channels?include=state`, `/channels/{id}?include=state`)

State is produced by `ChannelStateGetter::getState()` (`src/Model/ChannelStateGetter/ChannelStateGetter.php:63-79`):
it merges the output of every getter whose `supportedFunctions()` contains the channel's function. Serialisation
adds `state` only when the `state` group is requested (`src/Serialization/IODeviceChannelSerializer.php:62-69`).

| Function group | `state` keys (type) | Null handling in cloud | Source file:line |
| --- | --- | --- | --- |
| `THERMOMETER`, `HUMIDITYANDTEMPERATURE` (temperature) | `temperature` (number, raw float from server) | no `-1`→null mapping; absent key if server value not numeric | `TemperatureChannelStateGetter.php:12-30` |
| `HUMIDITY`, `HUMIDITYANDTEMPERATURE` (humidity) | `humidity` (number, raw float) | no `-1`→null mapping; absent key if not numeric | `HumidityChannelStateGetter.php:12-24` |
| `WINDSENSOR`, `PRESSURESENSOR`, `WEIGHTSENSOR` | `value` (number) | `-1` → `null` | `DoubleChannelStateGetter.php:19-26` |
| `RAINSENSOR` | `value` (number) | as Double, then value × 1000 when set | `RainChannelStateGetter.php:8-14` |
| `DISTANCESENSOR` / `DEPTHSENSOR` | `distance` / `depth` (number) | `-1` → `null` | `DistanceChannelStateGetter.php:19-30` |
| Binary/open/hi-lo sensors (list in section 2) | `hi` (boolean) | none; `hi` is `value == '1'`, so an unknown raw value yields `false` | `HiLowChannelStateGetter.php:19-22` |
| `CONTAINER`, `SEPTIC_TANK`, `WATER_TANK` | `fillLevel` (int or null), `warningLevel`, `alarmLevel`, `invalidSensorState`, `soundAlarmOn` (booleans) | `fillLevel` = raw − 1 when raw > 0, else `null`; raw read from `GET-CONTAINER-VALUE` (`VALUE:%d,%d`) | `TankChannelStateGetter.php:12-30` |
| `VALVEOPENCLOSE` | `closed` (boolean), `manuallyClosed`, `flooding`, `motorProblem` (booleans) | `closed` cast to bool | `ValveChannelStateGetter.php:12-31` |
| `VALVEPERCENTAGE` | `closed` (int, raw, not boolean), same three flags | none | `ValveChannelStateGetter.php:26` |
| every function | `connected` (boolean), `connectedCode` (string) | from supla-server connection status | `ConnectedChannelStateGetter.php:14-23` |
| every function | `extendedState` (object) only when channel flag `HAS_EXTENDED_CHANNEL_STATE` (`0x00010000`) is set | returns stored last-known state JSON | `ExtendedChannelStateGetter.php:12-18`, `src/Enums/ChannelFlags.php:65` |

Connected handling:
- `IODeviceChannelSerializer.php:65` sets top-level `connected` (default `false` when missing from state).
- `ChannelStateGetter.php:70-72` breaks the getter loop as soon as merged state has `connected` false.
- `ChannelStateGetter.php:75-78`: when the supla-server is down, the whole state becomes `{connected: false}`.
- Confidence: High.

Getter order: `services.yaml:30-33` and `:141-146` register all getters with `!tagged supla.channel_state_getter`.
`getDefaultPriority()` exists only on `ConnectedChannelStateGetter.php` and no code reads it in this repo. So the
order in which the `connected` getter runs (and therefore whether the early `break` happens before other supla-server
calls) is not determined by any explicit priority in this repo. Confidence: Medium.

Undocumented-in-code functions (only `connected`, plus `extendedState` when flagged):
`WEATHER_STATION`, `HVAC_DRYER`, `HVAC_FAN`, and the non-state functions (`DIMMER_CCT`, `CURTAIN`, etc.) are not in
any getter's `supportedFunctions()` (cross-check by grepping constants against all `supportedFunctions()` bodies).
`WEATHER_STATION` is one of the M2 sensors in the brief; no state keys exist for it in this repo.
Confidence: High (grep cross-check), but exact keys for a weather station are not in this repo.

## 4. OpenAPI state schemas (cross-check)

- `config/supla-api-docs.yaml:1570-1589` `ChannelState` is a `oneOf` of 15 schemas. It does **not** include
  Container/tank, Valve, Relay, HVAC or general-purpose state schemas.
  Those are documented only as `@OA` annotations in the source, e.g. `src/Model/ChannelStateGetter/TankChannelStateGetter.php`
  has no annotation at all; `ValveChannelStateGetter.php:11`, `HiLowChannelStateGetter.php:10` do.
- Schema-level comparisons (YAML line numbers):
  - `DepthState` 1640, `DistanceState` 1650 (`required: connected`), `DoubleState` 1660 (`value` only; description
    lists GPM and weight/wind/pressure/rain).
  - `HumidityState` 1701 (`humidity` documented as 0-100, includes configured delta adjustment).
  - `ImpulseCounterState` 1713-1722: lists `totalCost, pricePerUnit, counter, calculatedValue, currency, unit`.
    **Does not list `impulsesPerUnit`**, which the code returns (section 5). Discrepancy, High confidence.
  - `ElectricityMeterState` 1668-1700 and `ElectricityMeterStatePhase`: consistent with the code in section 5,
    apart from documentation of phase count (see section 5).
  - `HiState` 1734 (`hi` boolean). `OnState` 1724. `PartialOpenState` 1744 (`hi`, `partial_hi`).
- `ChannelStateConnected` annotation (`ConnectedChannelStateGetter.php:9-12`) documents `connectedCode`; the YAML
  does not show it. Confidence: High.

## 5. Scopes and roles for channel state

- Token scopes are stored with implicit read scopes added at write time: `src/Entity/Main/OAuth/AccessToken.php:152`
  calls `addImplicitScopes()`. `src/Auth/OAuthScope.php:72-82` adds `X_r` when `X_rw` is present. So a `channels_rw`
  token also carries `channels_r`. Confidence: High.
- Each request role is `'ROLE_' . strtoupper(scope)` for every stored token scope
  (`src/Auth/SuplaOAuth2Authenticator.php:87-90`).
- Routes that serve channel state:
  - `GET /channels` (`channels_list`) requires `ROLE_CHANNELS_R`, `src/Controller/Api/ChannelController.php:156-157`.
  - `GET /channels/states` requires `ROLE_CHANNELS_R`, `:225-226`. Returns `states` (per channel: `id`,
    `iodeviceId`, `state`, `checksum`) and `devices` (per device: `id`, `connected`, `checksum`),
    `:221-258`. Not documented in `supla-api-docs.yaml`.
  - `GET /channels/{channel}` requires `ROLE_CHANNELS_R` and `accessIdContains`, `:270-271`.
- Therefore `channels_r` is sufficient for every state read in this file. `channels_ea` is needed only for the
  `PATCH` action endpoints (`:529` requires `ROLE_CHANNELS_EA`). Confidence: High.
- `include` handling: `src/Controller/Api/RestController.php:45-58` splits a comma-separated `include` value, and
  any value outside the allowed groups yields HTTP 400 with the list of supported includes. `state` and `connected`
  are in the channel allow-list (`src/Controller/Api/ChannelController.php:120-122`, `getDefaultAllowedSerializationGroups`).
- Confidence: High.

## Rejected Information

| Information | Source | Why rejected | Re-include if |
| --- | --- | --- | --- |
| Logic of the Supla server (supla-server, C++ side) that fills `VALUE:` strings, applies `invertedLogic`, humidity/temperature adjustments, and battery fields | not in this repo (`supla-cloud` only consumes it) | Outside cloud-state scope; would need `supla-server` category | Scope adds a server-behaviour question (e.g. "does inversion happen before the cloud") |
| Charting, rendering and UI captions in the apps | `supla-android`, `supla-ios` | Belongs to app categories | Scope adds per-app rendering questions |
| Scene, schedule and channel-group state getters | `SceneStateGetter.php`, `ScheduleStateGetter.php`, `ChannelStateGetter.php:80-85` | M4 scope | M4 (scenes/groups) enters scope |
| Relay, gate, roller shutter, dimmer/RGB, thermostat and HVAC state keys | `RelayChannelStateGetter.php`, `RollerShutterChannelStateGetter.php`, `HvacChannelStateGetter.php:37-71`, `ColorAndBrightnessChannelStateGetter.php` | Control/thermostat functions are M3 or out of M2 scope | Control (M3) or thermostat scope enters |
| `ChannelFunction` `possibleActions` of the gate/roller/thermostat functions | `src/Enums/ChannelFunction.php:254-449` | Control functions (M3) | M3 scope |
| Icon fields (`maxAlternativeIconIndex`, `altIcon`) | `src/Enums/ChannelFunction.php:531-557` | Covered by cloud-history-icons | Icon category is merged with this one |
| Deprecated function-name aliases for the 3 meter types | `src/Enums/ChannelFunction.php:192-197` | Relevant to input parsing only, not to state; kept here as noted | Scope adds API input compatibility |
| `checksum` semantics for channel and device | `src/Entity/Main/IODeviceChannel.php:531-533` | Stored column; its update rule is not visible in this repo; not needed for state fields | Scope adds polling/change-detection design |
| Older API versions (`/channels/{id}` for v2.1/2.2 returning flat `param1..4` and `enabled`) | `src/Controller/Api/ChannelController.php:274-288`, `src/Serialization/IODeviceChannelSerializer.php:79-88` | Ostoja uses API v3; flat fields not relevant | Client must support API < 2.4 |
