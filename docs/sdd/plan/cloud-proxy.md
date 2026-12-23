# Plan — cloud-proxy

Status: approved
Approved-by: Łukasz Sawicki · 2026-12-13
Reads: docs/sdd/design/cloud-proxy.md, docs/sdd/threats/cloud-proxy.md,
docs/adr/0022-web-build-through-local-same-origin-proxy.md, docs/sdd/pipeline-review.md

## Summary

The plan builds `apps/proxy` in eight tasks, each with its own failing test first. It is a Dart workspace package,
with no dependencies beyond the SDK, that runs on `127.0.0.1` only. It serves the web build's files and forwards
`/cloud/<host>/api/...` to `https://<host>/api/...` for `cloud.supla.org` and `*.supla.org` hosts only. It keeps no
state, logs nothing per request, and puts `Cache-Control: no-store` on every `/cloud/` answer. The design has
ADR-0022 (accepted). The threat model accepts P7–P11; P1–P6 are covered by tests named below.

**Local checks** (`docs/sdd/pipeline-review.md` §2):

- Every task runs `just check` before its commit: format, `flutter analyze`, `just lint-ci`, the app's tests, the
  fake cloud's tests, and from T1 on the proxy's tests.
- T7 runs `(source ~/.config/ostoja.env; just live)`; it only reads.
- gitleaks runs on every commit.

**Order:**

1. The package, the allow-list and the checks wiring (T1).
2. Routing as pure logic (T2).
3. The server: forwarding against a stub upstream (T3), whole flows against the fake cloud (T4), files (T5).
4. The command line and `just proxy` (T6).
5. The live check (T7) and the docs (T8).

**Conventions:**

- Tests open real sockets, so they use `package:test`'s `test()`; timeouts are injected short, so no test waits on
  a real 10 s or 30 s timeout.
- No test or output prints a token, the account's host, e-mail, password, id or caption.
- Commits follow CLAUDE.md: the subject starts with `NO_TICKET`, at most 72 characters, and `git commit` runs in its
  own shell call.

## Tasks

- [x] **T1: Package, `CloudHostRule` and checks wiring**
  - Traces: design §6 Architecture; §5.2 Routing (step 5); G2; §8 (unit rows for `CloudHostRule` and the `dart:io`
    rule); §10 (`just check`, CI); threats P3
  - Files:
    - `pubspec.yaml` (root workspace: add `apps/proxy`), `pubspec.lock`;
    - `apps/proxy/pubspec.yaml` (name `ostoja_proxy`, `resolution: workspace`, no dependencies; dev dependencies
      `lints`, `test`, `supla_fake_cloud`), `apps/proxy/dart_test.yaml` (tag `live` skipped, as in
      `apps/mobile/dart_test.yaml`);
    - `apps/proxy/lib/domain/cloud_host_rule.dart`;
    - `apps/proxy/test/unit/cloud_host_rule_test.dart`, `apps/proxy/test/unit/architecture_test.dart`;
    - `justfile` (`check`: run `dart test` in `apps/proxy`; `ci`: add `apps/proxy` to the JUnit loop);
    - `.github/workflows/ci.yml` (upload `apps/proxy/build/test-results/junit.xml`).
  - Test first:
    - **Allowed:** `cloud.supla.org`, `svr1.supla.org`, `a-b.c.supla.org`.
    - **Refused:** `supla.org`, `Svr1.supla.org` (upper case), `svr1.supla.org:443`, `user@svr1.supla.org`,
      `supla.org.evil.com`, `xsupla.org`, `-a.supla.org`, `a-.supla.org`, `a..supla.org`, `127.0.0.1`, `[::1]`,
      the empty string.
    - **Architecture:** no file under `apps/proxy/lib/domain/` or `lib/use_cases/` imports `dart:io` or
      `entry/`; `domain/` does not import `use_cases/`. A directory that does not exist yet (`use_cases/` in T1)
      counts as passing.
  - Steps:
    1. Create the package and add it to the workspace; run `flutter pub get` at the root.
    2. Write the tests, then `CloudHostRule.allows(String host)` with the design's regular expression.
    3. Wire `just check`, `just ci` and `ci.yml`.
  - Done when: the tests pass, `just check` runs them, and `just lint-ci` passes.

- [x] **T2: `RouteRequest` and `ProxyRoute`**
  - Traces: design §5.2 Routing; G1, G2, G5; §8 (unit row for `RouteRequest`); threats P1, P2, P3, P6
  - Files: `apps/proxy/lib/domain/proxy_route.dart` (`Forward`, `ServeFile`, `Refuse`),
    `apps/proxy/lib/use_cases/route_request.dart`, `apps/proxy/test/unit/route_request_test.dart`.
  - Test first (one case per check, in the design's order):
    - **Host:** `127.0.0.1:<port>` and `localhost:<port>` pass; another port, another name or no `Host` give 403.
    - **Origin:** absent passes; `http://127.0.0.1:<port>` and `http://localhost:<port>` pass;
      `https://evil.example`, `null` and another port give 403.
    - **Path:** an empty middle segment, `.`, `..`, `%2e%2e`, `%2F` inside a segment, `%5C`, and a bad encoding
      (`%zz`) give 400; a trailing `/` is allowed.
    - **Files:** `/` gives `ServeFile('index.html')`; `/main.dart.js` gives `ServeFile('main.dart.js')`; POST to a
      file path gives 405; HEAD is allowed.
    - **Cloud host:** `/cloud/evil.com/api/3/channels` and `/cloud/SVR1.supla.org/...` give 403.
    - **Cloud path:** `/cloud/svr1.supla.org/index.html` gives 404; HEAD and OPTIONS give 405; GET, POST, PUT,
      PATCH and DELETE are forwarded.
    - **Target:** `/cloud/svr1.supla.org/api/3/channels?include=location,state` forwards to
      `https://svr1.supla.org/api/3/channels?include=location,state`, built from the raw path and raw query (an
      encoded `%20` stays `%20`).
    - **Dev upstream:** with `http://127.0.0.1:9000` as dev upstream the same request forwards to
      `http://127.0.0.1:9000/api/3/channels?include=location,state`, and a refused host is still refused.
    - **Refusal text** names no host or path (`proxy: <reason>`).
  - Steps: write the tests, then `ProxyRoute` and `RouteRequest.call(method, path, query, host, origin)` over
    `CloudHostRule`, with the port and optional dev upstream given at construction.
  - Done when: the tests pass, and the T1 architecture test still passes.

- [x] **T3: `ProxyServer` forwarding against a stub upstream**
  - Traces: design §5.3 Forwarding; §5.4 Files (the three headers on every response only); G3, G4, G5; §8 (stub
    upstream row, bind and no-output row); threats P1, P2, P4, P5, P6
  - Files: `apps/proxy/lib/entry/adapters/proxy_server.dart`, `apps/proxy/lib/entry/adapters/headers.dart`
    (request and response filters), `apps/proxy/test/integration/proxy_server_test.dart` (with a stub upstream:
    a small `HttpServer` on loopback that records each request and answers as the test says).
  - Test first, each through a running `ProxyServer` with the stub as dev upstream:
    - **Request headers:** of the headers the browser sent, the stub sees only `Authorization`, `Content-Type` and
      `Accept`, besides those `HttpClient` must set itself (`Host`, `Content-Length`, and `Accept-Encoding`, which
      §5.3's decompression needs); `User-Agent` is absent (`HttpClient.userAgent = null`); a `Cookie`, `Origin`
      (the proxy's own), `Referer` and `X-Forwarded-For` sent to the proxy never arrive.
    - **Body:** a 10-byte PATCH body arrives byte for byte with `Content-Length: 10` and no chunked encoding; a body
      over 1 MiB gives 413 and the stub records no request.
    - **Response:** status and body pass; `Content-Type`, `X-Total-Count`, `X-Count`, `X-Min-Timestamp`,
      `X-Max-Timestamp`, `SUPLA-MQTT-Password` pass; `Set-Cookie`, `Access-Control-Allow-Origin` and `Server` do
      not; `Cache-Control: no-store` on every `/cloud/` answer, also when the stub sends `Cache-Control: max-age=60`,
      and on a refusal (403).
    - **Failures:** a 302 with `Location` gives 502; a stub that is closed gives 502; a stub that waits longer than
      an injected 100 ms response timeout gives 504.
    - **Every response** carries `X-Content-Type-Options: nosniff`, `Referrer-Policy: no-referrer` and
      `X-Frame-Options: DENY`.
    - **Host and Origin through the server:** a request with `Host: evil.example:<port>` or a foreign `Origin` gets
      403 and the stub records nothing.
    - **Client goes away:** when the client closes its connection while the stub is still answering, the stub sees
      its connection closed.
    - **Traversal through the server:** `dart:io` gives the server `HttpRequest.uri`, already parsed by
      `Uri.parse`, which decodes `%2e` and removes dot segments (checked: `/%2e%2e/secret` becomes `/secret`). The
      server passes `req.uri.path` and `req.uri.query` to `RouteRequest`, so design §5.2's "raw path" is that
      normalised path in practice; the implementer logs this as a departure in review.md. A raw-socket request for
      `/cloud/svr1.supla.org/%2e%2e/%2e%2e/etc` never reaches the stub (it becomes the file path `/etc`, 404
      without a web dir), and `/cloud/svr1.supla.org/api/3/a%2Fb` gives 400.
    - **Bind:** the server's address is `127.0.0.1`.
    - **No output:** a run of the above inside `runZoned` with a `print` override and `IOOverrides` capturing
      `stdout` and `stderr` writes nothing per request.
  - Steps:
    1. Write the stub and the tests.
    2. `ProxyServer.start({port, webDir, devUpstream, connectTimeout = 10 s, responseTimeout = 30 s})`: bind
       `InternetAddress.loopbackIPv4`, route with `RouteRequest`, read the body up to 1 MiB, send with
       `HttpClient` (`followRedirects = false`, `connectionTimeout`), time the headers with `responseTimeout`,
       stream the response, abort upstream when the client goes away.
    3. `ServeFile` answers 404 in this task (files come in T5).
  - Done when: the tests pass, and `cd apps/proxy && dart test` takes under 10 s.

- [x] **T4: Whole flows through the proxy to the fake cloud**
  - Traces: design §8 (fake cloud row); G3, G6
  - Files: `apps/proxy/test/integration/fake_cloud_flow_test.dart`.
  - Coverage task: the tests run over T3's code and are not expected to fail first; a failing one is fixed in this
    task. Tests, with `FakeSuplaCloud.start(token:, email:, password:)` as dev upstream and the paths under
    `/cloud/svr1.supla.org/`:
    - `GET api/3/channels?include=location,state` with the token gives 200 and the fake's channel list.
    - `PATCH api/3/channels/<id>` of a switch found by function with `{"action":"TURN_ON"}` gives 202, and
      `/_control/actions` (asked of the fake directly) lists it.
    - `POST api/webapp-auth` with the fake's e-mail and password gives 200 with `access_token`; with that token,
      `POST api/3/oauth-personal-tokens` gives the new PAT, and `GET api/3/token-info` with the PAT gives 200.
    - A wrong token gives the fake's 401 through the proxy, unchanged.
    - The fake sends none of the paging headers, so their passing is shown by T3's stub, not here.
  - Steps: write the tests; fix `ProxyServer` only if a test shows a gap in T3.
  - Done when: the tests pass. The fake cloud is unchanged.

- [x] **T5: `StaticFiles`**
  - Traces: design §5.4 Files; G1; §8 (files row); threats P6
  - Files: `apps/proxy/lib/entry/adapters/static_files.dart`, `apps/proxy/lib/entry/adapters/proxy_server.dart`
    (serve `ServeFile`), `apps/proxy/test/integration/static_files_test.dart` (a temporary web directory).
  - Test first:
    - `/` serves `index.html` with `text/html` and `Cache-Control: no-cache`; `main.dart.js` is
      `text/javascript`; `x.wasm` is `application/wasm`; an unknown extension is `application/octet-stream`.
    - HEAD gives the headers and no body.
    - A missing file gives 404; without `--web-dir` every file path gives 404.
    - A symbolic link inside the directory pointing outside it gives 404; a raw-socket request for
      `/%2e%2e/secret`, with `secret` placed next to the web directory, never serves that file (404; see T3 on
      path parsing).
    - The three security headers of §5.4 are on file answers.
  - Steps: write the tests, then `StaticFiles` with the real-path check and the extension table.
  - Done when: the tests pass.

- [x] **T6: `ProxyConfig`, `bin/proxy.dart` and `just proxy`**
  - Traces: design §5.1 Command line; §6 (config, entry point); §8 (`ProxyConfig` row); §10 (`just proxy`);
    threats P3, P9
  - Files: `apps/proxy/lib/entry/config/proxy_config.dart`, `apps/proxy/bin/proxy.dart`, `justfile` (`proxy`
    recipe), `apps/proxy/test/unit/proxy_config_test.dart`, `apps/proxy/test/integration/proxy_cli_test.dart`.
  - Test first:
    - **Parsing:** defaults (port 8080, no web dir, no dev upstream); `--port 0`; `--port abc` and `--port 70000`
      refused; `--web-dir <dir>`; `--dev-upstream http://127.0.0.1:9000` and `http://localhost:9000` accepted;
      `https://127.0.0.1:9000`, `http://10.0.0.2:9000`, `http://svr1.supla.org`, `http://127.0.0.1:9000/x` and a
      value without a port refused; an unknown flag refused.
    - **Command line** (a child process with `--port 0`): prints `listening: http://127.0.0.1:<port>` and, with the
      flags, `serving: <dir>` and `dev-upstream: <url>`, and answers `/` from the web dir; a refused flag exits
      non-zero with a message; a port already in use exits non-zero (P9); a `--web-dir` that does not exist exits
      non-zero with `web dir not found: <dir>; build the web app first` (design §5.1 does not say; refusing at start
      shows the mistake at once, while serving 404s would look like a broken app).
  - Steps: write the tests, then `ProxyConfig.parse(List<String>)` and a thin `bin/proxy.dart`; add
    `just proxy` running it with `--web-dir apps/mobile/build/web`.
  - Done when: the tests pass; `just proxy` prints the not-found message while `apps/mobile/build/web` does not
    exist (it comes with `web-build`), and with a directory in place starts and prints its line.

- [x] **T7: Live check through the proxy**
  - Traces: design §8 (live row); §10 (`just live`); G6
  - Files: `apps/proxy/test/live/proxy_live_test.dart` (tag `live`), `justfile` (`live` is a shebang recipe that
    already did `cd apps/mobile`, so it then runs `(cd ../../apps/proxy && dart test test/live --run-skipped)`).
  - Test first: with `OSTOJA_LIVE_TOKEN` set, a `ProxyServer` on a free port, and the account's host decoded from the
    token's last segment inside the test, `GET /cloud/<host>/api/3/token-info` with the token gives 200 and a body
    whose `scope` lists the ten required scopes. It fails if the token is missing. It prints nothing but the test
    result: no token, host or body.
  - Steps:
    1. Write the test.
    2. Run `(source ~/.config/ostoja.env; just live)`.
  - Done when: `just live` passes (the app's live tests as before, and this one). The result goes in review.md.

  > Superseded by management-token design §11 · 2026-12-23: the test checks the fourteen scopes of ADR-0024.

- [x] **T8: Docs**
  - Traces: design §10 (`just proxy`, CLAUDE.md, `docs/development-setup.md`); §1 Problem (the roadmap's M7b open
    point on CORS)
  - Files: `CLAUDE.md`, `docs/development-setup.md`, `docs/roadmap.md`.
  - Test first: none, because these are docs.
  - Steps:
    1. **CLAUDE.md:** the workspace sentence names `apps/proxy`; Commands gain `just proxy`, and `just check` and
       `just live` mention the proxy's tests; a short paragraph on `apps/proxy` (what it forwards, allow-list,
       `127.0.0.1`, no logging, `no-store`, `--dev-upstream`, ADR-0022).
    2. **development-setup.md:** how to run the proxy and open the web build (built by `web-build`).
    3. **Roadmap:** in the M7b row, the CORS open point names the proxy (`cloud-proxy`, ADR-0022) as chosen.
  - Done when: `just check` is green, and the docs name no host, token, e-mail, id or caption.

Feature review: PASS — 7b6903c
Consistency review: PASS — a877786
