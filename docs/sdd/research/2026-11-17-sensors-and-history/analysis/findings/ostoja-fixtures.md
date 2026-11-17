# Findings — ostoja-fixtures

Category: ostoja-fixtures (RQ1, RQ2, RQ4, codebase and prior-research reuse) · Gathered 2026-11-17 by the
information-gatherer agent (returned as its final report; saved here by the orchestrator without content changes).

No captions, channel/device/location ids, token or cloud host. Counts and key names only. No network requests. The
local supla-cloud enum was read only to cross-check fixture id/name pairs.

## 1. Fixture function coverage

`packages/supla_fake_cloud/fixtures/channels.json`: 45 entries; `states.json`: 45 states, 3 devices.

Verified: every channel has exactly one states entry, no orphan states, `channel.state` equals `states.state` for
all 45, and `connected == (connectedCode == 'CONNECTED')` for all 45. Hand-made entries: 2 channels (array positions
43 and 44), 2 states, 2 devices, all created by `addHandmade` (`sanitiser.dart:56-103`; POWERSWITCH 130 and
LIGHTSWITCH 140 hard-coded at :62-65). Real recorded entries: 43. connectedCode overall: CONNECTED 40,
NOT_CONNECTED 5.

| Id | Name | n | State keys observed | Config | Actions | Type |
| --- | --- | --- | --- | --- | --- | --- |
| 40 | THERMOMETER | 6 (4 CONNECTED, 2 NOT_CONNECTED) | connected, connectedCode, temperature (num: 3 float, 1 int; absent in the 2 NOT_CONNECTED) | none | none | THERMOMETER 3034 |
| 110 | CONTROLLINGTHEROLLERSHUTTER | 4 | connected, connectedCode, shut (int, never null) | none | REVEAL, SHUT, REVEAL_PARTIALLY, SHUT_PARTIALLY, STOP, COPY | RELAY 2900 |
| 130 | POWERSWITCH | 1 (hand-made) | connected, connectedCode, on (bool) | none | TURN_ON, TURN_OFF | RELAY |
| 140 | LIGHTSWITCH | 1 (hand-made) | as POWERSWITCH | none | TURN_ON, TURN_OFF | RELAY |
| 310 | ELECTRICITYMETER | 4 | connected, connectedCode only (see §2) | none | none | ELECTRICITYMETER 5000 |
| 420 | HVAC_THERMOSTAT | 20 (18 CONNECTED, 2 NOT_CONNECTED) | connected: cooling, heating, humidityMain (null 18/18), manual, mode ('HEAT' 18), temperatureCool (null 18/18), temperatureHeat (9 int, 9 float), temperatureMain (float); NOT_CONNECTED: connected, connectedCode only (others absent, not null) | defaultTemperatureConstraintName ('room' 20/20), temperatureConstraints (auxMax, auxMin, heatCoolOffsetMax, heatCoolOffsetMin, histeresisMax, histeresisMin, roomMax, roomMin) | TURN_ON, TURN_OFF, HVAC_SWITCH_TO_PROGRAM_MODE, HVAC_SWITCH_TO_MANUAL_MODE, HVAC_SET_TEMPERATURE | HVAC 6100 |
| 500 | VALVEOPENCLOSE | 1 | connected, connectedCode, closed (bool) | none | OPEN, CLOSE | VALVEOPENCLOSE 7000 |
| 960 | PUMPSWITCH | 2 | connected, connectedCode, on (bool) | none | none | RELAY |
| 970 | HEATORCOLDSOURCESWITCH | 3 (2 CONNECTED with on; 1 NOT_CONNECTED without on) | connected, connectedCode, on (bool) | none | none | RELAY |
| 1000 | FLOOD_SENSOR | 3 | connected, connectedCode only | none | none | SENSORNO 1000 |

Sum 45. Id/name cross-check: all 10 pairs match supla-cloud `src/Enums/ChannelFunction.php` (THERMOMETER :124,
POWERSWITCH :137, LIGHTSWITCH :138, ELECTRICITYMETER :156, HVAC_THERMOSTAT :163, VALVEOPENCLOSE :169, PUMPSWITCH
:182, HEATORCOLDSOURCESWITCH :183, FLOOD_SENSOR :188, CONTROLLINGTHEROLLERSHUTTER :133). Type ids match
`ChannelType.php` (RELAY :86, SENSORNO :79, ELECTRICITYMETER :105, HVAC :109). Confidence: High.

**Functions not in the fixtures:** HUMIDITY 42, HUMIDITYANDTEMPERATURE 45 (in the app enum, no entry), pressure,
wind, rain, motion, open/close sensors, smoke/CO/gas, containers, battery, IC_* meters (315, 320, 330, 340),
VALVE_PERCENTAGE 510, GPM 520/530. Ids from prior research `android-findings.md` F7 (:80), F8 (:81), F9 (:82), F10
(:83), F14 (:87), F11 (:84). They would need hand-made entries. High.

## 2. Caveat: fixture absence is partly produced by the sanitiser

- `sanitiser.dart:10-27` `_stateKeys` is an allow-list of 16 keys: connected, connectedCode, mode, manual, heating,
  cooling, temperatureHeat, temperatureCool, temperatureMain, humidityMain, on, temperature, humidity, shut, flooded,
  closed. Any other state key is dropped (:157-169). So ELECTRICITYMETER and FLOOD_SENSOR show no value fields; the
  fixtures cannot show whether the cloud returns meter values (totals, power, current, voltage, calculatedValue).
  High (code).
- `flooded` is in the allow-list (:25, added in commit 2dc3a04); fixtures were recorded later (c67e741,
  2026-11-11). FLOOD_SENSOR's missing `flooded` therefore suggests the recorded cloud reply had no such key. Medium
  (inference; raw reply not stored).
- `closed` is present for VALVEOPENCLOSE: the cloud returned it at recording time. High.
- Top-level channel fields are allow-listed too: `_channel` (:105-136) copies id, caption, iodeviceId, locationId,
  location, functionId, function, type, possibleActions, config, state. `config` is reduced to
  temperatureConstraints and defaultTemperatureConstraintName (:171-189), so other config fields (units, precision,
  price, inversion, thresholds) cannot appear in the fixtures. High (code).

## 3. User icons in the fixtures (RQ4)

- grep for userIconId, altIcon, icon, imageIndex, user-icons across `fixtures/*.json`: 0 matches. High.
- Not evidence of absence: the sanitiser copies no icon field (:105-136). `test/sanitiser_test.dart:15-16` uses raw
  input with `altIcon: 3` and `userIcon: {...}`; no assertion checks those keys (only a generic "no secret present"
  check, :123). High.
- Prior research has no verified field name for userIconId or altIcon; only the `/user-icons` route
  (`cloudrest-api-surface.md:192`).
- Fake cloud has no icon route: `server.dart:138-171` handles token-info, channels, channels/states, PATCH
  channels/{id}; everything else is 404 (:168-169).

## 4. Current Ostoja code (apps/mobile/lib)

- `domain/entities/channel_function.dart:4-13` enum: thermometer 40, humidityAndTemperature 45, rollerShutter 110,
  powerSwitch 130, lightSwitch 140, thermostat 420, pumpSwitch 960, heatOrColdSourceSwitch 970, unsupported -1. No
  42, 310, 500, 1000 or other M2 ids. `fromId` (:19-22) maps others to unsupported; `isControllable` (:24-27) and
  `offers` (:30-35) are switch-based. High.
- Unknown functions are not filtered: REST client maps them to unsupported (`supla_cloud_rest_client.dart:95`);
  `list_channels.dart:9` passes them through; `channel_tile.dart:76` shows "unsupported in this version"; covered by
  `channel_list_screen_test.dart:131-134` and `supla_cloud_rest_client_test.dart:60-76`. High.
- `domain/entities/channel_state.dart:3-16`: on, shutPercent, temperature, humidity, targetTemperature. No closed,
  flooded, mode, heating, cooling, temperatureCool, connectedCode or meter values. High.
- `domain/entities/channel.dart:5-22`: id, caption, location, function, state, online, temperatureRange. No icon
  field, no history type. High.
- REST client endpoints: token-info (:34), channels?include=location,state (:43), channels/states (:53), PATCH
  channels/{id} (:82). No measurement-logs or user-icons. `_state` (:114-121) reads on, shut, temperatureMain or
  temperature, humidityMain or humidity, temperatureHeat. High.
- `online` comes from `state.connected` in listChannels (:97) but from `devices[].connected` in channelStates
  (:55-58, :63): two sources for one concept. High (code).
- `_range` (:102-112) reads temperatureConstraints via defaultTemperatureConstraintName (default 'room').
- `_read` (:125-137) is JSON-only and maps decode/parse failures to ServerError; `_send` (:139-179) returns raw bytes
  and maps status (401/403 Unauthorized, >=500 ServerError, >=400 ActionRejected for actions else ServerError). A
  binary fetch could reuse `_send`. High.
- `domain/repositories/channel_repository.dart:45-48`: listChannels, channelStates, execute. No history or icon
  method. High.
- `use_cases/refresh_channel_states.dart:22-38` merges states by id, ignores unknown ids. High.

## 5. Fake cloud and recorder

- `server.dart`: `_api` routes (:150-169); `GET channels` drops state unless include has 'state' (:154-161); PATCH
  returns 202 (:165-167); control routes :113-136; non-/api/3 paths 404 (:82-84). High.
- `state.dart`: reset (:28-49) loads both fixture files. apply (:73-97) checks possibleActions (:76-78); only
  TURN_ON/TURN_OFF, REVEAL, SHUT and HVAC_SET_TEMPERATURE (roomMin/roomMax only, :91) change state; STOP, OPEN,
  CLOSE and HVAC mode switches are accepted without change. setOffline (:61-70) sets connectedCode 'DISCONNECTED'
  (:68), a value not in recorded data. High.
- `bin/record.dart`: three GETs only (token-info, channels?include=location,state :81, channels/states :83); no
  measurement-logs or user-icons. Sanitiser is the only transform (:84-91). High.
- Adding a function touches: sanitiser `_stateKeys` (:10-27), `_config` (:171-189), `_channel` (:105-136),
  `addHandmade` (:56-103), and `state.apply` (`state.dart:73-97`).

## 6. Prior research reuse (docs/sdd/research/2026-11-11-mobile-app-foundation/)

- `research.md` K3 (:35): REST offers channel list/detail, PATCH actions, bulk `/channels/states`, measurement logs.
  High (code), Medium (behaviour). K15 (:47): supla-cloud `APP_ENV=e2e` exists, not run.
- `cloudrest-api-surface.md` §3.6 (:158-170): `GET /channels/{channel}/measurement-logs` (controller :506,
  ROLE_CHANNELS_R, yaml :372); CSV export ROLE_CHANNELS_FILES (:733, yaml :326). Params: afterTimestamp,
  beforeTimestamp, order (ASC/DESC), logsType (default, voltageHistory, powerActiveHistory, currentHistory,
  voltageAberrations), limit (1-5000, default 5000), offset. Headers X-Total-Count, X-Count, X-Min-Timestamp,
  X-Max-Timestamp. High (code).
- `cloudrest-api-surface.md` §3.8 (:192): `GET /user-icons` (controller :223); image
  `GET /user-icons/{userIcon}/{imageIndex}` (:265) with ROLE_CHANNELS_FILES.
- **Scope gap:** `cloudrest-api-surface.md:98` defers role→scope mapping to auth findings, but `cloudrest-auth.md`
  has no mapping for ROLE_CHANNELS_FILES. M1 token scopes: channels_r, channels_ea, locations_r (ADR-0002:18;
  `sanitiser.dart:7`). channels_r covering measurement-logs (ROLE_CHANNELS_R) is prior-supported; coverage of the
  file/icon routes (ROLE_CHANNELS_FILES) is not established. High (for the gap).
- `ios-transport-auth.md:72`: history REST with limit=5000 and afterTimestamp (SuplaCloudService.swift:498-506);
  :74: icons via `/api/3/user-icons?include=images&ids=` (SuplaCloudService.swift:510). High.
- `ios-feature-inventory.md:43` (F12 history for thermometer, humidity, electricity, impulse counter, GPM), :45 (F14
  user icons by id).
- `android-findings.md` F7 (:80) meters 310/315/320/330/340; F8 (:81) 40/42/45 with measurement-logs (18 GET
  methods, SuplaCloudService.kt:55-212); F14 (:87) sensor-only: FLOOD 1000, WIND 250, PRESSURE 260, RAIN 270,
  MOTION 1010, SMOKE 1030, CO 1040, GAS 1050 and others; F25 (:98) measurementsdownload to local DB; F26 (:99) icons
  via DownloadUserIconsWorker.kt:58; §4 (:127) unknown ids → UNKNOWN.
- `auraton-supla.md:45` (HUMIDITYANDTEMPERATURE 45), :47 (NOLIQUIDSENSOR 80; CHANNELTYPE_BINARYSENSOR 1000). Cloud
  enum FLOOD_SENSOR = 1000 (ChannelFunction.php:188) and type SENSORNO = 1000 (ChannelType.php:79): 1000 is both a
  function id and a type id.
- `00-summary.md:47` and `99-verification.md` V1/V3: REST in the official apps is used for history, OCR photos,
  user icons, electricity-meter detail; SRPC for live values. High.
- Prior research did not verify userIconId/altIcon field names, nor logsType or retention per function.

## 7. Gaps

- Meter value keys (ELECTRICITYMETER, IC_*): no fixture value; needs a raw reply or a sanitiser change.
- Icon fields on channels: no fixture, no verified field name.
- measurement-logs: no fixture, no fake-cloud route, no recorder call; contract only from code.
- Config fields for sensors and meters: dropped by the sanitiser (:171-189); only HVAC has config.

## Rejected Information

| Information | Source | Why rejected | Re-include if |
| --- | --- | --- | --- |
| Cloud enum FLOOD_SENSOR=1000 and type SENSORNO=1000 detail | ChannelFunction.php:188, ChannelType.php:79 | Full enum owned by cloud-state | Full function enum needed |
| Auraton fixture (function 80 NOLIQUIDSENSOR) | auraton-supla.md:48 | Cloud test fixture in another repo; Auraton not in M2 | Auraton devices in scope |
| Cloud `HasIcon getUserIcon()` | supla-cloud src/Entity/HasIcon.php:9 | Owned by cloud-history-icons | Icon contract needed from cloud side |
| sanitiser_test raw input with altIcon and userIcon | sanitiser_test.dart:15-16 | Test input only | Icon fields need explicit sanitiser test |
| connectedCode 'DISCONNECTED' from setOffline | state.dart:68 | Control value, not recorded data | Offline behaviour for sensors needed in tests |
| Android SuplaFunction 74-entry enum | android-findings.md:122-127 | Owned by android-app | Android function list needed |
| Thermostat screen default range 5-30 | thermostat_screen.dart:27 | M1 thermostat UI | Thermostat range work |
