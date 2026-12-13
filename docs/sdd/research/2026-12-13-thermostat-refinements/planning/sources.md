# Research Sources

Supla checkouts are read-only: `S=/home/lsawicki/Projects/CDV/supla`. Facts only, no code copied.

## Codebase Sources

### supla-cloud (category cloud-rest)
- `$S/supla-cloud/src/Model/ChannelActionExecutor/HvacSetTemperatureActionExecutor.php` - `HVAC_SET_TEMPERATURE`
- `$S/supla-cloud/src/Model/ChannelActionExecutor/HvacSetTemperaturesActionExecutor.php` - `HVAC_SET_TEMPERATURES`
- `$S/supla-cloud/src/Model/UserConfigTranslator/HvacThermostatConfigTranslator.php` - config keys, constraints
- `$S/supla-cloud/src/Enums/ChannelFunction.php`, `ChannelFunctionAction.php` - 420/422 and their actions
- `$S/supla-cloud/src/Model/UserConfigTranslator/IODeviceConfigTranslator.php`, `Model/Schedule/ScheduleManager.php` - mentions of constraints (context only)
- To find (grep `HVAC`, `hvac`, `THVACValue`): state serialisation for channels (`/channels/states`, `include=state`), value decoding
- REST docs/OpenAPI in the checkout (grep `openapi`, `swagger`, `api-docs`)

### supla-core (category core-proto)
- `$S/supla-core/supla-common/proto.h` - `SUPLA_HVAC_VALUE_FLAG_HEATING` (line 869) and the neighbouring flags,
  `THVACValue`, `TChannelConfig_HVAC` (ends line 3543), setpoint units, `SUPLA_CHANNELFNC_HVAC_*`
- Server/other dirs under `$S/supla-core` (grep `hvac`, `HVAC_VALUE`) for rounding, validation, value packing

### Official apps (category official-apps)
- `$S/supla-android/app/src/main/java/org/supla/android/ui/views/list/listitem/ThermostatListItemView.kt`
- `$S/supla-android/app/src/main/java/org/supla/android/features/details/thermostatdetail/general/ThermostatGeneralViewModel.kt`
- `$S/supla-android/shared-core/src/commonMain/kotlin/org/supla/core/shared/data/model/channel/Channel+Function.kt`
- `$S/supla-ios/SUPLA/Features/Details/ThermostatDetail/ThermostatGeneral/ThermostatGeneralVM.swift`
- `$S/supla-ios/SUPLA/Model/SuplaClient/ChannelConfig/SuplaChannelHvacConfig.swift`
- `$S/supla-ios/SUPLA/Model/CoreData/Extensions/SAChannelBase+Ext.swift`
- Grep both apps for `heating`, `cooling`, `setpoint`, `step`, `0.1`, `HvacValue`, `isHeating`

### Ostoja app (category ostoja-today), under `/home/lsawicki/Projects/CDV/ostoja`
- `apps/mobile/lib/entry/adapters/supla_cloud_rest_client.dart` - thermostat state and config mapping
- `apps/mobile/lib/domain/entities/channel_state.dart`, `channel_action.dart`, `channel_function.dart`, `state_kind.dart`
- `apps/mobile/lib/entry/flutter/ui/temperature_dial.dart` - `temperatureStep = 0.5` (line 8)
- `apps/mobile/lib/entry/flutter/thermostat/thermostat_screen.dart`, `schedule_screen.dart`
- `apps/mobile/lib/entry/flutter/ui/channel_card.dart` - card tint (`temperatureTint`, `tintedSurface`)
- `apps/mobile/lib/use_cases/set_thermostat_temperature.dart`
- `apps/mobile/lib/entry/flutter/channel_texts.dart`, `pending_tracker.dart`, `channels/channel_list_controller.dart`
- Tests: `apps/mobile/test/unit/` (adapters, domain, use_cases), widget tests and goldens for thermostat (grep `thermostat`)
- Fake cloud: `packages/supla_fake_cloud/lib/src/`, `packages/supla_fake_cloud/test/server_test.dart`

## Documentation Sources

### Approved designs and ADRs (Ostoja)
- `docs/sdd/design/mobile-app-foundation.md` §5.3 (0.5 °C steps)
- `docs/sdd/design/ux-refresh.md` G3 and §5.2 (tint by measured temperature)
- `docs/sdd/design/thermostat-modes.md` (modes, `HVAC_SET_TEMPERATURE(S)`)
- `docs/adr/0007-channel-state-sealed-per-kind.md`, `0010-ostoja-ui-kit-and-theme.md`, `0012-controls-offered-from-possible-actions.md`,
  `0020-live-values-over-srpc.md` (thermostats not covered), `0019-gpl-3-licence-and-ported-supla-protocol.md` (GPL limits)
- `docs/sdd/psp.md` (tier L1); earlier research under `docs/sdd/research/` (2026-12-10-live-updates: reuse, do not re-gather)
- `docs/roadmap.md`; GitHub issues #25 and #26 of the Ostoja repo (via `gh issue view`, read-only)

### Supla docs in the checkouts
- Docs/markdown in `$S/supla-cloud` and `$S/supla-core` (grep `thermostat`, `HVAC`)

## Configuration Sources
- `packages/supla_fake_cloud/fixtures/channels.json` (420 at lines ~11 and ~112), `states.json` - thermostat entries:
  config keys, state keys (inspect keys only; contents are sanitised, record no ids or captions)
- `apps/mobile/pubspec.yaml`, `.flutter-version` - only if a numeric/step widget library matters (unlikely)

## External Sources (category public-docs, web)
- Supla Cloud API docs: https://app.swaggerhub.com/apis/SUPLA/supla-cloud-api (and the cloud's `/api-docs` as in the checkout)
- Supla developer docs and GitHub wiki: https://github.com/SUPLA
- Supla forum: https://forum.supla.org (search: thermostat, HVAC, ogrzewanie, termostat, "heating", step 0.1)
- supla-cloud GitHub issues mentioning HVAC / thermostat setpoint
- Do not send anything about the user's account or project to these services; search with generic terms only.
