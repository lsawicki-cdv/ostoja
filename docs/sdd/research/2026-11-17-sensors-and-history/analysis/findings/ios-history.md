# iOS findings: measurement history, storage, aggregation and charts (RQ3, app behaviour)

Source root: `/home/lsawicki/Projects/CDV/supla/supla-ios` (paths relative to this root, `SUPLA/...` unless stated).
Category: `ios-app` (prefix `ios-`). Scope: how the official iOS app downloads `measurement-logs`, stores it, aggregates
it and draws charts. Cloud-side retention, frequency and scope are owned by `cloud-history-icons`; they are not
confirmed here. Behaviour and data shapes only; no code is copied.

Method: Grep for the endpoint strings and history use cases, then bounded reads of the download base class, the
per-function subclasses, the repositories, the aggregation enum and the chart view. No network requests were made.

## 1. Endpoints the iOS app calls

All requests go through the app's OAuth session helper (`Core/Infrastructure/RequestHelper.swift:50-55`). The iOS
repository does not declare an OAuth scope list; the scope the session token carries is not visible in this repo
(Confidence: Medium for "not visible", High for the code path).

| Use | URL template (path after host) | Evidence |
| --- | --- | --- |
| Initial probe: total count and two oldest rows | `/api/3/channels/{id}/measurement-logs?order=ASC&limit=2&offset=0` (optional `&logsType=`) | `Core/Networking/SuplaCloud/SuplaCloudService.swift:502`, `buildInitialMeasurementsUrl` at 462-471 |
| Incremental page | `/api/3/channels/{id}/measurement-logs?order=ASC&limit=5000&afterTimestamp=<unix seconds>` (optional `&logsType=`) | `SuplaCloudService.swift:504`, `buildMeasurementsUrl` at 452-460 (logsType at 456) |
| Latest row at or before a timestamp (baseline for deltas) | `/api/3/channels/{id}/measurement-logs?order=DESC&limit=1&beforeTimestamp=<unix seconds>` | `SuplaCloudService.swift:506`, `buildFirstMeasurementBeforeUrl` at 473-477 |

`logsType` values used by the app: `voltageHistory`, `currentHistory`, `powerActiveHistory`
(`Model/CloudApi/Measurements/HistoryMeasurement.swift`, enum `HistoryMeasurementType`). These are used only for the
per-phase electricity history (voltage, current, power active), via `Repositories/Measurements/VoltageMeasurementItemRepository.swift:99,103`
and the matching current and power-active repositories.

Paging model: the app does not use `offset` for paging. It uses a watermark on `afterTimestamp`, starting from the
newest locally stored timestamp, and stops when a page is empty (`UseCase/Channel/LogDownload/BaseDownloadLogUseCase.swift:152-~180`).
Timestamps are sent as whole Unix seconds (`Int(...)` in `SuplaCloudService.swift:456,468`). Whether `afterTimestamp`
is inclusive or exclusive on the server was not verified here (cloud category).

Total count: read from the `X-Total-Count` response header of the probe call, with a lower-case fallback
(`BaseDownloadLogUseCase.swift:189-192`). The probe also returns the two oldest rows, used for the cleanup check
(section 2).

Confidence: High (URL templates and the watermark loop are read directly). Page size 5000 is the app's request value;
the server's maximum was not checked here.

## 2. Download algorithm (base class, used by most functions)

Entry: `DownloadChannelMeasurementsUseCase.swift:73` (`startDownload`) chooses the subclass by channel function and
data type; the work runs in a detached task per channel and data type with a working-list guard
(`DownloadChannelMeasurementsUseCase.swift:169-~200`). Progress is emitted as started, in-progress (fraction), finished
or failed. A failure is logged and reported; no retry was found in this path.

Base class steps (`UseCase/Channel/LogDownload/BaseDownloadLogUseCase.swift`):

1. Probe (`loadInitialMeasurements`, line 55): call the probe URL; require HTTP 200; read `X-Total-Count`; decode the two rows.
2. Cleanup decision (`checkCleanNeeded`, line 83):
   - If the probe returned no rows, delete all local rows for the channel and server.
   - If there are no local rows, no cleanup.
   - Otherwise compare the local oldest timestamp with each probe row. If any probe row is within 1800 seconds
     (constant at line 21) of the local oldest timestamp, no cleanup. If none is, delete all local rows for the channel
     and server, then re-import everything. This is the app's way to detect a cloud-side history reset or retention cut.
   - Voltage, current and power-active turn this check off (`DownloadVoltageLogUseCase.swift:29`
     `cleanupHistoryWHenOldestDiffers` is false; the default in the base class is true, `BaseDownloadLogUseCase.swift:25`).
3. Skip check (`performImport`, around line 144): if the local count equals the remote total and no cleanup was done,
   skip with the message "Database and cloud has same size". Note: for electricity and impulse counters the local count
   includes synthesised rows (section 4), so the counts may never match and the import loop runs and finds nothing
   new. This is an observation from the code; the effect was not run.
4. Import loop (`iterateAndImport`, line 152): start from the local newest timestamp (`findMaxTimestamp`), request a page
   with `afterTimestamp`, store it, advance the watermark to the newest stored timestamp, and report progress as
   imported over (remote total minus local count at start). Stop on an empty page or when the operation is disposed.

Electricity meter and impulse counter override the loop (different baseline logic, section 4):
`UseCase/Channel/LogDownload/DownloadElectricityMeterLogUseCase.swift:32-86` and
`DownloadImpulseCounterLogUseCase.swift:34-~70`.

Per-function subclass map (`UseCase/Channel/LogDownload/`): Temperature, TempHumidity, GeneralPurposeMeasurement,
GeneralPurposeMeter, Humidity, ElectricityMeter, ImpulseCounter, Voltage, Current, PowerActive, ThermostatHeatpol.
Confidence: High.

Function-level gating (`DownloadChannelMeasurementsUseCase.swift:73-100`): THERMOMETER, HUMIDITYANDTEMPERATURE,
GENERAL_PURPOSE_MEASUREMENT, GENERAL_PURPOSE_METER, electricity meters (four data types), IC meters, HUMIDITY and
THERMOSTAT_HEATPOL are downloaded. Any other function raises "unsupported function" (line 99). So pressure, wind,
rain and binary or on/off sensors have no history download on iOS.

## 3. Wire shapes per logged function (as decoded by the app)

All timestamps are decoded as Unix seconds into `Date` (`Model/CloudApi/SuplaCloudClient.swift:26-33`). Field names
below are the decoded names; the JSON key names are the same snake-case names used in the decoders.

| Function (app) | Cloud model | Fields (type, nullability) | Evidence |
| --- | --- | --- | --- |
| Thermometer | TemperatureMeasurement | `date_timestamp`, `temperature` (Double, required) | `Model/CloudApi/Measurements/TemperatureMeasurement.swift` |
| Temperature and humidity | TemperatureAndHumidityMeasurement | `date_timestamp`, `temperature`, `humidity` (Double, required) | `TemperatureAndHumidityMeasurement.swift` |
| Humidity | HumidityMeasurement | `date_timestamp`, `humidity` (Double, required) | `HumidityMeasurement.swift` |
| General purpose measurement | GeneralPurposeMeasurement | `date_timestamp`, `avg_value`, `min_value`, `max_value`, `open_value`, `close_value` (Double, required) | `GeneralPurposeMeasurement.swift` |
| General purpose meter | GeneralPurposeMeter | `date_timestamp`, `value` (Double, required) | `GeneralPurposeMeter.swift` |
| Electricity meter | ElectricityMeasurement | `date_timestamp`; per phase 1-3: `phaseN_fae`, `phaseN_rae`, `phaseN_fre`, `phaseN_rre`; plus `fae_balanced`, `rae_balanced` (Double, all optional) | `ElectricityMeasurement.swift` |
| Voltage, current, power active (per phase history) | HistoryMeasurement | `date_timestamp`, `phaseNo` (Int), `avg`, `min`, `max` (Double) | `HistoryMeasurement.swift` |
| Impulse counter | ImpulseCounterMeasurement | `date_timestamp`, `counter` (Int64), `calculated_value` (Double) | `ImpulseCounterMeasurement.swift` |
| Thermostat (heatpol) | ThermostatMeasurement | `date_timestamp`, `measured_temperature`, `preset_temperature` (Double) | `ThermostatMeasurement.swift` |

Electricity values are converted by the app: each non-nil raw value divided by 100 000 gives kWh
(`Core/Extensions/Double+Ext.swift:74-77`, used in `Repositories/Measurements/ElectricityMeasurementItemRepository.swift:163-~200`).
The raw unit (0.00001 kWh per count) is inferred from this constant; confirm in the cloud category. Confidence: Medium.

Response header used: `X-Total-Count` only (section 2). The app reads no other headers.

## 4. Local storage and derived values

Storage: Core Data entities per function (`SATemperatureMeasurementItem`, `SATempHumidityMeasurementItem`,
`SAHumidityMeasurementItem`, `SAGeneralPurposeMeasurementItem`, `SAGeneralPurposeMeterItem`, `SAElectricityMeasurementItem`,
`SAImpulseCounterMeasurementItem`, voltage/current/power-active items, thermostat items). Every row carries `channel_id`
(remote id), `server_id` (the profile's server), `date` and date parts, and the value columns
(`Repositories/Measurements/TemperatureMeasurementItemRepository.swift`, `storeMeasurements` and queries; the same
pattern is used across `Repositories/Measurements/`). Rows are keyed by channel and server, so a second server or profile
keeps its own history.

Temperature-style functions store raw cloud rows (value as NSDecimalNumber). Electricity, impulse counter and GPM meter
store derived values, described next.

### 4.1 Electricity meter: per-interval differences

- Each stored row holds the difference from the previous sample for each phase and energy type, not the cumulative
  reading (`ElectricityMeasurementItemRepository.swift:163-~200`, `diff` at line 276-296).
- Gaps longer than twice the aggregation constant for "minutes" (600 s, so 1200 s) are split: the difference is
  divided by the number of missing 10-minute slots, and synthetic rows are created for the missing slots, marked
  `calculated`, in `generateMissingEntities` (`ElectricityMeasurementItemRepository.swift:177`).
- The baseline for the first delta is the latest cloud row before the local newest timestamp plus one second
  (`DownloadElectricityMeterLogUseCase.swift:88-96`, `beforeTimestamp: afterTimestamp + 1`).
- The local "oldest" lookup (`findOldestEntity`, `ElectricityMeasurementItemRepository.swift:98-~110`) orders by date
  descending with fetch limit 1. Its name says oldest; it returns the newest row. Confidence: High.
- After a download, the app refreshes the aggregated value for channels that use it
  (`DownloadElectricityMeterLogUseCase.swift:78`, `onDownloadFinished`).

### 4.2 Impulse counter: per-interval increments

- The cloud gives a cumulative `counter` and `calculated_value`. The app stores increments between consecutive samples
  (`ImpulseCounterMeasurementItemRepository.swift:191-~215`, `createEntityAndComplementMissing`).
- Reset detection (line 207): `reset` is set when the counter difference is negative and its absolute value is
  greater than 10% of the difference itself. Because the difference is negative, that test reduces to "the difference
  is negative". The 10% test on the previous value, used for GPM meters (section 4.3), is not applied here. Code-derived;
  Confidence: High for the reduction.
- When a reset is flagged or the difference is negative, the increment is zero (line 209).
- Gaps longer than 1200 s are spread over the missing 10-minute slots, with the same `calculated` flag
  (`ImpulseCounterMeasurementItemRepository.swift:217-232`, `generateMissingEntities` at line 237).
- The base `storeMeasurements` for impulse counters is intentionally not implemented (`ImpulseCounterMeasurementItemRepository.swift:105-107`);
  the subclass uses the variant with the latest-item baseline (lines 130-163).
- The `calculated_value` increments are summed for the summary card and the chart
  (`UseCase/Channel/MeasurementsProvider/ImpulseCounterMeasurementsProvider.swift`, `aggregatingImpulseCounter`).

### 4.3 General purpose meter: per-interval increments with counter type

- Stored value is the difference between samples. Counter type comes from the channel configuration:
  always-increment, always-decrement, or increment-and-decrement
  (`Repositories/Measurements/GeneralPurposeMeterItemRepository.swift:183-200`).
- Always-increment: reset when the drop is larger than 10% of the previous value; negative differences give zero.
  Always-decrement: mirror image. Increment-and-decrement: the raw difference is kept.
- Gap handling is the same family as sections 4.1 and 4.2 (`createEntityAndComplementMissing`).

### 4.4 Measurement-only functions

Temperature, temperature-and-humidity, humidity, GPM measurement and thermostat rows are stored as received (no
difference, no gap fill). Aggregation is done on read (section 5).

### 4.5 Retention on the device

No pruning by age was found in the download path. Local rows are removed only by: the cleanup decision (section 2),
explicit delete use cases (`UseCase/Channel/DeleteChannelMeasurementsUseCase.swift`, not read in detail), and
profile or channel deletion. Confidence: Medium (absence in the files searched).

## 5. Aggregation on the device

Reads: `findMeasurements(remoteId, serverId, startDate, endDate)` returns all local rows in the date window, ordered by
date (for example `TemperatureMeasurementItemRepository.swift:27` (protocol) and its implementation). Aggregation then runs in memory in the
chart's measurements provider (`UseCase/Channel/MeasurementsProvider/`).

Aggregation levels (`Model/Chart/ChartDataAggregation.swift`):

- Cases: minutes, hours, days, months, years, plus three rank modes (rank of hours, weekdays, months) used only by
  the electricity meter (lines 25-33).
- Nominal length used for gap logic and for "between" checks: minutes 600 s, hours 3600 s, days 86400 s, months
  2 592 000 s, years 31 536 000 s (lines 37-43). "Minutes" therefore means raw rows, with the app's assumption of a
  10-minute spacing for gap detection.
- Bucket anchor for a group (`groupTimeProvider`, line 96-104): hours use the middle of the hour, days use noon,
  months use the middle of the month, years use the middle of the year. Raw "minutes" use the row time.
- Grouping key (`aggregator`, lines 65-95): year, month, day and hour packed into one number; rank modes use hour,
  weekday or month number (`reductor` at line 114 builds a map from key to list).

Per-function aggregation rules (`ChannelMeasurementsProvider.swift:63-93` and the subclasses):

| Function | Raw (minutes) | Aggregated buckets | Evidence |
| --- | --- | --- | --- |
| Temperature (and temperature-humidity temperature) | value | average, minimum, maximum, first value (open), last value (close) | `ChannelMeasurementsProvider.swift:63-93` (`aggregatingTemperature`) |
| Humidity | value | as temperature rules (single value) | `MeasurementsProvider/HumidityMeasurementsProvider.swift:46` |
| GPM measurement | average, minimum, maximum, open, close | average of averages; min and max over the bucket; open of first and close of last | `MeasurementsProvider/GeneralPurposeMeasurementMeasurementsProvider.swift:61-82` |
| GPM meter | increment | sum of increments | `MeasurementsProvider/GeneralPurposeMeterMeasurementsProvider.swift:48-69` |
| Impulse counter | `calculated_value` | sum of `calculated_value` per bucket | `ImpulseCounterMeasurementsProvider.swift` (`aggregatingImpulseCounter`) |
| Electricity meter | phase and balance values | balance (vector, arithmetic, hourly) and phase totals | `MeasurementsProvider/Electricity/ElectricityConsumptionProvider.swift:131-~290`, `ElectricityMeasurementsProvider.swift:67` |

The `AggregatedValue` model holds single values (with optional min, max, open, close), multiple values, or a
value with phase (`Model/Chart/AggregatedEntity.swift`).

Range to aggregation mapping (`Model/Chart/DaysRange.swift:27-53`), in days:

- Minimum aggregation: under 31 days is minutes (raw); 31 to under 92 is hours; 92 and above is days.
- Maximum aggregation: 1 day or less is hours; up to 31 is days; up to 548 is months; above 548 is years.
- The chart offers the aggregations between the two bounds (`BaseHistoryDetailVM.swift:310-321`). The user's last choice
  is kept if it is still in range; otherwise the minimum is selected.
- Electricity voltage, current and power-active: minutes are removed for ranges longer than one day because there are
  "too many items" (`Features/Details/ElectricityMeterDetail/History/ElectricityMeterHistoryVM.swift:96-105`).
- Balance-hourly electricity charts drop minutes (`ElectricityMeterHistoryVM.swift:91-95`).

Preset ranges (`Model/Chart/ChartRange.swift:21-70`): last day, last week, last 30 days, last 90 days, last 365 days,
day, week, month, quarter, year, custom and all history. Day counts for presets: 1, 7, 30, 90, 365 (lines 37-47).

## 6. Chart rendering

- Library: DGCharts 5.1.0 (CocoaPods, `Podfile:7`, `Podfile.lock:3-5`). The repository ships a vendor patch,
  `ChartDataSet.patch`, which adds a `replaceSubrange` method to `ChartDataSet` in the vendored pod (12-line patch).
- Chart type: combined chart with a line data set per visible series (`Model/Chart/DataType/LineChartData.swift:21-37`).
- Line style (`LineChartData.swift:74-92`): horizontal cubic Bezier mode with cubic intensity 0.05; circles and
  circle holes off; line width 2; area fill on with alpha 0.08; values not drawn.
- Axes: humidity is attached to the right axis, all other series to the left (`LineChartData.swift:86`). Right axis
  fixed from 0 to 100 (`Core/UI/Charts/SuplaCombinedChartView.swift`, axis setup in the view-factory block, lines 140-165).
- X axis: four labels (`SuplaCombinedChartView.swift:155`), no grid lines, date-formatted through a value formatter
  that reads the chart's viewport (`AxisXFormatter` in the same file).
- No legend (`SuplaCombinedChartView.swift:157`); no chart description; markers enabled with custom marker views
  (`Core/UI/Charts/Marker/`).
- Pinch zoom is off on iPhone and on only when the app runs on Mac (`SuplaCombinedChartView.swift:164`). Zoom
  therefore comes from the range and aggregation controls and from the stored chart position.
- Stored chart position: after pan or zoom the app publishes scale and centre (`SuplaCombinedChartView.swift:~225-240`),
  and the history VM saves it per profile and channel (`BaseHistoryDetailVM.swift:454-466`, `updateChartPosition`).
  On the next open it restores the saved zoom (`BaseHistoryDetailVC.swift:~158-165`) unless defaults are stored.
- Pagination: left and right arrows shift the date window by the range length; disabled for custom ranges
  (`BaseHistoryDetailVC.swift`, `paginationView`).

Confidence: High for the chart configuration (read from the code). Medium for the exact arrow behaviour (not run).

## 7. When downloads run

1. Opening a history screen: the thermometer, humidity, GPM, impulse counter, electricity, thermostat and heatpol
   history view models start a download once per screen session on first load
   (`Features/Details/ThermometerDetail/History/ThermometerHistoryDetailVM.swift:65-71`, `startInitialDataLoad`).
2. Opening an electricity meter general screen or an impulse counter general screen (`ElectricityMeterGeneralVM.swift:83-90`,
   `ImpulseCounterGeneralVM.swift:84`) starts a download when the screen has not loaded yet.
3. Background refresh while the channel list is visible: the list starts a loop that runs every 15 seconds
   (`Features/ChannelList/ChannelListVM.swift:173-188`; started and stopped at lines 47 and 52). Each pass calls
   `TriggerLogHistoryDownload` (`UseCase/List/TriggerLogHistoryDownloadUseCase.swift:25-60`), which considers only:
   gas, heat and water meters, electricity meters, staircase timers, power switches and light switches with stored
   impulse-counter or electricity settings (channel lists in `invoke()` from line 42; `acceptableFunctions` of the
   impulse-counter handler at line 135).
   Refresh intervals: 10 minutes for normal channels and 60 minutes for OCR-flagged impulse counters
   (`TriggerLogHistoryDownloadUseCase.swift:19-20` and lines 97); a 5-minute guard stops duplicate scheduling
   (`MAX_REFRESH_INTERVAL`, line 19). Electricity meters are refreshed only when the aggregated-value setting is on
   (`TriggerElectricityMeterHistoryDownloadHandler`, line 146 onward).
4. Temperature, humidity and GPM history are not in the background loop (only refreshed on detail open or by the
   progress event). Confidence: High for the list of background-refreshed functions.

Each download emits progress events that the open screen listens to, and it reloads the chart when the download
reports finished (`BaseHistoryDetailVM.swift:224`, `handleDownloadEvents`).

## 8. Observations relevant to the design questions (no recommendation)

- The app computes per-interval deltas for electricity, impulse counter and GPM meter on the device, and stores
  synthesised rows for gaps. Temperature-style data is stored and aggregated as received.
- Cleanup relies on comparing the oldest local timestamp with the cloud's oldest two rows. A cloud-side reset or
  retention cut triggers a full local re-import for the channel.
- The first delta after a gap uses the cloud's latest row before the local newest timestamp (section 4.1).
- Time-window reads are unbounded in count; all rows of the window are loaded and aggregated in memory.

## Gaps and no-evidence statements

- Cloud retention, logging frequency and per-function max page size were not checked here (category `cloud-history-icons`).
- The `DeleteChannelMeasurementsUseCase` and the thermostat HVAC history path were not read.
- Whether the server treats `afterTimestamp` as inclusive was not determined from the client.
- Android behaviour is not compared (owned by `android-app`).

## Actor Relevance

Not applicable: the research plan is actor-agnostic.

## Rejected Information

| Information | Source | Why rejected | Re-include if |
| --- | --- | --- | --- |
| Impulse counter OCR photo history (`getImpulseCounterPhotoHistory`, OCR image endpoints `/integrations/ocr/{id}/images`) | `Core/Networking/SuplaCloud/SuplaCloudService.swift:330-365`, `SUPLA/Model/CloudApi/ImpulseCounterPhotoDto.swift` | OCR photos are not measurement logs and are not in the M2 list | Scope adds OCR counter photos |
| Thermostat HVAC history download (`ThermostatHistoryDetailVM` calls the downloader for main and aux channels) | `Features/Details/ThermostatDetail/HistoryDetail/ThermostatHistoryDetailVM.swift:93-96` | Thermostat is not an M2 function; the path was not traced | Scope adds thermostat history |
| Heatpol home-plus thermostat history | `UseCase/Channel/MeasurementsProvider/...` (thermostat heatpol provider) | Thermostat, outside M2 | Scope adds thermostat history |
| Electricity balance formulas (vector, arithmetic and hourly balance) | `UseCase/Channel/MeasurementsProvider/Electricity/ElectricityConsumptionProvider.swift:131-290` | Balance formulas are chart-specific semantics; the fact that they exist is recorded above | Design asks for balance semantics |
| Chart marker views and their colours | `Core/UI/Charts/Marker/*` | Chart UX is excluded from the research | Design phase asks for chart UX evidence |
| Data-set colour scheme and visibility persistence | `Model/Chart/TemperatureChartState.swift`, `BaseHistoryDetailVM.swift:454-466` | Chart UX persistence is design material | Design phase asks for remembered-state behaviour |
| DGCharts licence and maintenance facts | `Podfile`, pod metadata | RQ5 is owned by `flutter-charts`; no pod metadata read here | Charts comparison needs the iOS library as a reference point |
| Shared-core formatting of values (SharedCore value formatters) | `SharedCore.xcframework` headers | Not history logic; belongs to the sensors findings and `core-values` | Design asks for display units and decimals |
| Electricity "current month" summary computed from the local store | `UseCase/Channel/Measurements/LoadElectricityMeterMeasurementsUseCase.swift` | Summary card logic, covered by the sensors and meters findings | Design asks for summary-card semantics |
