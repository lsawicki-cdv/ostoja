# iOS feature inventory (category ios-app, RQ1, RQ2 client side)

Repo root: `/home/lsawicki/Projects/CDV/supla/supla-ios` (cited as `path:line`, relative to root).
Method: directory listings of `SUPLA/Features/`, `SUPLA/Repositories/`, `SUPLAWidgets/`, `SUPLA/CarPlay/`,
targeted greps for SRPC calls (`supla_client_*`, `supla_single_call_*`), REST paths, entitlements and
Info.plist keys. Directories listed but not opened are marked "dir only".

Transport tags: **SRPC** = persistent client session (`SASuplaClient`) or one-shot single call
(`SingleCallImpl`) against supla-core; **REST** = Supla Cloud HTTP API; **push** = APNs; **other** = local
device HTTP, local storage, OS API.

## Platform facts

| Fact | Evidence |
| --- | --- |
| Minimum iOS 15.6 for the app (pods); widgets gated to iOS 17 and iOS 18 | `Podfile:1`, `SUPLAWidgets/SUPLAWidgetsBundle.swift:26-33` |
| Targets: app `SUPLA`, unit tests `SUPLATests`, app extension `SUPLAWidgetsExtension`. No watch, App Intents-extension, or UI test target | `SUPLA.xcodeproj/project.pbxproj:8266-8330` (productType lines 8285, 8305, 8326) |
| Bundle IDs `com.acsoftware.ios.supla` and `com.acsoftware.ios.supla.SUPLAWidgets` | `SUPLA.xcodeproj/project.pbxproj:10540`, `:10689` |
| Background modes: `fetch`, `remote-notification` | `SUPLA/Info.plist:47-51` |
| 18 `*.lproj` localisation directories | `find . -name "*.lproj"` (18 hits); `SUPLA/Resources/` |
| Shared core is a prebuilt xcframework (`SharedCore`, `LibSuplaClient`, `LibSsl`) | repo root `*.xcframework`; `SUPLA/SuplaClient.h:22` (imports `SharedCore/SharedCore.h`) |
| Entitlements: APS `development` value; associated domain `applinks:supla.org`; CarPlay driving task; NFC `TAG`; Wi-Fi info and hotspot configuration; app group `group.org.supla.ios` | `SUPLA/SUPLA.entitlements:5-6, 9, 11-12, 17-19, 21-23`; `SUPLAWidgetsExtension.entitlements` (app group only) |

## Feature inventory

Channel functions column lists the `SUPLA_CHANNELFNC_*` values referenced in iOS code. The codebase
references 70 distinct channel-function constants (`grep -rhoE SUPLA_CHANNELFNC_ ... | sort -u`). Only
`SUPLA_CHANNELTYPE_BRIDGE` and `SUPLA_CHANNELTYPE_ELECTRICITY_METER` appear as channel-type constants.

| # | Feature | Description | Channel functions involved | Backend path | Evidence (path:line) |
| --- | --- | --- | --- | --- | --- |
| F1 | Account / profile add (Email or Access ID) | Creates a profile; auth type is `email` (0) or `accessId` (1). Autodiscover lookup by e-mail | all | SRPC register; REST autodiscover (`autodiscover.supla.org`) | `SUPLA/Model/CoreData/AuthorizationType.swift:20-22`; `SUPLA/Repositories/SuplaCloudClientRepository.swift:30`; `SUPLA/SuplaClient.m:514-525` |
| F2 | Multiple profiles, profile chooser, profile list, ordering | Several accounts/servers, switch active profile. Feature dirs `SUPLA/Features/ProfilesList/`, `ProfileChooser/`, `CreateProfile/` (5 files each, dir only) | all | SRPC per active profile | `SUPLA/UseCase/Profile/LoadActiveProfileUrlUseCase.swift:30-31` (cloud.supla.org and beta-cloud.supla.org presets); dir listing only for screens |
| F3 | Create account | Opens the web registration page in a WebView | n/a | other (web) | `SUPLA/Features/CreateAccount/CreateAccountVC.m:51` (`https://cloud.supla.org/register`) |
| F4 | Channel list (home) | Lists visible channels per location, live updated | all | SRPC (callbacks) | `SUPLA/Repositories/ChannelRepository.swift:24-31`; `SUPLA/SuplaClient.m:543` (`cb_channel_update`) |
| F5 | Live channel state | Pushes value changes from the server into the app while connected | all | SRPC (persistent session) | `SUPLA/SuplaClient.m:546` (`cb_channel_value_update`), handler `SUPLA/SuplaClient.m:895` |
| F6 | Control actions (switch, roller shutter, gate, valve, RGB/dimmer, facade blind, etc.) | Sends SRPC action (`execute_action`) for channel, group, or scene subject | SWITCH, ROLLERSHUTTER, GATE, VALVE, RGB/DIMMER, CONTROLLINGTHE* family (dir only) | SRPC | `SUPLA/SuplaClient.m:1680`; `SUPLA/UseCase/Client/ExecuteRgbActionUseCase.swift:37`; `SUPLA/UseCase/Client/ExecuteRollerShutterActionUseCase.swift:25`; `SUPLA/Model/SubjectType.swift:22-24` (channel, group, scene) |
| F7 | RGB / dimmer / CCT set | Sends colour, brightness, CCT in one call | RGBLIGHTING, DIMMER, DIMMER_CCT, DIMMERANDRGBLIGHTING, DIMMER_CCT_AND_RGB | SRPC | `SUPLA/SuplaClient.m:1218-1243` (`supla_client_set_rgbw`) |
| F8 | Channel detail screens (per type) | Detail screens: Switch (+Timer), Thermostat (+Schedule, History, Heatpol), Thermometer, Humidity, Window family, Gate, Valve, Container, Recuperator, RGB/Dimmer, Impulse counter (+Photo), Electricity meter (+Settings, History), General-purpose measurement / meter | SWITCH, THERMOSTAT, HVAC_*, THERMOMETER, HUMIDITY, CONTROLLINGTHE*, OPENINGSENSOR_*, VALVE_*, CONTAINER_LEVEL_SENSOR, HVAC_HRV, IC_*, ELECTRICITY_METER, GENERAL_PURPOSE_* | SRPC (state, config); REST (history, see F12) | `SUPLA/Features/Details/` (15 subfolders, 261 files, dir listing) |
| F9 | Channel and device configuration | Get and set channel config, device config, channel function, captions | all | SRPC | `SUPLA/SuplaClient.m:1414` (`getChannelConfig`), `:1478` (`setChannelCaption`), `:1521` (`supla_client_set_channel_function`); `SUPLA/SuplaClient.h:24-51` (protocol `SuplaClientProtocol`) |
| F10 | Timers on switches | Arms a timer on a remote channel (on/off after N ms) | SWITCH family | SRPC | `SUPLA/SuplaClient.m` `timerArmFor:` method calling `supla_client_timer_arm`; detail UI `SUPLA/Features/Details/SwitchDetail/TimerDetail/SwitchTimerDetailVC.swift` |
| F11 | Thermostat schedules (weekly calendar) | Editing and reading the weekly schedule program | HVAC_THERMOSTAT, HVAC_THERMOSTAT_HEAT_COOL, HVAC_DOMESTIC_HOT_WATER | SRPC (config) | `SUPLA/SAThermostatScheduleCfg.m`, `SUPLA/SAThermostatCalendar.m`, `SUPLA/Features/Details/ThermostatDetail/ScheduleDetail/` (dir); `SUPLATests/Tests/Model/SuplaClient/SuplaWeeklyScheduleProgramTests.swift` |
| F12 | Measurement history and charts | Initial and incremental measurement logs per channel, history for thermometer, humidity, electricity, impulse counter, GPM, thermostat | THERMOMETER, HUMIDITY, HUMIDITYANDTEMPERATURE, ELECTRICITY_METER, IC_*, GENERAL_PURPOSE_* | **REST** | `SUPLA/Core/Networking/SuplaCloud/SuplaCloudService.swift:500-506` (`/api/3/channels/{remoteId}/measurement-logs`), builders `:448-479`; per-type repos `SUPLA/Repositories/Measurements/` (11 files, dir) |
| F13 | Impulse counter photos (OCR) | Photo list and OCR images for a counter | IC_* | **REST** | `SUPLA/Core/Networking/SuplaCloud/SuplaCloudService.swift:508` (`/api/3/integrations/ocr/{remoteId}/images`); `SUPLA/Features/Details/ImpulseCounter/CounterPhoto/CounterPhotoVM.swift:82-83` |
| F14 | User icons | Fetches custom icon images by id | all | **REST** | `SUPLA/Core/Networking/SuplaCloud/SuplaCloudService.swift:510` (`/api/3/user-icons?include=images&ids=`) |
| F15 | Scenes | Lists visible scenes per profile or location; executes a scene; caption change | scene (SubjectType 3) | SRPC | `SUPLA/Repositories/SceneRepository.swift:25-32`; `SUPLA/SuplaClient.h` (`setSceneCaption`); `SUPLA/SuplaClient.m:569` (`cb_scene_update`), `:570` (`cb_scene_state_update`) |
| F16 | Channel groups | Lists groups, executes group action, caption change | group (SubjectType 2) | SRPC | `SUPLA/Repositories/GroupRepository.swift:23-30`; `SUPLA/SuplaClient.m:544` (`cb_channelgroup_update`); `SUPLA/Features/GroupList/` (dir) |
| F17 | Locations and location ordering | Lists locations, caption change, reordering of locations | n/a | SRPC (caption); local DB for ordering | `SUPLA/Repositories/LocationRepository.swift:23-46`; `SUPLA/Features/LocationOrdering/` (dir) |
| F18 | Notifications log | Local list of notifications received; filter, delete, delete older than a month | n/a | push (APNs payload stored locally) | `SUPLA/AppDelegate.swift:75-86` (`didReceiveRemoteNotification` inserts into store); `SUPLA/Repositories/NotificationRepository.swift:22-25`; `SUPLA/Features/NotificationsLog/` (5 files, dir) |
| F19 | Push registration (APNs token to Supla server) | Requests permission, registers for remote notifications, sends token to each profile's server; refreshes token at most every 7 days when unchanged | n/a | push + SRPC | `SUPLA/AppDelegate.swift:61-70` (token received), `:98-110` (permission, `registerForRemoteNotifications`); `SUPLA/SuplaClient.m:784-785` (token sent on registration), `:1691-1696` (`supla_client_pn_register_client_token`); `SUPLA/Features/UpdateToken/UpdateTokenTask.swift:22` (7-day pause), `:38`, `:86`; `SUPLA/Core/Networking/SingleCall/SingleCall.swift:30-35` (single-call variant) |
| F20 | Home-screen widgets (WidgetKit) | Value widget (small, medium; iOS 17+), single-action (small; iOS 17+), double-action (small; iOS 17+), all-actions (medium, large; iOS 17+), control button (iOS 18+, ControlWidget) | value/actions of any channel or scene | SRPC single call | `SUPLAWidgets/SUPLAWidgetsBundle.swift:23-37`; `SUPLAWidgets/Widgets/SuplaValueWidget.swift:26-39`, `SuplaSingleActionWidget.swift:25-34`, `SuplaDoubleActionWidget.swift:25-34`, `SuplaAllActionsWidget.swift:25-34`, `SuplaControlButtonWidget.swift:27-38` |
| F21 | Widget data sharing | Widget configuration and cached data via app group | n/a | other (local shared container) | `SUPLA/Core/Config/GroupSharedSettings.swift:22-38`; `SUPLA/Core/Config/GroupShared/WidgetAction.swift`, `WidgetChannel.swift` (App Intents import) |
| F22 | App Intents (widget configuration and trigger only) | `TriggerActionIntent` runs an action from a widget; widget-configuration intents; `AppEntity` types for channel, location, profile | single action | SRPC single call | `SUPLAWidgets/Widgets/TriggerActionIntent.swift:22-42`; `SUPLAWidgets/Parameters/ChannelParameter.swift:22`, `LocationParameter.swift:22`, `ProfileParameter.swift:22`; `SUPLAWidgets/Extensions/AppIntent+Action.swift:24-35` |
| F23 | Siri / Shortcuts (App Shortcuts) | **Not found.** No `AppShortcutsProvider`, no `AppShortcut(` declaration, no Siri intent-donation (`INInteraction`) | n/a | n/a | grep over `SUPLA`, `SUPLAWidgets` for `AppShortcutsProvider`, `AppShortcut(`, `INInteraction`, `INIntent` returned no matches |
| F24 | CarPlay | CarPlay scene (`SUPLA-Car`) shows a user-curated list of CarPlay items; items run an action via single call, or open the channel; list refreshed when channels update | channel, group, scene | SRPC single call (action); local DB (list) | `SUPLA/Info.plist:85-93`; `SUPLA/SUPLA.entitlements:11-12` (`carplay-driving-task`); `SUPLA/CarPlay/CarPlaySceneDelegate.swift:23-71` (scene, templates, refresh), `:100-111` (item click, `executeAction`); `SUPLA/Features/CarPlay/Add/CarPlayAddVM.swift:22-28`; `SUPLA/Features/CarPlay/List/CarPlayListVM.swift:21-32`; `SUPLA/Repositories/CarPlayItemRepository.swift:22-24` |
| F25 | Apple Watch | **Not found.** No WatchKit or WatchConnectivity code, no watch target, no `WKCompanionAppBundleIdentifier` key. The only match for "Watch" in code is a C variable name in the Z-Wave wizard | n/a | n/a | `SUPLA.xcodeproj/project.pbxproj:8266-8330` (three targets); `SUPLA/Features/ZWave/SAZWaveConfigurationWizardVC.m:86-87` (`_watchdogTimer`, not Apple Watch) |
| F26 | NFC tags | Prepare (write) and lock NFC tags with an `https://supla.org/tag/<uuid>` URI record; call a tag action on tap; deep link route `callNfcAction`; tag list and edit | any action | SRPC single call (execution); other (NFC) | `SUPLA/UseCase/Nfc/PrepareNfcTagUseCase.swift:44`, `:209` (URI record); `SUPLA/UseCase/Nfc/LockNfcTagUseCase.swift:44`; `SUPLA/Features/Nfc/Call/CallNfcActionVM.swift:24`, `:63`; `SUPLA/Core/Navigation/SwiftUI/DeepLinkRoute.swift:25-27`; `SUPLA/SUPLA.entitlements:17-19` (`TAG`); `SUPLA/Info.plist:102-103` |
| F27 | Universal / deep links | `applinks:supla.org` handled on continue-user-activity and open-URL; only one route (`callNfcAction`) | n/a | other | `SUPLA/SUPLA.entitlements:9`; `SUPLA/SceneDelegate.swift:135-147`, `:234-236`; `SUPLA/Core/Navigation/SwiftUI/DeepLinkRoute.swift:25-38` |
| F28 | App lock (Face ID / passcode) | Lock screen on app start, PIN setup | n/a | other (local) | `SUPLA/Features/LockScreen/LockScreenVM.swift:39` (`LAContext`); `SUPLA/Features/PinSetup/PinSetupVM.swift:31`; `SUPLA/Info.plist:7-8` (`NSFaceIDUsageDescription`) |
| F29 | Device Wi-Fi setup (add wizard) | Connects to the device's own Wi-Fi access point (`192.168.4.1`), reads device pages over local HTTP, posts Wi-Fi and server settings, then checks connectivity. Uses hotspot configuration and current SSID | device setup; `SUPLA/Model/Esp/EspDeviceProtocol.swift` (supla or mqtt device protocol) | **other** (local HTTP to device, not Supla Cloud) | `SUPLA/Repositories/Esp/EspRepository.swift:49-50` (`http://192.168.4.1`, `https://192.168.4.1`); `SUPLA/UseCase/Infrastructure/ProvideCurrentSsidUseCase.swift:28-31` (`CNCopyCurrentNetworkInfo`); `SUPLA/Features/AddWizard/AddWizardVM.swift:478-481` (`NEHotspotConfigurationManager`); `SUPLA/UseCase/AddWizard/AwaitConnectivityUseCase.swift:22` (`captive.apple.com` probe); `SUPLA/SUPLA.entitlements` (`hotspot`, `wifi-info` keys); `SUPLA/Info.plist:98-101` (location for SSID) |
| F30 | Z-Wave management | Add/remove/assign node ID, node list, wake-up settings, reset and clear, config mode | Z-Wave controller channel | SRPC | `SUPLA/SuplaClient.m:1577` (`supla_client_zwave_add_node`) and sibling `supla_client_zwave_*` calls; `SUPLA/Features/ZWave/` (3 files, Objective-C wizard) |
| F31 | Device calibration and config tools | Dimmer, RGBW, DIW, VL, digiglass calibration; device calibration commands | RGB/DIMMER, DIGIGLASS_*, VL | SRPC | `SUPLA/SuplaClient.m:1271`, `:1332` (`supla_client_device_calcfg_request`); `SUPLA/SADimmerCalibrationTool.m`, `SUPLA/SADiwCalibrationTool.m`, `SUPLA/SAVLCalibrationTool.m` |
| F32 | Device channel reconnect | Asks server to reconnect a device | n/a | SRPC | `SUPLA/SuplaClient.m:1561` (`supla_client_reconnect_device`) |
| F33 | Superuser authorization | Email and password authorization for superuser-only operations | n/a | SRPC | `SUPLA/SuplaClient.m:1384` (`supla_client_superuser_authorization_request`) |
| F34 | Light source lifespan | Reset counter, set lifespan time | LIGHTSWITCH, lamp-type channels | SRPC | `SUPLA/SuplaClient.m:1447` (`supla_client_set_lightsource_lifespan`); `SUPLA/Features/LightSourceLifespanSettings/` (dir) |
| F35 | Channel cleanup | Removes unavailable channels | n/a | SRPC | `SUPLA/Features/ChannelsCleanup/SuplaClientAsyncChannelsManager.swift` (dir only, not opened) |
| F36 | Device catalogue, status, app settings, about, rate app, web content | Dir listing only | n/a | other / REST-free | `SUPLA/Features/DeviceCatalog/` (3 files), `Status/` (5), `AppSettings/` (14), `About/` (5), `RateApp/` (3), `WebContent/` (2); external links `SUPLA/Core/Navigation/SwiftUI/AppRouter.swift:107-115` |

### Features with no iOS counterpart in this repo (iOS-specific or iOS-absent)

Items marked iOS-only are the ones the brief asks to surface. The Android side is not checked here, so
"iOS-only" means "found in iOS code, not verified against Android" (see the android-* findings for the
comparison).

| Feature | Status in iOS | Evidence |
| --- | --- | --- |
| Home-screen widgets incl. iOS 18 control widget | Present (iOS-specific in the sense of WidgetKit) | F20, F21 |
| CarPlay | Present | F24 |
| Siri / App Shortcuts | **Absent** | F23 |
| App Intents for widgets | Present (widget scope only) | F22 |
| Apple Watch | **Absent** | F25 |
| NFC tags | Present | F26 |
| Wi-Fi SSID and hotspot device setup | Present | F29 |
| Face ID app lock | Present | F28 |
| Live Activities (ActivityKit) | **Absent** (grep for `ActivityKit`, `ActivityAttributes`, `LiveActivity` no matches) | repo-wide grep |

## Gaps and open points

- Dir-only items (F2, F8 details, F35, F36) were not opened file by file. Their function list is taken from
  directory names, so they are not confirmed behaviour.
- The count of channel-type/function support is based on constant references. Some constants may be used
  only in shared mapping code. The counts are "referenced in iOS code", not "fully rendered".
- No evidence was gathered on push delivery on the server side (outside this category, see core-protocol).

## Rejected Information

| # | Information | Source | Rejection Reason | Re-include If |
| --- | --- | --- | --- | --- |
| 1 | `ChartDataSet.patch` at repo root patches the charting library | `supla-ios/ChartDataSet.patch` | Build/dependency patch for chart rendering, not a user feature or backend path | Scope includes chart-library maintenance or vendoring |
| 2 | Legacy `SUPLA/Features/Details/LegacyDetail/` UIKit detail screens coexist with SwiftUI detail screens | `SUPLA/Features/Details/LegacyDetail/` | Same features, older UI layer; not a separate feature | Scope includes migration to a single UI stack |
| 3 | Electricity meter history and impulse counter storage in Core Data (`SUPLA 14.xcdatamodeld`, measurement item entities) | `SUPLA/SAElectricityMeasurementItem+CoreDataClass.h`, `SUPLA/SUPLA.xcdatamodeld` | Storage of measurement items, a data-model detail below feature level | Scope includes offline caching or local data model |
| 4 | `EspDeviceProtocol.mqtt` enum case (device protocol id 1) | `SUPLA/Model/Esp/EspDeviceProtocol.swift:21-38` | Describes the device's own connection protocol chosen during provisioning, not a transport the app uses. Relevant to device side | Scope includes device firmware or device provisioning protocol (RQ3/RQ5) |
| 5 | Hpple HTML parser vendored under `SUPLA/hpple` | `SUPLA/hpple/` | Third-party library used to parse ESP device HTML | Scope includes dependency audit |
| 6 | Licence GPL-2.0 | `README.md` (licence section), `LICENSE` | Licensing is out of scope per plan (noting only) | Scope includes licence analysis |
| 7 | Android-side feature comparison | `sources.md` Android list (not opened here) | Other category (android-app) | Always in android-* findings |
| 8 | Xcode project features beyond the three targets (e.g. Podfile lock versions) | `Podfile.lock` | Dependency versions do not change the feature inventory | Scope includes dependency upgrade or security review |

## Actor Relevance

No actors defined. The research plan's Actors section names only the engineer and the Supla ecosystem roles
(mobile client, Supla Cloud, device/gateway); the plan states that no per-actor sections are needed.
