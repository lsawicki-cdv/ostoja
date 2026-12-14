# Review — web-build

Status: done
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
  - Files: apps/mobile/test/unit/font_asset_test.dart (T5's file, one line re-wrapped by `dart format`, which `just check` enforces), apps/mobile/lib/entry/adapters/web/browser_storage.dart, apps/mobile/test/web/browser_storage_test.dart, apps/mobile/test/web/send_mapped_test.dart, apps/mobile/web/index.html, apps/mobile/web/flutter_bootstrap.js, apps/mobile/web/manifest.json, apps/mobile/web/favicon.png, apps/mobile/web/icons/Icon-192.png, apps/mobile/web/icons/Icon-512.png, apps/mobile/web/icons/Icon-maskable-192.png, apps/mobile/web/icons/Icon-maskable-512.png, apps/mobile/pubspec.yaml, apps/mobile/.metadata, apps/mobile/analysis_options.yaml (`flutter build web` adds `- web/**` to `analyzer.exclude` on every run; committed so the tree stays clean), justfile, .github/workflows/ci.yml
  - Smoke check (headless Chrome against the proxy serving `build/web`, screenshot and `--dump-dom`): the sign-in screen renders (Ostoja title, e-mail and password fields, "Sign in with an access token instead", no "Other server"); no CSP violation and no "Refused to" in the console, so the CSP of design 5.7 stands unchanged. The only console errors are the expected 404s for `/font-fallback/` (Noto Sans Symbols, Noto Sans SC). Side effect: the "→" in the sign-in help text showed as an empty box, as design 5.7 predicts; replaced by ">" in the T6 fix (see the next bullet), and the re-run smoke check shows ">" with no box.

- T6 fix: sign-in help text arrow
  - Planned: the sign-in help text unchanged
  - Done: "→" replaced by ">" in both strings ("Security > Personal access tokens")
  - Why: Roboto has no arrow glyph and the web's fallback-font fetch is same-origin and 404s (design §5.7), so the arrow rendered as an empty box; the wording also changes on Android.
  - Files: apps/mobile/lib/entry/flutter/sign_in/sign_in_screen.dart, apps/mobile/lib/entry/adapters/web/browser_storage.dart and apps/mobile/test/web/browser_storage_test.dart (only `dart format` changes that `just check` requires; T6 had committed them unformatted)

- T7: Wide layout (`layout.dart`, rail in `HomeScreen`)
  - Planned: none
  - Done: the files in the task, as written; the plan's wrapped `Files:` line made the hook miss all of them.
  - Why: the hook reads a wrapped `Files:` line as listing only some of the files; nothing differs from the task.
  - Files: apps/mobile/lib/entry/flutter/ui/layout.dart, apps/mobile/lib/entry/flutter/home/home_screen.dart, apps/mobile/test/unit/entry/layout_test.dart, apps/mobile/test/widget/home_screen_test.dart

- T8: Wide layout (grids, Schedules and channel screens)
  - Planned: none
  - Done: the files in the task, as written; the plan's wrapped `Files:` line made the hook miss some of them.
  - Why: the hook reads a wrapped `Files:` line as listing only some of the files; nothing differs from the task.
  - Files: apps/mobile/lib/entry/flutter/ui/layout.dart, apps/mobile/lib/entry/flutter/covers/cover_screen.dart, apps/mobile/lib/entry/flutter/lights/light_screen.dart, apps/mobile/lib/entry/flutter/thermostat/thermostat_screen.dart, apps/mobile/lib/entry/flutter/thermostat/schedule_screen.dart, apps/mobile/lib/entry/flutter/meters/meter_screen.dart, apps/mobile/lib/entry/flutter/history/history_screen.dart, apps/mobile/lib/entry/flutter/channels/channel_list_screen.dart, apps/mobile/lib/entry/flutter/groups/group_list_screen.dart, apps/mobile/lib/entry/flutter/scenes/scene_list_screen.dart, apps/mobile/lib/entry/flutter/cloud_schedules/cloud_schedule_list_screen.dart, apps/mobile/test/widget/channel_list_screen_test.dart, apps/mobile/test/widget/group_list_screen_test.dart, apps/mobile/test/widget/scene_list_screen_test.dart, apps/mobile/test/widget/cloud_schedule_list_screen_test.dart, apps/mobile/test/widget/cover_screen_test.dart, apps/mobile/test/widget/light_screen_test.dart, apps/mobile/test/widget/thermostat_screen_test.dart, apps/mobile/test/widget/schedule_screen_test.dart, apps/mobile/test/widget/meter_screen_test.dart, apps/mobile/test/widget/history_screen_test.dart, apps/mobile/test/goldens/screens_golden_test.dart, apps/mobile/test/goldens/goldens/ci/home_wide.png

- T9: `just web-fake` and the same-origin check
  - Planned: step 2, a manual walk-through in Chrome with DevTools (e-mail sign-in, the four tabs, a channel screen, a
    history chart, an emoji rename, sign-out, token sign-in, reload, a new tab, a window across 840 dp).
  - Done: the engineer ran the walk-through on 2026-12-14 against `just web-fake` and reported "all look fine": no
    CSP violation, no request to another origin. The CSP of design §5.7 and `index.html` stay unchanged. Step 1 (the
    recipe) was checked by running it: the printed lines, `GET /` with the CSP, and a token request through the proxy
    answered 200 by the fake cloud.
  - Why: the walk-through is manual by design §8; no browser automation is available here.
  - Files: `justfile`
- T10: Docs
  - Planned: none
  - Done: the files in the task, as written; the plan's wrapped `Files:` line made the hook miss some of them.
  - Why: the hook reads a wrapped `Files:` line as listing only some of the files; nothing differs from the task.
  - Files: docs/roadmap.md, docs/development-setup.md, CLAUDE.md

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
- T6 code review 1 · Important 1 — `flutter build web` adds `- web/**` to `analyzer.exclude` in apps/mobile/analysis_options.yaml on every `just web`, `just check-web` or `just ci`, leaving the tree dirty — fixed in T6
- T6 code review 1 · Important 2 — the "→" in the sign-in help text ("Security → Personal access tokens") renders as an empty box on the web (Roboto has no arrow, the same-origin fallback-font fetch 404s), apps/mobile/lib/entry/flutter/sign_in/sign_in_screen.dart:60,267 — fixed in T6
- T6 code review 1 · Minor 1 — `check-web` passes `--reporter expanded`; sound, as `check` already does, and it combines with `--file-reporter` in `ci` — noted, no change needed
- T6 code review 1 · Minor 2 — T5's font_asset_test.dart re-wrapped by `dart format` inside the T6 commit, a drive-by to another task's file — noted, not fixed: format-only, declared in Departures
- T6 code review 1 · Minor 3 — `.metadata` keeps the android entry and adds web — noted, no change needed
- T6 code review 1 · Minor 4 — the `web` recipe does not clean `build/web` first — noted, not fixed: a rebuild overwrites it
- T6 code review 2 · Minor 1 — `just check` formats only git-tracked Dart files (justfile:3), so a new untracked file escapes the format check until it is committed; this explains the unformatted T6 and T5 files — noted, not fixed: CI sees the files tracked; later implementers are told to `git add` or `dart format` new files before `just check`
- T6 code review 2 · Minor 2 — one local `just check-web` run hung in headless Chrome (not reproduced); `.github/workflows/ci.yml` has no `timeout-minutes`, so a hang would hold the job for GitHub's 360-minute default — noted, not fixed: outside the plan; suggested `timeout-minutes: 20` on the CI job, left for the engineer
- T6 code review 2 · Minor 3 — the format-only fixes in font_asset_test.dart and browser_storage are declared in review.md — noted
- T7 code review 1 · Minor 1 — no test asserts that the rail shows its labels (`NavigationRailLabelType.all`), apps/mobile/test/widget/home_screen_test.dart — noted, not fixed: the setting is in home_screen.dart and `NavigationRail` supplies its own semantics
- T7 code review 1 · Minor 2 — `gridColumns`, `minColumn`, `sidePadding`, `gap` and `maxContent` in apps/mobile/lib/entry/flutter/ui/layout.dart are used only by tests so far — noted, not fixed: T8 wires them into the lists, Schedules and channel screens
- T8 code review 1 · Important 1 — the rule that a card with buttons takes its own row was tested only at 360 dp, not in a wide window, apps/mobile/test/widget/channel_list_screen_test.dart — fixed in T8
- T8 code review 1 · Minor 1 — Schedules and the six channel screens were not tested at exactly 840 dp — fixed in T8
- T8 code review 1 · Minor 2 — the new `ui/layout.dart` import was out of alphabetical order in the touched files — fixed in T8
- T8 code review 1 · Minor 3 — `_phone` in apps/mobile/test/goldens/screens_golden_test.dart now builds a 1280 dp screen, and a shared `late` controller links `builder` and `pumpBeforeTest` — fixed in T8 (renamed `_screen`); the shared controller is kept, because `pumpBeforeTest` needs the one `builder` creates
- T8 code review 1 · note — the six channel-screen tests were written after the `WideCap` wrap and passed at once; the reviewer confirmed they fail without `WideCap` (the finder on `WideCap` is empty) — noted
- T9 code review 1 (recipe) · Minor 1 — the `web-fake` wait loops sleep the full 30 s even when the process has died, so a busy port 8080 reports after 30 s, justfile:93,100 — noted, not fixed: same pattern as `ux`
- T9 code review 1 (recipe) · Minor 2 — `trap 'exit 0' INT TERM` also covers the build and the waits, so Ctrl-C there exits 0 with no message, justfile:90 — noted, not fixed: harmless
- T9 code review 1 (recipe) · Minor 3 — the recipe prints only the fake cloud's values and never reads `~/.config/ostoja.env` — noted, no change needed
- T10 code review 1 · Important 1 — docs/development-setup.md said the web app signs in with e-mail and password only; the access-token form is still offered, only "Other server" is hidden — fixed in T10
- T10 code review 1 · Important 2 — docs/roadmap.md called the web build done while the T9 browser check and `just ux` were pending — fixed in T10
- T10 code review 1 · Minor 1 — the docs did not say `just web-fake` also prints the fake's token — fixed in T10
- T10 code review 1 · Minor 2 — CLAUDE.md did not say why a second tab's e-mail sign-in signs the first out (shared install id, earlier PAT deleted) — fixed in T10
- T10 code review 1 · Minor 3 — CLAUDE.md "Below 840 dp nothing changed" missed the sign-in help-text change — fixed in T10
- T10 code review 1 · Minor 4 — the roadmap M7b open points still listed browser token storage, file-free history and the CORS proxy as open — fixed in T10
- T10 code review 1 · Minor 5 — a long line in docs/development-setup.md — fixed in T10
- T10 code review 2 · Minor 1 — docs/roadmap.md M7b ends "the management features and open points above are Planned" while three open points are marked resolved; "the remaining open points" would be exact — noted, not fixed: wording only
- T10 code review 2 · Minor 2 — two new CLAUDE.md lines run past 120 characters — noted, not fixed: cosmetic
- feature review 1 · Important 1 — the `HomeScreen` doc comment still says the tabs sit behind a navigation bar; a wide window shows a rail since T7, apps/mobile/lib/entry/flutter/home/home_screen.dart:6 — added as T11
- feature review 1 · Minor 1 — docs/roadmap.md M7b still says the manual browser check is pending, though T9 recorded it — added as T11
- feature review 1 · Minor 2 — the `ci` recipe's "just check took N s" line now includes `just check-web` — added as T11
- feature review 1 · Minor 3 — the 600 dp narrow-list breakpoint is a literal in `gridColumns`; design §5.8 asks for named constants in layout.dart, apps/mobile/lib/entry/flutter/ui/layout.dart:23 — added as T11
- feature review 1 · Minor 4 — `"orientation": "portrait-primary"` left over from `flutter create` in apps/mobile/web/manifest.json:9 — added as T11
- feature review 1 · Minor 5 — the no-live-factories test does not assert that the e-mail sign-in made no registration call; it holds by construction (no factory, no registration object) — noted, not fixed: nothing could register
- feature review 2 · Minor 1 — the corrected `HomeScreen` doc comment is one line of about 115 characters where the file wraps comments over two `///` lines, apps/mobile/lib/entry/flutter/home/home_screen.dart:6 — noted, not fixed: cosmetic, within the line limit
- feature review 2 · Minor 2 — feature review 1 Minor 5 (no explicit assertion that no registration ran) stays as logged — noted, not fixed: holds by construction
- branch check 1 · Important 1 — missed annotation: docs/sdd/design/email-sign-in.md §5.5 "Revoke hint" quotes the footer as "(Security → Personal access tokens)"; since the T6 fix it reads "Security > Personal access tokens" on every platform — added as T12
- branch check 1 · Minor 1 — docs/sdd/pipeline-review.md is out of date (no `just check-web`, `just web` or `just web-fake`, no junit-web.xml, shifted justfile line numbers); not an approved artifact, so no note — noted, not fixed here: refresh it with the pipeline-review skill before merge
- branch check 1 · Minor 2 — docs/sdd/design/mobile-app-foundation.md §5.5 says CI runs `just check`, gitleaks and `trivy fs`; CI now also runs `just check-web` (an addition; ADR-0006 is likewise out of date, and ADRs are not annotated) — added as T13
- branch check 1 · Minor 3 — ADR-0019 says the whole repository is GPL-3.0-or-later; the bundled Roboto files are Apache-2.0, which is GPL-3.0-compatible, and third-party assets keep their own licences as the supla-android CA does — noted, not fixed: the ADR stands; mentioned in the Summary
- T12 code review 1 · Minor 1 — the T12 note sits between two bullets of the email-sign-in §5.5 list, splitting the list when rendered; the template puts a note after the whole list, docs/sdd/design/email-sign-in.md:272 — noted, not fixed: placed where the T12 text asked
- feature review 3 · Minor 1–3 — repeats of T12 code review 1 Minor 1 (note placement), feature review 2 Minor 1 (long doc comment) and feature review 1 Minor 5 (no explicit no-registration assertion) — noted, as logged
- branch check 2 · Minor 1 — the T12 note is a top-level blockquote that splits the email-sign-in §5.5 bullet list; elsewhere notes on a list item are indented into the item (threats/cloud-proxy.md P5, ux-refresh.md §5.3) — noted, not fixed: wording correct, placement as the T12 text asked

## Summary

The web build runs today's app in Chrome through the local proxy (cloud-proxy, ADR-0022), on one origin. The pieces:
`main_web.dart`, the web adapters in `entry/adapters/web/` (`ProxyRoutingClient`, `SessionAccessTokenStore` over
browser storage, `MemoryHistoryStore`, `NoLiveIdentityStore`), and `apps/mobile/web/`, whose CSP allows only `'self'`.
There is no CDN, and Roboto is bundled. The shared app gained optional live factories, `allowOtherServer`,
`restClientFactoryWith`, a navigation rail and a 3–6 column grid from 840 dp, and a 720 dp cap on Schedules and the
channel screens. New recipes: `just web`, `just check-web` (Chrome tests, run by `just ci`, `junit-web.xml` uploaded)
and `just web-fake`. The engineer's manual Chrome walk-through (T9) found no CSP violation and no request to another
origin.

A pull request reviewer should look first at:
- `proxy_routing_client.dart` and `main_web.dart` (threat W2: no URL outside `CloudHostRule` reaches the network);
- `web/index.html` and `web/flutter_bootstrap.js` (W1, W4);
- `session_access_token_store.dart` (the token only in `sessionStorage`).

Visible on Android too: the bundled Roboto (Apache-2.0; GPL-3.0-compatible, so ADR-0019 stands), the sign-in help text
reading "Security > Personal access tokens", and the wide layout on tablets.

Before merge: `just ux` on the emulator (T4 changed `OstojaApp`), and a refresh of `docs/sdd/pipeline-review.md`.
Suggested, not done: `timeout-minutes` on the CI job, against a hung headless Chrome.
