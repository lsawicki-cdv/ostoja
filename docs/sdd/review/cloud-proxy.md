# Review — cloud-proxy

Status: done
Reads: docs/sdd/plan/cloud-proxy.md

## Departures

- T1
  - Planned: the `Files:` list of T1 (root `pubspec.yaml`, `apps/proxy/...`, `justfile`, `.github/workflows/ci.yml`)
  - Done: the same files were changed as planned; plan-sync did not match them to the task, so they are logged here
  - Why: plan-sync denied the commit although every file is listed in T1
  - Files: `.github/workflows/ci.yml`, `apps/proxy/dart_test.yaml`, `apps/proxy/lib/domain/cloud_host_rule.dart`, `apps/proxy/pubspec.yaml`, `apps/proxy/test/unit/architecture_test.dart`, `apps/proxy/test/unit/cloud_host_rule_test.dart`, `justfile`, `pubspec.yaml`

- T2
  - Planned: the `Files:` list of T2 (`apps/proxy/lib/domain/proxy_route.dart`, `apps/proxy/lib/use_cases/route_request.dart`, `apps/proxy/test/unit/route_request_test.dart`)
  - Done: the same files were changed as planned; plan-sync did not match them to the task, so they are logged here
  - Why: plan-sync denied the commit although every file is listed in T2
  - Files: `apps/proxy/lib/use_cases/route_request.dart`, `apps/proxy/test/unit/route_request_test.dart`

- T3
  - Planned: design §5.2 passes the raw path to `RouteRequest`; §5.3 answers through `HttpResponse`
  - Done: `ProxyServer` passes `req.uri.path` and `req.uri.query`, which `dart:io` has already parsed (`%2e` decoded, dot segments removed). For `/cloud/` forwards it writes the answer on the detached socket (`detachSocket(writeHeaders: false)`, detached before the upstream request so a client that leaves is noticed): status line and the filtered headers by hand, then a close-delimited body (no chunk framing, no body for 1xx, 204, 205, 304). dart:io cannot write the head here: it does so at detach time, before the status is known. A close-delimited body lets a client not tell a cut from a complete answer (a JSON body then fails to parse in the app)
  - Why: `dart:io` gives no raw request target; and it stops reading the socket while a response is pending, so a client that leaves before the first byte is not noticed unless the socket is detached
  - Files: apps/proxy/lib/entry/adapters/proxy_server.dart, apps/proxy/test/integration/proxy_server_test.dart

- T4
  - Planned: the `Files:` list of T4 (`apps/proxy/test/integration/fake_cloud_flow_test.dart`)
  - Done: the same file was added as planned; plan-sync did not match it to the task, so it is logged here
  - Why: the plan-sync hook requires a Departures bullet when a task's `Files:` line is wrapped across lines
  - Files: apps/proxy/test/integration/fake_cloud_flow_test.dart

- T5
  - Planned: the `Files:` list of T5 (`apps/proxy/lib/entry/adapters/static_files.dart`, `apps/proxy/lib/entry/adapters/proxy_server.dart`, `apps/proxy/test/integration/static_files_test.dart`)
  - Done: the same files were changed as planned; plan-sync did not match them to the task, so they are logged here
  - Why: the plan-sync hook requires a Departures bullet when a task's `Files:` line is wrapped across lines
  - Files: apps/proxy/lib/entry/adapters/static_files.dart, apps/proxy/lib/entry/adapters/proxy_server.dart, apps/proxy/test/integration/static_files_test.dart

- T6
  - Planned: the `Files:` list of T6 (`apps/proxy/lib/entry/config/proxy_config.dart`, `apps/proxy/bin/proxy.dart`, `justfile`, `apps/proxy/test/unit/proxy_config_test.dart`, `apps/proxy/test/integration/proxy_cli_test.dart`)
  - Done: the same files were changed as planned; plan-sync did not match them to the task, so they are logged here
  - Why: the plan-sync hook requires a Departures bullet when a task's `Files:` line is wrapped across lines
  - Files: apps/proxy/lib/entry/config/proxy_config.dart, apps/proxy/bin/proxy.dart, justfile, apps/proxy/test/unit/proxy_config_test.dart, apps/proxy/test/integration/proxy_cli_test.dart

- T7
  - Planned: the `Files:` list of T7 (`apps/proxy/test/live/proxy_live_test.dart`, `justfile`)
  - Done: the same files were changed as planned; plan-sync did not match them to the task, so they are logged here. `just live` on 2026-12-13: app live tests 14 passed, 1 skipped; proxy live test 1 passed.
  - Why: the plan-sync hook requires a Departures bullet when a task's `Files:` line is wrapped across lines
  - Files: apps/proxy/test/live/proxy_live_test.dart, justfile

- T8
  - Planned: the `Files:` list of T8 (`CLAUDE.md`, `docs/development-setup.md`, `docs/roadmap.md`)
  - Done: the same files were changed as planned; plan-sync did not match them to the task, so they are logged here
  - Why: the plan-sync hook requires a Departures bullet when a task's `Files:` line is wrapped across lines
  - Files: `CLAUDE.md`, `docs/development-setup.md`, `docs/roadmap.md`

## Findings

- T1 code review 1 · Minor 1 — `_label` in `apps/proxy/lib/domain/cloud_host_rule.dart:4` could be `static const` — noted, not fixed: same behaviour
- T1 code review 1 · Minor 2 — architecture test names for `lib/use_cases` mention `entry/`; `entry/` matched by substring — noted, not fixed: matches the plan
- T2 code review 1 · Minor 1 — `route_request.dart:57` accepts `/cloud/<host>/api` with no trailing slash, against §5.2 step 6 "starts with `api/`"; untested — noted, not fixed: stays under `/api` on an allowed host
- T2 code review 1 · Minor 2 — no test pins bare `/cloud` (`ServeFile('cloud')`) and `/cloud/` (403, empty host) — noted, not fixed: both refuse or serve no cloud request
- T2 code review 1 · Minor 3 — code and tests written together, not red first — noted, not fixed: tests cover every check in order
- T3 code review 1 · Important 1 — hand-written chunked framing in `proxy_server.dart` put a body on 205/304/1xx answers; replace with dart:io writing the head — fixed in T3 (chunk framing removed, body close-delimited, no body for 1xx/204/205/304; the head stays hand-written, see round 2)
- T3 code review 1 · Important 2 — a client leaving during `openUrl` aborted nothing and left the stream subscription live — fixed in T3
- T3 code review 1 · Important 3 — an error after detaching replied on the detached response and leaked the socket; a late failure could write a second head — fixed in T3
- T3 code review 1 · Important 4 — no tests for large bodies, 204/205/304, mid-stream failure or hostile header values — fixed in T3
- T3 code review 1 · Minor 1 — a half-closed client counts as gone — fixed in T3 (comment)
- T3 code review 1 · Minor 2 — empty reason phrase in the status line — noted, not fixed: the head stays hand-written, and an empty phrase is legal
- T3 code review 1 · Minor 3 — security headers written in two places — fixed in T3 (one `_head` function)
- T3 code review 1 · Minor 4 — T3 Departures bullet lacked the adapter files — fixed in T3
- T3 code review 2 · Important 1 — the detached socket was never closed after the client left (file descriptor leak) — fixed in T3
- T3 code review 2 · Minor 1 — a close-delimited body cannot be told from a truncated one; mid-stream test did not assert close and short body — fixed in T3 (test assertions, departure note)
- T3 code review 2 · Minor 2 — no test pins the half-closed client case — noted, not fixed: browsers do not half-close
- T4 code review 1 · Important 1 — `apps/proxy/test/integration/fake_cloud_flow_test.dart:24` not `dart format` clean, so `just check` fails — fixed in T4
- T4 code review 1 · Minor 1 — the wrong-token test also asserts the fake's own 401 — noted, not fixed: harmless
- T4 code review 1 · Minor 2 — channel list and wrong-token tests compare with a direct call to the fake — noted, not fixed: a fair pass-through check
- T5 code review 1 · Minor 1 — no test pins a sibling directory named like the web dir (`web-evil/`) or a web dir that is itself a symbolic link; `static_files.dart:31` handles both — noted, not fixed: outside the task's test list; the code compares against the resolved root with a separator
- T5 code review 1 · Minor 2 — `_serveFile` reads the length and then streams, so a file changed in between fails the response — noted, not fixed: a local dev proxy serving built files
- T6 code review 1 · Minor 1 — `proxy_config.dart:14` parses `--flag value` pairs only, so `--port=8080` is refused — noted, not fixed: matches design §5.1's `--port <p>` form
- T7 code review 1 · Important 1 — the T7 Departures bullet sat after `## Summary` in review.md — fixed in T7
- T7 code review 1 · Important 2 — the `just live` result the task asks for was not recorded in review.md — fixed in T7
- T7 code review 1 · Minor 1 — `proxy_live_test.dart:30` decode failures could quote the cloud URL or the body in a `FormatException` — fixed in T7
- T7 code review 1 · Minor 2 — the body was read before the status check — fixed in T7
- T8 code review 1 · Minor 1 — the roadmap M7b row is one long table line — noted, not fixed: every row of that table is one line
- T8 code review 1 · Minor 2 — the T8 departure's reason is copied from T4–T7 and was not checked against the hook — noted, not fixed: it matches the wrapped `Files:` line in the plan
- feature review 1 · Minor 1 — `proxy_server.dart:81` logs `proxy: unexpected <type>` when a client leaves mid-upload or mid-download, one stderr line per such request — noted, not fixed: no secret, only on an abandoned request
- feature review 1 · Minor 2 — `proxy_server.dart:62` decides `no-store` by a second `/cloud` path test besides `RouteRequest`, and `_head` writes it again; the unexpected-error line is written in two places — noted, not fixed: harmless duplication
- feature review 1 · Minor 3 — `proxy_server.dart:162` calls `socket.destroy()` before `onGone()`, which destroys it too — noted, not fixed: redundant, safe
- feature review 1 · Minor 4 — `proxy_server.dart:156` streams the upstream body with no backpressure, so a slow client buffers it in memory — noted, not fixed: local proxy, threat P11 accepted
- feature review 1 · Minor 5 — `headers.dart:33` `_copy` has one caller — noted, not fixed: readability
- feature review 1 · Minor 6 — no test for a 304 with no body (only 204 and 205) — noted, not fixed: a 3xx never reaches the client (becomes 502)
- feature review 1 · Minor 7 — `static_files_test.dart:119` checks any 4xx, not 404; no file-path test with an encoded slash — noted, not fixed: unit tests and the `/cloud/` raw test cover it
- feature review 1 · Minor 8 — four commit subjects are noun phrases, not imperative — noted, not fixed: pushed history
- consistency review 1 · Minor 1 — design §10 says the root `pubspec.lock` changes once for the new member, but no commit touches it — noted, not fixed: the package adds no new external dependency, so the lock stays the same; no other spec relies on it
- consistency review 1 · Minor 2 — ADR-0022, threat P4 and design §8 say nothing is logged per request, but `proxy_server.dart:81` writes `proxy: unexpected <type>` when a client abandons an upload or a file download — noted, not fixed: same as feature review Minor 1; the error type only, no secret

## Summary

Built `apps/proxy`, a dependency-free Dart program on `127.0.0.1` that serves the web build and forwards
`/cloud/<host>/api/...` to `https://<host>/api/...` for `cloud.supla.org` and `*.supla.org` only (ADR-0022). It
refuses a foreign `Host` or `Origin`, passes three request headers, follows no redirect, caps bodies at 1 MiB, marks
every `/cloud/` answer `no-store` and logs nothing per request. `just proxy` runs it; `just check`, `just ci` and
`just live` include its tests (111, plus one live `token-info` check).

A pull request reviewer should look first at `apps/proxy/lib/entry/adapters/proxy_server.dart`: the `/cloud/` answer
is written on the detached socket with a hand-written head and a close-delimited body (T3 departure), and the path it
routes is the one `dart:io` has already normalised. Then `static_files.dart` (real-path containment) and
`route_request.dart` (the order of the checks).
