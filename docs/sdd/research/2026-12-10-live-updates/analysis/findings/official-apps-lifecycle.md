# Official apps findings: category official-apps (Q6, client side of Q2)

Provenance: the gatherer returned this as its final report instead of writing a file; the orchestrator saved it here
unchanged in substance. Repo roots: `/home/lsawicki/Projects/CDV/supla/supla-android` and
`/home/lsawicki/Projects/CDV/supla/supla-ios`; paths are relative to these roots unless absolute. Local sources only,
facts only, no code copied, no network used, no account data recorded.

## 1. Answers at a glance

- **Session lifetime.** Both apps hold one long-lived SRPC session only while the UI is foregrounded. Android keeps it
  for 120 s after the app stops (10 s in debug), then disconnects; iOS disconnects immediately on
  `sceneDidEnterBackground`. Neither keeps a session for widgets or notifications: widgets, intents, NFC, CarPlay and
  Android Auto each open a one-shot SRPC call. (confidence high)
- **Reconnect.** Both use a plain retry loop (`while(!canceled)`) with a fixed floor of about 2 s between attempts, a
  5 s connect timeout and no exponential back-off in app code. A reconnect after foreground, a network event or an
  error restarts the loop. Native back-off or keepalive is not visible (binary `.so` and xcframework only).
  (confidence high for app code; low for native behaviour)
- **Credentials.** GUID and AuthKey are random bytes created once per profile and kept on the device. Android: encrypted
  DataStore (Tink AEAD, Keystore-backed keyset). iOS: Keychain, `AfterFirstUnlockThisDeviceOnly`. The e-mail password
  is one-time and cleared after each attempt in both apps; the Access ID password is stored with the profile.
  (confidence high)
- **Android RNG concern.** Android GUID and AuthKey come from `kotlin.random.Random(System.nanoTime())`, not a CSPRNG;
  iOS uses `UInt8.random(in:)`. A risk to flag for design, not a verified exploit. (confidence high that the code does
  this)
- **Registration errors.** Android treats `REGISTRATION_DISABLED` and `ACCESSID_NOT_ASSIGNED` as "authorize" errors and
  shows an e-mail and password dialog; any register error ends the loop. iOS cancels the loop on any register error.
  "Host not found" also cancels in both; other connection errors retry. (confidence high)
- **SRPC and REST together.** Both apps use SRPC for all live data and actions, and REST only for history, icons,
  photos and autodiscover. The REST Bearer token is obtained over SRPC (`scOAuthTokenRequest`) and is refused when the
  session is not registered. No separate OAuth or PAT path. (confidence high; M1 confirmed)
- **Network change.** Android's `NetworkCallback` reacts only to `onAvailable`, ignored while connected; it does not
  force a reconnect of a live session. iOS never produces its network event in this repo. Reconnects rely on the retry
  loop. (confidence medium-high)
- **Battery and Doze.** Android: no session foreground service, no wake lock, no Doze handling; battery-optimisation
  exemption asked only in widget configuration. iOS: `fetch` and `remote-notification` background modes declared, no
  fetch handler found; push only stores notifications. (confidence high for absence)

## 2. Lifecycle, Android (supla-android)

| Item | Mechanism | Evidence |
| --- | --- | --- |
| Process lifecycle observer | `ProcessLifecycleOwner` observer registered in `Application.onCreate` | `app/src/main/java/org/supla/android/SuplaApp.java:101`; `core/observers/AppLifecycleObserver.kt` |
| Foreground start | `onStart` cancels the finish worker and sends `SuplaClientEvent.OnStart` | `core/observers/AppLifecycleObserver.kt` |
| Background stop | `onStop` enqueues unique one-time `FinishConnectionWorker` (REPLACE) | `core/observers/AppLifecycleObserver.kt` |
| Background grace | Worker sleeps in 250 ms steps for `BACKGROUND_ACTIVITY_TIME_S = 120` (debug 10), then `disconnectUseCase.invokeSynchronous()` | `usecases/client/FinishConnectionWorker.kt:22-23`, `:33-50`, `:72-84` |
| After grace | App lock scope APPLICATION: `Lock`; otherwise `Finish(AppInBackground)` | `FinishConnectionWorker.kt:44-49` |
| Return within grace | Cancelling the worker keeps the session; after finish, `OnStart` moves `Finished` to `Connecting` | `core/networking/suplaclient/SuplaClientState.kt:173-188` |
| Disconnect | `DisconnectUseCase` cancels the client; the loop frees the native client | `usecases/client/DisconnectUseCase.kt:39-42`; `lib/SuplaClient.java:1401-1407`, `:452-462` |
| Connection loop | `while (!canceled())`: connect, iterate, free, wait so each attempt lasts ≥ 2 s | `lib/SuplaClient.java:1493-1585`; `MINIMUM_WAITING_TIME_MSEC = 2000` at `:108`; wait `:1569-1576` |
| Connect timeout | `CONNECTION_TIMEOUT_MS = 5000` | `lib/SuplaClient.java:109`, `:404-416` |
| Iterate step | `scIterate(ptr, 100000)` (100 ms) | `lib/SuplaClient.java:464` |
| No network at connect | `Error(NoNetwork)`, retry after the 2 s floor | `lib/SuplaClient.java:404-426` |
| Connection error | Cancels only on `SUPLA_RESULT_HOST_NOT_FOUND`; otherwise retries | `lib/SuplaClient.java:934-944` |
| Version error | Lowers preferred protocol version and reconnects when the server offers an older one; otherwise cancels | `lib/SuplaClient.java:902-925` |
| Registered | Resets counter, may reconnect on protocol upgrade, sets `Connected`, registers push token | `lib/SuplaClient.java:957-1000` |
| Register error | Stores the error, cancels the loop, posts `Error(RegisterError)` | `lib/SuplaClient.java:1017-1031` |
| Locked state | Lock → `Locked`; unlock → `Connecting` | `SuplaClientState.kt:44-63`, `:93-103` |

Notes: the 2 s floor is a minimum, not a back-off (no growth, no cap). No WakeLock, `PowerManager`, alarm or
JobScheduler use for live data. Only WorkManager's `SystemForegroundService` (`shortService`) is declared
(`AndroidManifest.xml:188-189`); no `FOREGROUND_SERVICE` permission. Inference (medium): the 120 s worker is a normal
WorkManager job and may be ended earlier by the OS; not verified under Doze.

## 3. Network handling, Android

- `SuplaApp.java:188-205` registers one `NetworkRequest` (cellular, ethernet, Wi-Fi, Wi-Fi Aware; INTERNET) via
  `registerNetworkCallback`.
- `core/networking/suplaclient/SuplaClientNetworkCallback.kt:9-17` overrides only `onAvailable` → `NetworkConnected`; no
  `onLost`.
- `NetworkConnected` is ignored in `Connected` (`SuplaClientState.kt:116-117`), `Disconnecting`, `Locking` and
  `Finished` (`:176-177`); in `Connecting` it re-enters `Connecting()` (`:101`), whose `SuplaClientInitIfNeed`
  (`SuplaClientStateHolder.kt:53-57`) is a no-op when a client runs.
- Conclusion: a new network does not force a live session to reconnect. (confidence medium-high)
- Widgets wait up to 10 s for a validated network (`widget/shared/WidgetCommandWorkerBase.kt:57`, `:346-365`).

## 4. Credentials and identity, Android

| Item | Mechanism | Evidence |
| --- | --- | --- |
| Per-profile record | `ProfileCredentials(accessIdPassword, guid, authKey)` as JSON per profile key | `data/model/settings/ProfileCredentials.kt`; `core/storage/EncryptedPreferences.kt:187-212`, `:250` |
| Generation | Missing or unreadable record → new random GUID and AuthKey written | `EncryptedPreferences.kt:192-202` |
| RNG | `Random(System.nanoTime())` (`RANDOM_GENERATOR`), not a CSPRNG | `di/ApplicationModule.kt:125-126` |
| Encryption at rest | DataStore wrapped by Tink AEAD (AES256-GCM), keyset in shared prefs with Keystore master key | `EncryptedPreferences.kt:83-103`, `:228-246` |
| File | `secured_preferences.preferences_pb` | `EncryptedPreferences.kt:56` |
| Use in registration | `clientGUID`, `AuthKey`, `AccessID`, `AccessIDpwd` (Access ID mode) or `Email` + one-time password (e-mail mode) | `lib/SuplaClient.java:1508-1550` |
| One-time password | Cleared after each attempt | `lib/SuplaClient.java:1552` |
| E-mail login entry | `LoginUseCase` passes the typed password to `SuplaClientInitIfNeed` | `usecases/client/LoginUseCase.kt:43` |
| Client name | `Build.MANUFACTURER + " " + Build.MODEL`; software `"Android<release>/<app version>"` | `lib/SuplaClient.java:1525-1526` |
| Protocol fallback | Access ID only: after two register tries, preferred version 4 | `lib/SuplaClient.java:1532-1535`, `:954`, `:907`, `:1020` |
| Backup | `allowBackup="true"`; transfer includes the DataStore file but excludes the Tink keyset | `AndroidManifest.xml:38-40`; `res/xml/data_extraction_rules.xml`; `res/xml/backup_descriptor.xml` |
| Backup consequence (inference, medium) | Restored blob without keyset → silently new GUID and AuthKey, i.e. new client identity | derived from the above |

Register errors: `SuplaClientState.kt:204-208` marks `REGISTRATION_DISABLED` and `ACCESSID_NOT_ASSIGNED` as
`shouldAuthorize()`; `features/status/StatusViewModel.kt:139-142` opens the authorization dialog; other texts from
`SuplaRegisterError.codeToString` (`:160`).

## 5. Lifecycle and credentials, iOS (supla-ios)

| Item | Mechanism | Evidence |
| --- | --- | --- |
| Background entry | `sceneDidEnterBackground` → `disconnectInBackground(.appInBackground)` at once, no grace | `SUPLA/SceneDelegate.swift:187-199` |
| Background task | `beginBackgroundTask("Disconnect")` around the disconnect | `SceneDelegate.swift:201-232` |
| Disconnect | Cancels the client, busy-waits until gone, revokes the OAuth token, clears update events | `SUPLA/UseCase/Client/DisconnectUseCase.swift:55-78` (revoke `:72`) |
| Foreground return | `sceneDidBecomeActive` → `.onStart`, or `.lock` when PIN required and background > 120 s (debug 10) | `SceneDelegate.swift:156-185`; `:62`, `:108` |
| 120 s value | Gates only the PIN lock; the connection is not kept | `SceneDelegate.swift:62`, `:171-175` |
| Loop | `while(!cancelled)`: connect (5000 ms), iterate (100 ms), wait so each attempt ≥ 2 s; NULL client → sleep 2 s | `SUPLA/SuplaClient.m:43-44`, `:584-640` |
| Connection error | Cancels only on `HOST_NOT_FOUND` | `SuplaClient.m:699-712` |
| Register error | Resets counter and cancels | `SuplaClient.m:730-741` |
| Register retry counter | At ≥ 2 the Access ID path sets preferred version 4 | `SuplaClient.m:517-519`, `:721-727`, `:735`, `:749` |
| Version error | Lowers preferred version and reconnects for remote ≥ 5; otherwise cancels | `SuplaClient.m:668-690` |
| Credentials | GUID and AuthKey per profile from the Keychain, random if missing | `SUPLA/Model/Helper/AuthProfileItemKeychainHelper.swift:20-40`; `SuplaClient.m:501-504` |
| Keychain attribute | `kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly` | `SUPLA/Model/Helper/SAKeychain.swift:61-64` |
| Keychain clear | On profile delete | `AuthProfileItemKeychainHelper.swift:44-47` |
| One-time password | E-mail mode only; cleared after each attempt | `SuplaClient.m:519-525`, `:530` |
| Access ID password | Read from the profile each attempt | `SuplaClient.m:514-518` |
| RNG | `UInt8.random(in: 0...255)` (system RNG) | `AuthProfileItemKeychainHelper.swift:24-32` |

## 6. Network and background, iOS

- No `NWPathMonitor` for the session; the only one is in the add-device wizard
  (`UseCase/AddWizard/AwaitConnectivityUseCase.swift:46`). (confidence high)
- `SuplaAppEvent.networkConnected` and `Reason.noNetwork` exist (`Core/State/SuplaAppEvent.swift:29`,
  `Core/State/SuplaAppState.swift:41`, `:121`, `:172`, `:179`) but no producer was found. (confidence high; "not found",
  not "does not exist")
- Background modes `fetch` and `remote-notification` (`SUPLA/Info.plist:47-51`); no `BGTaskScheduler` or fetch handler;
  the remote-notification handler only stores the notification (`SUPLA/AppDelegate.swift:75-86`).
- `SuplaClient.m:1189-1198` (`reconnect`) is used by the version-error path and the UI.
- Widgets, App Intents, CarPlay and NFC use one-shot `SingleCall`s (`Core/Networking/SingleCall/SingleCall.swift`), keys
  from the same Keychain item (`:101-109`).

## 7. Widgets, notifications, Android Auto and NFC

| Use | Android | iOS |
| --- | --- | --- |
| Live session | Dropped 120 s after the app stops | Dropped at once on background |
| Widget actions and reads | One-shot `SingleCall`, closed on result, protocol ≥ 19 (`lib/singlecall/SingleCall.kt:46-60`); WorkManager workers with 10 s network wait | One-shot `SingleCall`, 500 ms read and 5000 ms execute timeouts (M1) |
| Extended value widget refresh | Periodic WorkManager job every 15 min, `NetworkType.CONNECTED` (`widget/extended/ExtendedValueWidgetWorker.kt:105-112`) | Not traced |
| Notifications | FCM; token registered over SRPC on each registration (`lib/SuplaClient.java:1001-1013`) | APNs; token pushed per profile over SRPC (M1) |
| Android Auto, NFC | One-shot `SingleCall` (M1) | One-shot `SingleCall` (M1) |

Android widget configuration opens the battery-optimisation exemption (`features/widget/shared/BaseWidgetActivity.kt:55-60`,
`BaseWidgetViewModel.kt:82-90`); manifest asks for `REQUEST_IGNORE_BATTERY_OPTIMIZATIONS` (`AndroidManifest.xml:14`).

## 8. Battery and Doze

- Android: no session foreground service, WakeLock, alarm, or Doze/App Standby handling found; FCM is the only
  background wake-up. Live values are not pushed in the background. (confidence high for absence)
- The 120 s grace is the only background battery measure; real Doze behaviour not verified. (gap)
- iOS: no background session, no `BGTaskScheduler`; `fetch` has no handler. (confidence high)
- Neither app reads low-power mode for the session.

## 9. Combination with REST

- REST only where SRPC gives no data: measurement logs, OCR photos, user icons, autodiscover (Android
  `SuplaCloudService.kt:52`; iOS `SuplaCloudService.swift:498-510`).
- The REST Bearer token comes from an SRPC session (`scOAuthTokenRequest`, one request per 5 s: Android
  `lib/SuplaClient.java:548-556`; iOS `SuplaClient.m:1359-1372`), refused when not registered. Android refreshes it on a
  REST 401 (`core/networking/suplacloud/TokenAuthenticator.kt`, M1).
- Consequence for Ostoja: the official apps cannot run REST alone; Ostoja's PAT-based REST path does not depend on SRPC
  (ADR-0002, ADR-0015). (confidence high)

## 10. Comparison with Ostoja's polling (for design, not a recommendation)

- Ostoja: `PollController` every 10 s while resumed and on top; back-off to 60 s after three consecutive errors; no
  background work.
- Android official: session kept about 2 minutes after background; retries every ~2 s, no back-off.
- iOS official: session closed at once on background; retries every ~2 s, no back-off.

## 11. Gaps

- Native `libsuplaclient.so` and `LibSuplaClient.xcframework` are binary only: keepalive, ping interval, native
  back-off, TLS session reuse and read timeouts unverified here. (high impact for Q1 and Q6)
- Android `ExtendedValueWidgetWorker` transport not traced.
- iOS `SuplaAppStateHolder` read at state-machine level only.
- iOS `networkConnected` producer not found (may be in an unsearched file type).
- `iterate` behaviour on a mid-session socket drop is native; unknown.
- Android backup and keyset restore consequence is an inference, not a restore test.
- No runtime measurements (battery, Doze, reconnect timing).

## 12. Open questions for design

1. Does Ostoja need a background session at all, or is foreground-only enough?
2. If SRPC is used, which background policy: close at once (iOS), keep ~2 minutes (Android), or none?
3. Reconnect policy: fixed 2 s floor, or a capped back-off like Ostoja's poller?
4. GUID and AuthKey: CSPRNG generation, encrypted storage excluded from backup, behaviour on restore to a new device.
5. Which register errors lead to re-authorization; reuse the e-mail one-time password flow or the PAT (ADR-0015)?

## Rejected Information

| # | Information | Source | Rejection Reason | Re-include If |
| --- | --- | --- | --- | --- |
| 1 | Android Wi-Fi scanner and add-device network switching | `features/addwizard/usecase/*.kt`, `core/infrastructure/WiFiScanner.kt` | Device provisioning (M11) | Scope includes device setup |
| 2 | Android measurement download workers | `features/measurementsdownload/workers/*.kt` | History, not live data | Scope includes background history sync |
| 3 | Android impulse-counter photo worker | `features/details/impulsecounter/counterphoto/DownloadPhotoWorker.kt` | Photo feature, REST | Scope includes OCR or photos |
| 4 | Android user-icon download worker | `features/icons/DownloadUserIconsWorker.kt` | Icons are REST (M1) | Scope includes icon caching |
| 5 | Android FCM token update worker | `features/updatetoken/UpdateTokenWorker.kt:139-147` | Push (M6) | Scope includes push |
| 6 | Android app lock and its 120 s rule | `features/lockscreen/*`, `FinishConnectionWorker.kt` | Security UI, not transport | Scope includes app-lock design |
| 7 | iOS PIN-lock and `BackgroundDisconnectState` | `SUPLA/Core/State/*`, `SceneDelegate.swift:64-92` | Lock UI logic | Scope includes app-lock design |
| 8 | iOS CarPlay and App Intents details | `SUPLA/CarPlay/*`, `SUPLAWidgets/*` | Covered by M1 inventory | Scope includes CarPlay or widgets |
| 9 | Android superuser authorization flow | `SuperuserAuthorizationDialog.java:253`, `lib/SuplaClient.java:568-591` | Admin feature; M1 | Scope includes admin features |
| 10 | Manual reconnect call sites | `usecases/client/ReconnectUseCase.kt`, `SuplaClient.m:1189` | Same mechanism as the loop | Scope includes manual reconnect UX |
| 11 | Deprecated `getActiveNetworkInfo` check | `lib/SuplaClient.java:422-426` | Network check, not lifecycle | Scope includes network-change design |
| 12 | iOS `remote-notification` mode and APNs entitlements | `SUPLA/Info.plist`, `SUPLA/SUPLA.entitlements` | Push, out of scope | Scope includes push |

## Actor Relevance

None: the research plan declares no actors.
