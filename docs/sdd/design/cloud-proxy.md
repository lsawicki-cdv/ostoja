# Design — cloud-proxy

Status: draft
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
- **G4: no secrets kept.** The proxy keeps no state, stores no token or password, reads no body, and logs nothing per
  request.
- **G5: local only.** It listens on `127.0.0.1` only, and refuses requests whose `Host` or `Origin` is not its own
  (DNS rebinding, other sites in the same browser).
- **G6: tested in the workspace.** `just check` runs its tests, with the fake cloud as upstream; `just live` gets one
  read-only check through it against the real cloud.

Non-goals:

- The web build itself, the mapping of cloud URLs to proxy URLs in the app, browser token storage and the history
  store (package `web-build`).
- A public deployment: TLS, listening beyond loopback, rate limits, abuse protection (later feature).
- Self-hosted clouds or any host outside `*.supla.org` (M8 allows the web origin directly).
- SRPC: no browser transport exists (research K9); the web build polls.
- `/direct/` links, which the cloud already allows from any origin.

## 3. Constraints

- **Hosted cloud.** CORS cannot be changed by Ostoja (research K1). The account's cloud is a `svrN.supla.org` host
  named in the PAT's last segment and in `webapp-auth`'s `target_url`; sign-in starts at `cloud.supla.org`.
- **Browser.** WebCrypto, which `flutter_secure_storage` uses on the web, runs only in a secure context: HTTPS or
  `localhost`/`127.0.0.1` (research K9). Plain HTTP on loopback qualifies.
- **Workspace.** Dart only, one root `pubspec.lock`, entry points in the root `justfile` (ADR-0001); every workflow
  action pinned by SHA (`just lint-ci`).
- **Exposed headers.** The cloud's CORS rule exposes `X-Total-Count`, `X-Count`, `X-Min-Timestamp`,
  `X-Max-Timestamp` and `SUPLA-MQTT-Password` (research, cors-live).
- **Safety rules.** Live checks only read; nothing prints the token, host, e-mail, password, ids or captions.

## 4. Options considered

Decisions taken in the dialogue, each from two or three options:

| Question | Chosen | Not chosen |
| --- | --- | --- |
| Where it runs | Local first, built so a public deployment can follow | Local only; public host now |
| Allowed hosts | `cloud.supla.org` and `*.supla.org`, HTTPS | Plus configured extra hosts; any host |
| Origin | Proxy serves the web files too (one origin, no CORS) | API only with CORS for a configured origin; both |
| Language | Dart workspace package | Rust; Caddy or nginx configuration |
| Listening | `127.0.0.1`, plain HTTP | Loopback plus LAN over HTTPS; any address over HTTP |
| Logging | Nothing per request | One line per request; behind `--verbose` |

How the app names the cloud:

1. **Host in the path (chosen).** `/cloud/<host>/api/...`. The proxy is stateless, reads no body, and checks the
   allow-list on every request from the path alone. The app maps each cloud URL to `<origin>/cloud/<host>` in one
   place. Simplest.
2. **Host in a header.** `X-Ostoja-Cloud: <host>` with the path unchanged. Every request in two clients must set it,
   and a missing header needs a default host.
3. **Proxy rewrites responses.** It replaces `target_url` and the token's cloud with its own address, so the app is
   unchanged; but the proxy must parse JSON and tokens, which puts more code on the trust boundary and depends on
   Supla's formats.

## 5. Chosen design

ADRs: [ADR-0022](../../adr/0022-web-build-through-local-same-origin-proxy.md) (proposed).
Diagrams: [containers](../diagrams/cloud-proxy/containers.puml),
[one forwarded request](../diagrams/cloud-proxy/forward-request.puml).

### 5.1 Command line

`dart run apps/proxy/bin/proxy.dart [--port <p>] [--web-dir <dir>] [--dev-upstream <url>]`:

- `--port`: default 8080; 0 picks a free port.
- `--web-dir`: the directory of built web files (`apps/mobile/build/web` from the `web-build` package). Without it
  only `/cloud/` is served and every other path is 404.
- `--dev-upstream`: for the fake cloud only. It must be `http://127.0.0.1:<port>` or `http://localhost:<port>`;
  anything else stops the proxy at start. When set, every forwarded request goes to that address with the same path
  and query, after the same checks (the host in the path must still be allowed), and no Supla host is contacted.
- It prints `listening: http://127.0.0.1:<port>` and, with `--web-dir`, `serving: <dir>`; nothing else in normal
  use.
- `just proxy` runs it with `--web-dir apps/mobile/build/web`.

### 5.2 Routing (`RouteRequest`)

A pure decision over the method, the path's segments, the query, and the `Host` and `Origin` headers. Its result is
`Forward(target)`, `ServeFile(relativePath)` or `Refuse(status, reason)`. Checks, in order:

1. **Host.** `Host` must be `127.0.0.1:<port>` or `localhost:<port>`, else 403 (DNS rebinding).
2. **Origin.** When `Origin` is present it must be `http://127.0.0.1:<port>` or `http://localhost:<port>`, else 403
   (another site in the same browser).
3. **Path.** A segment that is empty (apart from a trailing one), `.` or `..`, or that decodes to contain `/` or `\`,
   gives 400.
4. **Files.** Any path not under `/cloud/` is a file: GET and HEAD only (else 405); `/` means `index.html`.
5. **Cloud host.** `/cloud/<host>/...`: `<host>` must be `cloud.supla.org` or match
   `^[a-z0-9]([a-z0-9-]*[a-z0-9])?(\.[a-z0-9]([a-z0-9-]*[a-z0-9])?)*\.supla\.org$`, lower case, with no port or
   user info, else 403.
6. **Cloud path.** The rest must start with `api/`, else 404. Methods: GET, HEAD, POST, PUT, PATCH, DELETE; others
   (including OPTIONS) give 405.
7. **Target.** `https://<host>/api/<rest>` with the query unchanged (or the `--dev-upstream` base with the same path
   and query).

The proxy's own refusals answer with a short plain-text body (`proxy: <reason>`) that names no host, token or path.

### 5.3 Forwarding (`ProxyServer`)

- **Request headers.** Only `Authorization`, `Content-Type` and `Accept` are sent upstream. `Host` is the target's;
  `Cookie`, `Origin`, `Referer`, `X-Forwarded-*` and everything else are dropped.
- **Request body.** Streamed up to 1 MiB; a larger body gives 413 and the upstream request is aborted.
- **Upstream.** `dart:io` `HttpClient` with the system trust store and certificate and host-name checks on;
  redirects are not followed; connect timeout 10 s, idle timeout 30 s.
- **Response.** The status passes through, except a 3xx, which becomes 502 (the API does not redirect, and a
  `Location` could point outside the allow-list). Only `Content-Type`, `X-Total-Count`, `X-Count`,
  `X-Min-Timestamp`, `X-Max-Timestamp` and `SUPLA-MQTT-Password` are passed; `Set-Cookie`, `Access-Control-*` and
  the rest are dropped. The body is streamed, decompressed by `HttpClient`.
- **Failures.** Upstream unreachable or TLS failure: 502. Timeout: 504. The client closing early aborts the upstream
  request.
- **Logging.** Nothing per request. An unexpected error is logged as its type only, with no URL, header or body.

### 5.4 Files (`StaticFiles`)

- Served from `--web-dir` only: the resolved real path (symbolic links resolved) must lie inside the directory's
  real path, else 404.
- `Content-Type` from the extension (`html`, `js`, `mjs`, `wasm`, `json`, `css`, `png`, `jpg`, `svg`, `ico`,
  `ttf`, `otf`, `woff2`, `txt`; others `application/octet-stream`).
- Every response from the proxy, files and API alike, carries `X-Content-Type-Options: nosniff`,
  `Referrer-Policy: no-referrer` and `X-Frame-Options: DENY`. `index.html` gets `Cache-Control: no-cache`.
- A Content-Security-Policy is left to `web-build`, which knows what the Flutter build loads.

## 6. Architecture

Approach B (clean architecture, as ADR-0005 applies it to the app), in a new package `apps/proxy` added to the root
workspace:

| Element | Layer | Directory |
| --- | --- | --- |
| `CloudHostRule` (allow-list), `ProxyRoute` (`Forward`, `ServeFile`, `Refuse`) | domain | `apps/proxy/lib/domain/` |
| `RouteRequest` | use case | `apps/proxy/lib/use_cases/` |
| `ProxyServer` (`HttpServer` on loopback, `HttpClient`), `StaticFiles`, header filters | adapter | `apps/proxy/lib/entry/adapters/` |
| Argument parsing and start | config | `apps/proxy/bin/proxy.dart` |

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
- **Outbound.** HTTPS to `*.supla.org` only, verified against the system trust store; no redirect followed, so the
  allow-list holds for every connection.
- **Files.** Only files under `--web-dir`; traversal and symbolic links outside it are refused.
- **PSP.** §3 is not filled in yet; the data above is the account's token, credentials and home-automation data,
  which the app already handles. PSP §2's security context gains a local service on the user's machine; a public
  deployment would change it again and gets its own design.

## 8. Testing approach

| Level | What | Where | Run by |
| --- | --- | --- | --- |
| Unit | `CloudHostRule`: allowed and refused hosts (upper case, port, user info, `supla.org.evil`, `xsupla.org`, labels with `-` at the ends, IP addresses) | `apps/proxy/test/unit/` | `just check` |
| Unit | `RouteRequest`: each refusal of §5.2 with its status, `/` to `index.html`, target built with the query unchanged, dev upstream mapping | `apps/proxy/test/unit/` | `just check` |
| Unit | No `dart:io` in `domain/` or `use_cases/` | `apps/proxy/test/unit/` | `just check` |
| Integration | Proxy in front of the fake cloud (`--dev-upstream` in the library form): GET channels with a token, `PATCH` an action, `webapp-auth` and PAT create; status, body and allowed headers pass; disallowed headers (cookie, origin) never reach the fake; `Set-Cookie` never reaches the client; 413 for a large body; 502 for a 3xx and for a closed upstream; 504 on a delayed upstream | `apps/proxy/test/integration/` | `just check` |
| Integration | Files: `index.html`, content types, `..` and encoded slashes refused, a symbolic link out of the directory refused, headers of §5.4 | `apps/proxy/test/integration/` | `just check` |
| Integration | Nothing written to stdout or stderr per request | `apps/proxy/test/integration/` | `just check` |
| Live | Through the proxy, `GET /api/3/token-info` on the account's cloud returns 200 with the token's scopes; read-only, prints nothing but pass or fail | `apps/proxy/test/live/` (tag `live`) | `just live` |

Tests open real sockets, so they use `package:test`'s `test()`. CI: `just ci` converts the proxy's JSON results to
JUnit and `ci.yml` uploads them with the others.

## 9. Open questions

None. The CSP and how the app builds proxy URLs belong to `web-build`.

## 10. Behaviour changes and consequences

- **`just check`.** It ran the app's and the fake cloud's tests; now it also formats, analyses and tests
  `apps/proxy`. Relied on by every commit and by CI (`just ci`); consequence: a slightly longer run, and the root
  `pubspec.lock` changes once for the new workspace member.
- **`just live`.** It ran `apps/mobile/test/live`; now it also runs the proxy's live test, one more read-only
  `GET /api/3/token-info` on the account's cloud. Relied on by the engineer before merging; consequence: none on the
  account.
- **CI.** `ci.yml` uploads a third JUnit file; consequence: the test report shows the proxy's tests.
- **Mobile app.** Unchanged.

## 11. Effect on existing specs

| Artifact | Section | Statement | Kind | What holds now |
| --- | --- | --- | --- | --- |
| docs/sdd/design/mobile-app-foundation.md | 5.5 Feedback loop | "`just check` … unit + widget + fake-cloud integration tests" | stale | `just check` also runs the proxy package's format, analysis and tests |

## 12. Assumptions

- The hosted cloud does not redirect API requests (a 3xx becomes 502).
- `HttpClient`'s system trust store accepts the cloud's REST certificate on port 443, as the app's REST client
  already does on Android and desktop Dart.
- `flutter analyze` at the root covers the new workspace member, as it covers `packages/supla_fake_cloud`.
