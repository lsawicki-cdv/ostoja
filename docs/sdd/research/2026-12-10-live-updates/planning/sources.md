# Research sources

Supla root: `/home/lsawicki/Projects/CDV/supla` (GPL-2.0, facts only, no code copied). Ostoja root:
`/home/lsawicki/Projects/CDV/ostoja`. M1 = `docs/sdd/research/2026-11-11-mobile-app-foundation/analysis/findings/`.
Paths below were checked to exist unless marked "locate".

## srpc-wire (local-only)
- `supla/supla-core/supla-common/proto.h` (structures, SUPLA_PROTO_VERSION, call ids, sizes, result codes)
- `supla/supla-core/supla-common/proto.c`, `srpc.c`, `srpc.h` (tag, framing, version negotiation, ping calls)
- `supla/supla-core/supla-common/supla-socket.c` and `supla/supla-core/supla-client/src/supla-socket.c` (TLS setup,
  cipher/cert checks, ports), `supla/supla-core/supla-client/src/supla-client.c` (iterate/ping loop, timeouts)
- `supla/supla-core/how-protocol-works.md`, `supla/supla-core/supla-client/src/supla-client.h`
- server accept side: `supla/supla-core/supla-server/src/accept_loop.cpp`, `supla/supla-core/supla-server/src/conn/`
- M1: `core-protocol-framing.md`, `core-server-components.md`
- grep terms: `SUPLA_PROTO_VERSION`, `SUPLA_TAG`, `PING_SERVER`, `SUPLA_CS_`, `SUPLA_SC_`, `TLS`, `ssl_method`

## srpc-login (local-only)
- `supla/supla-core/supla-common/proto.h` (`TCS_SuplaClientRegister*`, `TSC_SuplaRegisterClientResult*`, result codes)
- `supla/supla-core/supla-client/src/supla-client.c` (register, AuthKey/GUID, fields set)
- `supla/supla-core/supla-server/src/client/call_handler/` and `supla/supla-core/supla-server/src/client/client.cpp`
  (register handling, auth, access id/e-mail, client limit, enable flag)
- `supla/supla-core/supla-server/src/client/client_dao.cpp`, `abstract_client_dao.cpp` (client record in DB: side effects)
- `supla/supla-core/sql/` (client app table, registration enabled, accessid) - grep `supla_client`, `reg_enabled`
- supla-cloud: grep in `supla/supla-cloud/src` for `target_url`, `autodiscover`, `server-info`, `client_reg`,
  `ClientApp`, `clientRegistration`, `/api/server-info`
- supla-android and supla-ios: where server address is derived (`supla/supla-android/app/src/main/java/org/supla/android/lib/SuplaClient.java`, `supla/supla-ios/SUPLA/SuplaClient.m`); grep `autodiscover`, `AuthDialog`, `serverAddress`
- Ostoja: `docs/adr/0015-email-sign-in-creates-own-pat.md`, `docs/adr/0002-mobile-app-uses-supla-cloud-rest-with-pat.md`,
  `apps/mobile/lib/use_cases/decode_cloud_account.dart`, `apps/mobile/lib/use_cases/sign_in_with_password.dart` (locate)
- M1: `core-client-registration.md`, `ios-transport-auth.md`, `cloudrest-auth.md`

## srpc-live-data (local-only)
- `supla/supla-core/supla-common/proto.h` (`TSC_SuplaChannel*`, `TSC_SuplaChannelValue*`, `TSC_SuplaChannelExtendedValue`,
  `TSuplaChannelExtendedValue` and per-kind structs, location, scene, channel group, execute-action structs)
- `supla/supla-core/supla-server/src/client/client_channel_state_remote_updater.cpp`, `clientchannels.cpp`,
  `clientchannel.cpp`, `clientchannelgroups.cpp`, `client_scene*.cpp`, `client_channels_state.cpp`, `call_handler/`
- `supla/supla-core/supla-client/src/supla-client.c` (callbacks for value, extended value, channel pack, scenes)
- Android JNI: locate under `supla/supla-android/app/src/main/` (`find -name '*.c' -path '*jni*'`; prebuilt `libs/*/libsuplaclient.so` only)
- Ostoja mapping: `apps/mobile/lib/domain/` (ChannelState sealed kinds, ChannelAction), `docs/adr/0007-channel-state-sealed-per-kind.md`,
  `apps/mobile/lib/entry/adapters/supla_cloud_rest_client.dart` (locate), `docs/adr/0012-controls-offered-from-possible-actions.md`
- Action/execute: grep `EXECUTE_ACTION`, `SET_VALUE`, `ACTION_`, `SUPLA_CS_CALL_` in proto.h and client code
- M1: `android-findings.md`, `ios-transport-auth.md`

## official-apps (local-only)
- `supla/supla-android/app/src/main/java/org/supla/android/lib/SuplaClient.java` (connection loop, reconnect, state)
- `supla/supla-android/app/src/main/java/org/supla/android/` : grep `SuplaClientService`, `ForegroundService`, `WorkManager`,
  `onResume`, `onPause`, `disconnect`, `reconnect`, `timeout`
- `supla/supla-ios/SUPLA/SuplaClient.m`, `SuplaClient+Ext.swift`, `supla/supla-ios/SUPLA/Core/Networking/SuplaClientProvider.swift`,
  `supla/supla-ios/SUPLA/Model/SuplaClient/`, `supla/supla-ios/SUPLA/UseCase/Client/`; grep `background`, `applicationDidEnterBackground`, `reconnect`
- M1: `android-findings.md`, `ios-transport-auth.md`, `ios-feature-inventory.md`
- Ostoja current polling: `apps/mobile/lib/entry/flutter/` PollController (locate), CLAUDE.md "Architecture"

## licence (web, plus local headers)
- Local: `supla/supla-core/LICENSE`, header comments in `supla-common/proto.h`, `srpc.c`; `supla/supla-android` and `supla-ios` LICENSE files;
  `ostoja/LICENSE`, `ostoja/docs/roadmap.md` (open question), `docs/adr/` for licence ADRs (grep `Apache`, `GPL`)
- GPL FAQ: https://www.gnu.org/licenses/gpl-faq.html (search: "derivative work", "protocol", "clean room", "linking", "reimplement")
- GPL-2.0 text: https://www.gnu.org/licenses/old-licenses/gpl-2.0.html
- EU Directive 2009/24/EC Art. 5-6 (interoperability, decompilation): https://eur-lex.europa.eu/legal-content/EN/TXT/?uri=CELEX:32009L0024
- Case law/background: SAS Institute v World Programming (CJEU C-406/10, functionality and file formats not protected); Oracle v Google (US) as contrast
- Search terms: "clean room implementation protocol GPL", "implementing a protocol from GPL header file derivative work",
  "structs header file copyright interoperability"
- Supla licence statements: https://github.com/SUPLA/supla-core (LICENSE, README), https://github.com/SUPLA/supla-android, https://github.com/SUPLA/supla-ios

## third-party-clients (web)
- Supla docs/wiki: https://github.com/SUPLA/supla-core/blob/master/how-protocol-works.md, https://github.com/SUPLA/supla-core/wiki,
  https://docs.supla.org/ and https://github.com/SUPLA/supla-docs (look for protocol / SRPC / device and client docs)
- Forum: https://forum.supla.org (search: "protokół", "SRPC", "client protocol", "własny klient", "third party client", "proto.h", "Home Assistant")
- GitHub search (and the `mcp__github__search_code` / `search_repositories` tools): `SRPC supla`, `supla proto.h python`, `supla client protocol go`,
  `supla rust`, `supla node`, `supla-mqtt-client`, `supla home assistant`, `supla-device` ports; record each project's language, licence and approach
- Known starting points to verify: Home Assistant core `supla` integration (REST based), SUPLA/supla-mqtt-client-for-supla-cloud, SUPLA/supla-espressif-esp,
  SUPLA/supla-arduino (device side; relevant only to licence practice and protocol docs), any Dart/Flutter pub.dev package matching "supla"
- M1: `suplaext-public-docs.md`, `98-rejected.md`

## testing-dart (local plus web)
- Ostoja fake cloud: `packages/supla_fake_cloud/` (`lib/`, `bin/serve.dart`, `test/server_test.dart`), `docs/adr/0003-test-strategy-fake-cloud-live-suite-patrol.md`,
  `apps/mobile/test/integration/`, `apps/mobile/dart_test.yaml`, `justfile`
- Supla server tests with fake sockets: `supla/supla-core/test/`, `supla/supla-core/supla-server/test/`, `supla/supla-core/supla-common/test/` (locate; grep `srpc` and `client` tests)
- Supla client registration side effects: `supla-server/src/client/client_dao.cpp` and `supla-cloud` client app model (see srpc-login)
- M1: `fluttertest-options.md`, `cloudrest-docker-tests.md`
- Dart docs: https://api.dart.dev/stable/dart-io/SecureSocket-class.html, `SecureSocket.connect` (`onBadCertificate`, `SecurityContext`, `supportedProtocols`),
  https://api.dart.dev/stable/dart-io/SecurityContext-class.html (`setTrustedCertificatesBytes`, min TLS version / cipher notes), https://api.dart.dev/stable/dart-isolate/dart-isolate-library.html,
  `dart:typed_data` ByteData/Endian; `package:pointycastle`/`cryptography` only if the login needs hashing (check proto.h for AuthKey use)
- Search terms: "dart SecureSocket TLS 1.0 1.1 minimum version", "dart SecureSocket certificate pinning", "flutter background socket Android doze"
- Android platform: https://developer.android.com/training/monitoring-device-state/doze-standby (lifecycle context for Q6 corroboration)
