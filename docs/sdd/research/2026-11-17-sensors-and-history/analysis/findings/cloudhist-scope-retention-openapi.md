# Findings: scopes, retention, logging pipeline and OpenAPI (supla-cloud)

Category: cloud-history-icons · Research questions: RQ3, RQ4 · Source root: `/home/lsawicki/Projects/CDV/supla/supla-cloud`
Read-only gathering. No network requests. Paths are relative to the supla-cloud root.

## F1. Required OAuth scope per history and icon route (answer to "is channels_r enough?")

| Route | Role annotation | Scope that grants the role | channels_r sufficient? |
| --- | --- | --- | --- |
| GET `/channels/{id}/measurement-logs` | `ROLE_CHANNELS_R` (`ChannelMeasurementLogsController.php:507`) | `channels_r` | Yes |
| GET `/channels/{id}/measurement-logs-csv` | `ROLE_CHANNELS_FILES` (`:734`) | `channels_files` directly, or `channels_r` via hierarchy | Yes (hierarchy) |
| GET `/user-icons`, `/user-icons/{id}` | `ROLE_CHANNELS_R` (`UserIconController.php:224`, `:251`) | `channels_r` | Yes |
| GET `/user-icons/{id}/{imageIndex}` | `ROLE_CHANNELS_FILES` (`UserIconController.php:266`) | `channels_files`, or `channels_r` via hierarchy | Yes (hierarchy) |

Mechanics:
- Header token: role = `ROLE_` + upper-cased scope name (`src/Auth/SuplaOAuth2Authenticator.php:86-89`). `channels_r` gives `ROLE_CHANNELS_R`.
- Role hierarchy: `ROLE_CHANNELS_RW: ROLE_CHANNELS_R` (`config/packages/security.yaml:79`), `ROLE_CHANNELS_R: ROLE_CHANNELS_FILES` (`:80`). So `channels_r` implies `ROLE_CHANNELS_FILES`.
- Scope registry: `channels_files` is a known scope (`src/Auth/OAuthScope.php:142`; `getSupportedScopes` at `:128-130`). `channels_r`/`channels_rw` come from the generated list (`:147-163`).
- Query-string token: `access_token` in the URL is accepted only if the token contains `channels_files` (`SuplaOAuth2Authenticator.php:97-104`). Not relevant to header auth.
- The cloud's own scope description says `channels_files` covers "measurements history, user icons" (`src/Controller/DefaultController.php:98`). Under the hierarchy, `channels_r` already includes that role.
- The web app issues a separate `channels_files` download token for the WEBAPP client type (`src/Auth/SuplaOAuth2.php:~101-107`) and excludes it from the token list (`src/Controller/Api/OAuthController.php:231`). This is a webapp mechanism; a PAT does not get it.

Confidence: High for the role mapping and hierarchy (code). Medium-High for runtime (the hierarchy is applied by Symfony `is_granted`; not executed here).

The PAT scope set in the project (`channels_r`, `channels_ea`, `locations_r`) is enough for all four routes above, according to the code. No `channels_files` is needed for header-based requests.

## F2. Retention (cloud-side deletion)

Configured in `src/DependencyInjection/Configuration.php:109-115` and environment defaults in `config/packages/supla.yaml:41-44, 71-75`:

| Key | Default (days) | Env variable | Table |
| --- | --- | --- | --- |
| em_voltage_aberrations | 180 | SUPLA_MEASUREMENT_LOGS_RETENTION_DAYS_EM_VOLTAGE_ABERRATIONS | supla_em_voltage_aberration_log |
| em_voltage | 90 | ..._EM_VOLTAGE | supla_em_voltage_log |
| em_current | 90 | ..._EM_CURRENT | supla_em_current_log |
| em_power_active | 90 | ..._EM_POWER_ACTIVE | supla_em_power_active_log |

- The only cloud job that deletes by age is `DeleteOldMeasurementLogsCommand` (`src/Command/Cyclic/DeleteOldMeasurementLogsCommand.php:48-51`), which deletes rows where `date < (UTC today - N days)` (`:54-62`). It runs once a day at `02:20` by the `shouldRunNow` check (`:70-72`).
- No retention is configured in the cloud for temperature, humidity, electricity meter (default), impulse counter, thermostat, or general-purpose logs. A grep for `retention` across the repo (excluding tests and frontend) found only the four keys above. Consequence: for those tables the cloud keeps history indefinitely, unless the TSDB side has its own policy (not in this repo; `docker-compose.yml:16-23` runs `timescale/timescaledb:2.20.1-pg17` with no retention setting visible). Confidence: High (cloud code), Medium (TSDB side unknown).
- Test coverage: `tests/Integration/Command/Cyclic/DeleteOldMeasurementLogsCommandIntegrationTest.php` exists (not read in detail).

Confidence: High.

## F3. Orphan cleanup

- `DeleteOrphanedMeasurementLogsCommand` runs daily at `01:20` (`src/Command/Cyclic/DeleteOrphanedMeasurementLogsCommand.php:74-76`). It removes rows whose `channel_id` is no longer in `supla_dev_channel` (`:33-37`), for each table in `CopyMeasurementLogsCommand::LOG_TABLES` that has a `channel_id` column (`:44-71`).
- The table list is in `src/Command/CopyMeasurementLogsCommand.php:16-29` (12 tables, including `supla_energy_price_log`, which has no channel_id and is skipped).

Confidence: High.

## F4. Logs database selection and copy path

- Config key: `DATABASE_FOR_LOGS` (`config/packages/doctrine.yaml:9`; test env sets `mariadb`, `.env.test:10`).
- `MeasurementLogsEntityManagerProvider` maps `mariadb` to the `logs_mariadb` entity manager and `tsdb` to `logs_tsdb`; any other value throws (`src/Model/MeasurementLogsEntityManagerProvider.php:9-31`). `isTsdb()` / `isMariaDb()` helpers exist (later in the same file).
- In tsdb mode, `MoveNewMeasurementLogsCommand` runs every 5 minutes (`getIntervalInMinutes() = 5`, `src/Command/Cyclic/MoveNewMeasurementLogsCommand.php:71-73`). It selects up to `--batch-size` (default 500) rows per table where `date > NOW() - 3 DAY`, ordered by date ascending (`:40-62`), inserts them into TSDB with INSERT IGNORE, then deletes the MariaDB copies one by one (`:54-62`).
- Observations (inference, not run):
  - One batch per table per run means at most ~500 rows per table per 5 minutes. For a table fed by N channels at one row per 600 s, the sustainable N is about 1000 channels per table before a backlog forms (500 rows / 5 min = 100 rows/min; N channels / 10 min = N/10 rows/min). Confidence: Low-Medium; depends on how the cyclic runner invokes the command.
  - Rows older than 3 days at the time of a run are never selected by this query (`:45`). If a backlog grows past 3 days, those rows are not moved. Confidence: Medium (reading of SQL).
- Read path: the measurement-logs controller uses the logs entity manager chosen by `DATABASE_FOR_LOGS` (constructor, `ChannelMeasurementLogsController.php:75-84`).

Confidence: High for mechanics; Low-Medium for the throughput inference.

## F5. Logging frequency (cross-reference only, owned by core-values category)

The cloud does not write measurement rows. The writers are the server-side cyclic tasks in `supla-core/supla-server/src/datalogger/`. Task intervals found by grep (`task_interval_sec`):

| Logger | Interval (s) | Evidence |
| --- | --- | --- |
| temperature | 600 | `temperature_logger.cpp:41` |
| impulse counter | 600 | `impulse_logger.cpp:38` |
| total energy | 600 | `total_energy_logger.cpp:41` |
| HP thermostat | 600 | `hp_thermostat_logger.cpp:40` |
| general purpose measurement | 600 | `general_purpose_measurement_logger.cpp:43-45` |
| general purpose meter | 600 | `general_purpose_meter_logger.cpp:43-45` |
| voltage aberration | 600 | `voltage_aberration_logger.cpp:30-32` |
| voltage | 180 | `voltage_logger.cpp:28` |
| current | 180 | `current_logger.cpp:28` |
| power active | 180 | `power_active_logger.cpp:28` |

- Not located in this pass: the base electricity-meter logger that writes `supla_em_log` (the abstract class is `abstract_electricity_logger.*`, which defines no interval in the grep). Gap.
- The web app uses the same 600 s / 180 s values as its expected sampling interval (`frontend/src/channels/history/channel-measurements-storage.js`, `getExpectedInterval()`). That is a client-side agreement, not a contract.
- Whether the task interval equals the actual insert cadence depends on the core-values findings (not verified here).

Confidence: High (interval constants). Medium (that these constants define the cadence).

## F6. OpenAPI sources and their accuracy

Two OpenAPI documents exist in the cloud:

1. Static file `config/supla-api-docs.yaml`, served at `/api-docs/supla-api-docs.yaml` (`src/Controller/DefaultController.php:73-78`). Declares `info.version: 2.3.0` and `servers: /api/v2.3.0` (`config/supla-api-docs.yaml:1-7`). Hand-maintained.
2. Generated document served at `/api-docs/supla-api-docs-v3.yaml` (`DefaultController.php:120-135`). Built at request time with `Generator::scan` over `src/Controller`, `src/Enums` and `src/Model` (`:128-132`). Cached per version in production. Reflects the `@OA` annotations in the controllers. The annotations are the source for the findings in cloudhist-measurement-logs.md and cloudhist-user-icons.md.

Comparison for the history and icon paths:

| Item | Static yaml (2.3.0) | Annotations (generated v3) | Code |
| --- | --- | --- | --- |
| `measurement-logs` supported functions | THERMOMETER and HUMIDITYANDTEMPERATURE only (`config/supla-api-docs.yaml:382-383`) | Multiple logsType entries in the `oneOf` (`ChannelMeasurementLogsController.php:~440-500`) | 12 function classes (`:213-227`) |
| `limit` | 1 to 5000, default 5000 (`yaml:390-393`) | 1 to 5000, default 5000 (`:436`) | 10000 default and max (`:59`, `:138-139`, `:170`) |
| Query params | `limit`, `offset` only | `afterTimestamp`, `beforeTimestamp`, `order`, `logsType`, `limit`, `offset` (`:~430-437`) | same as annotations |
| Response headers | `X-Total-Count` only (`yaml:403-405`) | `X-Total-Count`, `X-Count`, `X-Min-Timestamp`, `X-Max-Timestamp` (`:~440-443`) | same as annotations (`:541-548`) |
| `measurement-logs-csv` supported functions | THERMOMETER and HUMIDITYANDTEMPERATURE (`yaml:336-337`) | `logsType` enum, no function list | 7 function groups (`MeasurementCsvExporter.php:68-170`) |
| `/user-icons` path | Present; `function`, `ids`, `include` params (`yaml:1243-1280`) | Present (`UserIconController.php:212-225`) | |
| `/user-icons/{id}/{imageIndex}` | No `dark` query parameter (`yaml:1335-1357`) | `dark` query parameter (`UserIconController.php:262`) | `dark` read at `:270` |
| `POST /user-icons` response schema | Refers to `AccessIdentifier` (copy error, `yaml:1320`) | `UserIcon` (`:88`) | |
| `UserIcon.id` description | "Schedule identifier" (copy error, `yaml:2384`) | n/a | |

Confidence: High for the differences (direct reading). The static file is clearly stale for the history contract and should not be used as the source.

Notes:
- The `/api/v2.3.0` server URL in the static file is not what clients use (`/api/3/`).
- The annotation description for the generated v3 API lists `channels_files` for downloads (`DefaultController.php:98`).

## F7. Client usage observed in the web app (cross-check only)

- Browser downloads use `access_token` in the URL, via `withDownloadAccessToken` (`frontend/src/common/filters.js:13-16`) for the CSV links (`frontend/src/channels/history/channel-measurements-download-form.vue:71`) and the icon images. These require `channels_files`, see F1.
- The web app calls the CSV endpoint with `logsType=voltage`, the legacy alias (`frontend/src/channels/channel-voltage-history.vue:6`). Alias supported by `getLogsType` (`ChannelMeasurementLogsController.php:707-721`).
- The web app deletes history per phase with `DELETE measurement-logs?logsType=voltage&phase=N` (`frontend/src/channels/channel-voltage-history.vue:362`). Write path, not relevant to M2.

Confidence: High.

## F8. Tests that define the contract (index only)

- `tests/Integration/MeasurementLogs/ChannelMeasurementLogsControllerIntegrationTest.php` (988 lines). Covers version switch (V22 strings, V24 typed), per-function shapes, counts and headers, timestamp ranges, CSV for voltage aberrations, voltage history, and electricity meter. Not read line-by-line in this pass beyond the cases cited in the other findings files.
- `tests/Integration/Command/Cyclic/DeleteOldMeasurementLogsCommandIntegrationTest.php` and `DeleteOrphanedMeasurementLogsCommandIntegrationTest.php`: retention and orphan jobs (not read).
- No test for user-icon endpoints was found by name in this pass (`tests/` grep for `user-icons` not run). Gap.

## Gaps and not verified

- No runtime execution (no PHP run, no test run, no request to any Supla cloud).
- FOSRest header-to-version mapping (`X-Accept-Version`) is in vendor code, not in this repo; not verified.
- Symfony `Cache-Control` output for the icon route: annotation read, header not checked.
- `Gumlet\ImageResize` accepted input formats: not verified.
- `DatabaseUtils::getTimestampFunction` exact SQL: not read.
- Rate limiting (`src/EventListener/ApiRateLimit/ApiRateLimitListener.php`) could affect polling or download pace; not read.
- TSDB-side retention, if any, is outside this repo.
- Electricity-meter base logger interval (`supla_em_log` writer): not located.

## Actor Relevance

No Actors section in the research plan. Not applicable.

## Rejected Information

| # | Information | Source | Why rejected | Re-include if |
| --- | --- | --- | --- | --- |
| 1 | Web app's IndexedDB schema and upgrade code | `frontend/src/channels/history/channel-measurements-storage.js:14-31` | Client persistence; belongs to the app categories (android/ios/ostoja) for comparison | Client cache design is in scope (app categories cover Android and iOS) |
| 2 | Cloud-side deletion of history by user request (`DELETE measurement-logs`) | `ChannelMeasurementLogsController.php:673-718` | Write path | Deleting history in scope |
| 3 | Orphan cleanup timing and table list | `src/Command/Cyclic/DeleteOrphanedMeasurementLogsCommand.php` | Operational; not visible to a client | Operating a self-hosted cloud is in scope |
| 4 | Electricity meter CSV unit labels and data export UX | `src/Model/MeasurementCsvExporter.php:60-134` | Export feature; scaling facts already recorded in cloudhist-measurement-logs.md F6 | Export feature in scope |
| 5 | Scene and channel-group icon references | `src/Serialization/SceneSerializer.php:53`, `IODeviceChannelGroupSerializer.php:49` | M4 scope | Scenes or groups in scope |
| 6 | Logger task intervals for non-M2 loggers (total energy, HP thermostat) | `supla-core/supla-server/src/datalogger/total_energy_logger.cpp:41`, `hp_thermostat_logger.cpp:40` | Functions not in M2 | Energy totals or HP thermostat in scope |
