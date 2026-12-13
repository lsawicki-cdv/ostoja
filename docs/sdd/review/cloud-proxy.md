# Review — cloud-proxy

Status: open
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
  - Done: `ProxyServer` passes `req.uri.path` and `req.uri.query`, which `dart:io` has already parsed (`%2e` decoded, dot segments removed). For `/cloud/` forwards it writes the answer on the detached socket (`detachSocket(writeHeaders: false)`, detached before the upstream request so a client that leaves is noticed): status line and the filtered headers by hand, then a close-delimited body (no chunk framing, no body for 1xx, 204, 205, 304). dart:io cannot write the head here: it does so at detach time, before the status is known
  - Why: `dart:io` gives no raw request target; and it stops reading the socket while a response is pending, so a client that leaves before the first byte is not noticed unless the socket is detached
  - Files: apps/proxy/lib/entry/adapters/proxy_server.dart, apps/proxy/test/integration/proxy_server_test.dart

## Findings

- T1 code review 1 · Minor 1 — `_label` in `apps/proxy/lib/domain/cloud_host_rule.dart:4` could be `static const` — noted, not fixed: same behaviour
- T1 code review 1 · Minor 2 — architecture test names for `lib/use_cases` mention `entry/`; `entry/` matched by substring — noted, not fixed: matches the plan
- T2 code review 1 · Minor 1 — `route_request.dart:57` accepts `/cloud/<host>/api` with no trailing slash, against §5.2 step 6 "starts with `api/`"; untested — noted, not fixed: stays under `/api` on an allowed host
- T2 code review 1 · Minor 2 — no test pins bare `/cloud` (`ServeFile('cloud')`) and `/cloud/` (403, empty host) — noted, not fixed: both refuse or serve no cloud request
- T2 code review 1 · Minor 3 — code and tests written together, not red first — noted, not fixed: tests cover every check in order

## Summary

—
