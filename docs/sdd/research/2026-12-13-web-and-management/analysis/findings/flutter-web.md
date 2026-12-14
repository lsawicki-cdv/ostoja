# Flutter web readiness (category flutter-web)

Date: 2026-12-13. Sources: local code under `apps/mobile/` and `docs/adr/`, plus pub.dev and docs.flutter.dev
(fetched 2026-12-13). Tags: **verified** = seen in code or a primary page; **declarative** = stated without proof.
No request was made to the Supla cloud. Paths are relative to the Ostoja root.

## 1. Dependencies (`apps/mobile/pubspec.yaml:10-14`)

| Package | Constraint | Web support | Evidence | Tag |
| --- | --- | --- | --- | --- |
| fl_chart | ^1.3.1 | Yes (pub.dev lists Android, iOS, Linux, macOS, web, Windows) | https://pub.dev/packages/fl_chart | verified (platform list); no statement on renderer |
| flutter_secure_storage | ^11.2.0 | Yes, but experimental: WebCrypto; keys kept in LocalStorage; HTTPS or localhost only; "use at your own risk"; ciphertext not portable between browsers or domains; HSTS needed against script hijacking; optional `WebOptions` `wrapKey`/`wrapKeyIv` | https://pub.dev/packages/flutter_secure_storage | verified |
| http | ^1.2.0 | Yes: `BrowserClient` on web, `IOClient` elsewhere, picked by `http.Client()`; `fetch_client` is an alternative | https://pub.dev/packages/http | verified |
| path_provider | ^2.1.6 | No (pub.dev lists Android, iOS, Linux, macOS, Windows) | https://pub.dev/packages/path_provider | verified |
| flutter (sdk) | Flutter 3.47.9 pinned | Web is a Flutter target | `.flutter-version:1` | verified |
| dev: patrol 4.9.0, alchemist 0.15.0, xml, fake_async, flutter_test, supla_fake_cloud | - | Not shipped in the app; not assessed for web. `supla_fake_cloud` uses `HttpServer`, so it is VM-only by nature | `apps/mobile/pubspec.yaml:17-25` | verified (listing); web status of dev deps unchecked |

Direct app dependencies: four. Only `path_provider` has no web implementation; `flutter_secure_storage` works with caveats.

## 2. Uses of `dart:io`, files and sockets in `lib/`

A grep for `dart:io`, `File`, `Directory`, `Socket`, `Platform.`, `HttpClient`, `InternetAddress`, `kIsWeb`, `dart:html`,
`dart:ffi` over `apps/mobile/lib` found only these places (verified):

| # | Place | What it uses | Web replacement | Has no web equivalent? |
| --- | --- | --- | --- | --- |
| 1 | `lib/main.dart:5,16` | `path_provider` `getApplicationSupportDirectory()`, passed to `FileHistoryStore(support)` at `main.dart:30` | Drop the call on web; pick a store with a conditional import | Directory: yes |
| 2 | `lib/entry/adapters/file_history_store.dart:2,11-16,26-27,66,85` | `dart:io` `Directory`, `File`, `Platform.pathSeparator` (throws `UnsupportedError` on web per Flutter FAQ), temp-file-then-rename write, directory listing for prune | A `HistoryStore` over IndexedDB or `shared_preferences`/localStorage (new dependency); the `HistoryStore` port (ADR-0009) keeps `domain/` unchanged | Atomic rename, per-file layout: yes. Port is storage-agnostic |
| 3 | `lib/entry/adapters/srpc/supla_srpc_client.dart:3,36-48,68-73,150,181,249,264` | `Socket`, `SecureSocket.connect(host, port, context:, onBadCertificate:)`, `SecurityContext(withTrustedRoots:false).setTrustedCertificatesBytes` for the bundled Supla CA | None. Browsers expose no raw TCP/TLS sockets; WebSocket/fetch only speak HTTP-framed protocols | Yes: SRPC on port 2016 has no browser path (declarative for "no other transport"; the cloud's SRPC-over-WebSocket, if any, was not checked here) |
| 4 | `lib/entry/adapters/http_errors.dart:2,21,25` | `SocketException`, `HandshakeException` in `catch` clauses of `sendMapped` | Keep `http.ClientException` (already caught, line 23); on web the `dart:io` types are never thrown, so these clauses are dead but compile. A `dart:io` import still blocks Wasm builds | Not needed |
| 5 | `lib/main.dart:17-18` | `rootBundle.load` of the CA asset and `SuplaSrpcClient.suplaContext` (a `SecurityContext`) | Skip on web together with SRPC | CA pinning in the browser: yes (the browser trusts system roots only) |
| 6 | `lib/main.dart:21-22` | `FlutterSecureStorage` for `SecureAccessTokenStore` and `SecureLiveIdentityStore` | Same class works on web (section 4) | No |

`dart:io` in `domain/` and `use_cases/` is already forbidden by `architecture_test.dart` (CLAUDE.md, live updates paragraph),
so all `dart:io` sits in `entry/adapters/`. `use_cases/register_live_updates.dart:53-54` uses `Uint8List` and `Random` only (verified), fine on web.
`http.Client()` is constructed at `supla_cloud_rest_client.dart:42` and `supla_password_sign_in_client.dart:18`; on web it becomes `BrowserClient` automatically.
The `allowCleartext` flag (`main.dart:27`, `kDebugMode`) is app-level logic, not a platform call.

Platform facts from Flutter docs (https://docs.flutter.dev/platform-integration/web/faq, verified): `dart:io` can be imported
when compiling to web but `Platform.isXYZ` throws `UnsupportedError`; file system is not accessible; pub.dev scores a package that
imports `dart:io` unconditionally as not web-capable; for Wasm use `dart.library.js_interop` in conditional imports. The page does not
say outright whether a bare `dart:io` import fails under Wasm (unverified; test with `flutter build web --wasm`).

## 3. Web behaviour of `package:http` (what changes for the REST client)

- `BrowserClient` is the web default (https://pub.dev/packages/http, verified). The browser, not the app, controls request headers
  (Flutter FAQ, verified). A cross-origin call with an `Authorization` header triggers a CORS preflight; whether the account's cloud
  answers it is category cors-live's question, not answered here.
- A CORS or network failure in a browser surfaces as `http.ClientException` (declarative; the http page does not say when
  `SocketException` is thrown). `sendMapped` already maps `ClientException` to `NotReachable`, but the user would see "not reachable" for a CORS block, with no distinction.
- The page does not document streaming limits, `withCredentials` or CORS; not checked further.

## 4. Token storage in the browser (ADR-0002, 0015, 0021)

- Today the PAT and base URL live in `FlutterSecureStorage` under `ostoja.baseUrl`, `ostoja.token`, `ostoja.installId`
  (`lib/entry/adapters/secure_access_token_store.dart:10-13,21-32`, verified); the live identity under `ostoja.live.*` (CLAUDE.md, verified).
- On web the same API writes WebCrypto-encrypted values to LocalStorage, with the key also in LocalStorage (pub.dev, verified). Any script running
  on the same origin (XSS, a compromised dependency, an extension content script) can read both the ciphertext and the key, so this is obfuscation
  against casual inspection and not an Android-Keystore equivalent (inference from the stated key storage; declarative).
- Options visible from the docs: use it as is with `WebOptions` wrap key (the wrap key would itself ship in the app, so it is weak); keep the PAT only in memory (re-sign-in on each load; the e-mail
  flow already issues a 1200 s `webapp-auth` token per CLAUDE.md); or session-only storage. Needs HTTPS or localhost and HSTS (pub.dev).
- History cache would also be readable by same-origin script; ADR-0009 already accepted unencrypted files under the Android sandbox, a premise that does not hold in a browser.
- Also relevant: the PAT is long-lived and has ten scopes (ADR-0018); a stolen browser copy is worth more than a 1200 s session token.

## 5. What does not translate

1. SRPC live updates (ADR-0020, ADR-0021): raw TLS to port 2016 with a pinned CA. No web equivalent; a web build would poll (the app already polls every 10 s, and 60 s only when SRPC covers all channels; `LiveController` and `PollController.slow` logic in CLAUDE.md).
   `OstojaApp` currently requires `liveIdentityStore`, `liveRegistrationFactory`, `liveSourceFactory` (CLAUDE.md), so a web entry point needs no-op or optional versions (design question).
2. File history store (ADR-0009) and `path_provider`.
3. E-mail sign-in to `POST /api/webapp-auth` is plain HTTP and so portable, subject to CORS (not checked here).
4. Android-specific config (network security config, `allowBackup`) is irrelevant on web; cleartext `10.0.2.2` fake-cloud use becomes `localhost` and needs the fake cloud to send CORS headers (unchecked; `packages/supla_fake_cloud` not read for this).

## 6. Rough effort pointers (evidence, not decisions)

| Item | Size | Reason |
| --- | --- | --- |
| Web entry point without SRPC | small | `main.dart` is the only wiring; ports are already abstract |
| Browser history store | small to medium | one port, JSON per channel; needs a new dependency or `dart:html`/`package:web` code |
| Conditional import for `http_errors.dart` | trivial | remove or guard two `catch` clauses |
| Token storage decision | design | security trade-off above |
| `flutter build web` smoke test and Wasm check | small | not run here |

Not done: no `flutter build web` was run, no code changed, and no dev-dependency web check.

## Rejected Information

| # | Information | Source | Rejection Reason | Re-include If |
| --- | --- | --- | --- | --- |
| 1 | Whether the cloud allows CORS from a browser origin | not examined | Belongs to category cors-live | Never for this file |
| 2 | Hosting, CDN and HSTS configuration for a web deployment | pub.dev secure-storage page | Design/deployment, outside research scope | Scope expands to hosting |
| 3 | `fetch_client` as an alternative HTTP client | pub.dev http page | Solution evaluation, not readiness | Design phase compares clients |

## Actor Relevance

No actors defined in the research plan; omitted.
