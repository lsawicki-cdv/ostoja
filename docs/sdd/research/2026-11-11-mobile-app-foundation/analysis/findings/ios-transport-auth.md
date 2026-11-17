# iOS authentication and transport (category ios-app, RQ2 client side)

Repo root: `/home/lsawicki/Projects/CDV/supla/supla-ios`. Paths are relative to it, with line numbers.

## 1. Summary

- The iOS app talks to supla-core over **SRPC** for almost everything: channel list and live updates, action
  execution, configuration, captions, scenes, groups, Z-Wave, calibration, push-token registration. The session
  is one long-lived client thread (`SASuplaClient : NSThread`) with C callbacks for every server message.
- **REST** (Supla Cloud HTTP API) is used only for: measurement history, impulse-counter OCR photos, user icons,
  and the e-mail autodiscover lookup. REST calls authenticate with an OAuth2 bearer token obtained over SRPC.
- Widgets, App Intents, CarPlay, and NFC do **not** keep a session. They make one-shot SRPC calls
  (`SingleCallImpl`) with timeouts of 500 ms (read) and 5000 ms (execute, push-token register).
- Push is **APNs only** in this repo (no FCM or Firebase code). The device token is registered with each
  profile's Supla server over SRPC. Server-side push delivery is outside this repo.
- Device provisioning talks to the device's own HTTP server at `192.168.4.1` (local, not Supla Cloud).
- No WebSocket, MQTT, or SSE client exists in the app. Live updates come only from the SRPC session.

## 2. Authentication

### 2.1 Profile and credential types

| Item | Evidence |
| --- | --- |
| Auth type enum: `email` = 0, `accessId` = 1 | `SUPLA/Model/CoreData/AuthorizationType.swift:20-22` |
| SRPC connect config: client GUID and AuthKey from profile; host from profile server address or the default cloud host | `SUPLA/SuplaClient.m:494-507` |
| Access-ID path: `scc.AccessID` and `AccessIDpwd` from profile | `SUPLA/SuplaClient.m:514-518` |
| E-mail path: `scc.Email` from profile; optional one-time password (`scc.Password`) only when the user supplies one | `SUPLA/SuplaClient.m:519-525` |
| Preferred protocol version from profile; falls back to version 4 after two registration tries (Access ID path) | `SUPLA/SuplaClient.m:527`, `:517-519` |
| Host resolution: profile server address; if empty and auth type is e-mail, the default host from `UseCaseLegacyWrapper.loadServerHostName` | `SUPLA/SuplaClient.m:480-488` |
| Client identification sent to server: device name, `iOS<version>/<app version>` | `SUPLA/SuplaClient.m:532-533` |
| Profile auth data completeness check (used before token/push calls) | `SUPLA/Model/CoreData/Extensions/AuthProfileItem+Ext.swift:40` (`isAuthDataComplete`) |
| Autodiscover: e-mail to target cloud, over REST | `SUPLA/Repositories/SuplaCloudClientRepository.swift:30` (`https://autodiscover.supla.org/users/%@`) |
| Built-in cloud presets: `cloud.supla.org`, `beta-cloud.supla.org` | `SUPLA/UseCase/Profile/LoadActiveProfileUrlUseCase.swift:30-31` |
| One-time password is cleared after each connect attempt | `SUPLA/SuplaClient.m:530` (`_oneTimePassword = nil`) |

### 2.2 OAuth2 bearer token (for REST)

| Item | Evidence |
| --- | --- |
| Token model: `tokenString`, `expiresIn`, `birthday`, `resultCode` | `SUPLA/SAOAuthToken.h:24-33` |
| Token is requested over SRPC: `supla_client_oauth_token_request`, rate-limited to one request per 5 s | `SUPLA/SuplaClient.m:1359-1372` |
| Token result arrives via callback `cb_on_oauth_token_request_result` and is stored in DI | `SUPLA/SuplaClient.m:551`, `:1040-1043` |
| `requireToken()` returns a live token, otherwise asks SRPC and polls for up to 50 rounds of 100 ms (1 round under XCTest) | `SUPLA/Core/Networking/SuplaCloud/SuplaCloudConfigHolder.swift:56-73` (poll count at `:64`) |
| REST requests send `Authorization: Bearer <token>` | `SUPLA/Core/Infrastructure/RequestHelper.swift:70-80` (`oauthRequest`) |
| On HTTP 401, the app asks for a new token and retries once | `SUPLA/Core/Infrastructure/RequestHelper.swift:50-63` (401 check at `:57`) |
| Token refresh is coupled to SRPC session: the request is sent through the live client | `SUPLA/Core/Networking/SuplaCloud/SuplaCloudConfigHolder.swift:62` (`clientProvider.provide()?.oAuthTokenRequest()`) |

Token lifetime value is not hard-coded in the app; the server provides `expiresIn`. Lifetime value not
observed in this repo.

### 2.3 Other credential handling

| Item | Evidence |
| --- | --- |
| Super-user login (e-mail and password) sent over SRPC | `SUPLA/SuplaClient.m:1384` |
| App lock uses Face ID or passcode (`LAContext`) | `SUPLA/Features/LockScreen/LockScreenVM.swift:39`, `SUPLA/Features/PinSetup/PinSetupVM.swift:31` |
| Secrets tests exist (`KeychainTests.swift`); storage location of AuthKey and tokens not confirmed in this pass (see gaps) | `SUPLATests/Tests/Other/KeychainTests.swift` |

## 3. Transport by feature

| Use | Transport | Mechanism | Evidence |
| --- | --- | --- | --- |
| Live session: channel list, state, groups, scenes, locations | SRPC, persistent | `SASuplaClient` thread, `supla_client_iterate` loop, callbacks | `SUPLA/SuplaClient.h:60`; callbacks `SUPLA/SuplaClient.m:535-572` |
| Action execution (switch, roller, RGB, scene, group) | SRPC, persistent | `supla_client_execute_action` | `SUPLA/SuplaClient.m:1680` |
| Get channel state on demand | SRPC, persistent | `supla_client_get_channel_state` | `SUPLA/SuplaClient.m:1409` |
| Channel/device config, captions, functions, lifespan, reconnect | SRPC, persistent | `supla_client_*` setters and getters | `SUPLA/SuplaClient.m:1414`, `:1447`, `:1478`, `:1521`, `:1561` |
| Push-token registration (after login, and on token change) | SRPC, persistent or one-shot | `supla_client_pn_register_client_token`; one-shot `supla_single_call_register_pn_client_token` | `SUPLA/SuplaClient.m:784-785`, `:1691-1696`; `SUPLA/Core/Networking/SingleCall/SingleCall.swift:30-35` |
| Widgets: read value, execute action | SRPC, one-shot | `supla_single_call_get_channel_value` (500 ms), `supla_single_call_execute_action` (5000 ms) | `SUPLA/Core/Networking/SingleCall/SingleCall.swift:48`, `:59`; `SUPLAWidgets/Widgets/SuplaValueWidget.swift:94`, `:150`; `SUPLAWidgets/Extensions/AppIntent+Action.swift:31-35` |
| CarPlay item action | SRPC, one-shot | `singleCall.executeAction` | `SUPLA/CarPlay/CarPlaySceneDelegate.swift:111` |
| NFC tag call | SRPC, one-shot | `singleCall.executeAction` | `SUPLA/Features/Nfc/Call/CallNfcActionVM.swift:24`, `:63` |
| Measurement history | REST, Bearer | `/api/3/channels/{id}/measurement-logs?order=ASC&limit=5000&afterTimestamp=` | `SUPLA/Core/Networking/SuplaCloud/SuplaCloudService.swift:498-506`, builders `:446-479` |
| Impulse counter photos (OCR) | REST, Bearer | `/api/3/integrations/ocr/{id}/images` | `SUPLA/Core/Networking/SuplaCloud/SuplaCloudService.swift:508` |
| User icons | REST, Bearer | `/api/3/user-icons?include=images&ids=` | `SUPLA/Core/Networking/SuplaCloud/SuplaCloudService.swift:510` |
| E-mail autodiscover | REST, no token | `https://autodiscover.supla.org/users/<email>` | `SUPLA/Repositories/SuplaCloudClientRepository.swift:30`, `RequestHelper.swift:32` (`getRequest`, no auth header) |
| Account creation | web (WebView) | `https://cloud.supla.org/register` | `SUPLA/Features/CreateAccount/CreateAccountVC.m:51` |
| Device Wi-Fi setup | local HTTP / HTTPS to device | `http://192.168.4.1`, `https://192.168.4.1`; Alamofire session | `SUPLA/Repositories/Esp/EspRepository.swift:49-50`, `:102`, `:130`, `:180` (POST) |
| Captive portal / connectivity check | HTTP GET | `http://captive.apple.com/hotspot-detect.html` | `SUPLA/UseCase/AddWizard/AwaitConnectivityUseCase.swift:22`, `:76-78` |

### 3.1 API version note

The app calls the cloud at **`/api/3/`** (`SuplaCloudService.swift:498`). The cloud OpenAPI file used as the
contract source says `servers: https://cloud.supla.org/api/v2.3.0` (`supla-cloud/config/supla-api-docs.yaml:2-5`),
and a cloud controller annotation says `https://cloud.supla.org/api/v3` (`supla-cloud/src/Controller/DefaultController.php:85`).
The cloud-rest findings must resolve this; it is recorded here as a cross-check item.

## 4. Live updates versus polling

- Live updates are server-pushed inside the SRPC session through callbacks (`cb_channel_value_update`
  `SUPLA/SuplaClient.m:546`, handler `:162-166` and `:895`). The app has no polling loop for channel state in
  the session path (state requests are on demand, `:1406-1409`).
- When the app is not in the foreground, or a widget or CarPlay refresh is needed, the app makes a one-shot
  SRPC call (section 3). No background session is kept by widgets.
- Background fetch is declared (`SUPLA/Info.plist:47-51`); the handler that performs fetch work was not found in
  this pass. The only background handler found is `didReceiveRemoteNotification` which stores a notification
  (`SUPLA/AppDelegate.swift:75-86`).

## 5. Push notifications

| Item | Evidence |
| --- | --- |
| Permission request: `.alert`, `.sound`, `.carPlay` | `SUPLA/AppDelegate.swift:100` |
| Register for remote notifications after permission | `SUPLA/AppDelegate.swift:101-103` |
| Device token received, saved in settings, handed to `UpdateTokenTask` | `SUPLA/AppDelegate.swift:61-70` |
| Denied permission clears saved token | `SUPLA/AppDelegate.swift:105-107` |
| Token update to each profile over SRPC, skipped when token equal and updated within 7 days | `SUPLA/Features/UpdateToken/UpdateTokenTask.swift:22`, `:37-38`, `:50-66` (per-profile loop), `:68-86`, `:86` |
| Notification payload stored locally as `SANotification` | `SUPLA/AppDelegate.swift:75-86`; `SUPLA/Repositories/NotificationRepository.swift:32` |
| Foreground presentation | `SUPLA/AppDelegate.swift:94-96` |
| Push-registration result handling after login | `SUPLA/SuplaClient.m:784-785` |
| APNs environment key in entitlements is `development` in the repo | `SUPLA/SUPLA.entitlements:5-6` |
| No FCM, Firebase, or other push SDK | grep over `SUPLA`, `SUPLAWidgets` for `FCM`, `Firebase`, `FirebaseMessaging` returned no matches |

Server side: which server component sends the APNs message, and with what payload format, is not in this repo.
It belongs to the core-protocol category (`supla-core/supla-server/src/push`).

## 6. Realtime path check

- No WebSocket, MQTT, SSE, or EventSource client code in `SUPLA` or `SUPLAWidgets`. Grep for `websocket`,
  `mqtt`, `EventSource`, `URLSessionWebSocketTask`, `Pusher` matched only `SUPLA/Model/Esp/EspDeviceProtocol.swift:21-38`,
  which is the device-provisioning protocol enum (`supla` or `mqtt` device protocol id), not an app transport.
- Conclusion for this repo: realtime for the iOS app is the SRPC session plus APNs for background
  notifications. A REST-only client would have no live state (see section 4 and the feature table in
  `ios-feature-inventory.md`).

## 7. Declarative Conclusions

| # | Claim | Speaker | Timestamp | Supporting Reasons (quoted) | Unsupported? |
| --- | --- | --- | --- | --- | --- |
| 1 | "It is a client application that communicates with SUPLA Cloud using the public REST API and native SUPLA client components." (`README.md:7`) | Repo README (no author) | n/a | Supported only in part. REST is used for measurement history, OCR photos, user icons, and autodiscover (`SuplaCloudService.swift:498-510`, `SuplaCloudClientRepository.swift:30`). Channel state, actions, and config go over SRPC (`SuplaClient.m:1680`). The README does not say that REST is this narrow | Partly. Overstates REST's role for a reader who is planning a REST-only client |
| 2 | "Automation logic and device communication are handled outside of the application." (`README.md:23`) | Repo README | n/a | The app edits thermostat schedules and switch timers (`SAThermostatScheduleCfg.m`, `SuplaClient.m:1218-1243`, timer arm), sends calibration commands (`SuplaClient.m:1271`, `:1332`), and manages Z-Wave nodes (`SuplaClient.m:1577`). Stated without justification in the README | Partly. Schedules and timers are configured in-app; the server runs them |
| 3 | "it does not communicate directly with devices" (`README.md:34`) | Repo README | n/a | Contradicted. The Wi-Fi setup flow talks HTTP and HTTPS to the device at `192.168.4.1` (`SUPLA/Repositories/Esp/EspRepository.swift:49-50`, POST at `:180`, used from `SUPLA/UseCase/AddWizard/ConfigureEspUseCase.swift:82`). Stated without justification | Yes (contradicted for the setup wizard). The sentence is true only for runtime control |

## Gaps

- Where AuthKey, GUID and OAuth tokens are persisted (Keychain or Core Data): not confirmed in this pass.
  `KeychainTests.swift` exists under `SUPLATests/Tests/Other/` but was not opened.
- Exact SRPC event-loop and reconnect policy (`supla_client_iterate`, backoff): the loop is in the prebuilt
  `LibSuplaClient` xcframework; only the app-side wrapper was read (`SUPLA/SuplaClient.m:1189` reconnect).
- Background fetch handler: declared in `Info.plist:47-51`; no handler located.
- Token lifetime: `expiresIn` is a server value; not observed.

## Rejected Information

| # | Information | Source | Rejection Reason | Re-include If |
| --- | --- | --- | --- | --- |
| 1 | Legacy UIKit and ObjC SRPC wrappers (`SuplaClient.m`, `SuplaClient+Ext.swift`) implement the same session as the Swift use-cases | `SUPLA/SuplaClient.m`, `SUPLA/SuplaClient+Ext.swift` | Implementation layering, not a different transport | Scope includes refactoring of the client layer |
| 2 | Calibration tools (dimmer, RGBW, DIW, VL, digiglass) and their device-side protocol | `SUPLA/SADimmerCalibrationTool.m`, `SUPLA/SADiwCalibrationTool.m`, `SUPLA/SAVLCalibrationTool.m` | Device-side calibration UI; feature-level already in inventory | Scope includes device calibration parity (RQ5 or device firmware) |
| 3 | Super-user authorization and its result type | `SUPLA/SuplaClient.m:1384`, `SUPLA/SASuperuserAuthorizationResult.m` | Admin-only operation, not part of a consumer app's parity list | Scope includes admin features |
| 4 | Esp device protocol enum `supla` / `mqtt` | `SUPLA/Model/Esp/EspDeviceProtocol.swift:21-38` | Describes what the device uses after provisioning, not what the app uses | Scope includes device protocol choice (RQ3, RQ5) |
| 5 | Exact list of SRPC message types and structures (`TCS_*`, `TSC_*`) | `supla-core/supla-common/proto.h` (other category) and `SUPLA/SuplaClient.m` | Message-level protocol belongs to core-protocol findings | Scope includes wire-protocol implementation of the Rust reimplementation |
| 6 | Cloud API endpoint definitions and OAuth server behaviour | `supla-cloud` (other category) | Server side, not client | Always in cloud-rest findings |
| 7 | Ostoja design or tool choice implied by the transport split | n/a | Design decision, out of scope | Design phase |

## Actor Relevance

No actors defined. The research plan's Actors section names only the engineer and the Supla ecosystem roles
(mobile client, Supla Cloud, device/gateway); the plan states that no per-actor sections are needed.
