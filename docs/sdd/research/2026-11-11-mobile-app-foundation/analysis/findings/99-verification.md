# Cross-source verification — mobile-app-foundation

## Confidence per finding

| # | Finding | Sources | Confidence |
| --- | --- | --- | --- |
| V1 | Official apps use SRPC for login, lists, live state, actions, config and push-token registration; REST only for history, OCR, icons, autodiscover | android-findings §1–3; ios-transport-auth; core-client-registration (client calls 140–1250) | High (two apps + server agree) |
| V2 | Apps obtain the REST token over SRPC; token = random + "." + base64(cloud URL) | android-findings §2; ios-transport-auth; core-client-registration (`client_dao.cpp:137-186`) | High |
| V3 | Cloud REST offers a usable client surface on its own (channels, states polling, actions, scenes ≥ 2.4, schedules, history, notifications) | cloudrest-api-surface | High for existence (code); Medium for behaviour (not run) |
| V4 | Third-party REST auth: auth-code (no PKCE), webapp password grant, PATs | cloudrest-auth; suplaext-public-docs | High (code + docs) |
| V5 | No WebSocket/SSE path anywhere; realtime only via SRPC, optional MQTT broker, state webhooks | android, ios, cloudrest, core, suplaext (all grep or docs) | High |
| V6 | Checked-in OpenAPI yaml is incomplete; v3 spec generated at runtime | cloudrest-api-surface; suplaext (17 vs 28 path items, see C3) | High |
| V7 | Self-hosting via supla-docker; cloud ↔ server over a Unix socket; DB_VERSION gate | suplaext; cloudrest-docker-tests; core-server-components | High |
| V8 | Push on self-hosted servers depends on Autodiscover service tokens | core-server-components (code); suplaext (release note + forum snippets) | High for mechanism (code), Low for operational details |
| V9 | No server-switch message; switching = device config + re-registration; new (user, GUID) row | core-device-registration-switchover; suplaext (SDK hints) | High (code), Medium (process) |
| V10 | AURATON Box is the only Auraton–Supla bridge; registers as one device with sub-devices | auraton-supla (supla.org news, device list, cloud fixture, `proto.h:599`) | High |
| V11 | AURATON Box can point to a private server | auraton-supla (manuals, forum title only) | Unknown — no evidence either way |
| V12 | Mill Gen3 local API exists for heaters and sockets, not purifiers | mill (official spec) | High |
| V13 | Mill cloud API endpoints and token flow | mill (pymill read through a summarising fetch) | Medium |
| V14 | Mill purifier cloud payloads | mill | Low (undocumented) |
| V15 | Flutter tooling facts (integration_test limits, Patrol, Maestro, alchemist, swagger_parser, pub workspaces) | fluttertest-options (official docs + pub.dev) | High for features, Low for speed/flakiness claims |
| V16 | Android app disables certificate and hostname validation for non-`.supla.org` REST hosts in some cases; core C client does no peer verification | android-findings §2; core-protocol-framing (`supla-socket.c:195-205`) | High (code) |

## Contradictions

| # | Topic | Source A | Source B | Resolution |
| --- | --- | --- | --- | --- |
| C1 | Role of REST in the apps | READMEs (Android `README.md:34`, iOS `README.md:7`): app talks to the cloud via REST, not to devices | Code: SRPC for nearly everything; add-wizard talks HTTP to the device | Code wins; READMEs overstate REST and are wrong for the setup wizard |
| C2 | API version | Apps call `/api/3/`; OpenAPI yaml says 2.3.0 | Cloud code: versions 2.1 (default) … 3 (`ApiVersions.php:23`) | Not a conflict in behaviour: the yaml is stale; clients must pin a version |
| C3 | Size of the static OpenAPI file | suplaext: 17 top-level paths | cloudrest: 28 path items, 52 operations | Different counting (top-level vs items); both agree it lacks scenes/notifications. Medium |
| C4 | Refresh-token lifetime | suplaext (docs): ~30 days with `offline_access` | cloudrest (code `supla.yaml:84-90`): 60 days, rotating | Code at the checked-out commit wins; verify on the target instance. Medium |
| C5 | Access-token lifetime | `fos_oauth_server.yaml:11-12`: 300/500 s | `supla.yaml:84-90`: 3600 s (auth-code), 1200 s (webapp); SRPC-issued token 300 s (`svrcfg.c:90-100`) | fos values overridden; SRPC-issued tokens are a separate path with 300 s |
| C6 | Self-hosted stack contents | suplaext: supla-docker = cloud, MariaDB, server (no scheduler, MQTT, push containers) | core + cloudrest: scheduler executable and TimescaleDB for measurement logs are required | Unresolved: supla-docker may bundle scheduler/TSDB inside images. Verify by reading supla-docker before the cloud phase |
| C7 | Byte order of SRPC | `how-protocol-works.md`: little-endian | `proto.c:320`: memcpy, host order | Effectively little-endian on all realistic hosts; a reimplementation must use LE explicitly |
| C8 | Packet framing | `how-protocol-works.md`: only `TSuplaDataPacket` on the wire | `proto.c:170-176`, `:312-320`: 5-byte "SUPLA" trailer after each packet | Code wins |
| C9 | Emulator on hosted CI | Patrol docs: Android emulator on default GitHub runner is "a bad idea" | GitHub changelog 2024-04 + `android-emulator-runner` docs: hardware-accelerated emulators supported | Vendor opinion vs platform capability; no neutral benchmark. Low |
| C10 | Cloud dev docs | `Development.md:61-105`, `composer.json:94` | Repo layout (`config/`, `public/`, root `phpunit.dist.xml`) | Docs stale; code layout wins |
| C11 | Self-hosted MQTT config | forum snippets: `MQTT_BROKER_ENABLED` env var | `.env.default` has no MQTT vars; core reads INI `[MQTT-BROKER]` | Unresolved, Low |

## Missing information

- AURATON Box server-address option; per-model Auraton channel functions.
- Mill: exact device models/generation; purifier payloads; sanctioned cloud access.
- supla-docker current compose (TSDB, scheduler, MQTT), Autodiscover registration flow for a private cloud.
- iOS/Android native TLS verification for SRPC.
- Runtime confirmation of any REST behaviour (no instance run).

## Declarative Conclusions

Claims stated as fact in sources. After the analytical-impact filter, these could distort a finding if accepted
uncritically.

| # | Claim | Speaker | Supporting Evidence | Corroborated By | Verdict |
| --- | --- | --- | --- | --- | --- |
| D1 | "communicates with SUPLA Cloud using the public REST API and native SUPLA client components" | supla-ios `README.md:7` | Both transports exist | Code shows REST is narrow (V1) | Partially supported |
| D2 | "it does not communicate directly with devices" | supla-android/ios `README.md:34` | None | Add-wizard HTTP to `192.168.4.1` in both apps | Contradicted |
| D3 | `config/supla-api-docs.yaml` is the SUPLA Cloud API contract | supla-cloud repo | Title/version in file | 151 routes in code vs 52 operations (V6) | Contradicted (as a complete contract) |
| D4 | Access tokens last 300 s, refresh 500 s | `fos_oauth_server.yaml:11-12` | None | Overridden by `supla.yaml:84-90` | Contradicted (effective values differ) |
| D5 | "When client/device not exists then is authorized" | supla-core `abstract_register_object.cpp:59-60` | Code path matches | core-device and core-client findings both trace it | Supported (as a description of behaviour; it is a security-relevant fact) |
| D6 | "All multi-byte values are encoded in little-endian" | `how-protocol-works.md` | Examples only | No byte-order conversion in code | Partially supported |
| D7 | "ServerName is equal to Server host name/IP" | `proto.h:1055-1056` | Device sends its host | No server code reads it | Partially supported (sent, unused) |
| D8 | supla-docker "provides … a complete set of SUPLA services" | supla-cloud `README.md:45-48` | External | suplaext found 3 services only (C6) | Partially supported |
| D9 | Development uses a mocked supla-server | supla-cloud `Development.md:7-11` | `services.yaml:175` | cloudrest-docker-tests | Supported |
| D10 | "Run available tests and checks: `./gradlew connectedCheck`" | supla-android `Development.md:36` | None | No `androidTest` sources; CI doesn't run it | Contradicted |
| D11 | Custom TLS trust is "used only by private supla cloud instances" | `OkHttpClientProvider.kt:51` | Condition `!contains(".supla.org")` | Broader than the comment | Partially supported |
| D12 | Android emulator on default GitHub runner is "a bad idea" | Patrol docs | Vendor experience | Contradicted by platform docs (C9) | Partially supported |

Derived conclusions flagged: any claim that "a self-hosted push works without Supla infrastructure" would contradict
V8 and is not made here.
