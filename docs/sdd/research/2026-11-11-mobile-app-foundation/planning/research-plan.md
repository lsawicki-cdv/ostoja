# Research plan: mobile-app-foundation

Status: draft. Research type: **mixed** (internal repositories + web). Tier L1.

## Research overview

Gather evidence to (a) design the first Ostoja feature (monorepo skeleton, minimal Flutter client, test pyramid)
and (b) cut a roadmap to feature parity with the official Supla apps. Six research questions (RQ1-RQ6) are
defined in `research-brief.md`:

- RQ1 feature inventory of the official apps
- RQ2 how the apps talk to the backend (REST vs SRPC vs push)
- RQ3 self-hosted Supla Cloud components and server switch-over
- RQ4 Auraton Smart in Supla
- RQ5 Mill Norway devices
- RQ6 Flutter test strategy

Findings are evidence only; no architecture or tool choice is made here (design phase).

## Scope

### In Scope
- Four local repos in `/home/lsawicki/Projects/CDV/supla`: supla-android, supla-ios, supla-cloud, supla-core.
- Public Supla docs, forum, supla-docker; Auraton and Mill public docs and open-source integrations; Flutter/Dart testing tools.
- Each feature tagged with the backend channel it needs (REST / SRPC / push / other).
- Licences of the Supla repos (noting only).

### Out of Scope
- Designing the Ostoja architecture or choosing tools.
- Rust device firmware internals beyond the protocol surface.
- Licensing analysis beyond noting licences.

### Source Restrictions
- Every finding cites a file path with line numbers or a URL. Memory/training data is not a finding.
- Prefer official docs (supla.org, github.com/SUPLA, Mill/Auraton official, flutter.dev, pub.dev); forum posts and blogs are labelled lower confidence.
- Large repos: targeted greps from the starting paths below, no full reads. Skip `vendor/`, `node_modules/`, `var/`, build outputs, `*.xcframework` binaries.

## Success Criteria

### Concrete Deliverables
- [ ] Feature inventory table (feature, Android evidence, iOS evidence, backend channel REST/SRPC/push/other), groupable into milestones.
- [ ] Statement, with evidence, of the minimum backend surface for a first Flutter client; whether REST alone suffices and what it loses (realtime, latency); whether any websocket/MQTT/push path exists.
- [ ] Component list and switch-over procedure for self-hosted Supla Cloud, plus the interfaces a Rust reimplementation must match.
- [ ] Auraton and Mill integration facts, or explicit gaps.
- [ ] Comparison table of Flutter test options vs the "efficient and precise feedback loop" requirement, plus what official apps test today.

### Information Quality Requirements
- Code-level claims confirmed in code (path:line). External claims: official doc URL; two sources where only community material exists.
- Gaps stated explicitly as "no evidence found" with the queries tried.

## Actors

Single engineer (author, user, operator). Actor-agnostic for presentation. The relevant "actors" are
the Supla ecosystem roles that determine the protocol surface: mobile client, Supla Cloud (REST + server),
device/gateway. No per-actor sections needed.

## Information Layers

### Big Picture
- RQ1: which features exist, how they cluster into milestones; RQ3: components of a Supla Cloud; RQ4/RQ5: which home devices are reachable and how.
### Modeling
- RQ1/RQ2: channel types/functions, scenes, schedules, access IDs, locations, profiles/accounts, state model; which channel carries which entity.
### Implementation
- RQ2: endpoints, OAuth2/token flow, SRPC registration messages; RQ3: docker deployment, device switch-over parameters; RQ5: Mill API calls; RQ6: concrete test tooling and run commands.

## Methodology

Primary: targeted codebase analysis of the four repos (Glob/Grep then bounded Read), cross-checked against
web documentation. Fallback: if a repo has no doc for a topic, derive from code and mark confidence "code-derived".
Analysis framework: feature inventory matrix; protocol surface matrix (feature x REST/SRPC/push); component
diagram list; options comparison against explicit feedback-loop criteria (cold start time, headless, emulator needed,
determinism, CI-friendliness).

Phases:
1. Broad discovery: list directories named below, record counts of features/channel types.
2. Targeted reading: bounded reads of entry points.
3. Deep dive: auth and registration flows, realtime path, docker deployment.
4. Verification: cross-check Android vs iOS vs server code; cross-check docs vs code; note contradictions.

## Gathering Strategy

### Instances: 8

| # | Category ID | File prefix | Local/Web | Answers | Focus |
| --- | --- | --- | --- | --- | --- |
| 1 | android-app | `android-` | local-only | RQ1, RQ2, RQ6 | Android feature inventory, backend calls, tests |
| 2 | ios-app | `ios-` | local-only | RQ1, RQ2, RQ6 | iOS feature inventory, widgets, CarPlay, tests |
| 3 | cloud-rest | `cloudrest-` | local-only | RQ2, RQ3, RQ6 | REST API, OAuth/tokens, OpenAPI, tests, docker |
| 4 | core-protocol | `core-` | local-only | RQ2, RQ3 | SRPC protocol, client registration, server components, push, MQTT, server switch |
| 5 | supla-external | `suplaext-` | needs web | RQ2, RQ3, RQ4 | Public docs, forum, supla-docker, push, MQTT, Auraton |
| 6 | mill | `mill-` | needs web | RQ5 | Mill Norway cloud/local API, HA integrations |
| 7 | flutter-testing | `fluttertest-` | needs web | RQ6 | Flutter testing tools and headless emulator loops |
| 8 | auraton-supla | `auraton-` | needs web | RQ4 | Auraton gateways/devices in Supla |

(Category 5 limits itself to Supla docs/forum/docker; Auraton details belong to category 8, no overlap.)

### Category 1: android-app (local-only, prefix `android-`)
Answers RQ1, RQ2 (client side), RQ6 (what is tested). Layers: Big Picture, Modeling.
Start at:
- `/home/lsawicki/Projects/CDV/supla/supla-android/README.md`, `Development.md`
- `app/src/main/java/org/supla/android/features/` (one dir per screen/feature: addwizard, androidauto, channellist, scenelist, details, widget, nfc, pinsetup, profileslist, notificationslog, measurementsdownload, devicecatalog, createaccount, lockscreen, appsettings ...)
- `app/src/main/java/org/supla/android/widget/`, `.../automotive/`, `.../lib/` (SuplaClient.java, SuplaConst.java, SuplaOAuthToken.java, SuplaRegisterResult.java, singlecall/)
- `app/src/main/java/org/supla/android/data/source/` (remote REST vs local DB) and `.../data/model`
- `app/src/main/AndroidManifest.xml` (permissions, services, intents), `app/src/main/res/values*/` (language directories count), `app/src/main/res/xml/`
- `shared-core/src/` (what logic is shared: channel function/state mapping)
- `app/src/test/`, `app/src/internaltest/`, and `app/build.gradle.kts` (test deps, Firebase/FCM)
Instructions: (1) list every feature dir with a one-line purpose from its main Fragment/ViewModel; (2) grep `SuplaConst.SUPLA_CHANNELTYPE_` and `SUPLA_CHANNELFNC_` for the supported channel types/functions (count and list); (3) grep Retrofit interfaces (`@GET`, `@POST`, `@PUT`) and `api/v2` to list REST endpoints used; (4) grep for `FirebaseMessaging`/`fcm`/`push` and SuplaClient native calls (`scRegister`, `oauth`) to tag each feature REST/SRPC/push; (5) count locales via `res/values-*`; (6) note test frameworks and test dir sizes. Output table rows with path:line.

### Category 2: ios-app (local-only, prefix `ios-`)
Answers RQ1, RQ2 (client side), RQ6. Layers: Big Picture, Modeling.
Start at:
- `/home/lsawicki/Projects/CDV/supla/supla-ios/README.md`, `SUPLA/Features/` (About, AddWizard, CarPlay, ChannelList, Details, SceneList, ProfilesList, Nfc, NotificationsLog, ZWave ...), `SUPLA/CarPlay`, `SUPLA/Controls`
- `SUPLAWidgets/` (widgets, intents), `SUPLA/Core/`, `SUPLA/Repositories/`
- `SUPLA/Info.plist`, `SUPLA.xcodeproj` targets only (grep `PRODUCT_NAME`), `Podfile`
- `SUPLATests/` and any Watch/Siri target directories (`ls /home/lsawicki/Projects/CDV/supla/supla-ios`)
Instructions: same as category 1 for iOS; additionally list widget kinds, App Intents/Shortcuts, CarPlay capabilities, watch presence, push (APNs) registration code (grep `registerForRemoteNotifications`, `pushToken`, `UNUserNotificationCenter`), and differences vs Android (features only on one platform). Do not read xcframework binaries.

### Category 3: cloud-rest (local-only, prefix `cloudrest-`)
Answers RQ2 (REST side), RQ3, RQ6. Layers: Modeling, Implementation.
Start at:
- `/home/lsawicki/Projects/CDV/supla/supla-cloud/README.md`, `AGENTS.md`, `Development.md`, `docs/agents/domain.md`
- `config/supla-api-docs.yaml` (OpenAPI 3.0.0, v2.3.0, the contract source; list all paths and operationIds)
- `src/Controller/Api/` (ChannelController, ClientAppController, OAuthController, TokenController, ServerController, NotificationController, ScenesController, ScheduleController, ChannelMeasurementLogsController, MqttSettingsController, StateWebhookController, DirectLinkController), `src/Controller/OAuth`
- `src/Auth/` (OAuthScope.php, SuplaAccessTokenManager.php, SuplaOAuth2.php, AutodiscoverPublicClientStub.php, ForwardRequestToTargetCloudException.php)
- `docker-compose.yml`, `compose.override.yaml`, `release.Dockerfile`, `config/packages/`, `.env*`, `composer.json`
- `tests/Integration/`, `tests/Controller/`, `phpunit.dist.xml`
Instructions: (1) table of OpenAPI paths x methods x tags; (2) OAuth2 grant types, scopes (OAuthScope.php), how mobile clients get tokens (personal tokens, client apps, autodiscover/target cloud forwarding), token lifetime; (3) which endpoints serve channel list, state, execute action, history, scenes, schedules, notifications; (4) whether a realtime path exists (grep `mqtt`, `websocket`, `webhook`, `sse`, `push`); (5) docker services and env vars (db, mqtt, supla-server, scheduler); (6) API versioning headers/constraints (grep `X-Accept-Version`, `api/v2`).

### Category 4: core-protocol (local-only, prefix `core-`)
Answers RQ2 (SRPC side), RQ3. Layers: Modeling, Implementation.
Start at:
- `/home/lsawicki/Projects/CDV/supla/supla-core/how-protocol-works.md` (ports 2015/2016, flow), `README.md`
- `supla-common/proto.h`, `proto.c`, `srpc.h`, `srpc.c`, `supla-socket.c` (message IDs `SUPLA_*`, structures, protocol version constants)
- `supla-client/src/` (client library API; used by apps), `supla-console-client/`
- `supla-server/src/`: `client/`, `device/`, `conn/`, `srpc/`, `push/`, `mqtt/`, `http/`, `ipc/`, `scene/`, `schedule/`, `amazon/`, `google/`, `cfg.c`
- `supla-scheduler/`, `sql/` (DB schema and migrations), `supla-dev/`
- `test/`, `supla-afl/`
Instructions: (1) list client-to-server message types in proto.h (`SUPLA_CS_*`, `SUPLA_SC_*`, `SUPLA_DCS_*`, `SUPLA_SD_*`) with purpose and struct name; (2) trace client registration (`SUPLA_CS_CALL_REGISTER_CLIENT*`): fields (access ID, password, email, OAuth token, GUID, AuthKey), result codes; (3) trace live value update flow server to client and how actions are sent (`SUPLA_CS_CALL_SET_VALUE`, `ACTION`); (4) push notification subsystem in `supla-server/src/push` (providers, registration of tokens, message flow); (5) device registration and server switch-over: server address config, location password/ e-mail auth, `GetSuplaServer`/ redirect messages (grep `server_name`, `reconnect`, `SERVER_TO`), ssl/certificate handling; (6) list server components/executables and the DB tables they use; (7) licence of each repo (LICENSE files, first lines).

### Category 5: supla-external (needs web, prefix `suplaext-`)
Answers RQ2, RQ3, RQ4 (partly). Layers: Big Picture, Implementation.
Start at (fetch):
- https://github.com/SUPLA/supla-docker (README, docker-compose.yml, `.env`, issues about self-hosting)
- https://github.com/SUPLA/supla-cloud (releases, wiki), https://github.com/SUPLA/supla-core
- https://svr1.supla.org/api-docs/docs.html (public API docs), https://github.com/SUPLA/supla-cloud/wiki
- https://forum.supla.org (search below), https://www.supla.org/arduino/ (device side), https://github.com/SUPLA/supla-device
- https://github.com/SUPLA/supla-openapi-documentation-style (if exists)
Search queries: "supla-docker self-hosted supla cloud install", "supla change server address device location password", "supla cloud own server mobile app add account server address", "supla push notifications self-hosted firebase", "supla cloud API oauth personal access token", "supla mqtt broker integration", "supla app feature list changelog", "supla cloud auto discover target cloud".
Instructions: cross-check code claims from categories 3-4 with docs; record procedure for a mobile app to connect to a custom server; push notification dependency on supla.org servers.

### Category 6: mill (needs web, prefix `mill-`)
Answers RQ5. Layers: Big Picture, Implementation.
Start at (fetch):
- https://github.com/Mill-Norway or https://github.com/Mill-heating (check existence), https://www.millnorway.com/ and https://developer.millnorway.com (search)
- https://github.com/Danielhiversen/pymill, https://github.com/Danielhiversen/home_assistant_mill, https://www.home-assistant.io/integrations/mill/
- https://github.com/Danielhiversen/mill_local (local API on Gen3)
- Any Mill air purifier / socket integrations (Home Assistant, Homebridge, openHAB)
Search queries: "Mill Norway API documentation developer", "Mill Gen3 local API", "Mill air purifier Home Assistant integration", "Mill WiFi socket API on off", "Mill open API rate limit", "Mill Norway openapi auth token".
Instructions: for each device (socket, purifier) record auth method, endpoints, capabilities (power, schedules, air quality, fan modes), rate limits, local vs cloud; list existing OSS code to cite. State explicitly if the model of the owner's devices is unknown (open question for engineer).

### Category 7: flutter-testing (needs web, prefix `fluttertest-`)
Answers RQ6. Layers: Implementation.
Start at (fetch):
- https://docs.flutter.dev/testing/overview, /testing/integration-tests, /testing/code-debugging, https://docs.flutter.dev/cookbook/testing
- https://pub.dev/packages/patrol, https://patrol.leancode.co ; https://maestro.mobile.dev ; https://pub.dev/packages/integration_test ; https://pub.dev/packages/golden_toolkit , https://pub.dev/packages/alchemist ; https://pub.dev/packages/mocktail , https://pub.dev/packages/http_mock_adapter, https://pub.dev/packages/nock or dio test tools; https://pub.dev/packages/openapi_generator or https://pub.dev/packages/swagger_parser (contract from OpenAPI)
- Pact/contract testing in Dart (https://pub.dev/packages/pact_dart), https://github.com/reactivecircus/android-emulator-runner (headless emulator CI), `flutter drive`, `flutter test --machine`, Android emulator `-no-window -gpu swiftshader_indirect`
Search queries: "flutter integration_test vs patrol vs maestro 2026", "flutter headless android emulator linux KVM", "flutter test hot reload feedback loop widget tests golden", "flutter contract testing openapi dart", "flutter integration test against docker backend", "flutter melos monorepo test".
Instructions: compare options on criteria: setup effort, run time, determinism, headless Linux, native dialog handling, debuggability; record version and last-release date of each package. Also record local machine facts that matter: check `/dev/kvm`, `which flutter adb emulator docker` (report only).

### Category 8: auraton-supla (needs web, prefix `auraton-`)
Answers RQ4. Layers: Big Picture, Modeling.
Start at (fetch):
- https://auraton.pl (search "Auraton Smart"), https://supla.org/ (device catalogue / "urządzenia"), https://forum.supla.org (search below)
- https://github.com/SUPLA/supla-device and supla-core repos (grep locally in `/home/lsawicki/Projects/CDV/supla` for `auraton`, `AURATON`, `Z-Wave`, `zigbee`, `thermostat` using `grep -ril auraton` excluding vendor; fold results in)
- https://cloud.supla.org device list pages / https://supla.org/produkty
Search queries: "Auraton Smart Supla", "Auraton Supla termostat", "Auraton Supla Zigbee gateway", "Auraton Smart własny serwer Supla", "Auraton Smart Wi-Fi Supla firmware server address", "Auraton Supla forum".
Instructions: list Auraton models integrating with Supla, communication medium, Supla channel types/functions they expose, setup method, whether server address can be changed (device web config page), gaps. Local grep results (channel types for HVAC/thermostat) cited with path:line.

### Rationale
Four local-only categories split by repo (large, independent, can run on a fast model with concrete grep lists); four web categories split by topic with no overlap. Android and iOS are separate because feature parity requires comparing them. Max 8 reached.

## Expected Outputs
- Findings in `analysis/findings/<prefix>-*.md`.
- Final research report: feature inventory table, protocol surface matrix, self-hosting component list and switch-over procedure, Auraton/Mill facts and gaps, test options comparison, open questions for the engineer.

## Open questions for the engineer (non-blocking)
- Exact Mill models and Auraton models owned; whether the Supla Cloud is already self-hosted or supla.org (cloud.supla.org / svr*).
