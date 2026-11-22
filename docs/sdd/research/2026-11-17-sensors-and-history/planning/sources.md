# Research Sources

Never record token, cloud host, captions or channel/device ids. Supla repos are GPL-2.0 (describe, do not copy).

## cloud-state (local)
Root: `/home/lsawicki/Projects/CDV/supla/supla-cloud`
- `src/Enums/ChannelFunction.php` - function ids and names
- `src/Model/ChannelStateGetter/` (ChannelStateGetter, Temperature, Tank, Valve, Distance, OnOff, Relay, Connected ...)
- `src/Serialization/IODeviceChannelSerializer.php`, `src/Controller/Api/ChannelController.php` (include=state, /channels/states)
- `src/Auth/OAuthScope.php`
- `config/supla-api-docs.yaml` (channel and state schemas)
- Grep targets: `getState`, `ELECTRICITYMETER`, `IC_`, `HUMIDITY`, `PRESSURE`, `WIND`, `RAIN`, `FLOOD`, `CONTAINER`, `SEPTIC`, `MAILSENSOR`, `OPENINGSENSOR`, `battery`

## cloud-history-icons (local)
Root: `/home/lsawicki/Projects/CDV/supla/supla-cloud`
- `src/Controller/Api/ChannelMeasurementLogsController.php`
- `src/Entity/MeasurementLogs/` (Temperature, TempHumidity, ElectricityMeter*, ImpulseCounter, GeneralPurpose*, Thermostat, EnergyPrice ...)
- `src/Model/MeasurementLogsEntityManagerProvider.php`, `src/Command/Cyclic/MoveNewMeasurementLogsCommand.php`, `DeleteOldMeasurementLogsCommand.php`, `DeleteOrphanedMeasurementLogsCommand.php`, `src/DependencyInjection/Configuration.php` (retention config)
- `src/Controller/Api/UserIconController.php`, `src/Entity/Main/UserIcon.php`, `src/Entity/HasIcon.php`, `src/Repository/UserIconRepository.php`, `src/Serialization/UserIconSerializer.php`, `src/Serialization/RequestFiller/UserAltIconRequestFiller.php`
- `config/supla-api-docs.yaml`: lines ~326 (`measurement-logs-csv`), ~372 (`measurement-logs`), ~1243-1340 (`/user-icons`, `/user-icons/{id}`, `/user-icons/{id}/{imageIndex}`)
- `src/Auth/OAuthScope.php` (scope required per route)

## android-app (local)
Root: `/home/lsawicki/Projects/CDV/supla/supla-android/app/src/main/java/org/supla/android`
- `features/details/` (thermometerdetail, humiditydetail, electricitymeterdetail, impulsecounter, gpmdetail, containerdetail, valveDetail, windowdetail, gatedetail, detailbase)
- `features/measurementsdownload/` (Download*LogUseCase.kt, workers/)
- `data/source/remote/rest/SuplaCloudService.kt`, `data/source/remote/rest/channel/` (Measurement models)
- `data/source/local/dao/`, `data/source/local/entity/` (measurement tables), `data/source/RoomUserIconRepository.kt`, `data/source/local/dao/UserIconDao.kt`
- `features/icons/DownloadUserIconsWorker.kt`, `LoadUserIconsIntoCacheWorker.kt`
- `ui/views/charts/` (CombinedChart.kt, markers), `app/build.gradle.kts` (chart library dependency)
- `/home/lsawicki/Projects/CDV/supla/supla-android/shared-core/src/` (function/state mapping)

## ios-app (local)
Root: `/home/lsawicki/Projects/CDV/supla/supla-ios`
- `SUPLA/Features/Details/` (ThermometerDetail/History, HumidityDetail/History, ElectricityMeterDetail/History, ImpulseCounter/History, GpmDetail/History, DetailBase/History, ContainerDetail, ValveDetail, WindowDetail)
- `SUPLA/Repositories/`, `SUPLA/Core/` (REST history download, icon loading/cache; locate via grep `measurement-logs`, `user-icons`)
- `ChartDataSet.patch`, `Podfile` (chart library)
- Skip `*.xcframework`

## core-values (local)
Root: `/home/lsawicki/Projects/CDV/supla/supla-core`
- `supla-common/proto.h` (`SUPLA_CHANNELFNC_*`, `SUPLA_CHANNELTYPE_*`, TSuplaChannelExtendedValue, electricity meter and impulse counter structs, `SUPLA_CHANNELFNC_*` units)
- `supla-server/src/datalogger/` (what is logged and how often)
- `how-protocol-works.md` (meaning only)

## ostoja-fixtures (local)
Root: `/home/lsawicki/Projects/CDV/ostoja`
- `packages/supla_fake_cloud/fixtures/channels.json`, `states.json`, `token_info.json`
- `packages/supla_fake_cloud/lib/`, `bin/serve.dart`, `test/`
- `apps/mobile/lib/domain/entities/` (channel.dart, channel_function.dart, channel_state.dart, ...), `apps/mobile/lib/entry/adapters/`, `apps/mobile/lib/entry/flutter/`
- `docs/adr/0002-mobile-app-uses-supla-cloud-rest-with-pat.md`, `0003-test-strategy-fake-cloud-live-suite-patrol.md`, `0005-flutter-app-structure-and-rest-client.md`
- `docs/roadmap.md`, `docs/sdd/psp.md`, `CLAUDE.md`
- Prior research (reuse): `docs/sdd/research/2026-11-11-mobile-app-foundation/research.md`, `analysis/findings/cloudrest-api-surface.md`, `android-findings.md`, `ios-feature-inventory.md`, `cloudrest-auth.md`, `99-verification.md`
- Instruction: report counts per function id and key names only

## flutter-charts (web)
- https://pub.dev/packages/fl_chart , https://github.com/imaNNeo/fl_chart
- https://pub.dev/packages/syncfusion_flutter_charts , https://www.syncfusion.com/products/communitylicense , https://github.com/syncfusion/flutter-widgets
- https://pub.dev/packages/graphic , https://github.com/entronad/graphic
- https://pub.dev/packages/community_charts_flutter , https://github.com/google/charts (original, discontinued status)
- https://pub.dev/packages/d_chart , https://pub.dev/packages/interactive_chart (optional extras)
- https://api.flutter.dev/flutter/rendering/CustomPainter-class.html (custom painting baseline)
- Public Supla API docs (cross-check only): https://svr1.supla.org/api-docs/docs.html , https://github.com/SUPLA/supla-cloud
- Search queries: "fl_chart time series large dataset performance", "fl_chart widget test golden", "syncfusion community license limits", "graphic flutter zoom pan time axis"
