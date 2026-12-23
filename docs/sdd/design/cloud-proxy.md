# Design — cloud-proxy

Status: approved
Approved-by: Łukasz Sawicki · 2026-12-13
Revision: 2 (revision 1 approved 2026-12-13 by Łukasz Sawicki; revision 2 adds `Cache-Control: no-store` to
every `/cloud/` response, from the threat discussion)
Reads: docs/sdd/psp.md, docs/roadmap.md, docs/sdd/research/2026-12-13-web-and-management/research.md,
docs/sdd/research/2026-12-13-web-and-management/analysis/findings/cors-live.md,
docs/sdd/research/2026-12-13-web-and-management/analysis/findings/flutter-web.md,
docs/sdd/research/2026-12-13-web-and-management/work-breakdown.md, docs/sdd/design/email-sign-in.md,
docs/sdd/design/mobile-app-foundation.md, docs/adr/0001-monorepo-layout-with-root-justfile.md,
docs/adr/0003-test-strategy-fake-cloud-live-suite-patrol.md, docs/adr/0005-flutter-app-structure-and-rest-client.md,
docs/adr/0021-live-values-over-srpc-trusting-supla-ca.md

## 1. Problem

Roadmap M7b builds Ostoja for the web. Research K1 found that Supla's hosted cloud sends `Access-Control-Allow-Origin`
only to its own web hosts (`app.supla.org`, `cloud.supla.org`) and refused a made-up origin, `localhost` and
`127.0.0.1`. A browser page served from anywhere else cannot read any answer from the cloud, so a web build of the
app cannot sign in or list a single channel. The engineer decided on 2026-12-13 to start with a proxy, so the web UI
comes before the self-hosted cloud (M8). The proxy runs locally first; a public deployment comes later as its own
feature.

## 2. Goals and non-goals

Goals:

- **G1: one origin.** A browser on the machine that runs the proxy loads the web build's files from it, and every
  request the app makes to the cloud goes to the same origin, so no CORS check applies.
- **G2: forward to Supla only.** `/cloud/<host>/api/<rest>` is forwarded to `https://<host>/api/<rest>` for
  `cloud.supla.org` and `*.supla.org` hosts only. Any other host, scheme, port or path is refused before a
  connection is made.
- **G3: pass-through.** Status, body and the headers the app needs pass unchanged both ways, for every method the
  app uses (GET, POST, PUT, PATCH, DELETE), including `POST /api/webapp-auth` and `/api/3/oauth-personal-tokens`.
- **G4: no secrets kept.** The proxy keeps no state, parses and stores no body, stores no token or password, and logs
  nothing per request.
- **G5: local only.** It listens on `127.0.0.1` only, and refuses requests whose `Host` or `Origin` is not its own
  (DNS rebinding, other sites in the same browser).
- **G6: tested in the workspace.** `just check` runs its tests, against the fake cloud for whole flows and a stub
  upstream inside the proxy's tests for header and failure cases; `just live` gets one read-only check through it
  against the real cloud.

Non-goals:

- The web build itself, the mapping of cloud URLs to proxy URLs in the app, browser token storage, the history store
  and the Content-Security-Policy (package `web-build`).
- A public deployment: TLS, listening beyond loopback, rate limits, abuse protection (later feature).
- Self-hosted clouds or any host outside `*.supla.org` (M8 allows the web origin directly).
- SRPC: no browser transport exists (research K9); the web build polls.
- `/direct/` links, which the cloud already allows from any origin.
- Any change to the fake cloud or the mobile app.

## 3. Constraints

- **Hosted cloud.** CORS cannot be changed by Ostoja (research K1). The account's cloud is a `svrN.supla.org` host
  named in the PAT's last segment and in `webapp-auth`'s `target_url`; sign-in starts at `cloud.supla.org`.
- **Browser.** WebCrypto, which `flutter_secure_storage` uses on the web, runs only in a secure context: HTTPS or
  `localhost`/`127.0.0.1` (research K9). Plain HTTP on loopback qualifies.
- **Workspace.** Dart only, one root `pubspec.lock`, entry points in the root `justfile` (ADR-0001); every workflow
  action pinned by SHA (`just lint-ci`).
- **App timeouts.** The app's REST and sign-in clients abort a request after 10 s
  (`supla_cloud_rest_client.dart:40`, `supla_password_sign_in_client.dart:16`).
- **Exposed headers.** The cloud's CORS rule exposes `X-Total-Count`, `X-Count`, `X-Min-Timestamp`,
  `X-Max-Timestamp` and `SUPLA-MQTT-Password` (research, cors-live).
- **Safety rules.** Live checks only read; nothing prints the token, host, e-mail, password, ids or captions.

## 4. Options considered

Decisions taken in the dialogue:

| Question | Chosen, and why | Not chosen, and why not |
| --- | --- | --- |
| Where it runs | Local first, built so a public deployment can follow: the web UI comes now without an internet-facing service | Local only (closes the door); public host now (TLS, abuse limits and hardening first) |
| Allowed hosts | `cloud.supla.org` and `*.supla.org` over HTTPS: the same rule the app's e-mail sign-in uses | Plus configured extra hosts (self-hosted clouds can allow the origin themselves in M8); any host (an open relay) |
| Origin | The proxy serves the web files too: one origin, no CORS header, no cross-site use | API only with CORS for a configured origin (a second host to run); both (more configuration) |
| Language | Dart workspace package: one toolchain and lock file, tests in `just check`, the fake cloud usable in tests | Rust (a second toolchain and CI setup now); Caddy or nginx (rules in configuration, hard to test, a server to install) |
| Listening | `127.0.0.1` over plain HTTP: a secure context for WebCrypto, nothing on the network | Loopback plus LAN over HTTPS (certificate handling now); any address over HTTP (secrets on the LAN, no WebCrypto) |
| Logging | Nothing per request: no record of when devices are used | One shaped line per request (timing reveals use); behind `--verbose` (a switch that can be left on) |

How the app names the cloud:

1. **Host in the path (chosen).** `/cloud/<host>/api/...`. The proxy is stateless, parses no body, and checks the
   allow-list on every request from the path alone. The app maps each cloud URL to `<origin>/cloud/<host>` in one
   place. Simplest.
2. **Host in a header.** `X-Ostoja-Cloud: <host>` with the path unchanged. Every request in two clients must set it,
   and a missing header needs a default host.
3. **Proxy rewrites responses.** It replaces `target_url` and the token's cloud with its own address, so the app is
   unchanged; but the proxy must parse JSON and tokens, which puts more code on the trust boundary and depends on
   Supla's formats.

## 5. Chosen design

ADRs: [ADR-0022](../../adr/0022-web-build-through-local-same-origin-proxy.md) (accepted).

Diagrams ([containers.puml](../diagrams/cloud-proxy/containers.puml),
[forward-request.puml](../diagrams/cloud-proxy/forward-request.puml),
[serve-file.puml](../diagrams/cloud-proxy/serve-file.puml)):

![Containers](../diagrams/cloud-proxy/containers.svg)

![One forwarded request](../diagrams/cloud-proxy/forward-request.svg)

![One served file](../diagrams/cloud-proxy/serve-file.svg)

The diagrams and ADR-0022 name `cloud.supla.org` and `svrN.supla.org`: public service names the allow-list is made
of, not the account's host.

### 5.1 Command line

`dart run apps/proxy/bin/proxy.dart [--port <p>] [--web-dir <dir>] [--dev-upstream <url>]`:

- `--port`: default 8080; 0 picks a free port.
- `--web-dir`: the directory of built web files (`apps/mobile/build/web` from the `web-build` package). Without it
  only `/cloud/` is served and every other path is 404.
- `--dev-upstream`: for the fake cloud only. Its consumer is the `web-build` package, which runs the web build against
  the fake cloud and does not touch `apps/proxy`, so the flag lands here. It must be `http://127.0.0.1:<port>` or
  `http://localhost:<port>`; anything else stops the proxy at start. When set, every forwarded request goes to that
  address with the same path and query, after the same checks (the host in the path must still be allowed), and no
  Supla host is contacted. It prints `dev-upstream: <url>` so it is never on by accident.
- It prints `listening: http://127.0.0.1:<port>` and, with `--web-dir`, `serving: <dir>`; nothing else in normal
  use.
- `just proxy` runs it with `--web-dir apps/mobile/build/web`.

### 5.2 Routing (`RouteRequest`)

A pure decision over the method, the raw path, the query, and the `Host` and `Origin` headers. Its result is
`Forward(target)`, `ServeFile(relativePath)` or `Refuse(status, reason)`. Checks, in order:

1. **Host.** `Host` must be `127.0.0.1:<port>` or `localhost:<port>`, else 403 (DNS rebinding).
2. **Origin.** When `Origin` is present it must be `http://127.0.0.1:<port>` or `http://localhost:<port>`, else 403
   (another site in the same browser).
3. **Path.** The raw path is split at `/`, and each segment is percent-decoded before it is checked. A segment that
   is empty (apart from a trailing one), decodes to `.` or `..` (so `%2e%2e` counts), contains `/` or `\` after
   decoding, or does not decode, gives 400.
4. **Files.** Any path not under `/cloud/` is a file: GET and HEAD only (else 405); `/` means `index.html`.
5. **Cloud host.** `/cloud/<host>/...`: `<host>` must be `cloud.supla.org` or match
   `^[a-z0-9]([a-z0-9-]*[a-z0-9])?(\.[a-z0-9]([a-z0-9-]*[a-z0-9])?)*\.supla\.org$`, lower case, with no port or
   user info, else 403.
6. **Cloud path.** The rest must start with `api/`, else 404. Methods: GET, POST, PUT, PATCH, DELETE; others
   (including HEAD and OPTIONS) give 405.
7. **Target.** `https://<host>/api/<rest>`, where `<rest>` is the raw, still-encoded path after the host segment and
   the query is the raw query, both unchanged (or the `--dev-upstream` base with the same path and query).

The proxy's own refusals answer with a short plain-text body (`proxy: <reason>`) that names no host, token or path.

### 5.3 Forwarding (`ProxyServer`)

- **Request headers.** Only `Authorization`, `Content-Type` and `Accept` are sent upstream. `Host` is the target's;
  `Cookie`, `Origin`, `Referer`, `X-Forwarded-*` and everything else are dropped.
- **Request body.** Read into memory, at most 1 MiB, before the upstream request starts; a larger body gives 413 and
  no upstream request. A body is sent with its `Content-Length`, never chunked. The proxy does not parse it.
- **Upstream.** `dart:io` `HttpClient` with the system trust store and certificate and host-name checks on;
  redirects are not followed.
- **Timeouts.** Connect: 10 s (`HttpClient.connectionTimeout`). Response: 30 s from sending the request to receiving
  the response headers, timed by the proxy itself. Both are parameters of the library form, so tests use short
  values. The app aborts its own requests at 10 s, so these only bound the proxy's work after the app gave up.
- **Response.** The status passes through, except a 3xx, which becomes 502 (the API does not redirect, and a
  `Location` could point outside the allow-list). Only `Content-Type`, `X-Total-Count`, `X-Count`,
  `X-Min-Timestamp`, `X-Max-Timestamp` and `SUPLA-MQTT-Password` are passed; `Set-Cookie`, `Access-Control-*` and
  the rest are dropped. Every `/cloud/` response, the proxy's own refusals included, carries
  `Cache-Control: no-store`, so the browser never keeps a token or channel data on disk (the `webapp-auth` answer
  holds a token and its request carries no `Authorization`). The body is streamed, decompressed by `HttpClient`.
- **Failures.** Upstream unreachable or TLS failure: 502. Response timeout: 504. The client closing early aborts the
  upstream request.
- **Logging.** Nothing per request. An unexpected error is logged as its type only, with no URL, header or body.

### 5.4 Files (`StaticFiles`)

- Served from `--web-dir` only: the resolved real path (symbolic links resolved) must lie inside the directory's
  real path, else 404.
- `Content-Type` from the extension (`html`, `js`, `mjs`, `wasm`, `json`, `css`, `png`, `jpg`, `svg`, `ico`,
  `ttf`, `otf`, `woff2`, `txt`; others `application/octet-stream`).
- Every response from the proxy, files and API alike, carries `X-Content-Type-Options: nosniff`,
  `Referrer-Policy: no-referrer` and `X-Frame-Options: DENY`. `index.html` gets `Cache-Control: no-cache`.

## 6. Architecture

Approach B (clean architecture, as ADR-0005 applies it to the app), in a new package `apps/proxy` added to the root
workspace. It sits under `apps/` because it is a program run on its own, not a library shared by others.

| Element | Layer | Directory |
| --- | --- | --- |
| `CloudHostRule` (allow-list), `ProxyRoute` (`Forward`, `ServeFile`, `Refuse`) | domain | `apps/proxy/lib/domain/` |
| `RouteRequest` | use case | `apps/proxy/lib/use_cases/` |
| `ProxyServer` (`HttpServer` on loopback, `HttpClient`), `StaticFiles`, header filters | adapter | `apps/proxy/lib/entry/adapters/` |
| `ProxyConfig` (argument parsing, `--dev-upstream` check), start | config | `apps/proxy/lib/entry/config/` |
| Entry point calling the config | — | `apps/proxy/bin/proxy.dart` |

`domain/` and `use_cases/` import no `dart:io`; a test in `apps/proxy/test/` checks it, like the app's
`architecture_test.dart`. The allow-list repeats the app's `isSuplaOrgHost` rule, tightened to valid DNS labels; the
proxy cannot import the app package, which depends on Flutter. The package has no dependencies beyond the SDK;
`test`, `lints` and `supla_fake_cloud` are dev dependencies.

## 7. Security-relevant surface

- **New network service.** An HTTP server on `127.0.0.1`, reachable by any process and any web page in a browser on
  the machine. The `Host` and `Origin` checks refuse DNS-rebinding and cross-site requests; a cross-site page still
  cannot add `Authorization` without a preflight, which the proxy refuses (405).
- **Secrets in transit.** The PAT (every request), the e-mail and password (`webapp-auth`), the 1200 s webapp token
  and the PAT it creates (`oauth-personal-tokens`), and all channel data, captions and states pass through the
  proxy's memory. None is stored or logged. Between browser and proxy they travel in clear over loopback only.
  `Cache-Control: no-store` keeps them out of the browser's disk cache.
- **Outbound.** HTTPS to `*.supla.org` only, verified against the system trust store; no redirect followed, so the
  allow-list holds for every connection. `--dev-upstream` reaches loopback only.
- **Files.** Only files under `--web-dir`; traversal and symbolic links outside it are refused.
- **PSP.** §3 is not filled in yet; the data above is the account's token, credentials and home-automation data,
  which the app already handles. PSP §2's security context gains a local service on the user's machine; a public
  deployment would change it again and gets its own design.

> Superseded by management-token design §11 · 2026-12-23: the webapp token also passes for `token-info` and `logout`,
> and later for management requests; it is still not stored or logged.

## 8. Testing approach

| Level | What | Where | Run by |
| --- | --- | --- | --- |
| Unit | `CloudHostRule`: allowed and refused hosts (upper case, port, user info, `supla.org.evil`, `xsupla.org`, labels with `-` at the ends, IP addresses) | `apps/proxy/test/unit/` | `just check` |
| Unit | `RouteRequest`: each refusal of §5.2 with its status (`%2e%2e`, `%2F`, bad encoding included), `/` to `index.html`, HEAD refused on `/cloud/`, target built from the raw path and query, dev upstream mapping | `apps/proxy/test/unit/` | `just check` |
| Unit | `ProxyConfig`: `--dev-upstream` refuses non-loopback and `https` URLs | `apps/proxy/test/unit/` | `just check` |
| Unit | No `dart:io` in `domain/` or `use_cases/` | `apps/proxy/test/unit/` | `just check` |
| Integration | Through the proxy to the fake cloud (`supla_fake_cloud`, unchanged, as dev upstream): list channels with a token, `PATCH` an action (seen in `/_control/actions`), `webapp-auth` and PAT create; status, body and allowed headers pass | `apps/proxy/test/integration/` | `just check` |
| Integration | Through the proxy to a stub upstream (a small `HttpServer` in the test) that records what it receives and answers as told: only the three headers arrive, cookie and origin never do; the body arrives with `Content-Length`; `Set-Cookie` and `Access-Control-*` never reach the client; `Cache-Control: no-store` on every `/cloud/` answer, also when the upstream sends another `Cache-Control`; 413 without an upstream request; 502 for a 3xx and for a closed upstream; 504 with a 100 ms response timeout | `apps/proxy/test/integration/` | `just check` |
| Integration | Files: `index.html`, content types, `..` and encoded slashes refused, a symbolic link out of the directory refused, headers of §5.4 | `apps/proxy/test/integration/` | `just check` |
| Integration | The server is bound to `127.0.0.1`; nothing is written to stdout or stderr per request | `apps/proxy/test/integration/` | `just check` |
| Live | Through the proxy, `GET /api/3/token-info` on the account's cloud returns 200 with the token's scopes; read-only, prints nothing but pass or fail | `apps/proxy/test/live/` (tag `live`) | `just live` |

Tests open real sockets, so they use `package:test`'s `test()`, with short timeouts injected so `just check` stays
fast. CI: `just ci` converts the proxy's JSON results to JUnit and `ci.yml` uploads them with the others.

## 9. Open questions

None. The CSP and how the app builds proxy URLs belong to `web-build`.

## 10. Behaviour changes and consequences

- **`just check`.** It ran the app's and the fake cloud's tests; now it also formats, analyses and tests
  `apps/proxy`. Relied on by every commit and by CI (`just ci`); consequence: a few seconds more (no test waits on a
  real timeout), and the root `pubspec.lock` changes once for the new workspace member.
- **`just live`.** It ran `apps/mobile/test/live`; now it also runs the proxy's live test, one more read-only
  `GET /api/3/token-info` on the account's cloud. Relied on by the engineer before merging; consequence: none on the
  account.
- **`just proxy`.** New recipe. CLAUDE.md (commands, workspace) and `docs/development-setup.md` describe it and the
  new package.
- **CI.** `ci.yml` uploads a third JUnit file; consequence: the test report shows the proxy's tests.
- **Mobile app and fake cloud.** Unchanged.
- **`/cloud/` caching (revision 2).** Revision 1 set no `Cache-Control` on forwarded answers; revision 2 sends
  `no-store` on every `/cloud/` answer, refusals included, overriding the upstream's. Relied on by `web-build` (the
  browser cache) and the threat model (P5); consequence: no token or channel data in the browser's disk cache, and
  no cached API answers. No plan or code relied on revision 1 yet.

## 11. Effect on existing specs

| Artifact | Section | Statement | Kind | What holds now |
| --- | --- | --- | --- | --- |
| docs/sdd/design/mobile-app-foundation.md | 5.5 Feedback loop | "`dart format --set-exit-if-changed` on tracked Dart files, `flutter analyze`, unit + widget + fake-cloud integration tests" | stale | `just check` also runs the proxy package's tests |
| docs/sdd/design/mobile-app-foundation.md | 5.1 Repository layout | "`pubspec.yaml                 # Dart pub workspace: apps/mobile, packages/supla_fake_cloud`" | stale | The workspace also holds `apps/proxy` |
| docs/sdd/design/mobile-app-foundation.md | 5.1 Repository layout | "`justfile                     # check, ux, live, record-fixtures, setup-hooks`" | stale | The justfile also has `proxy` (and `goldens`, `lint-ci`, `ci`, `setup-patrol` from earlier features); the tree also has `apps/proxy/` |
| docs/adr/0001-monorepo-layout-with-root-justfile.md | Decision | "`apps/` (Flutter apps; `apps/mobile` first)" | stale | `apps/` also holds `apps/proxy`, a pure Dart program (ADR, not annotated) |

## 12. Assumptions

- The hosted cloud does not redirect API requests (a 3xx becomes 502).
- `HttpClient`'s system trust store accepts the cloud's REST certificate on port 443, as desktop Dart already does
  in the live suite.
- `flutter analyze` at the root covers the new workspace member, as it covers `packages/supla_fake_cloud`.
