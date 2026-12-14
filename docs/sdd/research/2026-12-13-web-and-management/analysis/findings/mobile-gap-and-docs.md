# Findings: mobile gap and public docs (category 8)

Paths: `A` = `/home/lsawicki/Projects/CDV/supla/supla-android/app/src/main/java/org/supla/android`, `C` = `/home/lsawicki/Projects/CDV/supla/supla-cloud`. Tags: V = verified (code or primary source), D = declarative.
No request was made to the account's cloud. Web fetches were public pages only.

## 1. How supla-android talks to the cloud

- REST is a small side channel. The only Retrofit interface for the cloud is `SuplaCloudService` (V: `A/data/source/remote/rest/SuplaCloudService.kt:54`). Its calls are `GET channels/{id}/measurement-logs` (about 17 variants, lines 55-212), `GET integrations/ocr/{id}/latest|images|images/latest` (227-237), `GET channels/{id}/` (242, 247) and `GET user-icons?ids=&include=images` (252). All are reads. The only other `@GET/@POST` file is `EspService.kt`, which talks to the setup page of a device in setup mode (V: `A/data/source/remote/esp/EspService.kt:28-45`).
- A grep of `A` for `/schedules`, `/reactions`, `/direct-links`, `/client-apps` and `/access-identifiers` found no API path outside `SuplaCloudService` (V). So the Android app has no REST call for any management feature.
- Everything else goes over the native SRPC client (JNI `scSet...` calls in `A/lib/SuplaClient.java`). Examples (V):
  - `scSetChannelFunction` (277), `scSetChannelCaption` (279), `scSetChannelGroupCaption` (281), `scSetLocationCaption` (284), `scSetSceneCaption` (286).
  - `scSetRegistrationEnabled` (290), the device registration window.
  - `scDeviceCalCfgRequest` (260), device calibration/config.
  - `scSuperUserAuthorizationRequest` (268), which takes e-mail and password; the superuser gate for the calls above.
- Caption change is one use case over these calls (V: `A/usecases/captionchange/CaptionChangeUseCase.kt:40`, with per-type updaters at line 65).
- Account creation and deletion are not API calls. They open a WebView on the cloud's own pages: `create_url` = register page, `delete_url` = a fixed hashed path on the account's server (V: `/home/lsawicki/Projects/CDV/supla/supla-android/app/src/main/res/values/strings.xml:25-26`). Deletion is detected when the URL ends with `ack=true` (V: `A/features/deleteaccountweb/DeleteAccountWebViewModel.kt:55`).
- The notifications log lists pushes stored in a local DB (`NotificationEntity`, V: `A/features/notificationslog/NotificationsLogViewModel.kt:27`); it is not the cloud's notification object management.

## 2. Mobile gap table

Android directories checked: `A/features/*` (32 dirs, V: `ls`). iOS: `supla-ios/SUPLA/Features/` has the same shape (About, AccountRemoval, AddWizard, CaptionChangeDialog, ChannelsCleanup, CreateAccount, LocationOrdering, NotificationsLog, ZWave, ...; V: `ls`). No iOS dir for schedules, direct links, client apps, access IDs, reactions, OAuth/MQTT (V: absence in that listing, plus a name search that found only thermostat-schedule files). iOS adds nothing beyond Android.

"Effort" and "risk" are for Ostoja over REST v3 and are assessments (D), not measured. Cloud endpoints/scopes come from the sibling inventory findings, not this file.

| Web UI feature group | In supla-android? | Android transport | Notes for Ostoja (effort / risk) |
| --- | --- | --- | --- |
| Channel list, actions, states | Yes | SRPC | Ostoja has it (M1). |
| Scenes: run / stop | Yes (`scenelist`, `scenescleanup`) | SRPC | Ostoja has it. Scene create/edit: absent in Android; effort high (action lists), risk medium. |
| Channel groups: use | Yes (`grouplist`) | SRPC | Ostoja has it. Group create/edit: absent in Android; medium / medium. |
| Schedules: list, on/off | No cloud schedules (only device thermostat weekly schedule, `details/thermostatdetail`) | n/a | Ostoja already has list and on/off. Create/edit absent in Android; high effort (modes, cron-like rules), risk medium (a wrong schedule fires on real devices). |
| Reactions | No (grep: no reaction API; hits were unrelated UI words) | n/a | Absent. Needs condition + action forms; high effort, medium-high risk (auto-triggers). |
| Direct links | No (no match) | n/a | Absent. Low-medium effort; high risk: a link is a bearer secret that can run actions. |
| Access IDs | No (matches were the UI "accessid" wizard strings only, V: `A/features/addwizard`) | n/a | Absent. Low effort; medium risk (lockout of clients bound to an ID). |
| Client apps (list, delete, enable) | No | n/a | Absent. Low effort; medium risk (deleting Ostoja's own SRPC client app, see CLAUDE.md live notes). |
| Locations: rename | Yes, caption (`scSetLocationCaption`) | SRPC | REST equivalent not checked here. Reorder exists (`locationreorder`). Low effort, low risk. |
| Locations: create/delete | No | n/a | Low effort; medium risk (delete moves channels). |
| Channel/group/scene caption | Yes (`captionchangedialog`) | SRPC | Ostoja already PUTs caption for channels. Low / low. |
| Channel function change | Yes (`scSetChannelFunction`, superuser gate) | SRPC | Medium / high: changes device behaviour; cloud may refuse some states. |
| Device registration window | Yes (`scSetRegistrationEnabled`) | SRPC | Low / low-medium. |
| Device add (Wi-Fi wizard) | Yes (`addwizard`, `EspService`) | HTTP to the device itself | Not a cloud feature; needs local network; not web-capable. Out of REST scope. |
| Device delete, reset | No (not found) | n/a | Low effort; highest risk (irreversible). |
| Measurement history view | Yes | REST | Ostoja has charts. |
| History download (CSV) | Yes (`measurementsdownload`) | REST `measurement-logs` | Ostoja reads the same endpoint; export feature is mostly UI. Low / low. |
| History delete | No | n/a | Low effort; high risk (irreversible). |
| Impulse-counter OCR photos | Yes | REST `integrations/ocr` | Not in Ostoja. Low / low (read only). |
| Icons (view) | Yes | REST `user-icons` | Ostoja has it. Upload/delete: absent; medium / low. |
| Notifications (push log) | Local log only | local DB | Cloud notification objects (create/edit): absent in Android. Medium / low. |
| Account: create / delete | Yes, via WebView | Web pages | Delete is a web page flow, not an API (V above). Ostoja could do the same, with no REST call. |
| Account: password change, e-mail, settings | No (not found) | n/a | Unknown from local code; see sibling findings. |
| Integrations (OAuth apps, MQTT, webhooks, Alexa, Google Home) | No (no match for oauth/mqtt/webhook in `A`) | n/a | Absent in Android. Alexa/Google need their own apps. OAuth apps/MQTT/webhook: low-medium effort; medium-high risk (they emit secrets). |

Reading: the cloud's management surface (schedules, reactions, direct links, access IDs, client apps, integrations) is web-only today. Android's extras over REST-based Ostoja are mostly SRPC-backed device operations (function change, registration, calibration, wizard).

## 3. Public documentation

- API docs page (`https://svr1.supla.org/api-docs/docs.html`, V, primary): for "Try it out" it offers three ways: reuse the web app token (button shown only when logged in), a personal access token as `BearerAuth`, or a private OAuth application. It says integrators should "issue a personal access token or follow the OAuth2 flow" and warns that modifying requests change the account. The page states nothing about CORS or scopes. The rendered spec was not obtainable through the fetch tool, so the page gave no endpoint list.
- Wiki (`https://github.com/SUPLA/supla-cloud/wiki`, fetched index only): titles "OAuth scopes", "OAuth SUPLA Broker workflow", "Integrations". Page bodies not read; no CORS, REST or personal-token page seen. Gap: the "OAuth scopes" page body is unread.
- Releases (`https://github.com/SUPLA/supla-cloud/releases`, V): v26.11 (13 Nov) adds battery status, smoke/CO/gas sensors, feedback for queued device-configuration actions and warnings for conflicting channel changes. v26.11.01 lets action-trigger visibility change. v26.03 adds reactions for connection status and a new direct-link details page. v26.02 adds push notifications for self-hosted instances. v26.05 moves the backend to Symfony 5. Years were inferred by the fetch tool from version numbers, not shown on the page (D). No release note mentions CORS or an API change.
- CORS in public text: a web search for Supla CORS found no Supla-specific page or forum thread (V: only other vendors' threads returned). So there is no public statement either way (negative result, D for "does not exist").
- Local cross-check: `C/config/supla-api-docs.yaml` is OpenAPI 2.3.0 with `servers: https://cloud.supla.org/api/v2.3.0` (V: lines 1-4). It lists 28 paths (accessids, channels, channel-groups, client-apps, direct-links incl. audit, iodevices, locations, server-status/info, token-info, schedules, user-icons, users/current; V: grep of path keys). It is old: no scenes, reactions, notifications or oauth-personal-tokens appear in the path list (V). Treat the controllers as the source, not this file. Forum: not consulted (no result surfaced; lower evidence anyway).
- Config note for the CORS agent (V: `C/config/packages/nelmio_cors.yaml`): `^/api/` allows origin from env `CORS_ALLOW_ORIGIN` (regex), methods POST, PUT, PATCH, HEAD, GET, DELETE (no OPTIONS listed; the bundle answers preflights itself), headers `*`, exposes `X-Total-Count`, `X-Count`, `X-Min-Timestamp`, `X-Max-Timestamp`, `SUPLA-MQTT-Password`, max-age 3600. `^/direct/` allows any origin, methods OPTIONS and PATCH. The env value on the real cloud is unknown from code; the live probe must decide.

## Gaps and confidence

- Wiki bodies and the rendered Swagger were not read (fetch tool returned only index/summary). Confidence on public docs: medium.
- Android absence claims are from grep over `A` and directory listings: high for REST paths, medium for SRPC (there may be SRPC calls for features not grepped by name).
- Effort/risk columns are assessments: low confidence until sibling findings give the endpoint shapes.

## Rejected Information

| # | Information | Source | Rejection Reason | Re-include If |
| --- | --- | --- | --- | --- |
| 1 | Android widgets, Android Auto, NFC, PIN lock, profiles list | `A/features/{widget,androidauto,nfc,pinsetup,profileslist}` | Phone-local features, not cloud management | Scope widens to app parity |
| 2 | Wi-Fi add wizard device HTTP API (`EspService`) | `A/data/source/remote/esp/EspService.kt` | Talks to a device, not the cloud | Device onboarding is in scope |
| 3 | Z-Wave, calibration tools, digiglass UI | `supla-ios/SUPLA/Features/ZWave`, `A/lib/*CalibrationTool` | Device-specific, SRPC only | Device configuration is in scope |

## Actor Relevance

No actors defined in the research plan; section omitted by design.
