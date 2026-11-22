# Findings: measurement-logs contract (supla-cloud)

Category: cloud-history-icons · Research questions: RQ3 · Source root: `/home/lsawicki/Projects/CDV/supla/supla-cloud`
Read-only gathering. No network requests. No account data read (only code, tests, and the public OpenAPI file).
Paths below are relative to the supla-cloud root. Line numbers refer to the checked-out revision (HEAD 099f50f, 2026-10-20).

## F1. Route, version gate and base URL

- Route: `GET /api/{version}/channels/{channel}/measurement-logs`. Routes use the prefix `/api/{version}` (`config/routes.yaml:14-15`), and the route annotation is `src/Controller/Api/ChannelMeasurementLogsController.php:506`.
- The `version` value comes from `ApiVersions::fromRequest()` (`src/Model/ApiVersions.php:34-36`), which reads `$request->get('version', DEFAULT)`. Default is `2.1.0` (`ApiVersions.php:23`).
- The endpoint is refused below 2.2.0: `if (!ApiVersions::V2_2()->isRequestedEqualOrGreaterThan($request)) throw NotFoundHttpException` (`ChannelMeasurementLogsController.php:510-512`). So `/api/2.1.0/...` yields 404.
- Output format switches at 2.4.0: below 2.4 the PDO driver is set to stringify fetches (`ChannelMeasurementLogsController.php:516-518`), at 2.4 and above `adjustLogsFormat()` casts values (`:520-522`, `:552-629`).
- The mobile base `/api/3/` is above 2.4 (`ApiVersions::V3 = '3'`, `ApiVersions.php:22`; comparison via `version_compare`, `:27-32`), so typed output applies.
- Version header: `X-Accept-Version` is sent by the web frontend (`frontend/src/api/api.js:10`) and by the test helper (`tests/Integration/TestClient.php:24-25`). Where the header is mapped to the `version` attribute is not visible in this repo (FOSRest `versioning: true`, `config/packages/fos_rest.yaml:14`). Confidence on the header mapping: Medium. Path-based `/api/3/` is confirmed by the route prefix.

Confidence: High (route, gate, format switch). Medium (header mapping).

## F2. Query parameters

| Param | Behaviour | Evidence |
| --- | --- | --- |
| `afterTimestamp` | Unix seconds; `intval`; SQL `date > ?` (exclusive) | `ChannelMeasurementLogsController.php:512`, `:149`, `:101` |
| `beforeTimestamp` | Unix seconds; `intval`; SQL `date < ?` (exclusive) | `:513`, `:153`, `:104` |
| `order` | Only the exact string `ASC` gives ascending; anything else (incl. absent) gives `ORDER BY date DESC` | `:525`, `:142` |
| `limit` | Absent or `<= 0` becomes 10000 (`:138-139`); values above 10000 fail `Assertion::between(..., 0, 10000)` with HTTP 400 (`:170`, mapped by `ApiExceptionHandler` line 65-66) | see F3 for the doc conflict |
| `offset` | `intval`, no upper bound; `LIMIT ? OFFSET ?` | `:143`, `:171` |
| `logsType` | `default` (or absent) = per-function default table; `voltageHistory`, `powerActiveHistory`, `currentHistory`, `voltageAberrations` valid; legacy alias `voltage` = `voltageAberrations`; anything else 400 | `:707-721` (`getLogsType`), `:283` |

Notes:
- Both time bounds are exclusive. For cursor paging backwards, the cursor is the `date_timestamp` of the oldest row (the web app subtracts 300 s, see F7).
- `offset` and `beforeTimestamp` can be combined (test `testGetMeasurementLogsWithTimestampRangeAndOffset`, `tests/Integration/MeasurementLogs/ChannelMeasurementLogsControllerIntegrationTest.php:706-718`).

Confidence: High.

## F3. Limit: code, OpenAPI and tests disagree

- Code: default and maximum are 10000 (`ChannelMeasurementLogsController.php:59`, `:138-139`, `:170`). The integration test `testGettingLogsFromChannelWithManyLogs` expects 10000 items with no `limit` (`tests/.../ChannelMeasurementLogsControllerIntegrationTest.php:642-665`), which confirms the default.
- Annotation (served in the generated v3 spec): "from 1 to 5000", default 5000 (`ChannelMeasurementLogsController.php:436`).
- Static spec `config/supla-api-docs.yaml:372+`: "from 1 to 5000", default 5000.
- Test `testInvalidLimits` expects 4xx for `limit` 0, -1, 5001 (`...IntegrationTest.php:686-700`). The 5001 case fails as coded. The 0 and -1 cases are coded to become 10000 (`:138-139`), so they would return 200 on a loggable channel. The test uses `$this->deviceWithManyLogs->getChannels()[0]`, which is the RELAY/LIGHTSWITCH channel (setup list starts at `...IntegrationTest.php:171-172`). LIGHTSWITCH is not in the loggable list (`:213-227`), so the 4xx most likely comes from the function check, not from the limit. Confidence that the test does not test the limit: Medium-High (not executed).

Consequence for design: the real limit is 10000 per request as coded; treat the documented 5000 as stale.

## F4. Response envelope and headers

- Body: JSON array of log items, no envelope (`getMeasurementLogsAction`, `:509-550`).
- Headers (`:543-548`):
  - `X-Total-Count`: all rows for the channel and logsType, ignoring time filters. Computed with a second COUNT query only when a time filter is present (`:537-541`); otherwise equals X-Count.
  - `X-Count`: rows matching the time filters (`:542`).
  - `X-Min-Timestamp`, `X-Max-Timestamp`: min and max `date_timestamp` over the filtered set; set only when both are truthy (`:545-548`). Absent when there are no rows (test `testGettingLogsFromChannelWithNoLogs`, `...IntegrationTest.php:668-683`).
- Each request runs one COUNT(*) with MIN/MAX (`:88-117`), plus the optional second COUNT, plus the data query.

Confidence: High.

## F5. Ordering and dates

- `date` is stored as UTC datetime (`src/Entity/MeasurementLogs/*.php`, column type `stringdatetime`), converted to epoch seconds with `DatabaseUtils::getTimestampFunction` (`ChannelMeasurementLogsController.php:143` calls `DatabaseUtils::getTimestampFunction`; exact function is in `src/Utils/DatabaseUtils.php`, not read).
- Output key `date_timestamp` is integer seconds (`:552-629`).
- The integration test asserts ascending/descending ordering of timestamps (`...IntegrationTest.php:421-470`).

Confidence: High.

## F6. Loggable functions and response shape per function

Allowed list (400 otherwise): `ChannelMeasurementLogsController.php:213-227`:
HUMIDITYANDTEMPERATURE, THERMOMETER, HUMIDITY, ELECTRICITYMETER, IC_ELECTRICITYMETER, IC_GASMETER, IC_WATERMETER, IC_HEATMETER, THERMOSTAT, THERMOSTATHEATPOLHOMEPLUS, GENERAL_PURPOSE_MEASUREMENT, GENERAL_PURPOSE_METER.

Error for others: `Assertion::inArray` message "Cannot fetch measurement logs for channel with function <name>" (`:228-234`), HTTP 400.

Per-function output at version >= 2.4 (`adjustLogsFormat`, `:552-629`). Table name from `getLogsTableName` (`:177-210`). Column selection from `getMeasurementLogItemsAction` (`:246-349`).

| Function | logsType | Table | Keys (>= 2.4) | Types |
| --- | --- | --- | --- | --- |
| THERMOMETER | default | `supla_temperature_log` | date_timestamp, temperature | int, float |
| HUMIDITYANDTEMPERATURE | default | `supla_temphumidity_log` | date_timestamp, temperature, humidity | int, float, float |
| HUMIDITY | default | `supla_temphumidity_log` | date_timestamp, humidity | int, float (2.4 only, see F8) |
| ELECTRICITYMETER | default | `supla_em_log` | date_timestamp, phase1_fae, phase1_rae, phase1_fre, phase1_rre, phase2_fae, phase2_rae, phase2_fre, phase2_rre, phase3_fae, phase3_rae, phase3_fre, phase3_rre, fae_balanced, rae_balanced | int; each nullable (bigint in DB) |
| ELECTRICITYMETER | voltageHistory | `supla_em_voltage_log` | date_timestamp, phaseNo, avg, min, max | int, int, float, float, float |
| ELECTRICITYMETER | currentHistory | `supla_em_current_log` | date_timestamp, phaseNo, avg, min, max | same as above |
| ELECTRICITYMETER | powerActiveHistory | `supla_em_power_active_log` | date_timestamp, phaseNo, avg, min, max | same as above |
| ELECTRICITYMETER | voltageAberrations | `supla_em_voltage_aberration_log` | date_timestamp, phaseNo, countTotal, countAbove, countBelow, secBelow, secAbove, maxSecAbove, maxSecBelow, minVoltage, maxVoltage, avgVoltage, measurementTimeSec | int x9 + float x3 + int |
| IC_ELECTRICITYMETER / IC_GASMETER / IC_WATERMETER / IC_HEATMETER | default | `supla_ic_log` | date_timestamp, counter, calculated_value | int, float, float |
| THERMOSTAT / THERMOSTATHEATPOLHOMEPLUS | default | `supla_thermostat_log` | date_timestamp, on, measured_temperature, preset_temperature | int, bool, float, float |
| GENERAL_PURPOSE_MEASUREMENT | default | `supla_gp_measurement_log` | date_timestamp, open_value, close_value, avg_value, max_value, min_value | int, float x5 |
| GENERAL_PURPOSE_METER | default | `supla_gp_meter_log` | date_timestamp, value | int, float |

Evidence for each row:
- Table map: `:182-206`.
- Selects (`getMeasurementLogItemsAction`, `:237-345`): HUMIDITY/HUMIDITYANDTEMPERATURE `:250-260`; THERMOMETER `:261-271`; ELECTRICITYMETER `:272-297`; IC `:298-311`; THERMOSTAT `:312-322`; GP measurement `:324-334`; GP meter `:335-344`.
- Casts: `:552-629`.
- Entity column types: `src/Entity/MeasurementLogs/*LogItem.php`. E.g. `ImpulseCounterLogItem` counter and calculated_value are bigint non-null; `TemperatureLogItem` decimal(8,4); `ThermostatLogItem` `on` boolean non-null, decimals (5,2); `GeneralPurposeMeasurementLogItem` float; `ElectricityMeterLogItem` phase columns bigint nullable.

Units and scaling evidence (from the CSV exporter, which states the meaning):
- Electricity meter raw values are scaled by 100000: CSV divides each `*_fae`/`*_rae`/`*_fre`/`*_rre`/balanced field by 100000.00 and labels them kWh / kvarh (`src/Model/MeasurementCsvExporter.php:117-134`). The JSON endpoint does NOT divide (`ChannelMeasurementLogsController.php:272-297`, int cast only at `:576-586`). So JSON values are kWh x 100000 (integers). Confidence: High for the code; the unit inference is Medium (depends on the CSV labels being correct).
- Impulse counter `calculated_value` is divided by 1000 in SQL (`:304`, same in CSV `MeasurementCsvExporter.php:81`). Counter is raw.
- Voltage history and aberration values are decimal in DB (min/max/avg (5,2) for voltage, `ElectricityMeterVoltageLogItem.php`; (7,2) for aberrations, `ElectricityMeterVoltageAberrationLogItem.php`).

Confidence: High for keys and types; Medium for unit inferences.

## F7. Web app as reference client (supla-cloud frontend)

Not an app to copy; it documents how the cloud's own client pages through history. Evidence in `frontend/src/channels/history/channel-measurements-storage.js`:
- Initial load: `measurement-logs?order=DESC&limit=1000&logsType=...` (`:141`).
- Backfill: `measurement-logs?order=DESC&limit=2500&beforeTimestamp=<oldest date_timestamp - 300>&logsType=...` (`:162-164`), recursive until an empty page; progress uses `X-Total-Count` (`:167-168`). Cursor paging by time, not by offset.
- Local store: IndexedDB database named per channel, logsType, counterType and fill setting (`:14-24`), object store `logs` keyed by `date_timestamp` (`:27-31`). Rows are deduplicated by key.
- Expected sampling interval used by the chart: 600 s, or 180 s for `voltageHistory`, `currentHistory`, `powerActiveHistory` (`getExpectedInterval()`, same file).
- Charts aggregate client-side by minute, hour, day or month (`fetchDenseLogs`, `:106-139`).

Observation: `frontend/src/channels/channel-voltage-history.vue:235` sends `behforeTimestamp=` (typo). The server ignores unknown params, so that page requests without the bound. Confidence: High (typo visible); impact Low.

Confidence on the whole section: High.

## F8. Observed inconsistencies inside the cloud code

1. HUMIDITY at version 2.2 returns temperature too. The select is `'temperature, humidity'` for both HUMIDITY and HUMIDITYANDTEMPERATURE (`ChannelMeasurementLogsController.php:250-254`), and the key filtering exists only in the 2.4 branch (`:562-567`). Confidence: High.
2. CSV for ELECTRICITYMETER `currentHistory` and `powerActiveHistory` falls through to the default `supla_em_log` columns. `MeasurementCsvExporter.php:83-116`: only `voltageAberrations` and `voltageHistory` have their own branches; `else` builds the 14-column default export. No integration test covers those two CSV types (tests cover voltage aberration, voltage history and default electricity meter only, `...IntegrationTest.php:720-833`). Confidence: High (code), Medium (runtime not executed).
3. CSV does not apply `findTargetChannel`, so a relay with a related meter returns the JSON logs for the meter but the CSV endpoint refuses the relay (`src/Controller/Api/ChannelMeasurementLogsController.php:733-745` vs `:631-644`). Confidence: High.
4. Limit validation: see F3.

## F9. Deprecated and out-of-scope routes (found while reading)

- `GET /channels/{channel}/temperature-log-count`, `/temperature-and-humidity-count`, `/temperature-log-items`, `/temperature-and-humidity-items`: deprecated, return 404 for version >= 2.2 (`:353-420`). Not used by M2.
- `DELETE /channels/{channel}/measurement-logs`: requires `ROLE_CHANNELS_RW` and version >= 2.3 (`:673-676`, `:678`). Not read-only; excluded.
- Energy price log (`supla_energy_price_log`) is in the loggable table list for maintenance (`src/Command/CopyMeasurementLogsCommand.php:16-29`) but no measurement-logs route serves it. Confidence: High.

## Actor Relevance

No Actors section in the research plan. Not applicable.

## Rejected Information

| # | Information | Source | Why rejected | Re-include if |
| --- | --- | --- | --- | --- |
| 1 | Deprecated `temperature-log-count` / `-items` routes and their 404 behaviour for >= 2.2 | `ChannelMeasurementLogsController.php:353-420` | Deprecated; M2 targets API 3 | Client must support API < 2.2 |
| 2 | `DELETE /channels/{id}/measurement-logs` and `logsType` delete semantics | `ChannelMeasurementLogsController.php:673-718` | Write operation; M2 is read-only | Scope includes deleting history |
| 3 | Energy price log table and copy list | `src/Command/CopyMeasurementLogsCommand.php:16-29` | No route serves it; price and forecast are not M2 sensors | Energy price or forecast in scope |
| 4 | Server-side logger task intervals (600 s, 180 s) | `supla-core/supla-server/src/datalogger/*.cpp` | Belongs to category core-values; cited in cloudhist-scope-retention-openapi.md as cross-reference only | Logging cadence needed for a design decision (use core-values findings) |
| 5 | Web chart aggregation and rendering (`fetchDenseLogs`, chart strategies) | `frontend/src/channels/history/*` | Client rendering; belongs to the web app, not the mobile contract | Web UI parity is in scope |
| 6 | Voltage history CSV and download form links | `frontend/src/channels/history/channel-measurements-download-form.vue:71` | Download UX; covered by F6/F8 for the contract | Export feature in scope |
