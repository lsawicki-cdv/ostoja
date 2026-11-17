# Cross-source verification — sensors-and-history

Compares cloud code (contract), the two official apps (consumers), supla-core (meaning), Ostoja fixtures (account
evidence) and the web. No declarative conclusions: no transcripts or meeting notes were in scope.

## Agreements

| # | Finding | Sources that agree | Confidence |
| --- | --- | --- | --- |
| V1 | `measurement-logs` row shapes per function (thermometer, humidity, temp+humidity, EM with 12 phase fields + 2 balanced, IC counter + calculated_value, GPM, thermostat, per-phase history with phaseNo/min/max/avg) | `cloudhist-measurement-logs.md` F6; `android-app.md` §4a; `ios-history.md` §3 | High |
| V2 | `date_timestamp` is Unix seconds; `afterTimestamp`/`beforeTimestamp` in seconds | cloud F2/F5; android §4a-4b; ios §1 | High |
| V3 | Total row count comes from `X-Total-Count` | cloud F4; android §4b; ios §1 | High |
| V4 | EM energy raw integers / 100000 = kWh | cloud CSV exporter (F6); android AND-12; ios §4.1 (Medium there); core V3 extended `* 0.00001 kWh` | High (unit name Medium: from CSV label and core comment) |
| V5 | Logging cadence 10 minutes for temperature, IC, EM totals | core §5 (600 s); android comment `ChannelMeasurementsProvider.kt:114`; ios gap logic (600 s); cloudhist F5 | High |
| V6 | Wind, pressure, rain, binary sensors and containers have no history | cloud loggable list (F6, 400 otherwise); core §5 (no logger); android/ios (no history route, "unsupported function") | High |
| V7 | `channels_r` is enough for state, `measurement-logs` and user icons | cloudstate §5; cloudhist-scope F1 (role hierarchy `R → FILES`); apps set no scope (no contrary evidence) | High (code), Medium (runtime not executed) |
| V8 | Icons: base64 images via `include=images`, up to 4 light + 4 dark, dark falls back to light | cloudhist-user-icons F2/F3; android §7; ios §5, §7 | High |
| V9 | Neither app refreshes a user icon whose image changed in the cloud (download keyed by id only) | android §7; ios §7 | High (code) |
| V10 | Temperature/humidity "no reading" is −273 / −1 | core §3; android AND-05; ios key finding 2 | High |
| V11 | Battery is not a regular state field; apps read it from SRPC channel state | cloudstate §3 (`extendedState` only with flag); android AND-04; ios finding 16 | High (apps), Medium (cloud key names) |
| V12 | Function ids for fixtures match the cloud enum | ostoja-fixtures §1; cloudstate §2; core §1 | High |

## Contradictions and tensions

| # | Topic | Source A | Source B | Assessment |
| --- | --- | --- | --- | --- |
| X1 | `measurement-logs` limit | OpenAPI annotation, static yaml and public spec: 1-5000, default 5000 (`cloudhist-measurement-logs.md` F3; `charts-libraries.md` §5) | Controller and integration test: default and max 10000 (F3) | Code wins for behaviour (High). Both apps send 5000 explicitly, so either works; a request without `limit` gets 10000. |
| X2 | Loggable functions | Public/static spec: only THERMOMETER and HUMIDITYANDTEMPERATURE (`charts-libraries.md` §5) | Controller allows 12 functions (F6) | Static spec is stale (cloudhist-scope F6). High for the code list. |
| X3 | Flood sensor state key | Ostoja sanitiser allow-list expects `flooded` (`ostoja-fixtures.md` §2) | Cloud emits `hi` for all binary sensors, including FLOOD_SENSOR (`cloudstate-functions-and-states.md` §3) | Cloud wins (High). The recorded flood channels lost their `hi` key in sanitising; the M1 allow-list assumption is wrong for M2. |
| X4 | Rain scale | Cloud REST `value` = server double × 1000 (`RainChannelStateGetter.php:8-14`) | Android reads the SRPC double and divides by 1000 to show mm (`android-app.md` table) | Unresolved: the REST unit depends on what `getDoubleValue` returns for rain; no live sample. Low. |
| X5 | Smoke, CO, gas sensors | Android enum has SMOKE_SENSOR 1030, CARBON_MONOXIDE_SENSOR 1040 (`SuplaFunction.kt:95-96`; prior research lists GAS 1050) | Cloud checkout (2026-10-20) and core checkout (2026-06-20) have no such constants (cloudstate §2, core §1) | Probably newer than the cloud checkout; whether the engineer's cloud serves them is unknown. Medium. |
| X6 | Simple EM energy scale | proto.h header `* 0.01 kW` | Extended V3 `* 0.00001 kWh`, used by the server and the cloud state divisors | REST uses the extended form (cloudstate-meters §1); simple form irrelevant to REST. Medium. |
| X7 | Temperature/humidity sentinel in REST | Core emits −273 / −1 as values | Cloud state getters pass raw floats with no mapping (cloudstate §3), unlike wind/pressure (−1 → null) | REST probably returns −273 / −1 numbers for "no reading"; clients must treat them as missing. Medium (not observed live). |
| X8 | Icon request batch size | Android 4 ids per request | iOS 10 ids per request | Client choice; no cloud limit found. Informational. |
| X9 | `afterTimestamp` exclusive vs app watermark | Cloud: `date > ?` (cloudhist F2) | Both apps continue from the max timestamp of the previous page | Rows sharing that second beyond a page boundary (per-phase history) can be skipped (android AND-24). Medium. |
| X10 | IC zero value | Android formatter treats exact 0.0 as invalid (AND-16) | Cloud and core treat 0 as a valid count | App quirk; Medium. |

## Missing information

- Live payloads for M2 functions on the engineer's account (which functions exist, meter state, icon fields): no
  recording was done; the sanitiser would drop them anyway (`ostoja-fixtures.md` §2-3).
- REST battery key names (cloud evidence is mocks and fixtures only).
- Unit names for electricity power and energy in REST state (divisors only).
- `batteryHealth` scale; WEATHER_STATION payload.
- Flutter chart performance data; Syncfusion licence text.

## Declarative Conclusions

None: no local source in scope contained speaker statements.
