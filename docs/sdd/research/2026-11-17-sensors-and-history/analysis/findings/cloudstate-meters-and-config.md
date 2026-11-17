# Cloud state findings: meters and config fields (category cloud-state)

Source root: `/home/lsawicki/Projects/CDV/supla/supla-cloud` (`file:line`, relative to it).
Covers RQ2 (meters: state shape, config effects) and the config fields RQ1 asks for (thresholds, inverted logic,
adjustments, battery availability). Companion file: `cloudstate-functions-and-states.md` (ids, getters, connected,
scopes).
Evidence only. No live requests; no channel/device ids, captions, host or token.

## 1. Electricity meter (`ELECTRICITYMETER`, id 310)

### 1.1 Wire format and parsing

- The server command is `GET-EM-VALUE`; the raw reply is parsed by a regex of exactly **37 signed integers followed
  by an optional `[A-Z]*` currency token**: `src/Supla/SuplaServer.php:350-361` (`str_repeat('(-?\d+),', 37)`).
  Any reply that does not match yields `[]` (`:360`), so the state carries no `EM` keys.
- `ElectricityMeterChannelState` consumes the values in this order (`src/Model/ChannelStateGetter/ElectricityMeterChannelState.php:60-87`):
  1. `support` bitmask (1 value)
  2. `frequency` (1 value; raw × 0.01, 2 dp)
  3. 33 measurement values, grouped **by measure, then by phase** (11 measures × 3 phases)
  4. `totalCost` (raw × 0.01, 2 dp), `pricePerUnit` (raw × 0.0001, 4 dp), `currency` (string token)
  Confidence: High. The 3-phase count is forced by the regex arithmetic: 37 − 4 = 33 = 3 × 11. The constructor
  also asserts the count is a multiple of 11 (`:66`).
- Measure order and divisors (`:41-58`, `ElectricityMeterChannelState.php`):
  `voltage` ÷100, `current` ÷1000, `powerActive` ÷100000, `powerReactive` ÷100000, `powerApparent` ÷100000,
  `powerFactor` ÷1000, `phaseAngle` ÷10, `totalForwardActiveEnergy` ÷100000, `totalReverseActiveEnergy` ÷100000,
  `totalForwardReactiveEnergy` ÷100000, `totalReverseReactiveEnergy` ÷100000.
  (`RAW_POWER_PRECISION` and `RAW_ENERGY_PRECISION` are both 100000: `src/Utils/ElectricityMeterValueConverter.php:6-7`.)
  Energy/power **unit names** are not stated in the cloud code; open question (see section 6).
- An unsupported measure still consumes its 3 slots (`:85` increments the index outside the `if`), so the order is
  stable regardless of the support mask. Missing values read as `0` (`:80`).

### 1.2 Output shape (`/channels?include=state`)

```
state: {
  connected, support (int bitmask), totalCost, pricePerUnit, currency (string, may be ''),
  phases: [ {number:1, frequency?, voltage?, current?, powerActive?, powerReactive?, powerApparent?,
             powerFactor?, phaseAngle?, totalForwardActiveEnergy?, totalReverseActiveEnergy?,
             totalForwardReactiveEnergy?, totalReverseReactiveEnergy?}, ... 3 entries ]
}
```
- Keys for a measure appear only when its support bit is set (`isSupported`, `:89-108`). `frequency` is written into
  each phase object when `FREQUENCY` is supported (`:72-74`).
- `phases` always has exactly 3 entries from the regex (see 1.1).
- `currency` is returned as the raw token; an empty token yields `""`, not `null`. Contrast with the impulse counter
  (section 2), which maps empty to `null`.
- Support bits (`src/Enums/ElectricityMeterSupportBits.php:23-38`): FREQUENCY 0x1, VOLTAGE 0x2, CURRENT 0x4,
  POWER_ACTIVE 0x8, POWER_REACTIVE 0x10, POWER_APPARENT 0x20, POWER_FACTOR 0x40, PHASE_ANGLE 0x80,
  TOTAL_FORWARD_ACTIVE_ENERGY 0x100, TOTAL_REVERSE_ACTIVE_ENERGY 0x200, TOTAL_FORWARD_REACTIVE_ENERGY 0x400,
  TOTAL_REVERSE_REACTIVE_ENERGY 0x800, CURRENT_OVER65A 0x1000, POWER_ACTIVE_KW 0x100000, POWER_REACTIVE_KVAR 0x200000,
  POWER_APPARENT_KVA 0x400000. Power and current variants (`_KW`, `_KVAR`, `_KVA`, `CURRENT_OVER65A`) are alternative
  bits that make the same key present (`ElectricityMeterChannelState.php:91-104`).
- Config does **not** affect the state: `ElectricityMeterChannelStateGetter.php:11-13` passes the server reply through.
  So `disabledPhases` (config) does not remove phase objects from `state`. Whether the server omits disabled phases
  from the reply is not visible in this repo. Confidence on the cloud side: High.
- OpenAPI: `config/supla-api-docs.yaml:1668-1700` (`ElectricityMeterState`, `ElectricityMeterStatePhase`). Documents
  the same keys. Says unsupported measurements "will not be present in the response" (consistent with the code).
  Does not state the phase-count rule.
- Code annotation: `ElectricityMeterChannelState.php:13-36`.

### 1.3 Electricity meter config (`config` key, API ≥ 2.4)

`src/Model/UserConfigTranslator/ElectricityMeterUserConfigTranslator.php`:
- `getConfig` (`:44-69`): `pricePerUnit` (read from channel **param2** ÷ 10000, 4 dp, `:46`), `currency`
  (textParam1, `:47`), `resetCountersAvailable` (flag), `countersAvailable` (property list), `electricityMeterInitialValues`,
  `addToHistory`, `lowerVoltageThreshold`, `upperVoltageThreshold`, `disabledPhases`, `voltageLoggerEnabled`,
  `currentLoggerEnabled`, `powerActiveLoggerEnabled`, `enabledPhases` (= available − disabled), `availablePhases`
  (from flags `ELECTRICITY_METER_PHASE{1,2,3}_UNSUPPORTED`, `:163-175` helper), `usedCTType`, `availableCTTypes`,
  `usedPhaseLedType` (default `OFF`), `availablePhaseLedTypes`, `phaseLedParam1`, `phaseLedParam2` (÷100).
- `setConfig` rules (starts `:72`): `pricePerUnit` 0..1000 (stored ×10000 into param2, `:73-75`); `currency` must be
  three uppercase letters or empty (`:76-81`); `lowerVoltageThreshold` 5..240 and `upperVoltageThreshold` 10..500
  (`:99-106`); lower must be below upper (`:120-122`); at least one phase must stay enabled (`:115`).
- Supports only `ELECTRICITYMETER` (`:157-161`).
- Confidence: High.

Observation: `pricePerUnit` for the electricity meter is stored in the legacy `param2` column, while the impulse
counter stores it in user config (section 2). Confidence: High.

## 2. Impulse counters (`IC_ELECTRICITYMETER` 315, `IC_GASMETER` 320, `IC_WATERMETER` 330, `IC_HEATMETER` 340)

### 2.1 Wire format and state

- Server command `GET-IC-VALUE`. Parsing regex (`src/Supla/SuplaServer.php:329-348`): five signed integers, then
  `[A-Z]*` currency, then `(.*)` = base64 unit. Order of the five integers: `totalCost`, `pricePerUnit`,
  `impulsesPerUnit`, `counter`, `calculatedValue` (`:335`).
- Output (`:336-347`):
  - `totalCost` = raw × 0.01, 2 dp
  - `pricePerUnit` = raw × 0.0001, 4 dp
  - `impulsesPerUnit` = int (raw)
  - `counter` = int (raw, no divisor)
  - `calculatedValue` = raw × 0.001, 3 dp
  - `currency` = token, or `null` when empty
  - `unit` = base64-decoded and trimmed, or `null` when empty
- Non-matching reply → `[]` (`:348`). `connected` comes from the generic getter, not from here.
- Confidence: High.
- Via `ImpulseCounterChannelStateGetter.php:11-13`, no config is applied.

OpenAPI discrepancy: `config/supla-api-docs.yaml:1713-1722` (`ImpulseCounterState`) lists `totalCost, pricePerUnit,
counter, calculatedValue, currency, unit` and **omits `impulsesPerUnit`**, which the code returns. Confidence: High.

### 2.2 Impulse counter config

`src/Model/UserConfigTranslator/ImpulseCounterUserConfigTranslator.php`:
- `getConfig` (`:27-37`): `pricePerUnit` (userConfig ÷ 10000, 4 dp), `impulsesPerUnit`, `currency`, `unit`,
  `initialValue` (userConfig ÷ 1000, 3 dp), `addToHistory`, `resetCountersAvailable` (flag).
- `setConfig` (`:39-66`): `initialValue` in −100000000..100000000 with 3 dp, stored ×1000 (`:40-43`);
  `pricePerUnit` 0..1000, stored ×10000 (`:48-51`); `impulsesPerUnit` 0..1000000 (`:52-55`); `currency` three
  uppercase letters or empty→null (`:56-61`); `unit` ASCII, max 8 characters (`:62-66`).
- Supports the four IC functions (`:69-76`).
- Confidence: High. The cloud does not apply `initialValue` or `impulsesPerUnit` to the state; the server does
  (not visible here).

## 3. Sensor config fields relevant to the M2 functions

### 3.1 Binary / open / hi-lo sensors (inverted logic, filtering, timeout, sensitivity)

`src/Model/UserConfigTranslator/BinarySensorUserConfigTranslator.php`:
- `getConfig` (`:22-35`): `invertedLogic` (bool, default false), `filteringTimeMs` (only when > 0),
  `timeoutS` (stored in tenths of a second, returned ÷10, 1 dp; only when the stored value is not null),
  `sensitivity` (0..100; only when not null).
- `setConfig` (`:38-54`): `filteringTimeMs` 30..3000; `timeoutS` 0.1..3600 s (stored ×10, 1..36000);
  `sensitivity` 0..100. Each of `filteringTimeMs`, `timeoutS`, `sensitivity` asserts that the stored value is
  already not null before it is written (`:43`, `:47`, `:51`), so these three can only be changed when the server
  has already provided them.
- Supports: `MAILSENSOR`, `NOLIQUIDSENSOR`, the seven `OPENINGSENSOR_*` variants (`GATE`, `GATEWAY`, `GARAGEDOOR`,
  `DOOR`, `ROLLERSHUTTER`, `ROOFWINDOW`, `WINDOW`), `HOTELCARDSENSOR`, `ALARM_ARMAMENT_SENSOR`,
  `CONTAINER_LEVEL_SENSOR`, `FLOOD_SENSOR`, `MOTION_SENSOR`, `BINARY_SENSOR` (`:57-75`).
- Confidence: High.

Open point: no cloud state getter reads `invertedLogic`. Grep for `invertedLogic` in `src/` returns only this
translator, so the `hi` value in state is whatever the server reports (`HiLowChannelStateGetter.php:19-22`).
Whether the server inverts is not visible in this repo.

### 3.2 Humidity and temperature adjustment

- `src/Model/UserConfigTranslator/HumidityAdjustmentConfigTranslator.php:20-25`: `humidityAdjustment` (userConfig
  ÷100, 2 dp), `minHumidityAdjustment` (property, default −1000 → −10), `maxHumidityAdjustment` (property, default
  1000 → 10). Supports `HUMIDITY`, `HUMIDITYANDTEMPERATURE` (`:41-46`). setConfig range check (`:28-40`).
- `src/Model/UserConfigTranslator/TemperatureAdjustmentConfigTranslator.php:28-34`: same pattern for
  `temperatureAdjustment` / `minTemperatureAdjustment` / `maxTemperatureAdjustment`. Supports `THERMOMETER`,
  `HUMIDITYANDTEMPERATURE` (`:49-54`).
- OpenAPI `HumidityState` (`config/supla-api-docs.yaml:1701-1712`) says the humidity value "including possibly configured
  delta adjustment". The cloud does not apply the adjustment itself (`HumidityChannelStateGetter.php:19-24` passes
  the server value through), so the adjustment is applied by the server. Confidence: High on the cloud side.
- Virtual OpenWeather channels hide these fields (`src/Model/VirtualChannel/OpenWeatherVirtualChannelConfigurator.php:20-31,111`).
  Not relevant for physical sensors; noted for completeness.

### 3.3 Container / septic / water tank (level sensors, thresholds)

`src/Model/UserConfigTranslator/TankConfigTranslator.php`:
- `getConfig` (`:16-35`): `levelSensors` (list of `{channelId, fillLevel}` sorted by fillLevel), `levelSensorChannelIds`,
  `warningAboveLevel`, `alarmAboveLevel`, `warningBelowLevel`, `alarmBelowLevel`, `muteAlarmSoundWithoutAdditionalAuth`
  (bool), `fillLevelReportingInFullRange` (flag `TANK_FILL_LEVEL_REPORTING_IN_FULL_RANGE`, see `src/Enums/ChannelFlags.php:34`).
- `setConfig` (starts `:38`): sensors must be binary sensors (`ChannelType::SENSORNO`, `:62-65`); each `fillLevel` 1..100
  and unique (`:67-72`); at most 10 sensors (`:73`); thresholds must be one of `{0}` ∪ the sensors' fill levels, or 0..100
  when the full-range flag is on (`:76-86`).
- Supports `CONTAINER`, `SEPTIC_TANK`, `WATER_TANK` (`supports()` at `:126`).
- Confidence: High.
- Note: the state getter reads `GET-CONTAINER-VALUE` and maps raw `fillLevel` 0 to `null`
  (`src/Model/ChannelStateGetter/TankChannelStateGetter.php:19-21`); see the companion file.

### 3.4 Valve config (flood sensors)

`src/Model/UserConfigTranslator/ValveConfigTranslator.php:15-27`: `floodSensorChannelIds` (only when flag
`FLOOD_SENSORS_SUPPORTED` is set; mapped from channel numbers) and `closeValveOnFloodType` (when set). Supports
`VALVEOPENCLOSE` only (`:60-64`). Confidence: High.

### 3.5 Battery availability and battery state

- `src/Model/UserConfigTranslator/BatteryUserConfigTranslator.php:10-21` (applies to all channels, `supports()` returns true, `:26-28`):
  - `isBatteryCoverAvailable` = flag `BATTERY_COVER_AVAILABLE` (`0x80000000`, `src/Enums/ChannelFlags.php:57`) on.
  - `isBatteryAvailable` = flag `HAS_EXTENDED_CHANNEL_STATE` supported AND `batteryLevel` key present in the stored
    last-known channel state (`:16-17`).
- Battery values are not a separate `state` key. They live inside `extendedState`, which is the stored last-known channel
  state JSON, returned only when the `HAS_EXTENDED_CHANNEL_STATE` flag (`0x00010000`, `src/Enums/ChannelFlags.php:65`)
  is on (`src/Model/ChannelStateGetter/ExtendedChannelStateGetter.php:12-18`).
- Key names seen in cloud code (not in OpenAPI):
  - `batteryLevel` (checked by `BatteryUserConfigTranslator.php:17`; used in `tests/Integration/Model/HvacIntegrationTest.php:1112`).
  - `batteryPowered` (set in `src/DataFixtures/DevicesFixture.php:464`; in `src/Supla/SuplaServerMock.php:337`).
  - `batteryHealth` (`src/Supla/SuplaServerMock.php:345`, mock only).
  - The mock (`src/Supla/SuplaServerMock.php:331-345`) also writes `switchCycleCount`, `ipv4`, `mac`, `wifiRSSI`,
    `wifiSignalStrength`, `bridgeNodeOnline`, `bridgeNodeSignalStrength`, `uptime`, `connectionUptime`. These are
    test data; the real key set and value meanings are produced by supla-server (not in this repo).
- Not in OpenAPI: `extendedState` is not documented in `config/supla-api-docs.yaml` (grep returned no match).
- Confidence: High that the key names are used by the cloud. Medium on being the complete real set (mock-based).
- Note: the connected/battery names exist in the Android and iOS shared-core structs too (outside this category).

## 4. General purpose measurement / meter (for completeness; not in the M2 list)

- State: `GeneralPurposeMeasurementChannelStateGetter.php:11-17`: `value` = raw GPM string after `VALUE:`, float, or
  `null` when not numeric. Supports `GENERAL_PURPOSE_METER` and `GENERAL_PURPOSE_MEASUREMENT`.
- Config (`src/Model/UserConfigTranslator/GeneralPurposeMeasurementConfigTranslator.php:51-82`): `valueDivider`,
  `valueMultiplier`, `valueAdded` (÷1000, 3 dp), `valuePrecision`, `refreshIntervalMs` (default 1000), `unitBeforeValue`,
  `unitAfterValue`, `noSpaceAfterValue`, `noSpaceBeforeValue`, `keepHistory`, `chartType` (`LINEAR`, `BAR`, `CANDLE`),
  and `defaults` from properties. Before the config is initialised the translator returns only `waitingForConfigInit: true`
  (`:77-81`).
- Meter variant adds `includeValueAddedInHistory`, `fillMissingData`, `counterType` (`ALWAYS_INCREMENT`,
  `ALWAYS_DECREMENT`, `INCREMENT_AND_DECREMENT`), `resetCountersAvailable` (`GeneralPurposeMeterConfigTranslator.php:44-53`).
- Confidence: High. Included because the sensor/meter brief names `GENERAL_PURPOSE_*` in the category grep targets.

## 5. Cross-check summary (cloud internal consistency)

| Item | Code | OpenAPI | Status |
| --- | --- | --- | --- |
| `ElectricityMeterState` keys | `ElectricityMeterChannelState.php:60-87` | `config/supla-api-docs.yaml:1668-1700` | consistent |
| `ImpulseCounterState` keys | `SuplaServer.php:336-347` | `config/supla-api-docs.yaml:1713-1722` | **`impulsesPerUnit` missing in docs** |
| `DoubleState` value nullability | `DoubleChannelStateGetter.php:22` (`-1`→null) | `:1660-1667` (number, no nullable) | docs do not mention null |
| `HiState` | `HiLowChannelStateGetter.php:21` | `:1734-1743` | consistent |
| Tank / valve / GPM state | getters have no or partial annotation | not in `ChannelState` oneOf | **undocumented in OpenAPI** |
| `extendedState` | `ExtendedChannelStateGetter.php:14` | not present | **undocumented in OpenAPI** |

## 6. Open questions for design (evidence gaps, not recommendations)

1. Energy and power units for `ELECTRICITYMETER` (`totalForward...Energy`, `powerActive`) are not named in the cloud.
   Need supla-core / server or app code (other categories).
2. Whether the supla-server omits disabled phases or applies inverted logic, adjustments, or impulse `initialValue`
   before the cloud sees them (outside this repo).
3. Real `extendedState` battery key set (cloud evidence is mock- and fixture-based).
4. Whether `hi` for sensors can be a falsy default when the server has no value (cloud returns `false`, not `null`).
5. Order of getter execution for the `connected` early break (no explicit priority is used).

## Rejected Information

| Information | Source | Why rejected | Re-include if |
| --- | --- | --- | --- |
| Electricity meter energy/power unit names and rounding semantics of `NumberUtils::maximumDecimalPrecision` | `src/Utils/NumberUtils.php`, `src/Utils/ElectricityMeterValueConverter.php:9-14` | Unit meaning belongs to core/app categories; converter itself is in scope only as divisor | Units become part of the design |
| Electricity meter voltage/current logger thresholds used for history/alerts | `ElectricityMeterUserConfigTranslator.php:90-106` | Alerting and history settings (M5/history scope) | History or alerts enter scope |
| Electricity meter phase LED settings (`usedPhaseLedType`, `phaseLedParam1/2`) | `ElectricityMeterUserConfigTranslator.php:65-69, 120-150` | Hardware LED configuration, not read-only display data | Device settings screen enters scope |
| CT type settings (`usedCTType`, `availableCTTypes`) | `ElectricityMeterUserConfigTranslator.php:63-64` | Hardware configuration | Device settings screen enters scope |
| Electricity meter initial counter values (`electricityMeterInitialValues`) | `ElectricityMeterUserConfigTranslator.php:82-86`, `:177-` | Write-side configuration | Counter-editing feature enters scope |
| Virtual OpenWeather channel configurators | `src/Model/VirtualChannel/OpenWeatherVirtualChannelConfigurator.php` | Virtual channels are not physical sensors | Virtual channels enter scope |
| Thermostat/HVAC config and state (`HvacChannelStateGetter` keys, `HvacIpcValueFlags`) | `src/Model/ChannelStateGetter/HvacChannelStateGetter.php:37-71` | Thermostat (M3 or later); not in the M2 sensor list | Thermostat or M3 scope |
| Gate/garage partial-open state (`PartialHiLowRelatedChannelStateGetter`) | `src/Model/ChannelStateGetter/PartialHiLowRelatedChannelStateGetter.php:31-40` | Relates to control functions (M3), not to read-only sensors | Control state scope |
| Dimmer/RGB state and config | `ColorAndBrightnessChannelStateGetter.php`, `RgbwUserConfigTranslator.php` | Lighting control (M3) | M3 scope |
| Scene and schedule state | `SceneStateGetter.php`, `ScheduleStateGetter.php` | M4 | M4 scope |
| `checksum` values and `/channels/states` polling semantics | `ChannelController.php:221-258` | Polling and live updates belong to M5 or design; no state key here | Polling design enters scope |
| `ChannelFlags` bit values beyond the ones cited | `src/Enums/ChannelFlags.php` | Only the flags used by M2 configs are cited | Flag-driven feature enters scope |
| Connected-state reasons (`connectedCode` values) | `ConnectedChannelStateGetter.php:21` plus server connection status | Strings come from another class; not needed for state shape | Offline-reason UI enters scope |
