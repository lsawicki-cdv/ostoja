# Android app findings — category android-app

> Provenance: written by the `wizzdev-sdd:information-gatherer` agent (source_category=android-app) and returned in
> its final report instead of a file; persisted verbatim by the orchestrator on 2026-11-11. Repo root:
> `/home/lsawicki/Projects/CDV/supla/supla-android`; all paths relative to it.

## 1. Answers at a glance

- **Live state and actions (SRPC).** Channel list, channel values, and all control actions go over the native
  `libsuplaclient` (SRPC, port-based). The Java side is `app/src/main/java/org/supla/android/lib/SuplaClient.java`.
  The native library is prebuilt (`app/src/main/libs/*/libsuplaclient.so`); its C source is not in this repo.
- **History, photos, icons (REST).** REST `/api/3/...`
  (`app/src/main/java/org/supla/android/data/source/remote/rest/SuplaCloudService.kt:52`) serves measurement logs, OCR
  photos, electricity meter channel detail, user icons, and measurement export.
- **REST cannot run alone in this client.** The Bearer token for REST is obtained only through an SRPC session
  (`SuplaClient.java:547-550`: `oAuthTokenRequest()` returns early when `!registered()`). The app has no separate
  OAuth2 authorization-code, PKCE, or personal-access-token flow. A grep for
  `pkce|code_challenge|authorization_code|authorize\?|personal.?access|client_id|/oauth` in `app/src/main` and
  `shared-core/src` returned no matches.
- **Realtime.** Live value updates arrive only as SRPC callbacks: `SuplaClient.java:1216` (`channelValueUpdate`) and
  `:1232` (`channelExtendedValueUpdate`). No WebSocket, MQTT, or SSE client code was found.
- **Push.** Notification display uses Firebase Cloud Messaging: `app/build.gradle.kts:181-182` (`firebase-messaging`)
  and `app/src/main/java/org/supla/android/core/notifications/NotificationMessagingService.kt:37-80`. The FCM token is
  registered with the Supla server over SRPC: `SuplaClient.java:864-869` and `:1011`, native `:321`.
- **Device-local HTTP.** The add-device wizard talks to the device's own access point at `http://192.168.4.1`
  (`app/src/main/java/org/supla/android/di/EspModule.kt:91`, `data/source/remote/esp/EspService.kt:28-46`). This is
  HTML scraping with Jsoup, not Supla Cloud.

## 2. Authentication and transport

| Item | Mechanism | Evidence |
| --- | --- | --- |
| Profile model | Local Room entity with `serverForAccessId`, `serverForEmail`, `serverAutoDetect`, `emailAuth`, `accessId`, `preferredProtocolVersion` | `app/src/main/java/org/supla/android/data/source/local/entity/ProfileEntity.kt:29-50` |
| Auth method A: Access ID | Sends `cfg.AccessID` and `cfg.AccessIDpwd` in SRPC registration; host = `serverForAccessId` | `SuplaClient.java:1522-1531`; `ProfileEntity.kt:47` |
| Auth method B: e-mail + one-time password | `cfg.Email`, `cfg.setPassword(oneTimePassword)`; host = `serverForEmail` | `SuplaClient.java:1536-1549` |
| Server auto-discovery (e-mail mode) | HTTPS GET `https://autodiscover.supla.org/users/{email}`, reads JSON field `server` | `SuplaClient.java:1410-1450` (authority at `:1417`); trigger at `:1538-1545` |
| Client identity | `cfg.clientGUID`, `cfg.AuthKey` from encrypted prefs; `cfg.Name` = "MANUFACTURER MODEL"; `cfg.SoftVer` = "Android<ver>/<app version>" | `SuplaClient.java:1523-1526` |
| Protocol version | `cfg.protocol_version` = profile's preferred; after 2 failed tries it is forced to 4 ("supla-server v1.0 for Raspberry Compatibility fix") | `SuplaClient.java:124`, `:1533-1535`, `:1553` |
| TLS config visible in Java | `SuplaCfg` fields `tcp_port`, `ssl_port`, `ssl_enabled`; the handshake itself is native | `app/src/main/java/org/supla/android/lib/SuplaCfg.java:33-37` |
| REST token acquisition | `scOAuthTokenRequest` (native `SuplaClient.java:258`, wrapper `:547-566`, 5 s rate limit `:553`); result stored in `SuplaCloudConfigHolder.token` | `SuplaClient.java:547-566`; `:1254-1268` (`onOAuthTokenRequestResult`) |
| REST token model | `SuplaOAuthToken(resultCode, expiresIn, token)`. `getUrl()` base64-decodes the last `.`-separated segment of the token and parses it as a URL. `isAlive()` = remaining lifetime >= 20 s | `app/src/main/java/org/supla/android/lib/SuplaOAuthToken.java:56-75`, `:85-87` |
| REST base URL | Taken from the token's URL: `"${protocol}://${authority}/${path}"` | `app/src/main/java/org/supla/android/core/networking/suplacloud/SuplaCloudConfigHolder.kt:42-45` |
| REST auth header | `Authorization: Bearer <token>` | `core/networking/suplacloud/AuthInterceptor.kt:33` |
| REST 401 refresh | `TokenAuthenticator` requests a new SRPC token and polls up to about 5 s (51 x 100 ms) | `core/networking/suplacloud/TokenAuthenticator.kt:33-58` |
| Retrofit base URL wait | `requireUrl()` triggers `oAuthTokenRequest()` and polls the config up to about 5 s | `data/source/remote/rest/SuplaCloudService.kt:293-300` |
| Default cloud for web flows | `https://cloud.supla.org` when no server is set or in e-mail auto-detect mode | `usecases/profile/LoadActiveProfileUrlUseCase.kt:27-37`; `values/strings.xml:23` |

**Custom-server TLS (security-relevant evidence).**

- The custom trust manager applies whenever the token URL authority does not contain `.supla.org`
  (`core/networking/suplacloud/SuplaCloudConfigHolder.kt:59-65`).
- `checkServerTrusted` validates the chain only when `certs.size > 1` (`SuplaCloudConfigHolder.kt:76-95`). A
  single-certificate chain is accepted without validation.
- `checkClientTrusted` is empty (`SuplaCloudConfigHolder.kt:73-74`).
- `hostnameVerifier { _, _ -> true }` is set for the same case
  (`core/networking/suplacloud/OkHttpClientProvider.kt:53-54`).
- HTTP logging is `BODY` in debug builds and `BASIC` in release (`OkHttpClientProvider.kt:38-44`). No `redactHeader`
  call exists in that provider, so debug logs would include the Bearer header.

**Account creation and deletion.** Web views only, not native. Create:
`features/createaccountweb/CreateAccountWebViewModel.kt:42` (intercepts `https://cloud.supla.org/register`). Delete:
`values/strings.xml:26-27` (`delete_url` = `https://{SERVER_ADDRESS}/<hash path>`). Native create/edit form:
`features/createaccount/CreateAccountViewModel.kt:124-148`.

## 3. Feature inventory

Backend tag key: **SRPC** = native libsuplaclient session; **REST** = `/api/3` with Bearer token; **push** = FCM;
**other** = local DB, device-local HTTP, or web view. Channel functions use `SuplaFunction` names
(`shared-core/src/commonMain/kotlin/org/supla/core/shared/data/model/general/SuplaFunction.kt`, enum at `:23-97`).
Feature directories are under `app/src/main/java/org/supla/android/features/`.

| # | Feature | What it does | Channel functions involved | Backend | Evidence |
| --- | --- | --- | --- | --- | --- |
| F1 | `main`, `channellist` | Main list of channels, live state | all; mapped by `usecases/channel/ChannelToListItemMapper.kt` | SRPC (state); local Room | `lib/SuplaClient.java:957` (`onRegistered`), `:1059` (`channelUpdate`), `:1216`, `:1232` |
| F2 | `locationreorder`, `channelscleanup`, `scenescleanup` | Local ordering and hiding of locations, channels, scenes | n/a | other (local DB) | file names |
| F3 | `details/switchdetail` | Switch, light, staircase timer, pump, heat/cold source | LIGHTSWITCH 140, POWER_SWITCH 130, STAIRCASE_TIMER 300, PUMP_SWITCH 960, HEAT_OR_COLD_SOURCE_SWITCH 970 | SRPC (`scExecuteAction`, `scTimerArm`) | `usecases/details/ProvideChannelDetailTypeUseCase.kt:38-42`; `SuplaClient.java:476` (`timerArm`), native `:240` |
| F4 | `details/windowdetail/*` (roller shutter, roof window, facade blinds, terrace awning, projector screen, curtain, vertical blinds, garage door) | Open, close, stop, reveal, shut, partial positions; calibration | CONTROLLING_THE_ROLLER_SHUTTER 110, CONTROLLING_THE_ROOF_WINDOW 115, CONTROLLING_THE_FACADE_BLIND 900, TERRACE_AWNING 910, PROJECTOR_SCREEN 920, CURTAIN 930, VERTICAL_BLIND 940, ROLLER_GARAGE_DOOR 950 | SRPC (`executeAction`, `deviceCalCfgRequest`) | `usecases/details/BaseDetailTypeProviderUseCase.kt:31-38`; `SuplaClient.java:598-612`; `lib/actions/ActionParameters.kt:59-88` |
| F5 | `details/rgbanddimmer/*` | Dimmer, CCT, RGB/RGBW, combined | DIMMER 180, DIMMER_CCT 185, RGB_LIGHTING 190, DIMMER_AND_RGB_LIGHTING 200, DIMMER_CCT_AND_RGB 205 | SRPC (`setRGBW`, `executeAction`) | `BaseDetailTypeProviderUseCase.kt:26-30`; `SuplaClient.java:490` (`setRGBW`), native `:242`; `ActionId.SET_RGBW_PARAMETERS` |
| F6 | `details/thermostatdetail/*`, `details/recuperator/*` | HVAC thermostat: setpoints, mode, weekly schedule, timer, slave thermostats, history; HRV recuperator with schedule | HVAC_THERMOSTAT 420, HVAC_THERMOSTAT_HEAT_COOL 422, HVAC_DOMESTIC_HOT_WATER 426, HVAC_HRV 430, THERMOSTAT_HEATPOL_HOMEPLUS 410 | SRPC (channel and device config); REST (history) | `ProvideChannelDetailTypeUseCase.kt:43-44`; `BaseDetailTypeProviderUseCase.kt:52-60`; `features/details/thermostatdetail/schedule/ScheduleDetailViewModel.kt:450`; `usecases/client/SetWeeklyScheduleConfigUseCase.kt:48`; `data/source/remote/SuplaChannelConfig.kt:23-31`; `ChannelDetailThermostatHP.java:631-641`; `SuplaClient.java:616`, `:636`, `:884` |
| F7 | `details/electricitymeterdetail/*`, `details/impulsecounter/*` | Electricity meter and impulse counter (gas, water, heat, electricity): general, history, settings, OCR meter photo | IC_ELECTRICITY_METER 315, IC_GAS_METER 320, IC_WATER_METER 330, IC_HEAT_METER 340, ELECTRICITY_METER 310 | REST (history; `getElectricityMeterChannel`; OCR photos); SRPC (settings) | `BaseDetailTypeProviderUseCase.kt:44-48`; `SuplaCloudService.kt:247-250`, `:227-240`; `ElectricityMeterHistoryViewModel.kt:245`; `usecases/ocr/LoadOcrPhotosUseCase.kt:39`; `LoadLatestOcrPhotoUseCase.kt:75-76` |
| F8 | `details/thermometerdetail`, `details/humiditydetail` | Temperature, humidity, combined history and charts | THERMOMETER 40, HUMIDITY 42, HUMIDITY_AND_TEMPERATURE 45 | REST (`measurement-logs`); local measurements DB | `BaseDetailTypeProviderUseCase.kt:49-51`; `SuplaCloudService.kt:55-212` (18 `measurement-logs` GET methods) |
| F9 | `details/gpmdetail` | General-purpose measurement and meter | GENERAL_PURPOSE_MEASUREMENT 520, GENERAL_PURPOSE_METER 530 | REST (history); SRPC (config type 3/4) | `BaseDetailTypeProviderUseCase.kt:63-64`; `SuplaChannelConfig.kt:27-28`; `GeneralPurposeMeasurementLogRepository.kt` |
| F10 | `details/containerdetail` | Container, septic tank, water tank, level sensor | CONTAINER 980, SEPTIC_TANK 981, WATER_TANK 982 | SRPC (config type 6) | `BaseDetailTypeProviderUseCase.kt:65-67`; `SuplaChannelConfig.kt:30` |
| F11 | `details/valveDetail` | Valve open/close and percentage | VALVE_OPEN_CLOSE 500, VALVE_PERCENTAGE 510 | SRPC | `ProvideChannelDetailTypeUseCase.kt:49-50` |
| F12 | `details/gatedetail` | Gate, door lock, garage door, gateway lock | CONTROLLING_THE_GATE 20, GATEWAY_LOCK 10, DOOR_LOCK 90, GARAGE_DOOR 30 | SRPC | `BaseDetailTypeProviderUseCase.kt:68-71` |
| F13 | Digiglass (legacy Java) | Digiglass transparency control | DIGIGLASS_HORIZONTAL 800, DIGIGLASS_VERTICAL 810 | SRPC (`setDfgTransparency`) | `ChannelDetailDigiglass.java:109`; `BaseDetailTypeProviderUseCase.kt:61-62`; `SuplaClient.java:704` |
| F14 | Sensor-only channels (no detail screen) | State display only | DEPTH 210, DISTANCE 220, WIND 250, PRESSURE 260, RAIN 270, WEIGHT 280, WEATHER_STATION 290, FLOOD 1000, MOTION 1010, BINARY 1020, SMOKE 1030, CO 1040, GAS 1050, OPEN_SENSOR_* family, etc. | SRPC | `BaseDetailTypeProviderUseCase.kt:72-105` (returns `null`) |
| F15 | `scenelist` | Execute and stop scenes; create and edit scenes in web | SubjectType SCENE | SRPC (execute/interrupt); web (create/edit) | `features/scenelist/SceneListViewModel.kt:110-111`, `:117`, `:124`, `:175`; `SuplaClient.java:1600`, `:1607`, `:1614` |
| F16 | `grouplist` | Channel groups: state, group actions; add group in web | SubjectType GROUP | SRPC (actions); web (add) | `features/grouplist/GroupListViewModel.kt:152`; `lib/actions/ActionParameters.kt:36-42` |
| F17 | `captionchangedialog` | Rename channel, group, location, scene | n/a | SRPC | `SuplaClient.java:667`, `:676`, `:686`, `:695` |
| F18 | `widget` (+ `single`, `onoff`, `extended`) | Home-screen widgets: single button, on/off pair, extended value | any; widget actions | SRPC (short-lived `SingleCall`); local DB for config | `AndroidManifest.xml:67-101`, `:131`, `:138`, `:145`; `widget/shared/WidgetConfigurationUpdater.kt:116`; `lib/singlecall/SingleCall.kt:54-111` |
| F19 | `androidauto` + `automotive` | Android Auto IoT app: list of selected items, actions | any (selected items) | SRPC (`SingleCall`); local config | `AndroidManifest.xml:59`, `:191-198`; `automotive/screen/MainScreen.kt`; `res/xml/automotive_app_desc.xml` |
| F20 | `nfc` (27 files) | NFC tags trigger actions | any; ActionId | SRPC (`SingleCall`); local DB | `AndroidManifest.xml:153-177`; `features/nfc/call/screens/callaction/CallActionViewModel.kt` |
| F21 | `addwizard` (35 files) | Add a new device: join device Wi-Fi AP, configure device (SSID, password, server, protocol), enable registration | n/a; device-side protocol | other (device HTTP at 192.168.4.1); SRPC (`scSetRegistrationEnabled`, `scGetRegistrationEnabled`) | `di/EspModule.kt:91`; `data/source/remote/esp/EspService.kt:28-46`; `SuplaClient.java:518-522`, `:723-727`; `shared-core/.../usecase/addwizard/EnableRegistrationUseCase.kt`, `CheckRegistrationEnabledUseCase.kt`; `features/addwizard/usecase/FindEspSsidUseCase.kt:30-33` |
| F22 | `addwizard` protocol choice | Device protocol: Supla (0) or MQTT (1) in the ESP config model | n/a | other | `data/source/remote/esp/EspPostData.kt:90-107`; `features/addwizard/usecase/ConfigureEspUseCase.kt:124` sets `Supla` |
| F23 | `profileslist`, `createaccount`, `createaccountweb`, `deleteaccountweb` | Multiple profiles (servers and accounts), native create form, web register, web account delete | n/a | other (local DB, web view); SRPC (session per profile) | `ProfileEntity.kt:29-50`; `CreateAccountViewModel.kt:124-148`; `CreateAccountWebViewModel.kt:42`; `values/strings.xml:25-27` |
| F24 | `status` | Status screen with an authorization dialog (user name + password) | n/a | SRPC (not fully traced) | `features/status/StatusViewModel.kt:135`; `SuplaClient.java:568-591` |
| F25 | `measurementsdownload` (24 files) | Download and export measurement history to local DB | measurement-capable functions above | REST (`measurement-logs`); local DB | `features/measurementsdownload/*UseCase.kt`; `SuplaCloudService.kt:55-212`; `res/xml/backup_descriptor.xml` |
| F26 | `icons` | Download user icons | icon ids from channels | REST | `features/icons/DownloadUserIconsWorker.kt:58`; `SuplaCloudService.kt:252-256` |
| F27 | `notificationslog`, `notificationinfo`, `core/notifications` | Notification history, detail, FCM receive and display | any | push (FCM); local DB | `NotificationMessagingService.kt:42-80`; `SuplaClient.java:1011-1013` |
| F28 | `updatetoken` | FCM token registration to server profiles | n/a | push + SRPC | `features/updatetoken/UpdateTokenWorker.kt:75`, `:113`; `core/notifications/NotificationsHelper.kt:81-93` |
| F29 | `lockscreen`, `pinsetup` | App lock: biometric and PIN | n/a | other (local) | `features/lockscreen/LockScreen.kt`; `features/pinsetup/PinSetupScreen.kt`; `app/build.gradle.kts:171` |
| F30 | `developerinfo`, `about` | Protocol and version info | n/a | SRPC (`getProtoVersion` `SuplaClient.java:529`, `getMaxProtoVersion` `:538`) | `features/developerinfo/DeveloperInfoViewModel.kt` |
| F31 | `devicecatalog` | Web view of supla.org device catalogue | n/a | other (web) | `features/devicecatalog/DeviceCatalogFragment.kt:43`; `values/strings.xml:27` |
| F32 | `webcontent`, `appsettings` | Web content viewer; app settings | n/a | other | `features/webcontent/*`; `features/appsettings/SettingsViewModel.kt` |
| F33 | Z-Wave wizard (legacy Java) | Add or remove Z-Wave nodes, node list, wake-up time, reset | Z-Wave channel functions | SRPC | `ZWaveConfigurationWizardActivity.java`; `SuplaClient.java:742-838` |
| F34 | Device calibration (legacy Java) and roller shutter calibration | Device calibration commands | window/dimmer functions | SRPC (`deviceCalCfgRequest`) | `SuplaClient.java:598-612`, `:1271-1287`; `features/details/windowdetail/*ViewModel.kt` |
| F35 | Superuser authorization | Elevated authorization for calibration and Z-Wave | n/a | SRPC | `SuperuserAuthorizationDialog.java:257`; `SuplaClient.java:568-591` |
| F36 | Channel issues and battery icons | Warnings (battery, lifespan, valve, thermostat sensor, digiglass, relay) | per function | n/a (computed from state) | `shared-core/src/commonMain/kotlin/org/supla/core/shared/usecase/channel/issues/*.kt` |

**Localisation.** 27 `res/values*` directories (`app/src/main/res/`), including Polish, German, Italian, Czech,
Slovak, Greek, Romanian, Portuguese, Lithuanian, Ukrainian, Azerbaijani and Norwegian (Bokmål).

**Action vocabulary.** `ActionId` (`lib/actions/ActionParameters.kt:59-88`) has 21 values, including NONE.
`SubjectType` (`:36-42`) has CHANNEL 1, GROUP 2, SCENE 3. SHUT and COLLAPSE are both 30; REVEAL and EXPAND both 40;
whether the aliasing is intentional was not established.

**Shared logic.** `shared-core` is a Kotlin Multiplatform module (commonMain, androidMain, iosMain, androidHostTest)
holding the channel function model, value formatters, issue providers, add-wizard registration and icon naming use
cases. `SuplaFunction` has 74 entries, including UNKNOWN and NONE (`SuplaFunction.kt:23-97`).

## 4. Channel functions and channel types

- `SuplaConst.java` declares 63 `SUPLA_CHANNELFNC_*` constants at lines 77-139.
- The app keys on function, not channel type. `SuplaConst.java` declares only `IMPULSE_COUNTER = 5010` (`:158`) and
  `BRIDGE = 8000` (`:159`).
- `SuplaFunction.from(value)` falls back to UNKNOWN for unrecognised function ids (`SuplaFunction.kt:99-107`).

## 5. Existing test setup

| Layer | What exists | Evidence |
| --- | --- | --- |
| Unit (app) | 193 `.kt`/`.java` files under `app/src/test`; 1029 `@Test` lines; 0–18 test files per feature | `app/src/test/java/org/supla/android/` |
| Unit (shared-core) | 17 files in `shared-core/src/androidHostTest`; 74 `@Test` lines | `shared-core/src/androidHostTest/kotlin/...` |
| Unit libraries | JUnit 4.13.2, Hamcrest 1.3, MockK 1.14.11, AssertJ 3.27.7, kotlinx-coroutines-test, AndroidX test | `gradle/libs.versions.toml:69-76`, `:166-175`; `app/build.gradle.kts:200-211` |
| Unit config | `isReturnDefaultValues = true`, `isIncludeAndroidResources = true` | `app/build.gradle.kts:91-95` |
| Robolectric | 0 usages | grep over `app/src/test` |
| Instrumented | No `androidTest` source set | `find . -name androidTest` returned nothing |
| UI (Compose or View) | No compose test rules; no Espresso or UiAutomator in the catalog | grep; `gradle/libs.versions.toml` |
| Golden or screenshot | None | `gradle/libs.versions.toml` |
| Lint and format | Spotless with ktlint and google-java-format | `app/build.gradle.kts:214-225`; `Development.md:43-57` |
| CI | Drone runs `./gradlew build testDebugUnitTest` only; no GitHub workflows | `.drone.yml:21-28`; `.github/` |

## 6. Declarative Conclusions

| # | Claim | Speaker | Timestamp | Supporting Reasons (quoted) | Unsupported? |
| --- | --- | --- | --- | --- | --- |
| 1 | "it does not communicate directly with devices" | README.md:34 | n/a | None given; contradicted by the add-wizard HTTP client to `http://192.168.4.1` (`di/EspModule.kt:91`) | Yes; contradicted for the add-wizard flow |
| 2 | "Run available tests and checks: `./gradlew connectedCheck`" | Development.md:36 | n/a | None; no `androidTest` sources exist and CI does not run it (`.drone.yml:28`) | Yes |
| 3 | "supla-server v1.0 for Raspberry Compatibility fix" (force protocol 4 after two failures) | Code comment, `SuplaClient.java:124, 1533` | n/a | Mechanism visible in code (`:1533-1535`); no version evidence | Yes |
| 4 | "Used only by private supla cloud instances" (custom TLS trust) | Code comment, `OkHttpClientProvider.kt:51` | n/a | Condition is `!authority.contains(".supla.org")` (`SuplaCloudConfigHolder.kt:63`), broader than the comment | Partly |

## 7. Gaps and no-evidence findings

- **SRPC TLS and framing.** Native `libsuplaclient` source is not in this repo; only `ssl_port`/`ssl_enabled` visible
  (`SuplaCfg.java:33-37`). No evidence on certificate pinning or CA set.
- **OAuth2 for REST.** No auth-code, PKCE or PAT flow in the app; the only token path is SRPC `scOAuthTokenRequest`.
- **Token format.** Last `.`-separated segment treated as base64 URL (`SuplaOAuthToken.java:56-75`); code-derived.
- **Channel-to-REST mapping.** `SuplaCloudService.getChannel` (`:242-245`) has no caller in `app/src/main`.
- **Scene and group create/edit.** Web only (`SceneListViewModel.kt:110-111`, `GroupListViewModel.kt:152`).
- **Status screen call.** `StatusViewModel.onAuthorize` (`:135`) not traced to its SRPC call.
- **Event payload.** `onEvent` (`SuplaClient.java:1248`) event types not traced.
- **Device-side MQTT.** `EspDeviceProtocol.MQTT` exists (`EspPostData.kt:90-93`) but the configure flow sets only
  Supla (`ConfigureEspUseCase.kt:124`).

## 8. Rejected Information

| # | Information | Source | Rejection Reason | Re-include If |
| --- | --- | --- | --- | --- |
| 1 | Varilight dimmer vendor page and VL calibration tool | `res/values/strings.xml:331`; legacy Java | Vendor-specific device support | Third-party vendor device parity in scope |
| 2 | Exact hash path in `delete_url` | `values/strings.xml:26-27` | Environment-specific; shape recorded in F23 | Account-deletion endpoint must be copied |
| 3 | Firebase BOM version `34.15.0` | `gradle/libs.versions.toml:24` | Dependency version, not a feature | Dependency audit in scope |
| 4 | Drone CI encrypted webhook secrets | `.drone.yml:1-16` | Secrets; not reproduced | Never |
| 5 | Drone CI failure-log snippet (commented out) | `.drone.yml:30-37` | Dead configuration | CI debugging in scope |
| 6 | Legacy shells (`cfg/CfgActivity`, `WizardActivity.java`, `NavigationActivity.java`, `RateApp.java`) | `app/src/main/java/org/supla/android/*.java` | No distinct backend call | Full legacy-screen inventory needed |
| 7 | Localisation directory details | `app/src/main/res/values-*` | Covered in section 3 | Localisation parity in scope |

## 9. Actor Relevance

No actors defined.
