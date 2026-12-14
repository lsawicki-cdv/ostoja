# Findings: cloud-rest (supla-cloud checkout, local only)

Category: `cloud-rest` · Sub-questions: Q1 (heating/cooling now), Q2 (target step, rounding, wire unit)
Checkout: `/home/lsawicki/Projects/CDV/supla/supla-cloud` (read-only, commit 099f50f7). Paths below are relative to its `src/` unless stated.
No live request was made. No code copied; quotes are field names only.

## Q1: REST field for "heating now" / "cooling now" (functions 420 and 422)

### Finding 1.1: REST `state` carries boolean `heating` and `cooling` for both 420 and 422 (High)
- `Model/ChannelStateGetter/HvacChannelStateGetter.php:14-33`: OpenAPI schema `ChannelStateHvac` documents `heating` (boolean, line 17) and `cooling` (boolean, line 18).
- `HvacChannelStateGetter.php:47-48`: `'heating' => HvacIpcValueFlags::HEATING()->isOn($flags)` and the same for `COOLING`. Both are plain booleans in the returned state array.
- `HvacChannelStateGetter.php:74-81`: `supportedFunctions()` lists `HVAC_THERMOSTAT_HEAT_COOL` (422, line 76) and `HVAC_THERMOSTAT` (420, line 77), among others. So both functions get the same two keys.
- `Enums/ChannelFunction.php:163-164`: 420 = `HVAC_THERMOSTAT`, 422 = `HVAC_THERMOSTAT_HEAT_COOL`.
- Key names are exact: `state.heating`, `state.cooling`.

### Finding 1.2: The booleans come from the device's flags word, not from the mode (High for source, Medium for mode independence)
- `HvacChannelStateGetter.php:37-45`: the state is read with `getRawValue('HVAC', $channel)`, a live call to the Supla server. The value has the form `VALUE:%isOn,%mode,%setpointTemperatureHeat,%setpointTemperatureCool,%flags,%tempMain,%humidityMain` (comment, line 38). Seven fields are required; anything else throws (lines 42-44).
- `Enums/HvacIpcValueFlags.php:39-40`: `HEATING = 1 << 2` (bit 2, value 4), `COOLING = 1 << 3` (bit 3, value 8). The class comment cites supla-cloud issue 752 (line 21).
- `Enums/ChannelBits.php:23-29`: `isOn()` is a bitwise AND of the flags with the constant.
- Mode independence: `HvacChannelStateGetter.php:47-48` reads the flags only. The mode (`mode`, line 58) is separate. `tests/Integration/Model/HvacIntegrationTest.php:715` (`VALUE:0,1,2,3,7,0,0`, mode id 1 = OFF, flags 7) expects `heating: true`. The test fixture thus shows heating true while the mode is OFF, so the cloud does not derive heating from the mode. This is test data, so confidence is medium.
- Shape of the `heating` value: the flag is a bit the device sets. Whether it means "the relay is on now" is a device-side question (core-proto category), not answered here.

### Finding 1.3: Behaviour while offline or on error (High)
- `Model/ChannelStateGetter/ChannelStateGetter.php:63-79`: `getState()` merges the stateGetters' results. On a `SuplaServerIsDownException` (lines 75-78) it returns `{connected: false}`. Lines 70-72 stop merging when `connected` is false.
- So an offline thermostat returns no `heating` or `cooling` key at all, only `connected: false`. Clients must treat the absence as "unknown", not "false".
- `SuplaServer.php:254-261` (`getRawValue`): if the server reply does not start with `VALUE:`, it returns `false`. `rtrim(false)` then gives a one-element `explode`, which fails the count check at `HvacChannelStateGetter.php:42-44` and throws. So a bad reply also yields `connected: false`.

### Finding 1.4: Freshness (High)
- No caching exists in the state path. `ChannelStateGetter::getState()` calls the live server on every request (`HvacChannelStateGetter.php:39`, `SuplaServer.php:256`). The value is as fresh as the latest server reply at request time. Push updates (SRPC) are outside this category.

### Finding 1.5: Related keys in the same state (High)
- `HvacChannelStateGetter.php:49`: `partially` = `isOn - 2` when `isOn >= 3`, else 0. Not in the OpenAPI schema (lines 15-31). The web UI uses it as a percentage (see 1.7).
- `HvacChannelStateGetter.php:50`: `manual` = not `WEEKLY_SCHEDULE` flag.
- `HvacChannelStateGetter.php:59-64`: `temperatureHeat` and `temperatureCool` are `null` unless the matching `TEMPERATURE_*_SET` flag (bits 0 and 1, `HvacIpcValueFlags.php:37-38`) is set. Otherwise they are the setpoint divided by 100 (see Q2).
- `HvacChannelStateGetter.php:65-67`: `temperatureMain` is `null` when the raw value is `<= -27300` (sensor absent).
- `HvacChannelStateGetter.php:68-70`: `humidityMain` is `null` when the raw value is `<= -1`.

### Finding 1.6: Per-function visual states (Medium)
- `Enums/ChannelFunction.php:609`: `HVAC_THERMOSTAT` (420) maps to visual states `['heating', 'cooling']`. `HVAC_THERMOSTAT_HEAT_COOL` (422, line 610) maps to `['default']`. This is in `possibleVisualStates()`, which starts around line 559. So the cloud already models "heating" and "cooling" as visual states for 420 only, not for 422.

### Finding 1.7: How the cloud's own web UI reads these keys (High)
- `frontend/src/channels/channel-state-table-hvac.vue:6-7`: `state.heating` selects an up-arrow with class `heating`, else `state.cooling` selects a down-arrow.
- Lines 36-41: `state.partially` is shown as "Heating: N%" and as a progress bar whose colour depends on `state.heating`.
- The UI applies the same logic to both functions.

## Q2: target step, rounding and wire unit

### Finding 2.1: The config advertises no step or resolution (High)
- `Model/UserConfigTranslator/HvacThermostatConfigTranslator.php`: `getConfig` (around lines 120-185) returns the config. The keys are listed in the OpenAPI annotations at lines 25-66, including `temperatureConstraints` (line 58) with `roomMin`, `roomMax`, `auxMin`, `auxMax`, `histeresisMin/Max`, `autoOffsetMin/Max` (lines 59-66). None is a step or a precision.
- A grep for `step`, `precision` and `resolution` (case-insensitive) in `src/` gave no hit in this translator or in the executors, other than `NumberUtils::maximumDecimalPrecision` (see 2.4).
- `HvacThermostatConfigTranslator.php:153-154`: `temperatureConstraints` = the stored constraints, each run through `adjustTemperature` (line 452) which divides by 100 and rounds to 2 decimals. So the advertised limits are degrees with at most two decimals.
- `HvacThermostatConfigTranslator.php:164`: `defaultTemperatureConstraintName` = `aux` when `temperatureControlType` is `AUX_HEATER_COOLER_TEMPERATURE`, else `room` (lines 455-457).
- `HvacThermostatConfigTranslator.php:161-162`: `heatingModeAvailable` and `coolingModeAvailable`, computed by `isHeatingModeAvailable` / `isCoolingModeAvailable` (around lines 611-633).

### Finding 2.2: What the cloud accepts for HVAC_SET_TEMPERATURE (420, and also 422 at executor level) (High)
- `Model/ChannelActionExecutor/HvacSetTemperatureActionExecutor.php:21-29`: supported functions include `HVAC_THERMOSTAT` (420, line 23) and `HVAC_THERMOSTAT_HEAT_COOL` (422, line 26).
- Lines 36-37: exactly one parameter, `temperature`, is required.
- Lines 38-39 and 43-45: the default bounds are -1000 and 1000. If the subject has config, the bounds come from `{defaultTemperatureConstraintName}Min/Max` (`room` or `aux`), default -1000 and 1000 again.
- Lines 47-49: `Assert::that(...)->numeric()->between($min, $max)` on the value as sent, before rounding. No step check exists.
- Line 50: `round($value * 100)` is returned. PHP `round` rounds half away from zero on the float product. So finer input is silently rounded to hundredths. Input is never refused for precision.
- Lines 53-55: on output, `NumberUtils::maximumDecimalPrecision($v / 100)` (`Utils/NumberUtils.php:24-26`, `number_format` to 2 decimals). The API therefore reports 2 decimals.
- Refusal: out-of-range or non-numeric values fail the `Assert` (HTTP 400 per the test, see 2.6). Finer than 0.01 is not refused.
- Edge: the bound check uses the unrounded input, so an input just above the bound can pass the check and round to the bound value. Not tested in the repository (not verified).

### Finding 2.3: What the cloud accepts for HVAC_SET_TEMPERATURES (422 only) (High)
- `Model/ChannelActionExecutor/HvacSetTemperaturesActionExecutor.php:22-26`: supported function is `HVAC_THERMOSTAT_HEAT_COOL` only.
- Line 33: allowed keys are `temperatureHeat` and `temperatureCool`. Line 34: at least one is required.
- Lines 51-58: the bounds are `roomMin` (line 55) and `roomMax` (line 56), **always the room constraint**, even when the thermostat's default is `aux`. Compare 2.2, which uses `defaultTemperatureConstraintName`. `autoOffsetMin` (line 57, default 0) is the offset.
- Lines 59-64: each present setpoint is checked with `between(min, max)`.
- Lines 65-71: if both are present, `heat <= cool - autoOffsetMin` must hold. Only `autoOffsetMin` is used here, not `autoOffsetMax`.
- Lines 36-38: `round($temp * 100)` per setpoint. No step check.
- Lines 41-45: output is `maximumDecimalPrecision($temp / 100)` per setpoint.

### Finding 2.4: Wire unit and command format (High)
- `Entity/Main/IODeviceChannel.php:504-508`: `buildServerActionCommand` produces `"$command:" + implode(',', [userId, deviceId, channelId, ...params])`.
- `HvacSetTemperatureActionExecutor.php:58`: `ACTION-HVAC-SET-TEMPERATURE` with one parameter, the value in hundredths of a degree (an integer after `round`).
- `HvacSetTemperaturesActionExecutor.php:76`: `ACTION-HVAC-SET-TEMPERATURES` with `[heat, cool, flag]`, heat and cool in hundredths (0 when absent), flag from lines 80-93.
- Flag bits: `TEMPERATURE_HEAT_SET` = 1 (`HvacIpcValueFlags.php:37`, used at line 86), `TEMPERATURE_COOL_SET` = 2 (line 38, used at line 90).
- Test examples: `tests/Integration/Model/HvacIntegrationTest.php:621` maps `temperature: 22.5` to `ACTION-HVAC-SET-TEMPERATURE:1,1,3,2250` (so 22.5 °C is 2250). Line 624 maps `temperatureHeat` 22.5 to `...,2250,0,1`. Line 625 maps `temperatureCool` 21.5 to `...,0,2150,2`. Line 626 maps both to `...,2250,2350,3`.
- So the wire unit toward the server is 1/100 °C as an integer. Whether the device itself uses a coarser step is outside this checkout (core-proto category).

### Finding 2.5: Input precision that the cloud rounds, and how the value comes back (High)
- Input 22.004 passes the bound check and is stored as 2200 (round of 2200.4). Input 22.005 is stored as 2201 or 2200, depending on the float product (PHP `round` half-away on the binary product; not verified for this exact value).
- Reads: `HvacChannelStateGetter.php:60` and `:63` divide the stored setpoint by 100 and then `maximumDecimalPrecision` to 2 decimals. So reads are 2 decimals, the same as writes.
- No test in the checkout covers a sub-0.01 or 0.05 input.

### Finding 2.6: Refusal and error shape (Medium)
- `Assert` / `Assertion` failures are raised in the executors (2.2, 2.3). `tests/Integration/Model/HvacIntegrationTest.php` `testExecutingInvalidActionOnHvac` (around line 647) asserts HTTP 400 for every row in `hvacInvalidActionsProvider` (from line 655).
- That provider includes `[3, HVAC_SET_TEMPERATURE, temperature 0.5]` (line 658). The test does not say why it is invalid. It is probably below that channel's room minimum, but this is not verified. No row in the test refuses a value because of its precision.
- The error message text and code are produced by the framework's API exception handling. Not traced further (low importance for the question).

### Finding 2.7: Official-looking web UI step (High)
- `frontend/src/channels/action/hvac-setpoints-setter.vue:11-13` and `:28-30`: `NumberInput` with `:precision="1"` and `:min`/`:max` from `roomMin`/`roomMax` and the offset.
- `frontend/src/common/number-input.vue:46`: `step = 10^(-precision)`, so the step is 0.1 °C.
- `frontend/src/channels/action/channel-action-chooser.vue:76` and `:175-186`: 420 sends `temperature` (one setpoint), 422 sends `temperatureHeat`/`temperatureCool`.
- The web UI therefore offers 0.1 °C steps, while the cloud accepts and stores 0.01 °C.

### Finding 2.8: Action availability differs from the executor (High)
- `Enums/ChannelFunction.php:377-383`: `possibleActions` for 420 include `HVAC_SET_TEMPERATURE` (line 382).
- `Enums/ChannelFunction.php:384-389`: `possibleActions` for 422 include `HVAC_SET_TEMPERATURES` (line 389) and **not** `HVAC_SET_TEMPERATURE`.
- But `HvacSetTemperatureActionExecutor` also lists 422 as a supported function (line 26).
- `Model/ChannelActionExecutor/ChannelActionExecutor.php:72-83`: `getExecutor` finds the executor by action name and by the subject's function, using the executor's own `getSupportedFunctions()`. It does not check `possibleActions`.
- `Controller/Api/ChannelController.php:536`: `executeAction` calls this path directly.
- So a PATCH with `HVAC_SET_TEMPERATURE` on a 422 channel is accepted by the cloud although 422 does not advertise it. Confidence high for the code path, not tested live.

## Verification notes
- The state key names and the value rules were confirmed in three places: the OpenAPI annotations (`HvacChannelStateGetter.php:14-33`), the getter (`:46-70`), and the integration test (`HvacIntegrationTest.php:698-716`).
- The wire format was confirmed in the executors and in the test strings (`HvacIntegrationTest.php:621-626`).
- Not checked here: the C server (`supla-core`) that answers `GET-HVAC-VALUE` and executes `ACTION-HVAC-*` (core-proto category); the official apps (official-apps category); the fixtures in Ostoja (ostoja-today category).

## Open questions (cloud side)
1. Does the cloud ever clear `heating`/`cooling` while the device is off? The getter passes the flags through unchanged (`HvacChannelStateGetter.php:47-48`); the device decides. Confirm against the server code (core-proto).
2. Is `temperatureHeat`/`temperatureCool` in state present on 420 with the `TEMPERATURE_HEAT_SET` flag only, or also on 422 for both? The getter treats both the same (`:59-64`).
3. Exact API error text and code for a refused setpoint (framework layer, not traced).
4. Whether a device-side rounding happens below 0.01 (not in cloud code; core-proto).

## Rejected Information

| # | Information | Source | Rejection Reason | Re-include If |
| --- | --- | --- | --- | --- |
| 1 | `partially` (heating percent, `isOn - 2`) and the web UI progress bar | `HvacChannelStateGetter.php:49`, `frontend/src/channels/channel-state-table-hvac.vue:36-41` | Relates to a percentage output, not to "heating now" as a flag; kept in findings as context only | Design wants a percentage of heating output shown |
| 2 | Schedule (`weeklySchedule`, 672 quarters) and `programSettings` translation | `HvacThermostatConfigTranslator.php` (`adjustWeeklySchedule`, lines 490-520) | Schedules are out of scope for #25 and #26 | Schedule editing is part of the refinement |
| 3 | Sensor and humidity sentinels (-27300, -1) | `HvacChannelStateGetter.php:65-70` | Not about heating/cooling or step; already a known Ostoja behaviour (no reading) | Design of the climate card needs the sentinel rules restated |
| 4 | Minimum on/off times, `outputValueOnError`, anti-freeze settings, local UI lock | `HvacThermostatConfigTranslator.php:143-149`, `:176-179`, `:415-443` | Configuration of the device, not the target step or the heating flag | Thermostat settings screen is in scope |
| 5 | `HVAC_SET_PARAMETERS` executor (mode plus setpoints plus duration) | `Model/ChannelActionExecutor/HvacSetParametersActionExecutor.php:29-63` | Another action; the research asks about HVAC_SET_TEMPERATURE(S) only | Scope adds mode/duration control |
| 6 | Scene, group and schedule handling of HVAC setpoints (`ScheduleManager.php`, `ChannelGroupController.php`) | grep hits in `Model/Schedule/ScheduleManager.php`, `Controller/Api/ChannelGroupController.php` | Out of scope (schedules, groups) | Groups or schedules of thermostats are in scope |
| 7 | Alexa and Google Home translators mentioning HVAC | `Model/UserConfigTranslator/AlexaSettingsParamsTranslator.php`, `GoogleHomeConfigTranslator.php` | Third-party integrations, not the Ostoja app | Integrations are in scope |
| 8 | Frontend "minimum allowed from local UI" limits | `HvacThermostatConfigTranslator.php:176-179`, `:431-443` | Device-side user limits, not the cloud's accepted step | Local UI limits need to be shown in Ostoja |
| 9 | HVAC_DRYER, HVAC_FAN, DHW (426) state and actions | `Enums/ChannelFunction.php:371-400`, `HvacChannelStateGetter.php:79` | Other HVAC functions, out of scope | Other HVAC functions are added |
| 10 | Test-data mock of HVAC flags in the server mock | `src/Supla/SuplaServerMock.php:227-240` | Test double, not the production source of truth | Tests of the fake cloud need the mock rules |
