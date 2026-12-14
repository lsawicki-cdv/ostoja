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

- T5: Bundled Roboto
  - Planned: Roboto's licence assumed to be SIL OFL 1.1 (design §12)
  - Done: the fonts came from the pinned Flutter SDK (3.47.9, `material_fonts/`, Google's own artifact); their licence file is Apache-2.0, compatible with GPL-3.0-or-later; README credits Google.
  - Why: the design assumed the wrong licence; the files and their use are as planned.
  - Files: apps/mobile/assets/fonts/Roboto-Regular.ttf, apps/mobile/assets/fonts/Roboto-Medium.ttf, apps/mobile/assets/fonts/Roboto-Bold.ttf, apps/mobile/assets/fonts/Roboto_LICENSE.txt, apps/mobile/pubspec.yaml, README.md, apps/mobile/test/unit/font_asset_test.dart (the plan's wrapped `Files:` line made the hook miss some of them)
  - SHA-256 (Flutter 3.47.9): Roboto-Regular.ttf 79e851404657dac2106b3d22ad256d47824a9a5765458edb72c9102a45816d95; Roboto-Medium.ttf f205cc511821ea56078a105557fcea6253129404d411c997e1866fbd006abb68; Roboto-Bold.ttf 7d0b991ee3e0be7af01ad7ea8cd2beea6c00a25e679a0226b6737f079aafff86

- T6: Web target (`main_web.dart`, browser storage, `apps/mobile/web/`, `just web`, `just check-web`, CI)
  - Planned: none
  - Done: the files in the task, as written; the plan's wrapped `Files:` line made the hook miss some of them. `.metadata` keeps its android entry and gains a web one (`flutter create` replaced android with web).
  - Why: the hook reads a wrapped `Files:` line as listing only some of the files; nothing differs from the task.
  - Files: apps/mobile/test/unit/font_asset_test.dart (T5's file, one line re-wrapped by `dart format`, which `just check` enforces), apps/mobile/lib/entry/adapters/web/browser_storage.dart, apps/mobile/test/web/browser_storage_test.dart, apps/mobile/test/web/send_mapped_test.dart, apps/mobile/web/index.html, apps/mobile/web/flutter_bootstrap.js, apps/mobile/web/manifest.json, apps/mobile/web/favicon.png, apps/mobile/web/icons/Icon-192.png, apps/mobile/web/icons/Icon-512.png, apps/mobile/web/icons/Icon-maskable-192.png, apps/mobile/web/icons/Icon-maskable-512.png, apps/mobile/pubspec.yaml, apps/mobile/.metadata, justfile, .github/workflows/ci.yml
  - Smoke check (headless Chrome against the proxy serving `build/web`, screenshot and `--dump-dom`): the sign-in screen renders (Ostoja title, e-mail and password fields, "Sign in with an access token instead", no "Other server"); no CSP violation and no "Refused to" in the console, so the CSP of design 5.7 stands unchanged. The only console errors are the expected 404s for `/font-fallback/` (Noto Sans Symbols, Noto Sans SC). Side effect: the "→" in the sign-in help text shows as an empty box, as design 5.7 predicts.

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
- T5 code review 1 · Minor 1 — the licence test checks only for "Apache License" and "Version 2.0, January 2004", so it would not catch a truncated file, apps/mobile/test/unit/font_asset_test.dart:37 — noted, not fixed: the file's SHA-256 is recorded and matches the SDK's
- T5 code review 1 · note — `Roboto_LICENSE.txt` is also listed as an app asset, which the task's steps do not say; the reviewer judged it within the task's intent (Apache-2.0 asks for the licence to travel with the binary) — noted

## Summary

—
