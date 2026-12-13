# Cross-source verification

## Cross-checks

| # | Claim | Sources that agree | Confidence |
| --- | --- | --- | --- |
| V1 | REST state has `heating` and `cooling` booleans for 420 and 422 | cloud-rest (getter and OpenAPI), ostoja-today (420 fixtures carry both keys) | High |
| V2 | They are the HVAC value flags HEATING (bit 2) and COOLING (bit 3), meaning the output is on now, not the mode | core-proto (`proto.h:869`, `:871`), cloud-rest (`HvacIpcValueFlags.php:39-40`), official-apps (Android and iOS flag enums), public-docs (#752) | High |
| V3 | The mode bit COOL (bit 10) is not "cooling now" | core-proto (`proto.h:884`); official-apps (HEAT_OR_COOL imported, not used for the indicator) | High |
| V4 | Offline state has no heating or cooling key | cloud-rest (`ChannelStateGetter.php:70-78`); matches Ostoja's existing `{connected:false}` handling (CLAUDE.md) | High |
| V5 | Setpoints are integer hundredths of a degree on the wire | core-proto (`proto.h:918-921`), cloud-rest (executor `round($v*100)`), public-docs (#749, #739) | High |
| V6 | No step, precision or resolution field for thermostats in config or value | core-proto (grep of `proto.h`), cloud-rest (grep of `src`), official-apps (config classes), ostoja-today (fixture config keys) | High |
| V7 | The cloud accepts any value in range and rounds it to 0.01 °C; it has no step check | cloud-rest (both executors); core-proto (no rounding downstream) | High for the code; not run live |
| V8 | Supla's own clients step by 0.1 °C and round to tenths | official-apps (Android `TemperatureCorrection.kt`, iOS `TemperatureChangeStep.swift`), cloud-rest (web UI `hvac-setpoints-setter.vue`) | High |
| V9 | Ostoja hard-codes 0.5 °C in one constant used by all thermostat and schedule steppers | ostoja-today (`temperature_dial.dart:8` and its users) | High |

## Contradictions

- **C1: is "heating" gated by `isOn`?**
  - The supla-server helpers `is_heating()` and `is_cooling()` require `IsOn > 0` (core-proto).
  - The Home Assistant mapping and the state webhook use the flag alone (core-proto).
  - The cloud REST getter uses the flag alone; its test data has `heating: true` with mode OFF (cloud-rest).
  - Android's detail screen requires `isOn`; its list icon and iOS's list icon do not (official-apps).
  - **Resolution:** not resolved by the sources. The REST key is the raw flag. Whether it ever reads true while the
    thermostat is off depends on the device. It is an open question for the design: trust the flag, or also require a
    mode other than OFF.
- **C2: which flag wins when both are set?** iOS detail prefers heating, while Android list prefers cooling
  (official-apps). Not resolved; a design choice.
- **C3: unit drift in public docs.** Issue #739 gives a 0.01 multiplier but an example `histeresis: 2`
  (public-docs). The code is authoritative: the cloud translates the constraints to degrees, rounded to 2 decimals
  (cloud-rest). Resolved in favour of the code.
- **C4: `HVAC_SET_TEMPERATURE` on 422.** The cloud's executor accepts it on 422, but 422's `possibleActions` lists
  only `HVAC_SET_TEMPERATURES` (cloud-rest). Ostoja already uses `HVAC_SET_TEMPERATURES` for 422
  (thermostat-modes design). Noted, no conflict for Ostoja.

## Missing information

- **Device firmware.** Whether each real device type sets HEATING and COOLING, and whether it rounds below 0.1 °C.
  Firmware was not read; the only device-side mapping in supla-core is the heat-pump decorator.
- **A live reading.** A live `heating: true` reading was never seen: every fixture value is `false`. A read-only
  `GET /channels/states` while a thermostat heats would confirm it. That is a check to plan, not research.
- **Floating-point noise.** ostoja-today reasons, without running it, that `round(x / 0.1) * 0.1` can give values
  such as 21.200000000000003. The cloud rounds to 0.01 anyway, and the pending tolerance is 0.05 °C, so the effect is
  on display and equality only.

## Declarative conclusions

None. Every source is code, protocol headers or issue text written by Supla developers; no transcripts or interviews.
