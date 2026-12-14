# Plan — web-build

Status: approved
Approved-by: Łukasz Sawicki · 2026-12-14
Reads: docs/sdd/design/web-build.md, docs/sdd/threats/web-build.md,
docs/adr/0023-web-build-keeps-session-only-state-on-one-origin.md, docs/sdd/pipeline-review.md

## Summary

The plan puts today's app on the Flutter web target, served by the local proxy (ADR-0022), in ten tasks, each with
its failing test first. Web adapters come first and are tested on the VM: the memory history store and the empty
live identity store (T1), the rewriting HTTP client (T2) and the session token store (T3). Then the shared app gets
its switches (T4) and the bundled Roboto (T5). T6 adds the web target itself: `main_web.dart`, the browser storage,
`apps/mobile/web/` with the CSP and the bootstrap template, `just web`, `just check-web` and CI. T7 and T8 add the
wide layout. T9 adds `just web-fake` and runs the manual same-origin check, and T10 updates the docs. The design has
ADR-0023 (accepted); the threat model accepts W5–W9, and W1–W4 are covered by the tasks that trace them.

**Local checks** (`docs/sdd/pipeline-review.md` §2):

- Every task runs `just check` before its commit (format, `flutter analyze`, `just lint-ci`, the app's, the fake
  cloud's and the proxy's tests). This plan does not change `just check`.
- From T6 on, a task that changes code under `lib/entry/adapters/web/`, `lib/main_web.dart`, `apps/mobile/web/` or
  `test/web/` also runs `just check-web` (needs Chrome; `/usr/bin/google-chrome` here).
- Goldens: `just goldens` regenerates them; the images are committed with the task that changed them.
- gitleaks runs on every commit. Before merging, `just ux` on the emulator (T4 changes `OstojaApp`), result in the PR.

**Conventions:**

- Tests that open real sockets use `test()`; widget tests use in-memory fakes (CLAUDE.md test conventions).
- No test or output prints a token, the account's host, e-mail, password, id or caption.
- Commits follow CLAUDE.md: the subject starts with `NO_TICKET`, at most 72 characters, `git commit` in its own
  shell call.

## Tasks

- [x] **T1: `MemoryHistoryStore` and `NoLiveIdentityStore`**
  - Traces: design §5.4 History; §5.5 No live updates; G3
  - Files: `apps/mobile/lib/entry/adapters/web/memory_history_store.dart`,
    `apps/mobile/lib/entry/adapters/web/no_live_identity_store.dart`,
    `apps/mobile/test/unit/entry/memory_history_store_test.dart`,
    `apps/mobile/test/unit/entry/no_live_identity_store_test.dart`.
  - Test first:
    - **Memory store:** `read` of an unknown channel is null; `write` then `read` returns the samples; `read` with
      another function is null; `write` with an empty list makes `read` null; `retain({a})` drops channel b;
      `clear()` empties it and a later `write` is ignored (`read` stays null).
    - **No identity:** `loadIdentity()` is null; `saveIdentity(...)` and `clearIdentity()` complete without error and
      `loadIdentity()` stays null.
  - Steps: write the tests, then both classes (no `dart:io`, no `package:web`).
  - Done when: the tests pass and `architecture_test.dart` still passes.

- [x] **T2: `ProxyRoutingClient` and the `ostoja_proxy` dependency**
  - Traces: design §5.2 URL rewriting; §6 Architecture (dependency row); G2; threats W2
  - Files: `apps/mobile/pubspec.yaml` (`ostoja_proxy: {path: ../proxy}`), `pubspec.lock`,
    `apps/mobile/lib/entry/adapters/web/proxy_routing_client.dart`,
    `apps/mobile/test/unit/entry/proxy_routing_client_test.dart`.
  - Constructor: `ProxyRoutingClient(http.Client inner, {required String origin})`, where `origin` is a page origin
    such as `Uri.base.origin` (`http://127.0.0.1:8080`, no trailing slash).
  - Test first, with a `MockClient` as the inner client and origin `http://127.0.0.1:8080`:
    - `GET https://svr1.supla.org/api/3/channels?include=location,state` reaches the inner client as
      `http://127.0.0.1:8080/cloud/svr1.supla.org/api/3/channels?include=location,state`;
      `https://cloud.supla.org/api/webapp-auth` likewise; an encoded `%20` in the path and `%2C` in the query stay
      encoded; `https://svr1.supla.org:443/...` is allowed.
    - Method, headers (`Authorization`, `Content-Type`) and a PATCH body arrive unchanged.
    - Refused before any inner request, with `http.ClientException`: `http://svr1.supla.org/...`,
      `https://evil.example/...`, `https://user@svr1.supla.org/...`, `https://svr1.supla.org:444/...`.
    - Through `SuplaCloudRestClient(account, httpClient: routing)` a refused cloud gives `NotReachable`.
    - `close()` closes the inner client.
  - Steps:
    1. Add the path dependency; run `flutter pub get` at the root.
    2. Write the tests, then the client over `CloudHostRule` from `package:ostoja_proxy/domain/cloud_host_rule.dart`.
  - Done when: the tests pass; `apps/proxy`'s own tests still pass.

- [x] **T3: `SessionAccessTokenStore` over `KeyValueStorage`**
  - Traces: design §5.3 Token and install id; G3; threats W5, W6
  - Files: `apps/mobile/lib/entry/adapters/web/key_value_storage.dart` (the interface: `read`, `write`, `delete`),
    `apps/mobile/lib/entry/adapters/web/session_access_token_store.dart`,
    `apps/mobile/test/unit/entry/session_access_token_store_test.dart` (an in-memory `KeyValueStorage` per storage).
  - Test first:
    - `save(account)` writes `ostoja.baseUrl` and `ostoja.token` to the session storage only; `load()` returns the
      account; `clear()` deletes both and leaves `ostoja.installId` in the local storage.
    - `installId()` creates 8 lower-case hex characters in the local storage on first use and returns the same id
      afterwards, also after `clear()`.
    - A storage that throws on `write` makes `save` throw (nothing caught); one that throws on `read` makes
      `installId()` throw.
  - Steps: write the tests, then the interface and the store (random from `Random.secure()`, as on the phone).
  - Done when: the tests pass.

- [x] **T4: `OstojaApp` switches: optional live factories, `allowOtherServer`, `restClientFactoryWith`**
  - Traces: design §5.1 Web entry point (`restClientFactoryWith`); §5.5 No live updates; §5.6 Sign-in on the web;
    §10 (live factories)
  - Files: `apps/mobile/lib/entry/config/app.dart`, `apps/mobile/lib/entry/flutter/sign_in/sign_in_screen.dart`
    (an `allowOtherServer` parameter, default true, that hides the button; the controller is unchanged, since its
    `registerLiveUpdates` is already nullable), `apps/mobile/test/widget/app_test.dart`,
    `apps/mobile/test/widget/sign_in_screen_test.dart`.
  - Test first:
    - **No live factories:** `OstojaApp` without `liveRegistrationFactory` and `liveSourceFactory` (and with the T1
      `NoLiveIdentityStore`) signs in by e-mail against the in-memory fakes with no registration attempt, creates no
      `LiveController` (the channel list keeps its 10 s poll interval, never `slow`), and signs out cleanly.
    - Passing one factory without the other fails an assertion.
    - With both factories the existing live tests in `app_test.dart` pass unchanged.
    - **Other server:** with `allowOtherServer: false` the sign-in screen shows "Server: cloud.supla.org" and no
      "Other server" button; by default the button is there.
    - **Client factory:** `restClientFactoryWith(() => mock)` builds a `CloudClient` whose requests go through the
      given `http.Client`; `restClientFactory` still works as before.
  - Steps: write the tests; make the two factories nullable with the assertion; skip `RegisterLiveUpdates` and the
    `LiveController` when they are null; add `allowOtherServer` and pass it to the sign-in screen; add
    `restClientFactoryWith`. `main.dart` and `patrol_test/app_test.dart` keep passing the same arguments.
  - Done when: `just check` is green; `main.dart` is unchanged.

- [x] **T5: Bundled Roboto**
  - Traces: design §5.7 Same origin (Roboto); §10 Font; §12 Assumptions (licence); G4; threats W4
  - Files: `apps/mobile/assets/fonts/Roboto-Regular.ttf`, `Roboto-Medium.ttf`, `Roboto-Bold.ttf`,
    `apps/mobile/assets/fonts/Roboto_LICENSE.txt`, `apps/mobile/pubspec.yaml` (`fonts:` family `Roboto` with weights
    400, 500, 700), `README.md` (credit line), `apps/mobile/test/unit/font_asset_test.dart`,
    `docs/sdd/review/web-build.md`, golden images if they change.
  - Test first: `font_asset_test.dart` reads `pubspec.yaml` by line parsing (as `app_version_test.dart` does; no
    `package:yaml`) and checks a `Roboto` family with the three files and weights, that each file exists and starts
    with a TrueType header, and that the licence file is the Apache-2.0 text.
  - Steps:
    1. Copy the three files and `Roboto_LICENSE.txt` from the Flutter SDK's `bin/cache/artifacts/material_fonts/`.
       That copy is Google's own Roboto artifact, downloaded by the pinned Flutter SDK from Google's storage, which
       is the official source threats W4 asks for. Its licence is Apache-2.0, compatible with GPL-3.0-or-later;
       design §12 assumed OFL, so the implementer logs the actual licence as a departure in review.md. Record the
       Flutter version and the files' SHA-256 in review.md.
    2. Declare the family; run `just goldens` and commit the images only if they changed.
  - Done when: the test passes and `just check` is green.

- [x] **T6: Web target: `main_web.dart`, browser storage, `apps/mobile/web/`, `just web`, `just check-web`, CI**
  - Traces: design §5.1 Web entry point; §5.3 Token and install id (browser storage); §5.7 Same origin; §5.9
    Commands; §8 Testing approach; G1, G4, G6; threats W1, W3, W4
  - Files: `apps/mobile/lib/main_web.dart`, `apps/mobile/lib/entry/adapters/web/browser_storage.dart`,
    `apps/mobile/pubspec.yaml` (`web`), `pubspec.lock`, `apps/mobile/.metadata`, `docs/sdd/review/web-build.md`
    (smoke check), `apps/mobile/web/` (from `flutter create --platforms web .`:
    `index.html` with the CSP `<meta>`, the `flutter_bootstrap.js` template, `manifest.json`, icons),
    `apps/mobile/test/web/browser_storage_test.dart`, `apps/mobile/test/web/send_mapped_test.dart`, `justfile`
    (`web`, `check-web`, `ci`), `.github/workflows/ci.yml` (upload `junit-web.xml`).
  - Test first (Chrome, `flutter test --platform chrome test/web`):
    - **Storage:** `BrowserStorage.session()` and `.local()` write, read and delete a key; a
      `SessionAccessTokenStore` over them keeps the install id in `localStorage` after `clear()` and the token only
      in `sessionStorage`.
    - **Errors:** `sendMapped` with a `BrowserClient` to `http://127.0.0.1:1/` (nothing listens) throws
      `NotReachable`, so the `dart:io` clauses in `http_errors.dart` do no harm in the browser.
  - Steps:
    1. Write the tests and `browser_storage.dart` (`package:web`, `window.sessionStorage` / `localStorage`).
    2. `flutter create --platforms web .` in `apps/mobile`; keep only `web/` and the `.metadata` change, and delete
       any other file it adds (such as a counter-app `test/widget_test.dart`); set the manifest's name and colours;
       make `index.html` load only `<script src="flutter_bootstrap.js" async></script>`; add the CSP `<meta>` of
       design §5.7; add `web/flutter_bootstrap.js` with `{{flutter_js}}`, `{{flutter_build_config}}` and
       `_flutter.loader.load({config: {fontFallbackBaseUrl: '/font-fallback/'}})` (no service worker).
    3. `main_web.dart` as design §5.1: `SessionAccessTokenStore(BrowserStorage.session(), BrowserStorage.local())`,
       `restClientFactoryWith(() => ProxyRoutingClient(http.Client(), origin: Uri.base.origin))`, the password
       client with its own `ProxyRoutingClient`, `MemoryHistoryStore.new`, `NoLiveIdentityStore()`, no live
       factories, `allowCleartext: false`, `allowOtherServer: false`.
    4. `justfile`: `web` (`cd apps/mobile && flutter build web -t lib/main_web.dart --no-web-resources-cdn
       --release`) and `check-web *test_args` (`just web`, then `cd apps/mobile && flutter test --platform chrome
       {{test_args}} test/web`). `ci` runs `just check-web --file-reporter json:build/test-results/results-web.json`
       after `check`, keeps the first failing status, and converts the report to
       `apps/mobile/build/test-results/junit-web.xml`; `ci.yml` uploads that file.
    5. Check: `build/web/canvaskit/` exists (CanvasKit is in the build); `index.html` has no `<link>` or `<script>`
       pointing at another origin; `architecture_test.dart` passes; `main.dart` imports nothing under
       `entry/adapters/web/`. (`flutter.js` and `main.dart.js` still contain Google's default URLs as strings that
       are never requested; T9's network check is what proves no request leaves the origin.)
    6. Smoke check: serve the build with `dart run apps/proxy/bin/proxy.dart --port 0 --web-dir
       apps/mobile/build/web`, open it in Chrome, and see the sign-in screen with no CSP violation in the console;
       note the result in review.md.
  - Note: `send_mapped_test.dart` checks existing code against the design §12 assumption, so it may pass at once;
    it is not expected to fail first.
  - Done when: `just check` and `just check-web` are green, and `just lint-ci` passes.

- [x] **T7: Wide layout: rail and column rule**
  - Traces: design §5.8 Wide layout (`HomeScreen`, the column formula, `layout.dart`); G5; §10 (layout)
  - Files: `apps/mobile/lib/entry/flutter/ui/layout.dart` (`wideWindow = 840`, `minColumn = 240`, `sidePadding =
    16`, `gap = 8`, `maxContent = 720`, `isWide(BuildContext)`, `gridColumns({required bool wide, required double
    width})`), `apps/mobile/lib/entry/flutter/home/home_screen.dart`, `apps/mobile/test/unit/entry/layout_test.dart`,
    `apps/mobile/test/widget/home_screen_test.dart`.
  - Test first:
    - **Columns:** not wide: 599 → 2, 600 → 3; wide: 760 → 3, 1015 → 3, 1016 → 4, 1512 → 6, 2400 → 6 (formula
      `((w - 32 + 8) / 248).floor()` clamped to 3..6).
    - **Rail:** a window of 839 dp shows the `NavigationBar` and no `NavigationRail`; 840 dp shows the rail with the
      four destinations in order and no bar; selecting a destination on the rail hides and shows polls as the bar
      does (`onTabHidden` / `onTabShown`).
  - Steps: write the tests, then `layout.dart` and the rail in `HomeScreen` (same `_select`, same `IndexedStack`).
  - Done when: the tests pass; existing `home_screen_test.dart` cases pass unchanged.

- [x] **T8: Wide layout: grids, Schedules and channel screens**
  - Traces: design §5.8 Wide layout (Channels, Groups and Scenes; Schedules; channel screens); §8 Testing approach
    (wide layout); G5; §10 (layout)
  - Files: `apps/mobile/lib/entry/flutter/channels/channel_list_screen.dart`,
    `apps/mobile/lib/entry/flutter/groups/group_list_screen.dart`,
    `apps/mobile/lib/entry/flutter/scenes/scene_list_screen.dart`,
    `apps/mobile/lib/entry/flutter/cloud_schedules/cloud_schedule_list_screen.dart`, the six channel screens
    (`covers/cover_screen.dart`, `lights/light_screen.dart`, `thermostat/thermostat_screen.dart`,
    `thermostat/schedule_screen.dart`, `meters/meter_screen.dart`, `history/history_screen.dart`),
    `apps/mobile/lib/entry/flutter/ui/layout.dart` (a `WideCap` widget: in a wide window it centres its child at
    most `maxContent` wide, otherwise it returns the child), the widget tests `channel_list_screen_test.dart`,
    `group_list_screen_test.dart`, `scene_list_screen_test.dart`, `cloud_schedule_list_screen_test.dart`,
    `cover_screen_test.dart`, `light_screen_test.dart`, `thermostat_screen_test.dart`, `schedule_screen_test.dart`,
    `meter_screen_test.dart` and `history_screen_test.dart` (all in `apps/mobile/test/widget/`),
    `apps/mobile/test/goldens/screens_golden_test.dart` and its images.
  - Test first:
    - Channel, group and scene lists, by window width: 599 dp → 2 per row and 600 dp → 3 (as today), 839 dp → 3
      (no rail), 840 dp → 3 (rail), 900 dp → 3, 1600 dp → 6. The channel list still puts a card with buttons on its
      own row.
    - Schedules and each channel screen: at 1600 dp the content is 720 dp wide and centred; at 839 dp it is full
      width.
    - Goldens: the home screen at 1280 × 800 dp, light and dark, with the rail and the channel grid (in-memory fakes
      only, as `golden_fixture_guard_test.dart` requires).
  - Steps: write the tests; use `gridColumns(wide: isWide(context), width: box.maxWidth)` in the three lists; wrap
    the Schedules list and the six screens' bodies in `WideCap`; run `just goldens`.
  - Done when: `just check` is green; existing golden images are unchanged and only the new wide ones are added.

- [x] **T9: `just web-fake` and the same-origin check**
  - Traces: design §5.9 Commands (`web-fake`); §8 Testing approach (same origin); §12 Assumptions; G1, G4; threats
    W1, W3, W4
  - Files: `justfile` (`web-fake`), `apps/mobile/web/index.html` (only if the check needs a CSP change),
    `docs/sdd/review/web-build.md` (the check's result).
  - Test first: none automated (a manual browser check, as design §8 says); the recipe is checked by running it.
  - Steps:
    1. `web-fake`: `just web`; start `packages/supla_fake_cloud/bin/serve.dart --port <free> --advertise-url
       https://fake.supla.org`; wait for `listening:`; start `apps/proxy/bin/proxy.dart --port 8080 --web-dir
       apps/mobile/build/web --dev-upstream http://127.0.0.1:<fake port>`; print the fake's start token, e-mail and
       password (fake values, never the real account's) and the line `open: http://127.0.0.1:8080` (printed, not
       run); stop both on exit (trap, as `ux` does).
    2. Run it, open Chrome, and with DevTools (console and network) go through: e-mail sign-in, the four tabs, a
       channel screen, a history chart, renaming a channel to a caption with an emoji (so the engine needs a
       fallback font), sign-out, token sign-in (the printed start token), a reload (still signed in), a new tab
       (signed out), and a window narrower and wider than 840 dp. Record: CSP violations (must be none), requests
       to other origins (must be none), and that the fallback-font fetch went to `/font-fallback/` on the same
       origin (404, the emoji shown as an empty box).
    3. If a CSP violation shows, change the CSP by the smallest step that clears it and log it as a departure.
  - Done when: the result is in review.md with no CSP violation and no request to another origin; `just check` and
    `just check-web` are green.

- [x] **T10: Docs**
  - Traces: design §5.9 Commands; §10 Behaviour changes and consequences (CI, web sign-in); §1 Problem (GitHub #28)
  - Files: `CLAUDE.md`, `docs/development-setup.md`, `docs/roadmap.md`.
  - Test first: none, because these are docs.
  - Steps:
    1. **CLAUDE.md:** Commands gain `just web`, `just check-web` and `just web-fake`; a short "Web build" paragraph
       (`main_web.dart`, `ProxyRoutingClient`, session token store and local install id, memory history, no SRPC, no
       "Other server", CSP and same origin, wide layout from 840 dp, ADR-0023); `OstojaApp`'s live factories are
       optional; Roboto is bundled (`fonts:` in `apps/mobile/pubspec.yaml`, Apache-2.0) on Android too.
    2. **development-setup.md:** how to build and open the web app (`just web` then `just proxy`, or
       `just web-fake`), and Chrome for `just check-web`.
    3. **Roadmap:** the M7b web-build item marked done.
  - Done when: `just check` is green, and the docs name no host, token, e-mail, id or caption.

- [x] **T11: Feature-review clean-ups**
  - Traces: feature review
  - Files: `apps/mobile/lib/entry/flutter/home/home_screen.dart`, `docs/roadmap.md`, `justfile`, `apps/mobile/lib/entry/flutter/ui/layout.dart`, `apps/mobile/web/manifest.json`
  - Test first: none for the comment, docs, recipe label and manifest; for the 600 dp constant, the existing `layout_test.dart` cases (599 → 2, 600 → 3) must stay green.
  - Steps:
    1. `home_screen.dart:6`: the doc comment says the tabs sit "behind a navigation bar"; make it say a navigation bar, or a rail in a wide window (feature review Important 1).
    2. `docs/roadmap.md` M7b: the T9 browser check is done; only `just ux` and the merge are pending (Minor 1).
    3. `justfile` `ci`: the "just check took N s" line now includes `just check-web`; take the time and print it before `just check-web` runs (Minor 2).
    4. `layout.dart`: name the 600 dp narrow-list breakpoint as a constant beside the others (Minor 3).
    5. `web/manifest.json`: drop `"orientation": "portrait-primary"` (Minor 4).
  - Done when: `just check` and `just check-web` are green.

- [x] **T12: Superseded note in email-sign-in design (sign-in help text)**
  - Traces: consistency review
  - Files: `docs/sdd/design/email-sign-in.md`
  - Test first: none, because this is a spec note.
  - Steps: after the "Revoke hint" bullet of §5.5 (around line 267), whose statement reads "the footer, shown in both
    modes, becomes: "Signing in with e-mail adds an access token named `Ostoja · <id>` to your Supla Cloud account
    (Security → Personal access tokens). ..."", add the plan-task note (references/templates/common.md, "Superseded
    statements"): what holds now is "Security > Personal access tokens" (ASCII ">" instead of "→") on every platform,
    because Roboto has no arrow glyph and the web build's fallback-font fetch is same-origin and 404s (web-build design
    §5.7; review.md T6 fix). Write it with the Edit tool, never a shell command; if the claim guard refuses the write,
    stop and report it without retrying.
  - Done when: the note is in place and `just check` is green.

- [x] **T13: Superseded note in mobile-app-foundation design (CI runs check-web)**
  - Traces: consistency review
  - Files: `docs/sdd/design/mobile-app-foundation.md`
  - Test first: none, because this is a spec note.
  - Steps: after the §5.5 statement "CI (`.github/workflows/`): on every push run `just check`, gitleaks and `trivy fs`"
    (and its feedback-loop table), add the plan-task note: CI also runs `just check-web` (the web build and the Chrome
    tests in `apps/mobile/test/web`, reported as `junit-web.xml`), as the cloud-proxy note on `just check` did. Edit
    tool only; if the claim guard refuses, stop and report.
  - Done when: the note is in place and `just check` is green.

Feature review: PASS — 98bd53f
Consistency review: PASS — 98bd53f
