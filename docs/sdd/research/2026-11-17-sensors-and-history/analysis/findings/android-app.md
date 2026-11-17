# Findings — android-app

Category: android-app (RQ1-RQ4, app behaviour) · Gathered 2026-11-17 by the information-gatherer agent (returned as
its final report; saved here by the orchestrator, content unchanged, lightly reformatted). Repo
`/home/lsawicki/Projects/CDV/supla/supla-android` (HEAD `a206dd38`). **A/** = `app/src/main/java/org/supla/android/`.
No network, no GPL code copied, no tokens, hosts, captions or ids.

## 1. Data transport split (High)

- **AND-01** Live state, config and extended values come over SRPC (`A/lib/SuplaClient.java`: `getChannelState`
  :640-643, `channelExtendedValueUpdate` :1232, value/channel update :1072-1076). Config via `getChannelConfig`
  (`A/features/details/thermostatdetail/general/ThermostatGeneralViewModel.kt:151`,
  `A/usecases/channelconfig/RequestChannelConfigUseCase.kt:44`).
- **AND-02** REST (`A/data/source/remote/rest/SuplaCloudService.kt`, Retrofit, `/api/3/`): 18 ×
  `channels/{remoteId}/measurement-logs` (:55-219); 2 × `channels/{remoteId}/` (:242-251, EM config only); 1 ×
  `user-icons` (:252-256); 3 × `integrations/ocr/...` (:227-241, not M2). No channel list, no `channels/states`, no
  `include=state`, no PATCH.
- **AND-03** Bearer header via `A/core/networking/suplacloud/AuthInterceptor.kt:33`; token and URL from the SRPC
  session (`SuplaCloudService.kt:293-300`). Scopes not visible in app code.
- **AND-04** Battery and device state fetched on demand over SRPC `getChannelState`
  (`A/features/statedialog/StateDialogViewModel.kt:281,294`), shown in the state dialog
  (`StateDialogItem.kt:43-44,63-65`), stored in `A/data/source/local/entity/ChannelStateEntity.kt:25-35`. No REST
  battery use.

## 2. Sensor rendering by function (High unless noted)

Detail routing `A/usecases/details/BaseDetailTypeProviderUseCase.kt`; state `A/usecases/channel/GetChannelStateUseCase.kt`;
values `A/usecases/channel/valueprovider/*`, text `A/usecases/channel/stringvalueprovider/*`.

- **AND-05** Sensor values are little-endian doubles (`valueprovider/parser/DoubleValueParser.kt:9-20`). Sentinel
  −1.0 for pressure, wind, rain, depth, weight (`PressureSensorValueProvider.kt:34`, same in others). Invalid-value
  rules (`shared-core/src/commonMain/kotlin/org/supla/core/shared/usecase/channel/valueformatter/types/InvalidValue.kt:76-86`):
  Humidity ≤ −1, Pressure and Rain ≤ −1, Wind and Weight NaN or ≤ −1, Thermometer ≤ −273.
- **AND-06** Offline: value text replaced by the no-value text, except `NoValueStringProvider` entries
  (`A/usecases/channel/GetChannelValueStringUseCase.kt` `valueOrNull`, ~:67-76).

| Function | Detail page | Value and format | Icon (default) |
| --- | --- | --- | --- |
| HUMIDITY | HUMIDITY_HISTORY (:51) | double, Humidity spec (%, precision 1, `ValueFormatSpecification.kt:59-62`) | static `fnc_humidity` (`A/usecases/icon/GetDefaultIconResourceUseCase.kt:95`) |
| HUMIDITY_AND_TEMPERATURE | THERMOMETER_HISTORY (:48-49) | two values; second via `IconType.SECOND` | producer |
| THERMOMETER | THERMOMETER_HISTORY | double; altIcon 1-7 (`producers/ThermometerIconResourceProducer.kt:31-38`) | producer |
| PRESSURE_SENSOR | none (:91) | hPa, precision 0 (`ValuePrecision.kt:46`, `ValueUnit.kt:30`); sentinel −1 | static (:98) |
| WIND_SENSOR | none | m/s, precision 1 (`ValueUnit.kt:32`); sentinel −1 | static (:97) |
| RAIN_SENSOR | none | value/1000 then mm, `RainPrecision` (`stringvalueprovider/RainSensorValueStringProvider.kt:44`, `ValueUnit.kt:31`) | static (:99) |
| WEIGHT_SENSOR | none | kg when \|v\| ≥ 2000, else g (`shared-core/.../formatters/WeightValueFormatter.kt`) | static (:100) |
| DEPTH_SENSOR | none | double, −1 sentinel; in `hasMeasurements()` (`A/data/source/local/entity/ChannelBaseExtensions.kt:31-35`) but not downloadable (`DownloadChannelMeasurementsUseCase.kt:123` warning) | static (:107) |
| DISTANCE_SENSOR | none | distance formatter | static (:108) |
| Opening sensors (door, gate, gateway, garage door, roller shutter, roof window, window), VALVE_OPEN_CLOSE, VALVE_PERCENTAGE | none (valves route to valve detail, :96-97) | boolean open/closed (`GetChannelStateUseCase.kt:84-106`); no text value (`NoValueStringProvider`, `GetChannelValueStringUseCase.kt:82-101`) | producers |
| MAIL, HOTEL_CARD, ALARM_ARMAMENT, NO_LIQUID, FLOOD | none | boolean on/off (`GetChannelStateUseCase.kt:107-124`) | producers |
| MOTION, BINARY, SMOKE, CARBON_MONOXIDE, GAS, CONTAINER_LEVEL_SENSOR | none | boolean on/off (:119-123) | motion altIcon 1-4 (`MotionSensorIconResourceProducer.kt`); smoke on/off; container level on/off |
| CONTAINER, SEPTIC_TANK, WATER_TANK | CONTAINER_GENERAL (:65) | `ContainerValue.from(status, bytes)` (`valueprovider/ContainerValueProvider.kt`); EMPTY/HALF/FULL (`GetChannelStateUseCase.kt:147-154`) | EMPTY/HALF/FULL, altIcon 1-3 (`ContainerIconResourceProducer.kt`) |
| ELECTRICITY_METER | EM_GENERAL, EM_HISTORY, EM_SETTINGS (:44) | §3 | producer |
| IC_ELECTRICITY/GAS/WATER/HEAT_METER | IC_GENERAL, IC_HISTORY (:45-46) | §3 | static (:114-116) |
| GENERAL_PURPOSE_MEASUREMENT / METER | GPM_HISTORY (:63-64) | §3 | producers |

- **AND-07** SMOKE, CO, GAS, MOTION, BINARY, CONTAINER_LEVEL, ALARM_ARMAMENT have no entry in the providers or
  `NoValueStringProvider` lists (`GetChannelValueStringUseCase.kt:~56-101`): logs "No value formatter" and returns
  no-value text. UI effect not checked at runtime. (Note: the Android enum has SMOKE/CO/GAS; see cross-check.)
- **AND-08** Battery icons in list items (`A/ui/views/list/listitem/DoubleIconValueListItemView.kt:161,188`) are in
  the `@Preview` region (from :137); no runtime battery icon logic in the list.
- **AND-09** (Medium) `ThermometerValues.kt:132`, `ContainerGeneralDetailView.kt:163,204` use literal `Battery50`;
  not checked whether previews.

## 3. Meters (EM, IC, GPM)

- **AND-10** Meter detection by function id, by `subValueType` (SUBV_TYPE_ELECTRICITY_MEASUREMENTS /
  SUBV_TYPE_IC_MEASUREMENTS), or by a METER child relation (`A/data/source/local/entity/custom/ChannelWithChildren.kt:78-84`). High.
- **AND-11** EM current state from the extended value
  (`A/features/details/detailbase/electricitymeter/ElectricityMeterGeneralStateHandler.kt`): phases from
  `measuredValues` by `ordering`; phase shown unless disabled by flags; balanced values when > 1 phase and both
  directions; frequency and phase angle (/10). High.
- **AND-12** EM energy = raw Long / 100 000 (`A/data/source/local/entity/measurements/ElectricityMeterLogEntity.kt:268`
  `toKWh()`). High.
- **AND-13** EM current-month totals computed locally from DB rows
  (`A/usecases/channel/measurements/electricitymeter/LoadElectricityMeterMeasurementsUseCase.kt`): balanced sum when
  > 1 phase and `hasBalance`, else arithmetic sum; hourly/arithmetic via `userStateHolder.currentMonthBalancing`. High.
- **AND-14** REST `ElectricityMeterConfigDto`: `pricePerUnit`, `currency`, `voltageLoggerEnabled`,
  `currentLoggerEnabled`, `powerActiveLoggerEnabled` (`shared-core/.../rest/channel/ElectricityMeterConfigDto.kt:20-25`);
  logger flags decide offered sub-charts (`measurementsprovider/electricity/ElectricityChartFilters.kt:108-110`). High.
- **AND-15** IC total = extended `calculatedValue` with price and currency
  (`A/features/details/detailbase/impulsecounter/ImpulseCounterGeneralStateHandler.kt:45-58`); unit
  `ImpulseCounterValue.unit` (`ChannelMeasurementsProvider.kt` `getImpulseCounterUnit`). High.
- **AND-16** (Medium) IC formatter sentinel `Equals(0.0)` (`InvalidValue.kt:79`): exact 0 may show as no value.
- **AND-17** GPM format from config (`GpmValueFormatter+Extensions.kt:26-50`): `valuePrecision` (default 2),
  `unitBeforeValue`/`unitAfterValue`, `noSpaceBeforeValue`/`noSpaceAfterValue`; config class
  `A/data/source/remote/gpm/SuplaChannelGeneralPurposeBaseConfig.kt:25-45`. High.
- **AND-18** GPM `valueDivider`, `valueMultiplier`, `valueAdded` (`SuplaChannelGeneralPurposeBaseConfig.kt:29-31`,
  `SuplaChannelGeneralPurposeMeterConfig.kt:24-25`) not referenced elsewhere in the app. High (app code).
- **AND-19** GPM history gated by config `keepHistory`
  (`A/features/details/gpmdetail/history/GpmHistoryDetailViewModel.kt:167-175`, re-checked :134-150). High.
- **AND-20** GPM chart type from config: meter BAR/LINEAR (:216-229); measurement BAR/LINEAR/CANDLE (:231-242). High.

## 4. Measurement-log download

### 4a. Remote row shapes (High)

`date_timestamp` is integer seconds (`A/core/networking/suplacloud/SuplaDateConverter.kt`, ×1000 to ms).

| Function / type | Fields (`A/data/source/remote/rest/channel/*.kt`) |
| --- | --- |
| Thermometer | date_timestamp, temperature (Float) |
| Humidity | date_timestamp, humidity |
| Humidity and temperature | date_timestamp, temperature, humidity |
| GPM measurement | date_timestamp, avg_value, min_value, max_value, open_value, close_value |
| GPM meter | date_timestamp, value |
| Electricity meter | date_timestamp, phase{1,2,3}_{fae,rae,fre,rre} (nullable Long), fae_balanced, rae_balanced (`ElectricityMeasurement.kt`) |
| Impulse counter | date_timestamp, counter (Long), calculated_value (Float) |
| Thermostat (HomePlus heatpol) | date_timestamp, on, measured_temperature, preset_temperature |
| Voltage / current / power-active history | date_timestamp, phaseNo, min, max, avg (`HistoryMeasurement.kt`), via logsType voltageHistory / currentHistory / powerActiveHistory |

No CSV endpoint used.

### 4b. Requests (High)

- Initial probe: `GET channels/{id}/measurement-logs?order=ASC&limit=2&offset=0` (+ `logsType` for history types);
  total from `X-Total-Count` (`A/features/measurementsdownload/BaseDownloadLogUseCase.kt:196-201`;
  `SuplaCloudService.kt:65-69`).
- Incremental: `?order=ASC&limit=5000&afterTimestamp=<unix s>` (`A/workers/BaseDownloadLogWorker.kt:110`
  ITEMS_LIMIT_PER_REQUEST = 5000; e.g. `A/data/source/TemperatureLogRepository.kt:70-74`).
- Predecessor probe (EM, IC): `?order=DESC&limit=1&beforeTimestamp=<afterTimestamp+1>`
  (`DownloadElectricityMeterLogUseCase.kt:81-96`, `DownloadImpulseCounterLogUseCase.kt:81-95`) for the previous
  absolute counter.
- History types: incremental call passes no `limit` → server default (`SuplaCloudService.kt:195-211`;
  `A/data/source/PowerActiveLogRepository.kt:59-60`).
- `afterTimestamp` in seconds (`A/extensions/DateExtensions.kt:206`).
- Paging ends on an empty page or disposal (`BaseDownloadLogUseCase.kt:170-193`).

### 4c. Algorithm (High)

1. Probe; missing `X-Total-Count` or body fails the download (:71-89).
2. `checkCleanNeeded` (:91-133): remote empty → clean; any local row with empty grouping string → clean; no local
   rows → no clean; else compare local `MIN(date)` with the two oldest remote rows — within 1 800 000 ms → no clean,
   otherwise clean. Skipped for history types (`DownloadPowerActiveLogUseCase.kt:32`, `DownloadVoltageLogUseCase.kt`,
   `DownloadCurrentLogUseCase.kt:32`).
3. Clean = delete all local rows for channel and profile (:144-146).
4. Local count == remote total and no clean → skip (:148-151).
5. Else page forward from the newest local row with `afterTimestamp`; cursor = max date seen (:168-169, :182-184, :189).
6. Progress `imported / (total − local)` (:192); denominator can be ≤ 0 (Medium-Low).

- **AND-21** `findOldestEntity` is `ORDER BY date DESC LIMIT 1` in every DAO (e.g.
  `A/data/source/local/dao/measurements/TemperatureLogDao.kt:53-54`): returns the newest row. High.
- **AND-22** EM and IC override `iterateAndImport`: diff each raw row against the previous (`ElectricityMeasurement.diff`
  :187; IC :135-140); negative diff > 10% of previous = counter reset → 0 and `counterReset`
  (`ElectricityMeterLogEntity.kt:243-258`, IC :135); gap > 2 × 600 s (EM :135) or > 1.5 × 600 s (IC :143) is split
  evenly into synthetic 10-minute rows marked `manuallyComplemented`; rows in DB but no predecessor → delete and
  restart (EM :54-61, IC :57-62). The DB stores per-interval diffs, not cumulative counters. High.
- **AND-23** History rows are per phase; unique index includes phase
  (`PowerActiveHistoryLogEntity.kt:48`); `Phase.from(entry.phaseNo)!!` (`PowerActiveLogRepository.kt:85`). High.
- **AND-24** (Medium) If `afterTimestamp` is exclusive and a page boundary splits rows sharing one second (multi-phase
  history), the remaining rows of that second are skipped; no guard in the app.
- **AND-25** (Medium) No guard against a page that does not advance.
- **AND-26** Insert `OnConflictStrategy.REPLACE` (`TemperatureLogDao.kt:41`, `ImpulseCounterLogDao.kt:41`); unique
  indexes (channelid, date, profileid) for temperature (`TemperatureLogEntity.kt:41-46`) and EM
  (`ElectricityMeterLogEntity.kt:33-45`); (channelid, date, phase, profileid) for history. High.
- **AND-27** `groupingString` = `yyyyMMddHHmm` + weekday digit in the device default timezone
  (`BaseDownloadLogUseCase.kt:203-204`); migration recomputes empty ones with SQL `localtime`
  (`TemperatureLogDao.kt:85-95`, `A/usecases/migration/GroupingStringMigrationUseCase.kt`). No timezone-change
  handling found (Medium).
- **AND-28** `deleteAndDownloadData` (`A/features/details/detailbase/history/BaseHistoryDetailViewModel.kt:345-365`)
  refused while a download runs. High.

### 4d. Triggers

Enqueued via `A/usecases/channel/DownloadChannelMeasurementsUseCase.kt` (unique name per worker and channel,
`ExistingWorkPolicy.KEEP`, :50-125; unsupported functions warn, :123).

- (a) Detail screen opened, once per view model (`initialLoadStarted`): thermometer history
  (`ThermometerHistoryDetailViewModel.kt:97`), humidity history (`HumidityHistoryDetailViewModel.kt:99`), EM general
  (`ElectricityMeterGeneralViewModel.kt:98-99`), EM history (`ElectricityMeterHistoryViewModel.kt:279`), IC general
  (`ImpulseCounterGeneralViewModel.kt:105`), IC history (`ImpulseCounterHistoryDetailViewModel.kt:110`), GPM history
  (`GpmHistoryDetailViewModel.kt:181-187`, only with `keepHistory`), thermostat and heatpol history
  (`ThermostatHistoryDetailViewModel.kt:51`, `HeatpolHistoryDetailViewModel.kt:94`), switch general
  (`SwitchGeneralViewModel.kt:192`). High.
- (b) Channel-list polling (`A/usecases/list/TriggerLogHistoryDownloadUseCase.kt`): started on `onStart`
  (`A/features/channellist/ChannelListViewModel.kt:113-116`); 5 s delay then every 30 s (:132-141);
  **stop is a no-op** (`downloadJob?.cancel()` commented out, :118-121, :145-146); covers IC meters, STAIRCASE_TIMER,
  POWER_SWITCH, LIGHTSWITCH, ELECTRICITY_METER (:74-82) only when list-value aggregation is on; refresh when last
  row older than 10 min (1 h for OCR channels), throttled to once per 5 min per channel, 1 s between channels
  (:45-48, :120-170); workers use network constraint CONNECTED (`BaseDownloadLogWorker.kt:117-119`). High for
  code; runtime unverified.
- (c) After channel list sync (EOL): user icons only (`A/lib/SuplaClient.java:1087`). High.

## 5. Local storage (High)

- Room tables per function (`A/data/source/local/entity/measurements/*LogEntity.kt`, DAOs
  `A/data/source/local/dao/measurements/*`), keyed (channel, profile, date), grouped by `groupingString`; EM uses
  `GROUP BY SUBSTR(groupingString, …)` (`ElectricityMeterLogDao.kt:139`).
- Tables: humidity, temperature, GPM, IC, EM, thermostat, plus current, voltage, power-active history.
- Chart state (aggregation, range, visible sets, scale, position) as JSON in SharedPreferences per profile and
  channel (`A/core/storage/UserStateHolder.kt:42-54`).

## 6. Aggregation and charts (High)

- Ranges (`A/data/model/chart/ChartRange.kt:26-37`): last 1/7/30/90/365 days; current day/week/month/quarter/year;
  custom; all history.
- Minimum aggregation (`A/data/model/chart/DateRange.kt:53-58`): ≤ 31 days MINUTES; ≤ 92 days HOURS; else DAYS.
- Maximum aggregation (:60-70): custom and all-history YEARS; else ≤ 1 day HOURS, ≤ 31 days DAYS, ≤ 420 days MONTHS,
  else YEARS. Selected aggregation kept if within bounds, else min (`BaseHistoryDetailViewModel.kt:562-575`).
- Units (`A/data/model/chart/ChartDataAggregation.kt:41-80`): MINUTES 600 s, HOURS 3600, DAYS 86400, MONTHS
  2 628 000, YEARS 31 536 000; rank types RANK_HOURS, RANK_WEEKDAYS, RANK_MONTHS. Bucket key = `groupingString`
  prefix (MINUTES 0-12, HOURS 0-10, DAYS 0-8, MONTHS 0-6, YEARS 0-4).
- Aggregator: avg/min/max/open/close for temperature, humidity, GPM
  (`ChannelMeasurementsProvider+Temperature.kt`; `GeneralPurposeMeasurementMeasurementsProvider.kt:76-100`); IC sum
  of `calculatedValue` per bucket (`ImpulseCounterMeasurementsProvider.kt`); MINUTES plots raw rows.
- Gap splitting: break when the gap exceeds 1.5 × 600 s (MINUTES; `ChannelMeasurementsProvider.kt:115`) or 1.5 × the
  unit (:141-165); code comment "Server provides data for each 10 minutes" (:114).
- Chart types (`A/data/model/chart/datatype/`): Line (Bezier, 2 px, fill alpha 15; `LineChartData.kt:64-87`), Bar,
  Candle, ImpulseBar (IC history, `ImpulseCounterHistoryDetailViewModel.kt:133`), Pie.
- View: MPAndroidChart `CombinedChart` v3.1.0 (`A/ui/views/charts/CombinedChart.kt`; `gradle/libs.versions.toml:18,86`;
  `app/build.gradle.kts:121`); zoom/pan reported to the VM (`ChartObserver`, :219-246) and restored (:111-122,
  :193-199); x-label format by visible span (`CombinedChartAxisXFormatter`, :248-272); humidity on the right axis;
  5 x labels.
- Range navigation `shiftRange` (`BaseHistoryDetailViewModel.kt:752`); data min/max from local DB
  (`A/usecases/channel/LoadChannelMeasurementsDataRangeUseCase.kt`).
- Empty-state messages by download state (Started, InProgress %, Finished) (`BaseHistoryDetailViewModel.kt:~574-600`).
- Tests: `DateRangeTest.kt`, `LineChartDataTest.kt`; download use-case tests for temperature, temp+humidity, GPM,
  GPM meter, EM. No IC download test found.

## 7. User icons (High unless noted)

- Reference: channel `userIcon` (> 0 means set). `ChannelDao.kt:460-469` `findIconIdsToDownload` returns visible
  channels with `userIcon > 0` and no local icon row; groups and scenes unioned in
  `A/usecases/icon/FindIconsToDownloadUseCase.kt`.
- Fetch: `GET /api/3/user-icons?ids=<list>&include=images` (`SuplaCloudService.kt:252-257`), batches of 4
  (`A/features/icons/DownloadUserIconsWorker.kt:27,54`), sequential; failed batch logged and skipped, worker still
  succeeds (:57-69); retry only when no service (:43); ids ≤ 0 skipped (:61); triggered after channel list sync EOL
  with KEEP and CONNECTED (:88-95).
- Response `UserIconDto(id, functionId, images: List<String>, imagesDark: List<String>?)`
  (`shared-core/src/commonMain/kotlin/org/supla/core/shared/data/model/rest/UserIconDto.kt:5-12`), base64 strings,
  up to 4 light + 4 dark.
- Storage: `UserIconEntity` `image1..4`, `image1Dark..4Dark` byte arrays + `remoteId`, `profileId`
  (`DownloadUserIconsWorker.kt:102-115`); REPLACE (`A/data/source/local/dao/UserIconDao.kt:36`).
- **Refresh gap:** a local icon row is never refetched (`ChannelDao.kt:466`); a changed cloud icon is not picked up.
- Memory cache: static unbounded `LinkedHashMap<ImageId, Bitmap>` (`A/images/ImageCache.java:34`),
  `BitmapFactory.decodeStream` (:141); `LoadUserIconsIntoCacheUseCase.kt:40-48` loads all rows for all profiles
  (`UserIconDao.loadAllIcons` :39) and 8 images per row (:70-80); triggered by `LoadUserIconsIntoCacheWorker.kt:58`
  and `widget/shared/WidgetProviderBase.kt:58`.
- No app check of type, dimensions or count beyond 4+4.
- Selection (`A/usecases/icon/GetChannelIconUseCase.kt`): user icon from cache, else built-in drawable (:124-133).
  Sub-id (`userImageId`, :172-205): THERMOMETER 1; HUMIDITY_AND_TEMPERATURE 2 main, 1 for SECOND; GATE/GARAGE_DOOR
  OPEN → 1, PARTIALLY_OPENED → 3, else 2; DIMMER_AND_RGB 1-4; everything else 2 if `state.isActive` else 1 (:204).
  `isActive` true for CLOSED, ON, TRANSPARENT (`A/data/model/general/ChannelState.kt:25-29`); humidity sensor
  always sub-id 1.
- altIcon used only by built-in producers (`GetDefaultIconResourceUseCase.kt:143-152`), e.g. thermometer 1-7,
  container 1-3, motion 1-4; unknown → `ic_unknown_channel` (:152).
- Night mode: missing dark variant falls back to light (`ImageCache.java:37-50`).

## 8. Gaps for other categories

1. Server default page size for history types; inclusive/exclusive `afterTimestamp` (AND-24).
2. Retention and logging frequency (only "10 minutes" comment, `ChannelMeasurementsProvider.kt:114`).
3. Unit of raw EM energy counters (AND-12).
4. Token scope for measurement-logs and user-icons (AND-03).
5. Cloud-side image format, size and count.
6. Effect of GPM valueDivider/Multiplier/Added (AND-18).
7. Whether SRPC or REST delivers battery state in the cloud contract (AND-04).
8. Runtime behaviour of the list-poll loop after `onStop`.
9. Timezone change effect on grouping strings (AND-27).

## 9. Quirks (code-level)

- **AND-30** `DoubleValueParser.kt:9-20`: the `if (it.isEmpty()) null` result is discarded; dead check. High.
- **AND-31** `Phase.from(...)!!` force unwrap (`PowerActiveLogRepository.kt:85`). High.
- **AND-32** progress denominator can be ≤ 0. Medium.
- **AND-33** unbounded image cache. High.

## Rejected Information

| # | Information | Source | Why rejected | Re-include if |
| --- | --- | --- | --- | --- |
| 1 | SRPC live value and extended-value update flow | `A/lib/SuplaClient.java:1072-1076, :1232` | Live updates are M5 | M5 in scope |
| 2 | Action and control code | `A/usecases/channel/ChannelActionUseCase.kt`, `A/features/details/windowdetail/` | M3 | M3 in scope |
| 3 | OCR impulse-counter photos | `SuplaCloudService.kt:227-241`, `features/details/impulsecounter/counterphoto/*` | Not an M2 sensor or meter | OCR in scope |
| 4 | Thermostat schedule/timer/HVAC screens | `features/details/thermostatdetail/*` | Not M2 | Thermostats in scope |
| 5 | Group and scene total-value aggregation | `usecases/group/*` | M4 | M4 in scope |
| 6 | Widget rendering of sensors | `widget/shared/*` | Out of M2 | Widgets required |
| 7 | Chart marker and tooltip UI | `ui/views/charts/marker/*`, `data/model/chart/marker/*` | Chart UX is a design decision | Chart UX evidence needed |
| 8 | DB migration 36→37 test | `MeasurementsDbMigration36to37Test.kt` | Schema history | M2 plans a migration |
| 9 | Developer DB diagnostics | `usecases/developerinfo/LoadDatabaseDetailsUseCase.kt` | Diagnostics only | Needed for M2 |
| 10 | Formatter internals for non-M2 functions | `shared-core/.../valueformatter/*` | Not M2 | Those functions in scope |
| 11 | EM sub-charts (voltage, current, power) — kept above, flagged only | `Download{Voltage,Current,PowerActive}LogUseCase.kt`, `ElectricityChartFilters.kt` | May be out of M2 if only the EM summary is in scope | — |

## Confidence summary

High: §1, §2 table, §3 (except AND-16, AND-18 interpretation), §4a-4d, §5, §6, §7 (except image format). Medium:
AND-07 UI effect, AND-09, AND-16, AND-18 interpretation, AND-24, AND-25, AND-27, AND-32, AND-33 runtime. Not
checked: runtime behaviour, server behaviour, non-M2 rendering.
