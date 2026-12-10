# Rejected Information

Research question: what does Ostoja need to receive live values and action results over Supla's SRPC client
protocol, and may it implement it without becoming GPL-2.0?
Scope: client-side SRPC, local Supla repositories, Ostoja, M1 research, public web sources. Out of scope: device side
(M11), server side (M9), push (M6), self-hosting (M8), design decisions.

## Out of Scope (Different Component: device side, M11)

| # | Information | Source | Why Rejected | Re-include If |
| --- | --- | --- | --- | --- |
| 1 | Device-only call types (60–76, 100–120, 460–685, 700, 1100–1110) and device registration variants D–G | `proto.h:100-120`, `:188-210`, `:276-281`; `abstract_register_device.cpp` | Device side | M11 starts |
| 2 | Device registration side effects (`supla_add_device`) | `supla-server/src/device/` | Device side | M11 |
| 3 | Add-device wizard: Wi-Fi scanner, ESP HTML parser, ESP certificate messages, `192.168.4.1` hosts | supla-android `addwizard`, `EspHtmlParser.kt`, `EspCustomRootCaProvider.kt`; supla-ios `EspRepository.swift` | Device provisioning | Device setup in scope |
| 4 | AVR/ESP8266 packet sizes and integer widths | `proto.h:44`, `:129-137` | Embedded builds | Rust device or embedded client work |
| 5 | Device-side libraries (libsupla, pysupladevice, supla-device), openHAB Zamel decoding | web search results | Device side | M11 |
| 6 | GMock device-side method list | `SrpcAdapterMock.h` | Device side | M11 |

## Out of Scope (Different Component: push M6, server M9, self-hosting M8, integrations)

| # | Information | Source | Why Rejected | Re-include If |
| --- | --- | --- | --- | --- |
| 1 | Push token registration (1120), FCM and APNs workers, remote-notification modes, FCM `RemoteNotification` | proto.h, `register_pn_client_token.cpp`, supla-android `UpdateTokenWorker.kt`, supla-ios Info.plist, Android docs | Push is M6 | M6 starts |
| 2 | Server ACL, call-handler registration, authkey cache internals, Valgrind/MariaDB test harness | `supla-server/src/conn/*`, `test/supla-server-test.sh` | Server internals | Running a real supla-server (M8/M9) |
| 3 | Cloud internal text command session to supla-server | `SuplaServerReal.php:62-80` | Server-to-server, not SRPC (only the no-TLS-verify fact kept) | Cloud internals in scope |
| 4 | Broker-cloud role, public-client and broker save paths, account registration routing | `SuplaAutodiscover.php` | Cloud operator features | Self-hosting (M8) |
| 5 | SuplaOS packaging of supla-docker | github.com/Goral64/SuplaOS | Not a protocol client | M8 |
| 6 | Alexa, Google Home and MQTT credential code; MQTT as recommended HA integration | `supla-server/src/{amazon,google,mqtt}`, supla.org | Other integrations or transports | Alternatives to SRPC in scope |
| 7 | Server config: OAuth lifetimes, authkey cache sizes; time zone library | `svrcfg.c`, `supla-server/src/date` | Not addressing or login | Token lifetime or scheduling design |

## Out of Scope (Different Feature of the app)

| # | Information | Source | Why Rejected | Re-include If |
| --- | --- | --- | --- | --- |
| 1 | Measurement download, photo and user-icon workers | supla-android workers | REST features already in Ostoja | Background history or icon sync |
| 2 | App lock (PIN, biometric) and its 120 s rule, iOS lock states | supla-android `lockscreen`, supla-ios `SceneDelegate.swift:64-92` | Security UI, not transport | App-lock design (M7) |
| 3 | CarPlay, App Intents, widgets details | supla-ios `CarPlay`, `SUPLAWidgets` | M1 inventory covers them | Widgets (M7) |
| 4 | Superuser authorization flow (420/430) and OAuth token request calls | `SuperuserAuthorizationDialog.java`, `proto.h:227-244` | Admin path; its registration effect is kept in srpc-login | Admin features or security review of admin calls |
| 5 | Channel function and config calls (520–1250), timers (800), action triggers (700), Digiglass, Heatpol extended value | proto.h, call handlers | Not in Ostoja's feature set | Those functions are added |
| 6 | Old EM V1/V2 extended value conversions | `channel_em_extended_value.cpp:69-86` | App gets V3 at protocol 28 | Support for protocol < 25 |
| 7 | Manual reconnect call sites, deprecated `getActiveNetworkInfo` | supla-android, supla-ios | Same as the retry loop | Network-change UX design |
| 8 | E-mail templates and translations | `supla-cloud/src/Resources/views/Email/*` | Not addressing | Notifications in scope |
| 9 | supla-core CLA mechanics | CONTRIBUTING.md | Only for contributing upstream | Ostoja contributes to Supla |
| 10 | Test SQL dumps; Android ESP cert strings; channel-group scope mechanics | supla-core `sql/*`, `clientchannelgroups.cpp:150-185` | Covered elsewhere or fixtures only | Test or session-flow design needs them |

## Out of Scope (Different Information Layer: licence)

| # | Information | Source | Why Rejected | Re-include If |
| --- | --- | --- | --- | --- |
| 1 | Patents ("clean-room is not a defense against patents") | Wikipedia clean-room | Question is copyright | Patent risk added to scope |
| 2 | SAS v WPL US jury award on manual copying | Wikipedia SAS | US law, about a manual | Ostoja copies Supla doc text |
| 3 | AGPL network-use clauses | GPL FAQ | Supla is GPL-2.0-or-later, not AGPL | Supla changes licence |

## Insufficient Evidence

| # | Information | Source | Why Rejected | Re-include If |
| --- | --- | --- | --- | --- |
| 1 | Measured HVAC temperature via a main-thermometer relation | `proto.h:1541-1545` | Candidate only | Gap resolved |
| 2 | TrustPin Flutter SDK | pub.dev search result | Vendor HTTP pinning, not read | Third-party pinning wanted |
| 3 | `flutter_background_service`-style packages | not researched | Background execution is a design choice | Design considers a foreground service |

## Out of Scope (Platform)

| # | Information | Source | Why Rejected | Re-include If |
| --- | --- | --- | --- | --- |
| 1 | iOS `SecurityContext` trust-store note | api.dart.dev | M5 targets Android | iOS build (M7) |

## Summary

- Rejected items consolidated: 30 (from 69 rows in 12 findings files; duplicates and near-duplicates merged).
- None of the rejections removes evidence the design needs for Q1–Q9.
