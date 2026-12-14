# testing-dart: Dart TLS, byte parsing, isolates, lifecycle, existing packages (Q9)

Gathered 2026-12-10. Web (URLs and access date 2026-12-10), local SDK source (Dart 3.13.7 at
`/home/lsawicki/Downloads/development/flutter/bin/cache/dart-sdk/lib/io/`), local Ostoja files, and supla-core facts
(paths relative to `/home/lsawicki/Projects/CDV/supla/supla-core`, GPL-2.0, facts only).

## 1. Constraints from Ostoja itself

| Fact | Evidence | Confidence |
| --- | --- | --- |
| Dart SDK `^3.13.7`; Flutter pinned `3.47.9` | `apps/mobile/pubspec.yaml`, `.flutter-version` | High |
| Runtime deps: `fl_chart`, `flutter`, `flutter_secure_storage`, `http`, `path_provider`. No socket, crypto or isolate helper package. Dev: `fake_async`, `patrol 4.9.0`, `alchemist 0.15.0`, `xml` | `apps/mobile/pubspec.yaml` | High |
| Lints: `package:flutter_lints/flutter.yaml`, no extra rules; analyzer excludes `build/**`, `android/**` | `apps/mobile/analysis_options.yaml` | High |
| `domain/` and `use_cases/` may not import `package:flutter/`, `package:http/` or `entry/`; `dart:io` is not in the forbidden list shown, so a socket in `entry/adapters/` fits the existing layering | `apps/mobile/test/unit/architecture_test.dart:7-47` (partial read) | Medium |
| Only permission is `INTERNET`; no foreground service declared | `apps/mobile/android/app/src/main/AndroidManifest.xml` | High |
| Polling already uses `AppLifecycleListener(onResume, onPause)` with `onTopRoute` and a 10 s / 60 s back-off | `apps/mobile/lib/entry/flutter/poll_controller.dart:20,36`; CLAUDE.md | High |

## 2. TLS in Dart (`dart:io`)

### 2.1 Versions
- `SecurityContext.minimumTlsProtocolVersion` default is `TlsProtocolVersion.tls1_2`; the SDK source says "Only TLS versions supported by `dart:io` are included" and the class has only `tls1_2` (0x0303) and `tls1_3` (0x0304). So Dart cannot negotiate TLS 1.0 or 1.1. If the peer does not support the minimum or later, `SecureSocket.connect` throws `TlsException`. Local SDK `security_context.dart:8-24, 195-209`; https://api.dart.dev/stable/dart-io/SecurityContext/minimumTlsProtocolVersion.html . High.
- The Supla server context is `TLS_server_method()` with `SSL_CTX_set_min_proto_version(TLS1_VERSION)`, `max = TLS1_3_VERSION`, `SSL_CTX_set_security_level(0)` (`supla-common/supla-socket.c:109-121, 278-281`). OpenSSL then negotiates 1.3 or 1.2 with a Dart client, so Dart's 1.2 floor is not a conflict by itself. The actual server OpenSSL build and cipher list in production are not visible here: Medium (a probe needs a network connection, which is forbidden).
- `allowLegacyUnsafeRenegotiation` exists on `SecurityContext` (local SDK `security_context.dart:~195`) but nothing in supla-core suggests renegotiation. Low relevance.

### 2.2 Certificate trust
- Default `SecurityContext` verifies the peer against built-in roots and the hostname; my loopback probe (2026-12-10, own throwaway self-signed cert) gave `HandshakeException` for a default client, and also for a context that trusted the exact cert via `setTrustedCertificatesBytes` when connecting to `127.0.0.1` because the cert had no IP SAN. High (probe). Docs: https://api.dart.dev/stable/dart-io/SecureSocket/connect.html ("The certificate provided by the server is checked using the trusted certificates set in the SecurityContext object"; `onBadCertificate` "should return true to continue").
- `onBadCertificate(X509Certificate)` is called only for certificates that failed verification; `X509Certificate` exposes `der`, `pem`, `sha1`, `subject`, `issuer`, `startValidity`, `endValidity` (local SDK `secure_socket.dart:~505-518`). Probe: returning `c.sha1 == expectedPin` connected on a match and failed on a mismatch. So a fingerprint-based trust-on-first-use or pin is possible with the API as is (SHA-1 only from the getter; a stronger hash needs `der` plus a hash library, i.e. `package:crypto`, not currently a dependency). High (probe) for the mechanics.
- Dart has no built-in pinning option; discussion of the gap and workarounds: https://github.com/dart-lang/sdk/issues/35981 (open request for hash pinning in `SecurityContext`), https://github.com/dart-lang/sdk/issues/49088 (callback accepts any bad certificate; a pin check must be written by the caller), pattern article https://dev.to/koral/ssl-certificate-pinning-in-flutter-5dg8 (third-party; Medium). Accessed via search 2026-12-10; the issue pages themselves were not fetched in full, so their current state is unverified: Low-Medium.
- `SecurityContext(withTrustedRoots: false)` keeps the OS/built-in roots out; https://api.dart.dev/stable/dart-io/SecurityContext-class.html does not explain the flag and does not mention pinning (page read 2026-12-10). The search snippet attributing the "no roots" tip to issue 35981 is third-hand: Low.

### 2.3 What the Supla server presents and what the C client checks
- The server loads PEM certificate and key from files and checks key/cert match (`supla-common/supla-socket.c:123-148`); it logs expiry (`:150-161`). Whether a hosted cloud presents a CA-issued or self-signed certificate on port 2016 is not in the repo (`test/cert/cert.crt` is a self-signed development cert, subject equals issuer, expired 2025-04-13). Open question for the design phase, answerable only with a network look that this research is barred from doing. Confidence the repo answer is "unknown": High.
- The C client context uses `TLS_client_method()` with no verify mode, no CA store and no hostname check (`supla-common/supla-socket.c:195-205, 676-700`; M1 `core-protocol-framing.md` lines 13, 81-84 confirm; I re-read the same lines). So the reference client accepts any certificate. A Dart client that accepts any certificate would match the reference behaviour but would give no authentication of the server; this is a trade-off for the design phase and for the threat model. High (facts), no recommendation.
- Android REST client in the official app uses a custom trust manager for non-`.supla.org` hosts and "validates the chain only when `certs.size > 1`" (M1 `android-findings.md:50-54`, not re-read): this is the REST path, not SRPC; Medium.
- Ports: default plain 2015, TLS 2016 (`supla-server/src/svrcfg.c:58-62`; `supla-client/src/supla-client.c:1211-1213`), TLS enabled by default on both ends. High.

## 3. Byte parsing and endianness
- The wire structs sit inside `#pragma pack(push, 1)` (`supla-common/proto.h:692` to `:3946`), so there is no padding. The packet header is `tag[5]`, `version` (u8), `rr_id` (u32), `call_id` (u32), `data_size` (u32), then `data[]` (`proto.h:694-701`). High.
- `proto.h`/`proto.c`/`srpc.c`/`tools.c` contain no `htonl/ntohl/htons/bswap` calls (grep, no hits), so byte order is the sender's host order, which is little-endian on every platform Supla ships (x86, ARM, ESP). `how-protocol-works.md` states "All multi-byte values are encoded in little-endian format" (`how-protocol-works.md:40`). M1 `core-protocol-framing.md:159` makes the same point (a host property, not a written protocol rule). High that the Dart reader must use little-endian.
- `ByteData` multi-byte getters/setters default to **big** endian (`endian = Endian.big`), so every read needs an explicit `Endian.little`. https://api.dart.dev/stable/dart-typed_data/ByteData-class.html (2026-12-10). My probe confirmed (little 67305985 vs default 16909060 for bytes 1..4). High.
- `ByteData.sublistView(Uint8List)` gives a view without copying; a `SecureSocket` yields `Uint8List` chunks of arbitrary size, so a framing buffer must handle partial and coalesced packets (inference from TCP semantics; the probe wrote 5 bytes in one chunk only). Medium.
- Floating-point values and 64-bit fields (`double`, 64-bit flags such as `SUPLA_CHANNEL_FLAG_*` at `0x400000000`, `proto.h:689-691`) need `getFloat64`/`getUint64`/`getInt64` with `Endian.little`; Dart `int` is 64-bit on the VM (so no loss) but not on web (`dart2js`). Ostoja M1 is an Android app only (CLAUDE.md), so web limits do not apply. Medium.
- Strings are fixed-size NUL-terminated byte arrays (`Name[201]`, `Email[256]`, per M1); UTF-8 decoding must stop at the first NUL. Medium (from M1, not re-verified in every struct).

## 4. Isolates versus the main isolate
- Socket I/O in Dart is event-loop based and asynchronous on any isolate; only CPU-heavy work blocks the UI isolate. Flutter docs: "There is only one hard rule for when you should use isolates, and that's when large computations are causing your Flutter application to experience UI jank." https://docs.flutter.dev/perf/isolates (2026-12-10). A channel-list-sized SRPC stream (tens of small structs) is not heavy computation; this is an inference from the docs, High-Medium. No measurement was made.
- Dart's concurrency doc: messages between isolates cannot carry objects with native resources such as `Socket` (so a socket opened in one isolate cannot be handed to another); `Isolate.run` is recommended for one-off work, `Isolate.spawn` for long-lived workers. https://dart.dev/language/concurrency (2026-12-10). High.
- Platform plugins can run in background isolates via `BackgroundIsolateBinaryMessenger`, but the isolate "can't receive unsolicited messages from the host platform", and no `rootBundle` or UI work. https://docs.flutter.dev/perf/isolates . Relevance: `flutter_secure_storage` (token store) from a worker isolate needs that setup (inference, Medium).
- Costs of an isolate (from the same page): spawn overhead and copying of messages between isolates. The existing architecture (no DI/state library beyond `ChangeNotifier`, CLAUDE.md) keeps the controllers on the main isolate; a main-isolate socket plugs into `PollController`-style lifecycle without ports.
- Test impact (fact from CLAUDE.md): socket tests use `test()`; a client in a worker isolate would add `ReceivePort` plumbing to tests and to `fake_async` usage (inference: `fake_async` controls timers in one zone, not across isolates; Medium).

## 5. App lifecycle and Android background limits
- `AppLifecycleState`: `resumed` (visible, has focus), `inactive` (visible, no focus: split screen, dialogs, notification shade), `hidden` (synthesised between inactive and paused on Android and iOS), `paused` ("not currently visible to the user, and not responding to user input"; the engine stops frame callbacks), `detached`. https://api.flutter.dev/flutter/dart-ui/AppLifecycleState.html (2026-12-10). High.
- Doze: with the screen off, unplugged and stationary, the system "suspends network access", ignores wake locks, defers alarms and JobScheduler/WorkManager; maintenance windows become rarer over time. https://developer.android.com/training/monitoring-device-state/doze-standby (2026-12-10). High. Direct consequence: an open SRPC TCP connection of a backgrounded app can be starved or cut during Doze (inference from "suspends network access"; the page does not say "sockets are closed"): Medium.
- App Standby exemptions: an app with "a process currently in the foreground, either as an activity or foreground service" is not considered idle; idle apps get network "about once a day". Same page. High.
- Android's own guidance: if an app needs a persistent connection for real-time messages, use FCM where possible instead of holding its own connection; exemption from battery optimisation is allowed for a narrow list of cases (task automation, safety, peripheral companion with persistent connection, messaging without FCM) and Google Play policy prohibits requesting direct exemption unless the core function breaks. Same page. High.
- Foreground services: apps targeting Android 12+ cannot start one from the background except listed cases (start from a visible activity, high-priority FCM message, user action on a notification/widget, exact alarm for a user-requested action, battery optimisation turned off, ...). https://developer.android.com/develop/background-work/services/fgs/restrictions-bg-start (2026-12-10). High. Ostoja has no push (M6) yet and declares no foreground service.
- `Socket`-level keepalive: Dart has `SocketOption.tcpNoDelay` (default off, local SDK `socket.dart:~401-406`) but no named keepalive option; `RawSocketOption` takes raw level/option ints for `setsockopt` and has no keepalive helper. https://api.dart.dev/stable/dart-io/RawSocketOption-class.html (2026-12-10). So liveness would rest on the application ping (`PING_SERVER`, per the srpc-wire category) rather than OS keepalive; platform integer constants for `SO_KEEPALIVE` differ per OS (inference, Medium).
- Relation to the official apps' behaviour and the current `PollController` back-off is for the official-apps category; not repeated here.

## 6. Existing Dart/Flutter Supla packages
- pub.dev search for "supla": 21 results, the first ten (page 1) were unrelated (`supabase_progress_uploads`, `super_player`, uploaders, etc.); none named Supla. https://pub.dev/packages?q=supla (fetched 2026-12-10; pages 2-3 not read). A general web search for "pub.dev supla dart package" also surfaced no Supla package. Confidence there is none on pub.dev: Medium (search-engine and first-page evidence, not an exhaustive listing). GitHub-hosted Dart clients are the third-party-clients category's job.
- No SRPC library is available locally in the pub cache (`~/.pub-cache/hosted/pub.dev` has no `supla*` entry; checked). High for this machine.

## 7. Gaps and open questions for the design phase
1. Server certificate on the hosted cloud's SRPC port (CA-signed or self-signed; hostname in SAN): needs a network observation, forbidden here.
2. Trust policy: verify, pin (SHA-1 getter or `der` + hash), or accept-any like the C client.
3. Main isolate versus worker isolate: no measurement; facts above only.
4. Background behaviour: whether to keep the socket only while `resumed` (matches current polling) or add a foreground service (no research evidence of what official apps do here in this file).
5. Hash helper dependency (`package:crypto`) is not in the pubspec; adding a dependency would be a design choice. Login hashing needs depend on the srpc-login category.
6. Not verified on a device: TLS 1.2/1.3 negotiation against a real Supla server, Doze behaviour of a Dart socket, Android emulator reachability (`10.0.2.2`) of a `SecureServerSocket` fake.

## Rejected Information

| # | Information | Source | Rejection Reason | Re-include If |
| --- | --- | --- | --- | --- |
| 1 | TrustPin SDK for Flutter (commercial pinning service) | https://pub.dev/documentation/trustpin_sdk/6.3.0/ (search result only) | Vendor SDK for HTTP pinning, not read, not evidence about Dart sockets | Design wants a third-party pinning service |
| 2 | iOS `SecurityContext` trust-store note | https://api.dart.dev/stable/dart-io/SecurityContext-class.html | iOS not in M5 scope (Android app only) | iOS target added |
| 3 | `flutter_background_service`-style packages for background isolates | not researched | Background execution is a design choice outside gathering; no evidence collected | Design considers a foreground service |
| 4 | FCM `RemoteNotification` details | developer.android.com page above | Push is M6 | M6 research |

## Actor Relevance

None: the research plan defines no actors.
