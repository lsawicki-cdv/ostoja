# Review — web-build

Status: open
Reads: docs/sdd/plan/web-build.md

## Departures

- T1: `MemoryHistoryStore` and `NoLiveIdentityStore`
  - Planned: none
  - Done: the four files in the task, as written; the plan's wrapped `Files:` line made the hook miss three of them.
  - Why: the hook reads a wrapped `Files:` line as listing only some of the files; nothing differs from the task.
  - Files: apps/mobile/lib/entry/adapters/web/no_live_identity_store.dart, apps/mobile/test/unit/entry/memory_history_store_test.dart, apps/mobile/test/unit/entry/no_live_identity_store_test.dart

- T2: `ProxyRoutingClient` and the `ostoja_proxy` dependency
  - Planned: none
  - Done: the files in the task, as written; the plan's wrapped `Files:` line made the hook miss two of them.
  - Why: the hook reads a wrapped `Files:` line as listing only some of the files; nothing differs from the task.
  - Files: apps/mobile/lib/entry/adapters/web/proxy_routing_client.dart, apps/mobile/test/unit/entry/proxy_routing_client_test.dart

- T3: `SessionAccessTokenStore` over `KeyValueStorage`
  - Planned: none
  - Done: the files in the task, as written; the plan's wrapped `Files:` line made the hook miss two of them.
  - Why: the hook reads a wrapped `Files:` line as listing only some of the files; nothing differs from the task.
  - Files: apps/mobile/lib/entry/adapters/web/session_access_token_store.dart, apps/mobile/test/unit/entry/session_access_token_store_test.dart

- T4: `OstojaApp` switches: optional live factories, `allowOtherServer`, `restClientFactoryWith`
  - Planned: none
  - Done: the files in the task, as written; the plan's wrapped `Files:` line made the hook miss two of them.
  - Why: the hook reads a wrapped `Files:` line as listing only some of the files; nothing differs from the task.
  - Files: apps/mobile/test/widget/app_test.dart, apps/mobile/test/widget/sign_in_screen_test.dart, apps/mobile/test/unit/use_cases/fake_live.dart (fix: `loads` counter on `FakeLiveIdentityStore`, so the widget test can see that no LiveController loads an identity)

## Findings

- T1 code review 1 · Minor 1 — `MemoryHistoryStore.read` returns the stored list itself, so a caller could mutate the store (`FileHistoryStore` returns a fresh list), apps/mobile/lib/entry/adapters/web/memory_history_store.dart:17 — noted, not fixed: no caller mutates the list
- T2 code review 1 · Minor 1 — the routed request does not copy `contentLength` (harmless in the browser, which buffers the body), apps/mobile/lib/entry/adapters/web/proxy_routing_client.dart:26 — noted, not fixed: no effect on the web
- T2 code review 1 · Minor 2 — `send` is not `async`, so a direct `send()` with a refused URL throws synchronously; the `get`/`post`/`patch` helpers turn it into a failed Future, proxy_routing_client.dart:15 — noted, not fixed: adapters call through the helpers
- T2 code review 1 · Minor 3 — no test of a streamed request body; streaming is covered only through a finalised PATCH `Request` — noted, not fixed: the adapters send only `Request`s
- T3 code review 1 · Minor 1 — no Dart coding standard exists in the plugin references; style checked only by `dart format` and `flutter analyze` — noted, not fixed: nothing to check against
- T3 code review 1 · Minor 2 — `save()` writes `ostoja.baseUrl` before `ostoja.token`, so a failing second write leaves a partial account that `load()` reads as null, apps/mobile/lib/entry/adapters/web/session_access_token_store.dart — noted, not fixed: same as `SecureAccessTokenStore`, and `SignInWithPassword` deletes the PAT when saving fails
- T4 code review 1 · Important 1 — the no-live-factories test only showed the list polling every 10 s, which also holds with a `LiveController` and no stored identity, so it did not prove that none is created; its name overclaimed a registration check, apps/mobile/test/widget/app_test.dart — fixed in T4
- T4 code review 1 · Minor 1 — the default `restClientFactory` has no dedicated test — noted, not fixed: it is `restClientFactoryWith(http.Client.new)`, which is tested
- T4 code review 2 · Minor 1 — same as code review 1 Minor 1 — noted, not fixed: as above
- T4 implementer note — the first implementer wrote the tests and the code in one pass and did not see the tests fail first; code review 1 confirmed that each new test fails to compile on the parent commit — noted

## Summary

—
