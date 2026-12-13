# Findings: core-proto (supla-core, local-only)

Source checkout: `/home/lsawicki/Projects/CDV/supla/supla-core` (read-only; HEAD `8cd3bbff`, `supla-common/proto.h` last
changed in `856c610a`). Sub-questions: Q1 (heating or cooling now), Q2 (target step and resolution).
GPL code: facts only, identifiers and numbers cited, no code copied.

Paths below are relative to `supla-core/`. `supla-common/proto.h` is written `proto.h`.

## 1. Heating and cooling flags in the HVAC value (Q1)

### 1.1 The value struct

- `supla-common/proto.h:915-923` `THVACValue`:
  - `IsOn` (unsigned char): "DS: 0/1 (for off/on) or 2..102 (for 0-100%)" (`proto.h:916`).
  - `Mode` (unsigned char): `SUPLA_HVAC_MODE_` (`proto.h:917`).
  - `SetpointTemperatureHeat` and `SetpointTemperatureCool` (`_supla_int16_t`): "* 0.01 Celcius degree" (`proto.h:918-921`).
  - `Flags` (`unsigned _supla_int16_t`): `SUPLA_HVAC_VALUE_FLAG_` (`proto.h:922`).
- The same struct is the channel value and the action payload: `TAction_HVAC_Parameters` embeds `Mode`, both setpoints and
  `Flags` (`proto.h:1676-1684`). `Flags` is 16 bits wide, so the 1ULL << 14 maximum flag fits.

### 1.2 Flag definitions (`proto.h:866-888`)

| Flag (bit) | Line | Comment in proto.h (paraphrase) |
| --- | --- | --- |
| `SETPOINT_TEMP_HEAT_SET` (0) | 866 | setpoint heat is set |
| `SETPOINT_TEMP_COOL_SET` (1) | 867 | setpoint cool is set |
| `HEATING` (2) | 868-869 | "Tells if output responsible for heating function is enabled" |
| `COOLING` (3) | 870-871 | "Tells if output responsible for cooling function is enabled" |
| `WEEKLY_SCHEDULE` (4) | 872-874 | 0 means manual mode |
| `COUNTDOWN_TIMER` (5) | 875 | no comment |
| `FAN_ENABLED` (6) | 876-877 | fan function enabled |
| `THERMOMETER_ERROR` (7) | 878 | |
| `CLOCK_ERROR` (8) | 879 | |
| `FORCED_OFF_BY_SENSOR` (9) | 880 | |
| `COOL` (10) | 881-884 | "Only for SUPLA_CHANNELFNC_HVAC_THERMOSTAT. If the COOL flag is not set, the thermostat works in heating mode." |
| `WEEKLY_SCHEDULE_TEMPORAL_OVERRIDE` (11) | 885 | |
| `BATTERY_COVER_OPEN` (12) | 886 | |
| `CALIBRATION_ERROR` (13) | 887 | |
| `ANTIFREEZE_OVERHEAT_ACTIVE` (14) | 888 | |

Confidence: high (direct reading of the defines).

Note: the `HEATING` and `COOLING` flags are "output enabled" bits, not the mode. `COOL` (bit 10) is the mode bit for
thermostat 420 only; it is not "cooling now".

### 1.3 Who sets and who reads HEATING and COOLING (server side)

- Derived helpers in `supla-server/src/device/value/channel_hvac_value.cpp`:
  - `is_heating()` (line 219-221): `IsOn > 0` AND `Flags & HEATING`.
  - `is_cooling()` (line 224-226): `IsOn > 0` AND `Flags & COOLING`.
  - So a set HEATING flag with `IsOn == 0` is reported as not heating. This is the "behaviour while off" rule of the core.
- `get_template_data()` (lines 296-304) exposes `heating`, `cooling` and `heating_or_cooling` (`HEATING`/`COOLING`/`IDLE`);
  `is_heating()` takes precedence over `is_cooling()`.
- `get_vbt_value()` (lines 343-349) maps `heating`, `cooling`, `heating_or_cooling` to 0/1 for VBT conditions.
- `get_home_assistant_action()` (lines 129-141): `HEATING` flag -> "heating"; `COOLING` -> "cooling";
  mode OFF or NOT_SET -> "off"; otherwise "idle". It reads the flags and not `IsOn`.
- Webhook (`supla-server/src/webhook/state_webhook_client.cpp:871-875`): the flags array contains the strings
  `"HEATING"` and `"COOLING"` when those bits are set, and `"COOL"` at line 905. It does not check `IsOn`.
- Hot-water/heat-pump decorator (`supla-server/src/device/extended_value/channel_hp_thermostat_ev_decorator.cpp:60-80`):
  `HEATING` is set from `HP_STATUS_HEATING`; `WEEKLY_SCHEDULE` from `HP_STATUS_PROGRAMMODE` and `HP_STATUS_POWERON`.
  The decorator's `is_heating()` feeds `IsOn` (`supla-server/src/device/value/channel_hvac_value_with_temphum.cpp:169`).
  So for heat-pump-backed thermostats the server sets `IsOn = 1` when heating, and `HEATING` in the flags.
- Note the inconsistency in the core: `get_home_assistant_action()` ignores `IsOn`, while `is_heating()` requires it.
  Confidence in the inconsistency: high (both functions read at the lines above).

### 1.4 Thermostat state in the REST cloud (what the core can say)

The core does not produce REST JSON; that is the `cloud-rest` category. From the core we know only the value that reaches
the cloud: a `THVACValue` (IsOn, Mode, two setpoints, Flags) per channel. The cloud's key names are out of scope here;
see `cloud-rest` findings for the mapping of `Flags` to REST `state`.

## 2. Setpoint units (Q2)

- Units: hundredths of a degree Celsius (`proto.h:918-921` "* 0.01 Celcius degree"; `proto.h:1679-1680` the same for the
  action parameters).
- Server conversion to degrees: `get_setpoint_temperature_heat_dbl()` returns `get_setpoint_temperature_heat() / 100.00`
  (`supla-server/src/device/value/channel_hvac_value.cpp:61-62`); cool at lines 75-77. The string form uses `%.2f`
  (line 67).
- Server writes the value of a heat-pump's preset as `get_preset_temperature() * 100` and the measured temperature the
  same way (`channel_hvac_value_with_temphum.cpp:157`), confirming hundredths on the value side.
- Confidence: high for units (three independent sites: proto comment, `/100.00` and `*100`).

### 2.1 Action path (what reaches the device)

- IPC action codes `ACTION_HVAC_SET_TEMPERATURE` 234 and `ACTION_HVAC_SET_TEMPERATURES` 233, plus `..._SET_PARAMETERS` 230,
  `..._SWITCH_TO_PROGRAM_MODE` 231 and `..._SWITCH_TO_MANUAL_MODE` 232 (`proto.h:1641-1645`).
- `supla-server/src/ipc/abstract_action_command.cpp:156-168` parses the single-setpoint parameters with
  `sscanf("%i,%i,%i,%i")` into an `int`, then passes it as `supla_action_hvac_setpoint_temperature`. No rounding, no range
  check at this layer.
- `ACTION_HVAC_SET_TEMPERATURES` (`abstract_action_command.cpp:174-190`) parses heat and cool with `%hi` (C `short`), and
  uses the `flags` word (`%u`) to decide which setpoint is present (`SETPOINT_TEMP_HEAT_SET` / `COOL_SET`).
  The `%hi` conversion truncates values outside the 16-bit range (observation, not tested; low impact because the cloud's
  constraints should bound the value first).
- The executor (`supla-server/src/actions/abstract_action_executor.cpp:315-330`) forwards the parameter object only if
  `dynamic_cast` succeeds. Nothing in the server path validates a step.
- `supla-server/src/device/devicechannels.cpp:1415-1440` (`action_hvac_set_temperature`): for a heat-pump thermostat it
  sends a `TSD_DeviceCalCfgRequest` with `Command = SUPLA_THERMOSTAT_CMD_SET_TEMPERATURE` and
  `cfg->Temperature[0] = temperature->get_temperature()`, unchanged. The device gets the same int16 hundredths.
- `devicechannels.cpp:1250-1320` (`action_hvac_set_parameters`): for a program-mode thermostat with a heat setpoint, the
  server first forces `SUPLA_THERMOSTAT_CMD_SET_MODE_NORMAL` (manual), then sends `SET_TEMPERATURE` with
  `cfg->Temperature[0] = params->get_setpoint_temperature_heat()`. Again no rounding.
- Confidence: high for "no rounding in the core server", medium for the device-side behaviour (the device firmware is not
  in this checkout).

### 2.2 Step and precision fields

- A grep of `proto.h` for `step`, `precision`, `resolution`, `increment` finds nothing in `TChannelConfig_HVAC` or
  `THVACValue`. The only "precision" fields are `ValuePrecision` and `DefaultValuePrecision` for general-purpose
  meters/counters (`proto.h:3561`, `3587`, `3616`, `3646`). They are not thermostat fields.
- `TChannelConfig_HVAC` (`proto.h:3392-3543`) has no step or resolution member. The temperature limits are carried only as
  `THVACTemperatureCfg` entries with bit names in `Index` (see 2.3).
- Confidence: high that the core's wire format has no step field; medium on absence in the device protocol generally
  (the grep covers this checkout only).

### 2.3 Constraints carried in the config (`THVACTemperatureCfg`, `proto.h:2583-2587`)

- `Index` is a bit map, `Temperature[24]` is `int16`, bit N selects entry N. Bit names (`proto.h:2530-2580`):
  - `TEMPERATURE_ROOM_MIN` (bit 10, `proto.h:2562`) and `TEMPERATURE_ROOM_MAX` (bit 11): room range, read-only for the user.
  - `TEMPERATURE_AUX_MIN` (12), `TEMPERATURE_AUX_MAX` (13).
  - `TEMPERATURE_HISTERESIS_MIN` (14), `TEMPERATURE_HISTERESIS_MAX` (15).
  - `TEMPERATURE_HEAT_COOL_OFFSET_MIN` (bit 16, `proto.h:2575`) and `..._MAX` (17): allowed gap between heat and cool in
    HEAT_COOL mode.
  - `TEMPERATURE_AUX_HISTERESIS` (bit 18, `proto.h:2547`).
  - `SUPLA_TEMPERATURE_INVALID_INT16` = -32768 (`proto.h:2580`): the "no value" marker.
- `proto.h:3346-3377` "Temperature validation rules": a setpoint "in Room Constrain" means
  `ROOM_MIN <= t <= ROOM_MAX`; for an auto (heat-cool) pair the rule is `t_max - t_min >= HEAT_COOL_OFFSET_MIN` and
  `<= HEAT_COOL_OFFSET_MAX`, both endpoints within room range. The comments state no step rule.
- The server stores the same bit map in JSON as `temperatures.roomMin`, `roomMax`, `heatCoolOffsetMin`, `heatCoolOffsetMax`
  etc. (`supla-server/src/jsonconfig/channel/hvac_config.cpp:91-110`). The raw int16 values are copied without division
  (`hvac_config.cpp:288-309`, `cJSON_AddNumberToObject(... Temperature[a])`). So the JSON config carries hundredths too,
  unless the cloud translates. Confidence medium: the core does not divide; the cloud's translation is `cloud-rest`.
- Min/max for HEAT and COOL setpoints, and the minimum step, are not in the core. Constraint keys exist, step keys do not.

### 2.4 Rounding at the device

- Not in this checkout. The core does not round, quantise or clamp the setpoint. Any 0.1 or 0.5 °C step is a device
  or cloud decision; search for the device firmware is out of scope for this category.
- Open question for `cloud-rest` and `public-docs`: whether the cloud rounds to 0.5 °C before the wire.

## 3. Mapping summary (Q1 for the SRPC value)

| Quantity | proto.h field | Server accessor | Notes |
| --- | --- | --- | --- |
| Heating now | `Flags` bit 2 (`HEATING`, line 869) | `is_heating()` = `IsOn > 0 && HEATING` (channel_hvac_value.cpp:219) | IsOn required |
| Cooling now | `Flags` bit 3 (`COOLING`, line 871) | `is_cooling()` = `IsOn > 0 && COOLING` (line 224) | IsOn required |
| Mode is cool (thermostat 420) | `Flags` bit 10 (`COOL`, line 884) | webhook `"COOL"` (state_webhook_client.cpp:905) | not "cooling now" |
| Output on | `IsOn` (line 916) | `is_on()` clamps to 102 (channel_hvac_value.cpp:212-217) | |
| Setpoint heat | `SetpointTemperatureHeat` (line 918-919) | `/100.00` (line 61-62) | hundredths |
| Setpoint cool | `SetpointTemperatureCool` (line 920-921) | `/100.00` (line 75-77) | hundredths |

Whether these bits reach the SRPC client's HVAC value unchanged is out of this category: the SRPC frame carries the
`THVACValue` (`proto.h:922` `Flags` is part of the value structure). The Ostoja side (ADR-0020) keeps thermostats out of
SRPC coverage, so this is a fact about the protocol only.

## Actor Relevance

No actors in the research plan. Not applicable.

## Rejected Information

| # | Information | Source | Rejection Reason | Re-include If |
| --- | --- | --- | --- | --- |
| 1 | Server-side `get_home_assistant_action()` returns "heating" from the flag without checking `IsOn`, unlike `is_heating()` | `supla-server/src/device/value/channel_hvac_value.cpp:129-141` | Integration-layer (Home Assistant) behaviour, not an input for the Ostoja app's own rule | The design needs a Home Assistant or Alexa parity decision |
| 2 | Alexa mode mapping `get_alexa_mode()` and Google Home mode strings | `channel_hvac_value.cpp:103-118` (HA), `:120-127` (Google Home), `:144-150` (Alexa) | Third-party assistant mapping, not Ostoja's UI | Scope expands to voice-assistant integrations |
| 3 | Webhook flag list: `WEEKLY_SCHEDULE`, `COUNTDOWN_TIMER`, `FAN_ENABLED`, error flags | `supla-server/src/webhook/state_webhook_client.cpp:871-930` | Other flags; only heating/cooling asked | Scope includes error or fan display |
| 4 | Heat-pump preset and decorator mapping of HP status bits to `HEATING`/`POWERON`/`PROGRAMMODE` | `channel_hp_thermostat_ev_decorator.cpp:40-80`, `channel_hvac_value_with_temphum.cpp:150-175` | Only relevant if the 420 channel is a heat-pump device; the research question is about the function, not the device type | A heat-pump device type is in scope |
| 5 | `ACTION_HVAC_SET_PARAMETERS` flow: forced switch to manual mode on setpoint change | `supla-server/src/device/devicechannels.cpp:1250-1320` | Mode behaviour belongs to the thermostat-modes design, not to the step question | `thermostat-modes` design is reopened |
| 6 | `TEMPERATURE_FREEZE_PROTECTION`, `ECO`, `COMFORT`, `BOOST`, alarm temperatures, aux min/max setpoints | `proto.h:2530-2580`, `hvac_config.cpp:91-110` | Not the step or heating-now question | Scope includes preset or alarm temperatures |
| 7 | Local UI locking (`LOCAL_UI_LOCK_*`, min/max from local UI) | `proto.h:3440-3500` | Device UI concern, not app step | Scope includes local-UI parity |
| 8 | Algorithm bit map (`ON_OFF_SETPOINT_MIDDLE`, `AT_MOST`, `PID`) and min on/off times | `proto.h:3299-3333`, `3381-3392` | Control algorithm, not displayed state | Design needs to show the algorithm or explain why heating is delayed |
| 9 | Thermometer validation rules and aux thermometer types | `proto.h:3304-3316`, `2530-2587` | Configuration of sensors, not step or heating | Scope includes sensor setup |
| 10 | Supla-common `ValuePrecision` for meters and counters | `proto.h:3561`, `3587`, `3616`, `3646` | Different channel type (meters), not thermostats | Scope adds meter precision |
| 11 | Action-trigger `WEEKLY_SCHEDULE_ENABLED` flag and button modes | `proto.h:820-850` | Action trigger, not HVAC state | Scope includes action triggers |
| 12 | Observation: `sscanf` `%hi` truncation for `ACTION_HVAC_SET_TEMPERATURES` | `supla-server/src/ipc/abstract_action_command.cpp:174-190` | Not tested; cloud bounds the value first; this is a robustness note | A fault is reported with an out-of-range setpoint |

## Open Questions

1. The core does not round setpoints. Whether the cloud or device rounds to 0.5 °C (or any step) is not answered here.
   Next: `cloud-rest` (validation in `HvacSetTemperature*ActionExecutor`) and `public-docs`.
2. `get_home_assistant_action()` and `is_heating()` disagree when `IsOn == 0` but `HEATING` is set. Which one the device
   sends in practice is not known from this checkout.
3. Whether the cloud's REST `state` carries `HEATING`/`COOLING` under those names, or derives them. Next: `cloud-rest`.
4. Per-device-type presence of the HEATING flag for 420 and 422 (only the heat-pump decorator sets it in this checkout).
   Device firmware is out of scope.

## Confidence summary

- Heating/cooling flags and their meaning in proto.h: high.
- `IsOn` gating in the server helpers: high.
- Hundredths of a degree for setpoints: high.
- Absence of a step field in the core wire format: high (within this checkout).
- Device-side rounding: unknown in this category.
