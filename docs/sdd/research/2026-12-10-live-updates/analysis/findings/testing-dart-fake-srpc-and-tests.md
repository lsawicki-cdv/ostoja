# testing-dart: faking an SRPC server and how supla-core tests SRPC (Q8, parts 1 and 2)

Gathered 2026-12-10. Layer: Implementation. Local reading plus one loopback probe (no Supla server contacted). Facts and
options only; no design choice. Supla repo paths are relative to `/home/lsawicki/Projects/CDV/supla/supla-core`
(GPL-2.0: facts and identifiers only, no code copied). Ostoja paths are relative to `/home/lsawicki/Projects/CDV/ostoja`.

## 1. What the Ostoja fake cloud is today

| Fact | Evidence | Confidence |
| --- | --- | --- |
| `FakeSuplaCloud` wraps one `HttpServer` bound to `127.0.0.1` on a port (0 = ephemeral); `start({token, scopes, port, fixturesDir, email, password, advertiseUrl})` | `packages/supla_fake_cloud/lib/src/server.dart:9-50` | High |
| State lives in `CloudState` (646 lines), loaded from JSON fixtures: `channels`, `channel_groups`, `scenes`, `schedules`, `states`, `token_info`, `user_icons` | `lib/src/state.dart`; `fixtures/*.json` | High |
| The package depends only on `dart:io`/`dart:convert` (dev deps `lints`, `test`); no third-party runtime deps | `packages/supla_fake_cloud/pubspec.yaml` | High |
| `bin/serve.dart --port <p> --advertise-url <url>` runs it standalone for Patrol and prints the token, e-mail, password and `listening:` line | `packages/supla_fake_cloud/bin/serve.dart:1-60` | High |
| Test controls under `/_control/` (reset, revoke-token, fail, device offline, actions log, account-disabled) | CLAUDE.md "Architecture" | High |
| Tests that open real sockets use `test()`, never `testWidgets()` (the widget binding answers HTTP with 400) | CLAUDE.md "Test conventions" | High |
| `FakeSuplaCloud` has no SRPC code, no TLS, no binary framing; fixtures are JSON in REST shape, not SRPC structs | listing of `lib/src` and `fixtures/` | High |
| `docs/adr/0003` says the fixtures and contract tests become the compatibility suite for the Rust cloud (M9) | `docs/adr/0003-test-strategy-fake-cloud-live-suite-patrol.md:30` | High |

## 2. Dart server-side TLS: what is available (local SDK source and loopback probe)

- `SecureServerSocket.bind(address, port, SecurityContext context, {requestClientCertificate, requireClientCertificate, supportedProtocols, ...})`: incoming connections are promoted to TLS "using the server certificate and key set in `context`". https://api.dart.dev/stable/dart-io/SecureServerSocket/bind.html (fetched 2026-12-10). High.
- Server context: `useCertificateChain(File|Bytes)`, `usePrivateKey(File|Bytes)`; documented as "Sets the chain of X509 certificates served by SecureServerSocket". https://api.dart.dev/stable/dart-io/SecurityContext-class.html (2026-12-10). High.
- Dart cannot generate a certificate itself; a self-signed PEM pair must exist as a checked-in test asset or be created by calling `openssl` at test setup (inference from the API surface: no generation method exists). Medium.
- Loopback probe (Dart 3.13.7, local, my own throwaway self-signed RSA-2048 cert, `CN=localhost`; script in scratchpad, not committed). Results:
  1. Client with the default context: `HandshakeException` (self-signed cert rejected).
  2. Client with `SecurityContext(withTrustedRoots: false)` + `setTrustedCertificatesBytes(cert)` connecting to host `127.0.0.1`: `HandshakeException` (CN is `localhost`, no IP SAN, so hostname/IP check fails). A cert with an IP SAN or connecting by name would be needed for this route.
  3. Client with `onBadCertificate: (c) => ...`: callback fires, `X509Certificate` exposes `der` (781 bytes here) and `sha1`; returning `sha1 == pin` connected, returning false for a wrong pin gave `HandshakeException`.
  4. Server wrote 5 bytes; client read them; `ByteData.sublistView(...).getUint32(0, Endian.little)` = 67305985 for bytes 1,2,3,4 and the default (no argument) read gave the big-endian value 16909060.
  Confidence: High for this machine and SDK; the Android VM uses the same BoringSSL-based `dart:io`, not re-tested on a device.
- Server-side handshake failures surface as stream errors on the server socket's listener (probe printed `srv err HandshakeException`); a fake must set `onError` or the test zone sees them. High (probe).
- The supla-core server accepts TLS 1.0 to 1.3 at OpenSSL security level 0 (`supla-common/supla-socket.c:278-281`), so a Dart fake need not copy that leniency; it only has to speak what Dart's client supports (TLS 1.2/1.3, see `testing-dart-tls-and-runtime.md`).

## 3. Options for an SRPC-capable fake (facts about each, no recommendation)

| Option | What it takes | Facts that bear on it |
| --- | --- | --- |
| A. New `SecureServerSocket` inside `FakeSuplaCloud` (same package, same `CloudState`) | cert asset; frame codec (tag, version, rr_id, call_id, data_size, payload); per-call encoders for the structs the client reads | Reuses scenes/groups/channels state so REST and SRPC views agree; the package then needs a binary encoder that Ostoja's client also needs (see risk below). |
| B. Plain `ServerSocket` (no TLS) in unit/integration tests, TLS only in a few tests | an injectable `SocketFactory` in the client | Port 2015 is the plain port in supla-core (`supla-server/src/svrcfg.c:58`), so plain mode is protocol-valid; but production uses 2016 TLS (`svrcfg.c:61-62`; `supla-client/src/supla-client.c:1211-1213` default `ssl_port = 2016`, `ssl_enabled = 1`). Ostoja's Android config forbids cleartext for the main app (CLAUDE.md "Android config"); `dart:io` sockets are outside Android's network security config (inference, Low-Medium; not tested). |
| C. Scripted socket pair in-process (fake `Stream<List<int>>`/`StreamSink`) | the client takes a byte stream interface rather than a `SecureSocket` | No cert and no ports; mirrors how supla-core tests inject `data_read`/`data_write` (see section 4). Does not exercise real TLS. |
| D. Record-and-replay hex fixtures | byte transcripts of calls | Recording needs a live SRPC connection, which the research restrictions forbid here; transcripts could instead be hand-built from `proto.h` sizes. |

Shared risk (fact-based): if the fake's encoder and the client's decoder share one codec, a wrong field offset is invisible to both. supla-core's `SrpcTest` avoids that for its own code by checking raw sizes against expected constants (section 4). Independent expected-size constants or hex vectors derived from `proto.h` would be the Dart-side analogue. This is an inference from the supla-core pattern; Medium.

Fixture considerations (facts):
- The existing sanitiser (`lib/src/sanitiser.dart`, 930 lines) and the rule "never record token, host, captions, ids" apply to REST recordings; SRPC fixtures would be hand-made (`_handmade` style entries are already allowed in the REST fixtures, CLAUDE.md "Architecture").
- `just check` runs fake-cloud package tests with `dart test` (`justfile:6`), so a TLS server test in the package runs in CI with no extra tooling; a cert file must be committed (gitleaks pre-commit hook exists, `just setup-hooks`; a committed private key for a throwaway test cert may trigger it: not tested, Low).
- Patrol runs on the emulator reach the host at `10.0.2.2` (CLAUDE.md); `serve.dart --advertise-url` already exists for REST; an SRPC listener would need its own port argument and a host/port the client is told about (open design question: how the client learns the SRPC host, covered by the srpc-login category).

## 4. How supla-core tests SRPC

### 4.1 Unit level: `supla-common/test/SrpcTest.cpp` (4488 lines, GoogleTest)
- Injection point: `TsrpcParams` takes `data_read` and `data_write` callbacks plus `on_version_error` and `on_remote_call_received`; the fixture wires them to member functions (`supla-common/test/SrpcTest.cpp:283-345`, `srpcInit` at about `:345`). So no sockets and no TLS: the tests feed bytes in memory. High.
- Pattern per call, generated by macros (`SRPC_CALL_WITH_NO_DATA`, `SRPC_CALL_BASIC_TEST`, `..._with_over_size`, `_with_minimum_size`, `_with_full_size`, `_with_zero_size`, `_with_caption_over_size`; `SrpcTest.cpp:36-230`): fill a struct with random bytes (`set_random`), call the `srpc_*` send function, loop the written bytes back into the read callback (`SendAndReceive(call_id, expected_size)`), then `memcmp` the received struct against the original. Over-size and variable-length (caption, extended value) cases check rejection and truncation. High.
- Version gating: one test per protocol version 1..15 and later checks which call ids are allowed (`srpcCallAllowed(vN, get_call_ids(N))`, `SrpcTest.cpp:563-589`). High.
- Tag/size constants: the test defines its own `sproto_tag = {'S','U','P','L','A'}` (`SrpcTest.cpp:255`), i.e. an independent expected value. High.
- Max sizes: `BUFFER_MAX_SIZE 131072` and `MAX_CALL_ID 10000` are local test constants (`SrpcTest.cpp:30-31`). High.

### 4.2 Server level: `supla-server/src/test/` (GoogleTest + GoogleMock)
- `doubles/SrpcAdapterMock.{h,cpp}` is a GMock of `supla_abstract_srpc_adapter` with one `MOCK_METHOD` per outgoing SRPC call (version, ping result, channel pack updates, scene state packs, etc.) (`supla-server/src/test/doubles/SrpcAdapterMock.h:28-67`). Handlers (register, set value, execute action) are tested against the mock plus mocked DAOs (`doubles/device/RegisterDeviceMock`, `device/RegisterDeviceTest.cpp`, `client/ClientAuthorizationOnlyTest.cpp`). No real socket. High.
- `srpc/MultipartCallTest.cpp`, `srpc/MultipartCallStoreTest.cpp`: reassembly of multi-part calls. High.
- `integration/client/ClientSceneIntegrationTest.cpp` and other `integration/*` tests need a MariaDB `supla_test` database. `test/supla-server-test.sh` runs `db_init`, builds `supla-server/Test`, and runs the binary under valgrind with `--gtest_shuffle` (`test/supla-server-test.sh:1-30`). High.

### 4.3 End-to-end: `supla-console-client`
- `test/supla-console-client-test.sh` copies a repo test certificate and key to `/etc/supla-server/`, writes a config pointing `cert`/`private_key` at them and `[MySQL]` at the test DB, starts a real `supla-server` as a daemon, then builds and runs `supla-console-client/Test` (a GoogleTest binary that is a real client) against it (`test/supla-console-client-test.sh:9-55`). So the C project's own live-protocol test is a real server on loopback with a committed self-signed cert. High.
- The committed test cert `test/cert/cert.crt` is self-signed (subject equals issuer) with notAfter 2025-04-13, so it is expired as of 2026-12-10 (checked with `openssl x509`). The server only logs expiry (`supla-common/supla-socket.c:150-161`) and the C client does no verification (see TLS file), so the expiry never failed their test. A Dart client with default verification would reject it; with an `onBadCertificate` handler it connects. High (local check). Do not reuse it in Ostoja (GPL repo asset; generate an own cert instead).

## Gaps
- No Supla-side fixture or hex transcript of a full client session exists to reuse; every SRPC test exchange is generated from structs (searched `test/` and `supla-server/src/test`). Medium (grep-based, not exhaustive).
- Not tested: a Dart `SecureServerSocket` on Android emulator; gitleaks reaction to a committed test private key; `dart:io` socket behaviour under Android's network security config.

## Rejected Information

| # | Information | Source | Rejection Reason | Re-include If |
| --- | --- | --- | --- | --- |
| 1 | Valgrind and MariaDB harness details of the server integration tests | `test/supla-server-test.sh`, `test/common` | Server-side infrastructure; Ostoja does not run a Supla server | Scope extends to running a real supla-server for Ostoja integration tests |
| 2 | GMock method list for device-side calls | `SrpcAdapterMock.h` | Device side of SRPC is out of scope | M11 device work |

## Actor Relevance

None: the research plan defines no actors.
