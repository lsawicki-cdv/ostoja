# Findings — core-values

Category: core-values (RQ1, RQ2: function constants and meaning of channel value fields) · Gathered 2026-11-17 by
the information-gatherer agent (returned as its final report; saved here by the orchestrator without content
changes). Root: `/home/lsawicki/Projects/CDV/supla/supla-core`; paths are relative to it. GPL-2.0: behaviour only,
no code copied. No account data, hosts, tokens, captions or ids.

## 1. Function constants (supla-common/proto.h)

| Function | ID | Proto ver | Source |
| --- | --- | --- | --- |
| THERMOMETER | 40 | - | proto.h:441 |
| HUMIDITY | 42 | - | proto.h:442 |
| HUMIDITYANDTEMPERATURE | 45 | - | proto.h:443 |
| OPENINGSENSOR_GATEWAY / GATE / GARAGEDOOR / DOOR / ROLLERSHUTTER / ROOFWINDOW / WINDOW | 50 / 60 / 70 / 100 / 120 / 125 / 230 | - | proto.h:444-452, 466 |
| NOLIQUIDSENSOR | 80 | - | proto.h:447 |
| ALARM | 160 | - | proto.h:457 |
| HOTELCARDSENSOR / ALARMARMAMENTSENSOR | 235 / 236 | 21 | proto.h:467-468 |
| MAILSENSOR | 240 | 8 | proto.h:469 |
| WINDSENSOR | 250 | 8 | proto.h:470 |
| PRESSURESENSOR | 260 | 8 | proto.h:471 |
| RAINSENSOR | 270 | 8 | proto.h:472 |
| WEIGHTSENSOR | 280 | 8 | proto.h:473 |
| WEATHER_STATION | 290 | 8 | proto.h:474 |
| ELECTRICITY_METER | 310 | 10 | proto.h:476 |
| IC_ELECTRICITY_METER | 315 | 12 | proto.h:477 |
| IC_GAS_METER / IC_WATER_METER / IC_HEAT_METER | 320 / 330 / 340 | 10 | proto.h:478-480 |
| IC_EVENTS / IC_SECONDS | 350 / 360 | 21 | proto.h:481-482 |
| CONTAINER / SEPTIC_TANK / WATER_TANK | 980 / 981 / 982 | 26 | proto.h:507-509 |
| CONTAINER_LEVEL_SENSOR | 990 | 26 | proto.h:510 |
| FLOOD_SENSOR / MOTION_SENSOR / BINARY_SENSOR | 1000 / 1010 / 1020 | 27 | proto.h:511-513 |
| DEPTHSENSOR / DISTANCESENSOR (not M2) | 210 / 220 | 5 | proto.h:464-465 |

Channel types (proto.h:401-409, 419-420): THERMOMETER 3034, HUMIDITYSENSOR 3036, HUMIDITYANDTEMPSENSOR 3038,
WINDSENSOR 3042, PRESSURESENSOR 3044, RAINSENSOR 3048, WEIGHTSENSOR 3050, WEATHER_STATION 3100, CONTAINER 3200,
ELECTRICITY_METER 5000, IMPULSE_COUNTER 5010, BINARYSENSOR 1000.

**Smoke, CO, gas:** no dedicated constants in this supla-common version (grep SMOKE, CARBON, CO_ in proto.h and
supla-server/src: nothing). Only generic ALARM (160). High.

## 2. Value encoding and sentinels by function

Channel value is 8 bytes (`SUPLA_CHANNELVALUE_SIZE`, proto.h:375); extended values up to 1024 bytes (proto.h:381).
Value class chosen by function in `supla-server/src/device/value/channel_value_factory.cpp:40-133`; unmatched
functions get a generic raw value (:132).

**Temperature and humidity** (`supla-server/src/device/value/channel_temphum_value.cpp`):
- `is_humidity_available()` (:67) is false only when type is THERMOMETER or DS18B20 and function is THERMOMETER;
  then temperature is an 8-byte double (:75-77). Otherwise temperature is int32 thousandths of a degree (bytes 0-3)
  and humidity int32 thousandths of a percent (bytes 4-7) (:80-92, :100-111). /1000 on read.
- Temperature sentinel -273 = "no reading" (:32), constructor default (:41), floor on set (:95-97).
- Humidity sentinel -1 (:35), floor on set (:109-111).
- Units: Celsius (Alexa scale `CELSIUS`, `supla-server/src/amazon/alexa_client.cpp:336,356`; MQTT HA label `°C`
  precision 1, `supla-server/src/mqtt/mqtt_channel_message_provider.cpp:1003`); humidity `%` precision 1 (:1012).
- THERMOMETER 40: temperature only; HUMIDITY 42: humidity only (temperature field unused); HUMIDITYANDTEMPERATURE 45:
  both. Function 42 on HUMIDITYSENSOR type uses the int ×1000 layout (:67-72).

**Wind, pressure, rain, weight, depth, distance**
(`supla-server/src/device/value/channel_floating_point_sensor_value.cpp:62-72`):
- 8-byte IEEE double over the whole field (:36-44). No sentinel. Distance alone excludes negatives in vbt output
  (:85-90).
- Units only from MQTT HA labels (`mqtt_channel_message_provider.cpp:1972-1984`): WINDSENSOR `m/s` p1;
  PRESSURESENSOR `hPa` p0; RAINSENSOR `l/m` p2 (unusual, Low confidence); WEIGHTSENSOR `g` p0; depth/distance `m` p2.
- WEATHER_STATION 290: no value class or struct; generic raw value. High (absence).

**Binary sensors** (`supla-server/src/device/value/channel_binary_sensor_value.cpp`):
- State is byte 0, nonzero = hi (:57). No sentinel. Applies to opening sensors, MAIL, NOLIQUID, HOTELCARD,
  ALARMARMAMENT, CONTAINER_LEVEL, FLOOD, MOTION, BINARY_SENSOR (:95-112).
- Opening sensors: `closed` = hi, `open` = its negation (:84-90).
- Legacy NC type inverts hi (:61-64); config `invertedLogic` inverts hi server-side (:66-71); the device does not
  apply it on the wire (proto.h comment above TChannelConfig_BinarySensor, ~:2625-2629).
- Config (`supla-server/src/jsonconfig/channel/binary_sensor_config.cpp:33-38`): `invertedLogic`,
  `filteringTimeMs`, `timeout` (0.1 s, max 36000), `sensitivity` (1..101 → 0-100%; 1 = OFF), `alarmMuted`.

**Containers** (`supla-server/src/device/value/channel_container_value.cpp`, proto.h:2464-2472):
- Level is one byte: 0 = unknown; 1-101 = 0-100% (level − 1); outside 1-101 invalid (`get_raw_level` :52-58,
  `is_invalid` :60).
- Flags (uint16): bit0 WARNING_LEVEL, bit1 ALARM_LEVEL, bit2 INVALID_SENSOR_STATE, bit3 SOUND_ALARM_ON
  (proto.h:2464-2467).
- Config `TChannelConfig_Container` (proto.h:3720-3730): `warningAboveLevel`, `alarmAboveLevel`,
  `warningBelowLevel`, `alarmBelowLevel` (0 = not set, 1-101 = 0-100%), `muteAlarmSoundWithoutAdditionalAuth`, up to
  10 `sensors` (fill level + channel reference). JSON keys: `supla-server/src/jsonconfig/channel/container_config.cpp:39-44`.

**Electricity meter 310** (`supla-server/src/device/value/channel_em_value.cpp`, proto.h):
- Simple form `TElectricityMeter_Value` (proto.h:2054-2057): flags byte (bit0-2 phase 1-3 on, proto.h:2049-2051)
  and uint32 `total_forward_active_energy`, header comment `* 0.01 kW` — conflicts with the extended form
  (Medium).
- Simple form has no `convert2extended`; base returns null (`abstract_channel_value.cpp:66-70`).
- Config initial value applied to the simple total after /1000
  (`supla-server/src/jsonconfig/channel/electricity_meter_config.cpp:450-452`).
- Extended V3 (proto.h:2013-2047, type code 14, `EV_TYPE_ELECTRICITY_METER_MEASUREMENT_V3`; ~proto.h:760-790):
  per-phase forward/reverse active energy `* 0.00001 kWh` (plus balanced totals); reactive `* 0.00001 kvarh`.
  `measured_values` bitmask (EM_VAR_*, proto.h:1930-1960) says which fields are valid and switches units
  (EM_VAR_CURRENT_OVER_65A → 0.01 A; EM_VAR_POWER_ACTIVE_KW / REACTIVE_KVAR / APPARENT_KVA → kW/kvar/kVA at 0.01).
  `period` ≈ seconds between measurements; `m_count` records (1 on constrained devices, else 5; proto.h:1954-1956).
- Measurement record (~proto.h:1886-1906): frequency `* 0.01 Hz`; voltage `* 0.01 V`; current `* 0.001 A`; active /
  reactive / apparent power `* 0.00001 W/var/VA`; power factor `* 0.001`; phase angle `* 0.1°`.
- `supla-server/src/device/extended_value/channel_em_extended_value.cpp`: voltage `* 0.01` (:177), energy
  `* 0.00001` (:327, :340, :350); voltage/current/power return 0.0 when `m_count` is 0 (:175-184) — fallback, not a
  protocol sentinel. `total_cost` `* 0.01`; price per unit `* 0.0001` (:107-133, :149); cost = sum of three phase
  energies × price.
- Config (`electricity_meter_config.cpp`): `countersAvailable` (:59), `electricityMeterInitialValues` (:63),
  `addToHistory` (:66), `upperVoltageThreshold` (:70), `lowerVoltageThreshold` (:74), `disabledPhases` (:77),
  `voltageLoggerEnabled`, `currentLoggerEnabled`, `powerActiveLoggerEnabled` (:81-89), per-counter keys
  `forwardActiveEnergy`, `reverseActiveEnergy`, … (:35-40).
- EM and IC sub-value max is 1 (`supla-server/src/device/devicechannel.cpp:177-178`).

**Impulse counters 315/320/330/340** (`channel_ic_value.cpp`, `extended_value/channel_ic_extended_value.cpp`,
`jsonconfig/channel/impulse_counter_config.cpp`):
- Simple: `TDS_ImpulseCounter_Value` uint64 `counter` (proto.h:2073-2075); `TSC_ImpulseCounter_Value`
  `calculated_value * 0.001` (proto.h:2153-2155).
- Extended type code 20 (`EV_TYPE_IMPULSE_COUNTER_DETAILS_V1`, struct proto.h:2059-2071): `counter`,
  `impulses_per_unit`, `calculated_value` (×0.001), `price_per_unit` (×0.0001), `total_cost` (×0.01), `currency`
  (3 chars), `custom_unit` (≤ 8 bytes UTF-8).
- `calculated_value = counter * 1000 / impulses_per_unit` (integer; :58-60); 0 when `impulses_per_unit` is 0.
- Default unit when config `unit` absent (`impulse_counter_config.cpp:150-165`): electricity `kWh`, gas and water
  `m³`, heat `GJ`.
- Config keys (:44-50): `pricePerUnit`, `currency`, `unit`, `impulsesPerUnit` (0..1000000), `initialValue`,
  `addToHistory`. `initialValue` read as ×0.001 units, clamped ±1e8 (:29-30, :89-92), added as pulses with
  saturation (`add_initial_value`, :99 on); matches proto.h:3697-3699.
- `addToHistory` (:57-63): true → logged counter includes the initial value; false → raw device counter
  (`channel_ic_value.cpp:84-89`).
- IC_EVENTS 350 and IC_SECONDS 360 have no value class (`channel_ic_value.cpp:96-106`).
- Cost: `total_cost = price_per_unit × 0.01 × count` (`channel_billing_value.cpp:45-50`); currency 3 letters from
  config, else default.

**Battery and channel state** (proto.h:2664-2715, `supla-server/src/device/channel_state.cpp`):
- Flags: BATTERYLEVEL 0x0004, BATTERYPOWERED 0x0008, BATTERYHEALTH 0x0200, DEVICE_BATTERYLEVEL 0x10000
  (proto.h:2664-2686).
- `BatteryLevel` uint8 0-100%; `BatteryPowered` bool; `BatteryHealth` uint8 with undefined scale (proto.h:2707-2715).
- JSON keys (`channel_state.cpp:57-71`): `batteryLevel`, `batteryPowered`, `batteryHealth`, `deviceBatteryLevel`.
- Emitted only when its bit in `Fields` is set (:331-338): absent = not reported, not zero.
- `deviceBatteryLevel` parsed as bool presence flag (:283-286, :422-426); :286 assigns `OperatingTime` from a stale
  `dbl_val` (:280) — probable copy-paste bug. Medium.
- Cloud-side mapping belongs to cloud-state; not confirmed here.

## 3. Sentinels summary

- Temperature −273 = no reading (`channel_temphum_value.cpp:32`), lower values clamped up.
- Humidity −1 = no reading (:35).
- Container level 0 = unknown (`channel_container_value.cpp:52-58`).
- EM and IC: no explicit sentinel; accessors fall back to 0 (`channel_em_extended_value.cpp:175-184`,
  `channel_ic_extended_value.cpp:58-60`).
- Binary, wind, pressure, rain, weight: no sentinel.
- Sub-values: SUBV_TYPE_NOT_SET_OR_OFFLINE = 0 (proto.h:760); written only when the related channel is online
  (`supla-server/src/user/user.cpp:380-420`).

## 4. Scaling conflicts

- Simple EM energy `0.01 kW` (proto.h:2056) vs extended V3 `0.00001 kWh`; the server reads the extended value at
  0.00001 kWh (High); simple scale unresolved (Medium).
- Simple EM initial value /1000 (`electricity_meter_config.cpp:450-452`): relative scale undocumented (Low).
- Temperature/humidity encodings differ by type and function (High).
- MQTT rain label `l/m` vs the physical quantity (Low).

## 5. Logging behaviour (code-derived, Medium)

- Temperature/humidity (`supla-server/src/datalogger/temperature_logger.cpp`): interval 600 s (:41); online channels
  only (:69); row written when temperature > −273 OR humidity > −1 (:91-96), so a row can carry one sentinel;
  humidity-only channels still store bytes 0-3 as temperature (:91-101) — possible junk (Medium); thermometer-only
  stores temperature only (:98-101).
- Electricity totals (`total_energy_logger.cpp:41`): 600 s; V3 totals (:22-35); all-zero rows skipped
  (`total_energy_logger_dao.cpp:94-106`).
- Current, voltage, power active (`current_logger.cpp:28`, `voltage_logger.cpp:28`, `power_active_logger.cpp:28`):
  180 s; per-phase min/max/avg/first/last (`analyzer/simple_statistics.cpp:24-70`, `analyzer/electricity_analyzer.cpp`);
  window reset after each run (`abstract_electricity_logger.cpp:36-70`).
- Voltage aberration: 600 s (`voltage_aberration_logger.cpp:30-31`), thresholds from config.
- Impulse counters (`impulse_logger.cpp:38`): 600 s; online only (`devicechannel.cpp:395-398`); rows only when
  `counter` non-zero (`impulse_logger.cpp:64-65`).
- Not logged: wind, pressure, rain, weight, binary sensors, containers, battery (absent from
  `supla-server/src/datalogger/`). High (absence).

## 6. Protocol documentation

`how-protocol-works.md:170-183`: channel value changes "to be documented". High.

## 7. Coverage gaps

No smoke/CO/gas constants; no core units for wind/pressure/rain/weight (MQTT labels only); no sentinel for
wind/pressure/rain/weight/binary/EM/IC; no `batteryHealth` scale; no WEATHER_STATION 290 payload meaning.

## 8. Open questions (evidence gaps)

1. Does the cloud REST `state` expose −273 / −1 as numbers or as null? (cloud-state)
2. Which EM energy scale does the cloud return for the simple form, if used without the extended form?
3. Rain unit: `l/m` (MQTT label) or `mm`?
4. `batteryHealth` scale and meaning.
5. Does a humidity-only history row carry a meaningful temperature or junk?
6. Are WEATHER_STATION 290 and IC_EVENTS / IC_SECONDS (350, 360) in M2 scope?

## Confidence summary

- High: function ids and names; sentinels; encodings per class; IC and EM scaling in code; container level mapping;
  battery field names and flags; logger intervals and gates.
- Medium: humidity-only temperature in history; EM simple-form scale; `deviceBatteryLevel` parser bug; logging
  behaviour inferred from code paths.
- Low: rain unit label; EM initial-value divisor.

## Rejected Information

| Information | Source | Why rejected | Re-include if |
| --- | --- | --- | --- |
| Functions the server pushes to clients | `supla-server/src/client/clientchannel.cpp:258-330` | Live updates are M5 | M5 planned |
| Alt-icon max index per function (`trim_alt_icon_index`: 7 for THERMOMETER and HUMIDITYANDTEMPERATURE, 9 for BINARY_SENSOR, 14 for GP meter) | `supla-server/src/device/devicechannel.cpp:167-220` | Icons owned by cloud-history-icons / app categories; useful for RQ4 altIcon | RQ4 icons reviewed |
| GP base value uses `value != NAN` (always true) | `channel_general_purpose_base_value.cpp:60,78` | GP functions not M2 | GP added to M2 |
| HVAC temp/hum sentinels ×100 (−27300, −100) | `channel_hvac_value_with_temphum.cpp:30-48` | Thermostat, not M2 | HVAC/thermostat history in scope |
| Heat-pump thermostat logger filters > −273 | `datalogger/hp_thermostat_logger.cpp:65` | Thermostat history | Thermostat history in scope |
| EM aberration thresholds and logger flags | `analyzer/electricity_analyzer.cpp:167-300`, `electricity_meter_config.cpp:70-74` | Outside M2 read-only view | Voltage-aberration history in scope |
| `deviceBatteryLevel` stale OperatingTime | `device/channel_state.cpp:283-286` | Device ingestion, not REST | Device state ingestion in scope |
| GP data loggers (600 s) | `datalogger/general_purpose_*_logger.cpp:40-44` | Not M2 | GP functions added |
| Auto gate closing task | `cyclictasks/abstract_auto_gate_closing.cpp` | Control, M3 | M3 scope |
| Server-to-client update notifications | `supla-server/src/client/clientchannel.cpp` | Live updates, M5 | M5 scope |
