# Design — web-build

Status: approved
Approved-by: Łukasz Sawicki · 2026-12-14
Reads: docs/sdd/psp.md, docs/sdd/research/2026-12-13-web-and-management/research.md,
docs/sdd/research/2026-12-13-web-and-management/work-breakdown.md, docs/sdd/design/cloud-proxy.md,
docs/sdd/design/mobile-app-foundation.md, docs/sdd/design/email-sign-in.md, docs/sdd/design/sensor-history.md,
docs/sdd/design/live-updates.md, docs/sdd/design/ux-refresh.md, docs/sdd/design/scenes-groups-schedules.md,
docs/sdd/design/cloud-schedules.md, docs/adr/0005-flutter-app-structure-and-rest-client.md,
docs/adr/0009-on-device-history-store-file-per-channel.md, docs/adr/0010-ostoja-ui-kit-and-theme.md,
docs/adr/0011-golden-tests-with-alchemist.md, docs/adr/0015-email-sign-in-creates-own-pat.md,
docs/adr/0021-live-values-over-srpc-trusting-supla-ca.md, docs/adr/0022-web-build-through-local-same-origin-proxy.md

## 1. Problem

The engineer wants the web UI before the self-hosted cloud (M8): "first proxy then own cloud but it will come later
and I want the web UI earlier". `cloud-proxy` gives a same-origin route to the hosted cloud (ADR-0022), but the app
has no web target. `apps/mobile/web/` does not exist, `main.dart` wires the SRPC client, a file history store and
`flutter_secure_storage`, and the app calls `https://<host>/api/...` directly, which the browser blocks (research
K1, K9). The layout is a phone layout: a bottom bar, and lists in a grid of two columns below 600 dp and three from
600 dp, which leaves a desktop window mostly empty (GitHub #28).

## 2. Goals and non-goals

Goals:

- **G1: today's app in a browser.** A web build of today's app (channels, groups, scenes, schedules, history, e-mail
  and token sign-in) works when served by `just proxy` and opened at `http://127.0.0.1:8080`.
- **G2: every request through the proxy.** Each cloud request goes to `<page origin>/cloud/<host>/api/...`; the app's
  domain and use cases still see the account's real cloud URL.
- **G3: the token lasts as long as the tab.** The token lives in the tab's session storage and the history in the page's
  memory, so closing the tab ends both (a browser that restores tabs after a restart may bring the token back,
  5.3). The only thing kept longer is the install id, which is not secret.
- **G4: one origin.** The page loads nothing from another origin and its Content-Security-Policy allows only
  `'self'`.
- **G5: a wide layout.** From 840 dp wide the app shows a navigation rail and wider card grids; below that it looks
  as today.
- **G6: checked in CI.** The web build and its browser-only adapters are built and tested by `just check-web`, which
  CI runs; `just web-fake` runs the web build against the fake cloud.

> Superseded by management-read-views design §11 · 2026-12-23: G3 — the theme choice is kept longer too, in local
> storage; it is not secret either (management-read-views design §5.7).

Non-goals:

- Live updates in the browser: SRPC has no browser transport (research K9); the web build polls as the app does
  without SRPC.
- Management features (later M7b packages), a public deployment (ADR-0022), a WebAssembly build, an installable PWA
  with offline use.
- "Other server" and self-hosted clouds on the web: the proxy reaches `*.supla.org` only (ADR-0022).
- A detail pane beside the list on wide screens (option 3 in the dialogue).

## 3. Constraints

- Flutter 3.47.9 (`.flutter-version`), JavaScript output (`dart2js`); `dart:io` compiles to JavaScript but throws at
  run time, so web code paths must not use it (checked: a program importing `dart:io` compiles with
  `dart compile js`).
- `path_provider` has no web support; `flutter_secure_storage` on the web is experimental and keeps its key next to
  the ciphertext (K9).
- The proxy (ADR-0022): `127.0.0.1` only, `/cloud/<host>/api/...` for `cloud.supla.org` and `*.supla.org` only, the
  page on the same origin, `Cache-Control: no-store` on every `/cloud/` answer, `X-Frame-Options: DENY` on every
  answer.
- Clean Architecture (approach B, ADR-0005); `architecture_test.dart` keeps Flutter, `package:http`, `dart:io` and
  `entry/` out of `domain/` and `use_cases/`.
- `just check` keeps its one-minute target (mobile-app-foundation G5); the engineer chose to keep it free of a
  browser too (§4).
- Licence GPL-3.0-or-later (ADR-0019); a bundled font must have a GPL-compatible licence.

## 4. Options considered

Asked one by one; chosen in **bold**:

- Token storage: **session storage** (one tab's storage: survives reloads, gone when the tab closes), memory only
  (sign in after every reload), or `flutter_secure_storage` on the web (survives restarts; its key sits next to the
  ciphertext).
- History store: **memory only**, IndexedDB (kept across sessions, new dependency), or local storage (about 5 MB).
- Wide layout: width cap only, **rail and wider grid from 840 dp**, or rail, grid and a detail pane.
- Browser-only code: build check and manual run, **plus `flutter test --platform chrome` tests**, or plus an
  end-to-end browser test with chromedriver.
- Third-party requests: **same origin only** (CanvasKit served locally, Roboto bundled, CSP `'self'`), allow Google's
  CDN in the CSP, or no CSP.

Wiring (chosen: **1**):

1. **A separate web entry point and a rewriting HTTP client.** `lib/main_web.dart` wires web adapters and passes both
   cloud adapters an `http.Client` that rewrites the URL. No domain change; the web build never imports the SRPC
   client or the file store.
2. One `main.dart` with conditional imports: one entry point, but stub files that are harder to read and test.
3. A transport URL in `CloudAccount`: explicit, but changes the domain and every sign-in check for the web only.

Where the browser checks run (confirmed by the engineer on 2026-12-14 after review): in `just check` (every
developer needs Chrome, and `just check` grows by about a minute) or **in a separate `just check-web`, run by CI and
by tasks that touch web code**.

Which hosts the web client rewrites: only those `CloudHostRule` allows, through a path dependency on `ostoja_proxy`
(**chosen**: a refused cloud fails at once with `NotReachable`, and the rule has one copy), or every `https` host,
leaving the refusal to the proxy (no new dependency, but the proxy's 403 reaches the app as `Unauthorized`, which
signs the user out with a misleading reason).

## 5. Chosen design

ADRs: [ADR-0023](../../adr/0023-web-build-keeps-session-only-state-on-one-origin.md) (accepted).
![web-wiring](../diagrams/web-build/web-wiring.svg)

Source: [web-wiring.puml](../diagrams/web-build/web-wiring.puml) (C4 component).

### 5.1 Web entry point (`lib/main_web.dart`)

A second composition root beside `main.dart`, built by `just web`
(`flutter build web -t lib/main_web.dart --no-web-resources-cdn --release`). It runs `OstojaApp` with:

- `store`: `SessionAccessTokenStore` (5.3);
- `clientFactory`: `restClientFactoryWith(newHttpClient)`, a new function in `entry/config/app.dart` that builds the
  same `CloudClient` record as `restClientFactory` but gives `SuplaCloudRestClient` the `http.Client` it is handed;
  `restClientFactory` becomes `restClientFactoryWith(http.Client.new)`. The web build hands it a new
  `ProxyRoutingClient` (5.2) per account, so there is still one client per account;
- `passwordSignInFactory`: `SuplaPasswordSignInClient(httpClient: ProxyRoutingClient(...), allowCleartext: false)`;
- `historyStoreFactory`: `MemoryHistoryStore.new` (5.4);
- `liveIdentityStore`: `NoLiveIdentityStore`, and no live factories (5.5);
- `allowCleartext: false` and `allowOtherServer: false` (5.6).

`main.dart` passes the same arguments as today under the same names, so the Android build wires exactly as before.

### 5.2 URL rewriting (`ProxyRoutingClient`)

An `http.BaseClient` in `entry/adapters/web/proxy_routing_client.dart` wrapping an inner `http.Client` (the browser
client in the web build). For each request:

- An `https` URL with no user info, no port other than 443, and a host that passes `CloudHostRule` becomes
  `<origin>/cloud/<host><path>?<query>`, with path and query copied unchanged (still encoded). `CloudHostRule` is the
  proxy's own class, imported from `ostoja_proxy` so the rule has one copy. `<origin>` is the page origin
  (`Uri.base`), given at construction.
- Any other URL is refused before a request with `http.ClientException`, which the adapters already map to
  `NotReachable` ("The cloud is not reachable.").
- Method, headers and body are copied. `close()` closes the inner client.
- `http_errors.dart` is unchanged: a browser network failure is an `http.ClientException`, a timeout a
  `TimeoutException`. Its `on SocketException` and `on HandshakeException` clauses import `dart:io`; under dart2js
  they never match, which a Chrome test checks (§8, §12).

Domain, use cases, `DecodeCloudAccount`, the "Sign in to <host>?" confirmation and the `sameCloud` checks see the real
`https://<host>` URL.

### 5.3 Token and install id (`SessionAccessTokenStore`)

`entry/adapters/web/session_access_token_store.dart` implements `AccessTokenStore` over a small `KeyValueStorage`
interface (`read`, `write`, `delete`), with two implementations in `entry/adapters/web/browser_storage.dart` over
`package:web`: `window.sessionStorage` and `window.localStorage`.

- The base URL and token go to session storage under the phone's keys (`ostoja.baseUrl`, `ostoja.token`); `clear()`
  deletes them.
- `installId()` reads or creates `ostoja.installId` in local storage (8 hex characters from a secure random source,
  as on the phone). `clear()` keeps it, so each e-mail sign-in in this browser still deletes the earlier
  `Ostoja · <install id>` PAT (ADR-0021, E-mail sign-in flow); clearing the site's data in the browser removes it.
- Storage exceptions (storage blocked, quota) propagate, as `SecureAccessTokenStore`'s do. A failing `installId()`
  fails the e-mail sign-in before any PAT is created; a failing save makes `SignInWithPassword` delete the new PAT,
  as on the phone; both show the sign-in screen's usual error.

Lifetime, as browsers implement session storage:

- It belongs to one tab. Reloading keeps it; closing the tab ends the sign-in. A new tab opened by typing the address
  starts signed out; a tab opened from the app's own page by the browser's "duplicate" gets a copy.
- An e-mail sign-in in a second tab deletes the install's earlier PATs, which include the first tab's. The first tab's
  next request gets 401 and it signs out as when access is revoked. A token sign-in in a second tab leaves the first
  alone.
- A browser set to restore tabs after a restart (Chrome "Continue where you left off", Firefox session restore) keeps
  session storage in the profile on disk and restores the tab signed in.
- A PAT whose tab closed without sign-out stays on the account until the next e-mail sign-in in the same browser
  deletes it, or until the user revokes it in the Supla web UI.

### 5.4 History (`MemoryHistoryStore`)

`entry/adapters/web/memory_history_store.dart` implements `HistoryStore` with a map per channel id, keeping the
function with the samples. `read` returns null for an unknown channel or another function; `write` with an empty
list deletes the channel's entry; `retain` drops other channels; `clear` empties the map and ignores later writes,
as `FileHistoryStore` does. Sync, pruning and the 30-day window stay in the use cases, so a chart opened in a new
session downloads that channel's logs again.

### 5.5 No live updates

- `OstojaApp`'s `liveRegistrationFactory` and `liveSourceFactory` become optional, together (an assertion refuses one
  without the other). `liveIdentityStore` stays required.
- Without the factories, the e-mail sign-in does not run `RegisterLiveUpdates` (no client-app registration, no
  second password send, no Supla e-mail), no `LiveController` is created, and every list polls at 10 s as it does
  today while SRPC is not connected.
- The web build passes `NoLiveIdentityStore` (`entry/adapters/web/no_live_identity_store.dart`): it reads no identity
  and its `clearIdentity()` does nothing, so `SignOut` and its three steps are unchanged.

### 5.6 Sign-in on the web

`OstojaApp` takes `allowOtherServer` (default true) and passes it to the sign-in screen. With false, the screen shows
"Server: cloud.supla.org" without the "Other server" button: the e-mail form signs in at `cloud.supla.org`, and the
token form takes any token, whose cloud then has to pass 5.2; a token for a cloud outside `*.supla.org` ends in
`NotReachable` at verification. The sign-in texts stay as they are, including the hint that mentions "this phone".

### 5.7 Same origin (`apps/mobile/web/`)

- `flutter create --platforms web` adds `apps/mobile/web/` (index.html, manifest, icons); the manifest gets the app
  name and colours, and no service worker is registered.
- `index.html` carries a CSP `<meta>`: `default-src 'self'; script-src 'self' 'wasm-unsafe-eval'; style-src 'self'
  'unsafe-inline'; img-src 'self' data: blob:; font-src 'self' data:; connect-src 'self'; object-src 'none';
  base-uri 'self'; form-action 'none'`. `frame-ancestors` cannot be set by `<meta>`; the proxy's
  `X-Frame-Options: DENY` covers it. The plan fixes the exact list by running the build in Chrome until the console
  shows no CSP violation.
- `--no-web-resources-cdn` puts CanvasKit in the build. Roboto (regular, medium, bold) is bundled as the font family
  `Roboto` in `pubspec.yaml`, so the web engine does not fetch it.
- For a character outside Roboto (an emoji in a caption) the engine looks for a fallback font. A custom
  `web/flutter_bootstrap.js` template (Flutter's `{{flutter_js}}` and `{{flutter_build_config}}` placeholders, then
  `_flutter.loader.load({config: {fontFallbackBaseUrl: '/font-fallback/'}})`) is built into a same-origin file, so
  the setting needs no inline script and fits `script-src 'self'`. The proxy answers `/font-fallback/...` with 404:
  the character shows as an empty box, and no request leaves the origin or breaks the CSP. `index.html` only loads
  `flutter_bootstrap.js` with `<script src>`.

> Superseded by ostoja-branding design §11 · 2026-12-29: of Roboto only the regular weight is bundled, as the last
> fallback; Inter and Space Grotesk are bundled too. The engine looks for a fallback font for a character outside all
> three (ostoja-branding design §5.3).

### 5.8 Wide layout

"Wide" means the window is at least 840 dp wide (`MediaQuery.sizeOf(context).width`), whatever part of it a screen
gets. All widths are logical pixels (dp).

- **`HomeScreen`.** In a wide window a `NavigationRail` on the left replaces the bottom `NavigationBar`, with the same
  four destinations, order and `shown` handling. Otherwise the bar stays.
- **Channels, Groups and Scenes.** Each list keeps its own row rules (the channel list: a card with buttons takes a
  row of its own and a short last row keeps the column width; the group and scene lists fill a short row with empty
  space). Only the column count changes. Not wide: 2 when the list's `LayoutBuilder` width is below 600 dp, 3 from
  600 dp, as today. Wide: `((w - 32 + 8) / (240 + 8)).floor()` clamped to 3..6, where `w` is the list's
  `LayoutBuilder` width (the window minus the rail), 32 the side padding and 8 the gap.
- **Schedules.** In a wide window: one column of cards, at most 720 dp wide and centred. Otherwise as today.
- **Channel screens** (cover, light, thermostat, schedule, meter, history): in a wide window at most 720 dp wide and
  centred. Otherwise as today.
- The numbers are constants in `entry/flutter/ui/layout.dart`.

> Superseded by management-read-views design §11 · 2026-12-23: the rail and the bar have five destinations; the fifth,
> Manage, has no poll, so no `shown` handling (management-read-views design §5.4).

The rule applies to every platform, so an Android tablet or a phone in landscape wider than 840 dp gets it too.

### 5.9 Commands

- `just web`: `cd apps/mobile && flutter build web -t lib/main_web.dart --no-web-resources-cdn --release`.
- `just check-web`: `just web`, then `cd apps/mobile && flutter test --platform chrome test/web`. CI runs it from
  `just ci`, with the JSON report in `apps/mobile/build/test-results/results-web.json` (so it does not overwrite
  `just check`'s) converted to `junit-web.xml` and uploaded with the others. A plan task that changes web code runs
  it besides `just check`.
- `just web-fake`: builds the web app, starts the fake cloud with `--advertise-url https://fake.supla.org` and the
  proxy with `--web-dir apps/mobile/build/web --dev-upstream http://127.0.0.1:<fake port>`, prints the fake's e-mail,
  password and the proxy URL, and stops both on exit. The fake cloud is unchanged.
- `just check` is unchanged; the VM tests of the new adapters run in it as `test/unit` and `test/widget` tests.

## 6. Architecture

Approach B (clean), as ADR-0005.

| Element | Layer and directory |
| --- | --- |
| `main_web.dart` | composition root for the web, `apps/mobile/lib/` |
| `ProxyRoutingClient`, `SessionAccessTokenStore`, `KeyValueStorage` and its browser implementations, `MemoryHistoryStore`, `NoLiveIdentityStore` | adapters, `lib/entry/adapters/web/` |
| `OstojaApp` optional live factories, `allowOtherServer` | config, `lib/entry/config/app.dart` |
| "Other server" hidden | Flutter, `lib/entry/flutter/sign_in/` |
| `HomeScreen` rail, list grids, `layout.dart` | Flutter, `lib/entry/flutter/home/`, the list and channel screens, `lib/entry/flutter/ui/` |
| `apps/mobile/web/` | web shell (index.html with CSP, manifest) |
| `test/web/` | Chrome-only tests of `browser_storage.dart` |
| `ostoja_proxy` and `web` dependencies | `apps/mobile/pubspec.yaml` (`ostoja_proxy` by path, in the workspace) |

No domain entity, port or use case changes. Only `browser_storage.dart` imports `package:web`, and only
`main_web.dart` imports it; `MemoryHistoryStore`, `NoLiveIdentityStore` and `ProxyRoutingClient` use no browser API
and are tested on the VM.

## 7. Security-relevant surface

- **Trust boundaries (web build).** Browser ↔ proxy over loopback HTTP on the same origin; proxy ↔ Supla Cloud over
  HTTPS with the proxy's system trust store (ADR-0022). The browser's storage for origin `127.0.0.1:8080` is a new
  place where the token is kept.
- **Token in the browser.** The PAT (ten scopes) sits in session storage. Any script running in that origin can read
  it; the CSP (5.7) keeps scripts to the build's own files, and `connect-src 'self'` keeps a script from sending it
  anywhere but the proxy, which forwards only to `*.supla.org`.
- **Password.** Typed into the page, sent once to `/cloud/cloud.supla.org/api/webapp-auth` over loopback HTTP to the
  proxy, and never stored. Unlike the phone, it is not sent a second time for SRPC.
- **Session end.** Closing the tab drops the token but not the PAT on the account; a browser that restores tabs
  keeps the token in the profile on disk (5.3).
- **Origins.** `http://127.0.0.1:8080` and `http://localhost:8080` are different origins, each with its own storage
  and install id, so each leaves its own `Ostoja · <install id>` PAT.
- **Install id** in local storage: not secret; it names the PAT.
- **History** in memory only; channel captions and values are not written to browser storage.
- **Other origins.** None are contacted (5.7), so no third party learns that the app was opened.
- **PSP data:** the token, the password and the account's channel data, as for the phone; the PSP §2 context gains a
  browser on the user's machine as a client.

> Superseded by management-token design §11 · 2026-12-23: the PAT has the fourteen scopes of ADR-0024 and can also read
> devices, client apps, access IDs with passwords, and the account.
>
> Superseded by management-token design §11 · 2026-12-23: the password is also sent once per management unlock, to the
> account's own cloud through the proxy (management-token design §5.6).

## 8. Testing approach

| What | How |
| --- | --- |
| `ProxyRoutingClient` | Unit (VM) with `MockClient`: allowed host rewritten with path and encoded query kept; method, headers and body copied; `http`, another host, user info and port 444 refused before any request |
| `MemoryHistoryStore` | Unit (VM): read, other function, retain, clear and a late write, as `FileHistoryStore`'s tests |
| `SessionAccessTokenStore` | Unit (VM) over an in-memory `KeyValueStorage`: save, read, clear, install id kept after clear, storage failure |
| Browser storage | `flutter test --platform chrome test/web`: session and local storage round trip; `clear()` deletes the token and keeps the install id |
| Errors in the browser | `flutter test --platform chrome test/web`: a request that fails in the browser, sent through `sendMapped`, gives `NotReachable` |
| Optional live wiring | Widget: `OstojaApp` without live factories signs in by e-mail without registration, creates no `LiveController` and signs out; one factory without the other fails the assertion |
| No "Other server" | Widget: hidden with `allowOtherServer: false`, shown by default |
| Wide layout | Widget and golden, by window width: 599 and 600 dp (2 and 3 columns, bar), 839 dp (bar, 3 columns, Schedules full width), 840 dp (rail, 3 columns), 1600 dp (rail, 6 columns); Schedules and a channel screen capped at 720 dp only in a wide window |
| Web build | `just check-web` in CI; `architecture_test.dart` still passes |
| Same origin | Manual in the plan: `just web-fake`, open in Chrome, sign in by e-mail, go through the four tabs, open a channel and a chart, sign out, sign in with a token; no CSP violation and no request to another origin in the network panel |
| Android | `just check` and `just ux` as today |

> Superseded by management-read-views design §11 · 2026-12-23: the Same origin row goes through five tabs.

## 9. Open questions

None.

## 10. Behaviour changes and consequences

- **Live-update factories in `OstojaApp`.** Required before, optional together now. Relied on by `main.dart`,
  `test/widget/app_test.dart` and `patrol_test/app_test.dart`, which pass both as today, so the Android build behaves
  as before.
- **Layout in a window from 840 dp wide.** Before: a bottom bar and three columns from 600 dp; the Schedules list
  and channel screens took the full width. Now: a rail, 3 to 6 columns, and Schedules and channel screens capped at
  720 dp. Relied on by Android tablets and landscape phones wider than 840 dp, which get the wide layout too; golden
  tests add the wide sizes. In a narrower window nothing changes.
- **Font.** Material's `Roboto` came from the system on Android (a variable font); the bundled `Roboto` in three
  static weights (regular, medium, bold, the only ones the app uses) is used on all platforms now. The typeface is
  the same, so this is not the "custom fonts" ux-refresh §2 rules out; the APK grows by the three font files, and
  golden images are regenerated if they change.

  > Superseded by ostoja-branding design §11 · 2026-12-29: Inter and Space Grotesk are used on all platforms, with
  > Roboto Regular as the fallback (ostoja-branding design §5.3).
- **CI.** `just ci` also runs `just check-web`, adding about a minute and needing Chrome on the runner
  (`CHROME_EXECUTABLE` if it is not found). `just check` is unchanged.
- **App package dependencies.** `apps/mobile` depends on `ostoja_proxy` (path) for `CloudHostRule` and on
  `package:web`; the root `pubspec.lock` changes.
- **Web sign-in differs from the phone's.** On the web an e-mail sign-in does not register for SRPC, the sign-in
  ends with the tab, an e-mail sign-in in a second tab signs the first out, and there is no "Other server". Relied on
  by nobody yet: the web build is new.

## 11. Effect on existing specs

| Artifact | Section | Statement | Kind | What holds now |
| --- | --- | --- | --- | --- |
| docs/adr/0005-flutter-app-structure-and-rest-client.md | Decision | "`main.dart` is the composition root." | stale | `main.dart` for Android and `main_web.dart` for the web are the two composition roots (web-build §5.1) (ADR, not annotated) |
| docs/adr/0009-on-device-history-store-file-per-channel.md | Decision | "History is stored behind the `HistoryStore` port by `FileHistoryStore`: one JSON file per channel, `<app support directory>/history/<channelId>.json`, …" | stale | On Android; the web build keeps history in memory for the session (`MemoryHistoryStore`, ADR-0023) (ADR, not annotated) |
| docs/adr/0021-live-values-over-srpc-trusting-supla-ca.md | Decision, Session | "The PAT stays until the user signs out, revokes it, or the start check fails." | stale | On Android; on the web it also ends when the tab closes, and an e-mail sign-in in another tab revokes it (ADR-0023) (ADR, not annotated) |
| docs/adr/0021-live-values-over-srpc-trusting-supla-ca.md | Decision, E-mail sign-in flow | "Then it sends the password once more, to register the install over SRPC (variant D), …" | stale | On Android; the web build does not register and sends the password once (web-build §5.5) (ADR, not annotated) |
| docs/adr/0021-live-values-over-srpc-trusting-supla-ca.md | Decision, What the phone keeps | "The PAT; and, for registered installs, the SRPC host, the e-mail, a GUID and an AuthKey … in secure storage." | stale | On Android; the web build keeps the PAT in session storage and no SRPC identity (ADR-0023) (ADR, not annotated) |
| docs/adr/0022-web-build-through-local-same-origin-proxy.md | Consequences | "The app maps each cloud URL to `<origin>/cloud/<host>` in one place (web-build package); the mobile build does not change." | stale | The mapping is in one place (`ProxyRoutingClient`), but the shared code changes too: optional live factories, `allowOtherServer`, the wide layout, the bundled Roboto and two dependencies (web-build §10) (ADR, not annotated) |
| docs/sdd/design/mobile-app-foundation.md | 5.1 Repository layout | the tree and its `justfile` line (`check, ux, live, …`) | stale | `apps/mobile/web/` is added, and the justfile gains `web`, `check-web` and `web-fake` (web-build §5.7, §5.9) |
| docs/sdd/design/mobile-app-foundation.md | 6. Architecture | "`main.dart` constructs the adapters and use cases and hands them to the controllers." and the Entry / Config row "composition root (`main.dart` wiring)" | stale | `main_web.dart` is a second composition root for the web build (web-build §5.1) |
| docs/sdd/design/mobile-app-foundation.md | 7. Security-relevant surface | "**Trust boundaries:** phone ↔ Supla Cloud over HTTPS with the platform's default certificate and hostname validation …" | stale | For the web build: browser ↔ proxy over loopback HTTP, proxy ↔ Supla Cloud over HTTPS (web-build §7) |
| docs/sdd/design/email-sign-in.md | 2. Goals and non-goals, G2 | "The user stays signed in until they sign out, revoke access in Supla Cloud, or the session-start check fails" | stale | On Android; on the web the sign-in also ends when the tab closes, or when an e-mail sign-in in another tab revokes its PAT (web-build §5.3) |
| docs/sdd/design/email-sign-in.md | 5.1 | "kept in secure storage under `ostoja.installId`. `clear()` does not remove it, so sign-out keeps it, and uninstalling removes it (`allowBackup="false"`)." | stale | On Android; the web build keeps it in local storage, sign-out keeps it, clearing the site's data removes it (web-build §5.3) |
| docs/sdd/design/email-sign-in.md | 5.5 | "Server: the line "Server: cloud.supla.org" with an "Other server" button." | stale | The web build shows the line without the button (web-build §5.6) |
| docs/sdd/design/email-sign-in.md | 7. Security-relevant surface | "phone ↔ the sign-in server over HTTPS, with platform certificate validation as today" | stale | For the web build: browser ↔ proxy over loopback HTTP, proxy ↔ sign-in server over HTTPS (web-build §7) |
| docs/sdd/design/sensor-history.md | 5.3 | "`app.dart` creates one `FileHistoryStore` per signed-in session" and "`main.dart` resolves the directory with `path_provider`" | stale | On Android; the web build creates a `MemoryHistoryStore` per session and resolves no directory (web-build §5.4) |
| docs/sdd/design/live-updates.md | 2. Goals and non-goals, G3 | "Each e-mail sign-in registers the install as a new Supla client app, with the password the user just typed" | stale | On Android; a web e-mail sign-in does not register (web-build §5.5) |
| docs/sdd/design/live-updates.md | 5.2 | "`SignInController` calls it right after `SignInWithPassword` succeeds" | stale | Only when `OstojaApp` has the live factories; the web build has none (web-build §5.5) |
| docs/sdd/design/live-updates.md | 5.5 Flutter: `LiveController` and polling | "`LiveController` …: one per signed-in session, created by `OstojaApp` next to the `ChannelListController`" | stale | Only when `OstojaApp` has the live factories (web-build §5.5) |
| docs/sdd/threats/cloud-proxy.md | P5 | "**The browser keeping a token or channel data on disk.** … Covered by `Cache-Control: no-store` on every `/cloud/` answer" | stale | `no-store` covers the HTTP cache only; a browser that restores tabs keeps the web build's session storage, with the PAT, in the profile on disk (web-build §5.3, ADR-0023); the web-build threat model takes this over |
| docs/sdd/design/ux-refresh.md | 2. Goals and non-goals, note | "the signed-in home has a navigation bar with Channels, Groups and Scenes; the push routes stay" (with cloud-schedules' Schedules) | stale | In a window narrower than 840 dp; in a window at least 840 dp wide a navigation rail with the same destinations replaces the bar (web-build §5.8) |
| docs/sdd/design/ux-refresh.md | 5.3 | "a grid of `ChannelCard`s, two columns below 600 dp width and three from 600 dp" | contradiction | Two below 600 dp and three from 600 dp of list width, as today; in a window at least 840 dp wide, as many 240 dp columns as fit, 3 to 6 (web-build §5.8) |
| docs/sdd/design/scenes-groups-schedules.md | 5.3 Navigation and polling | "It has a Material 3 `NavigationBar` with Channels, Groups and Scenes, and an `IndexedStack` of the three tab screens." | stale | In a window narrower than 840 dp; in a window at least 840 dp wide a `NavigationRail` with the same destinations replaces the bar (web-build §5.8) |

## 12. Assumptions

- Bundling a font family named `Roboto` stops the web engine from fetching Roboto from `fonts.gstatic.com`.
- `--no-web-resources-cdn` puts every engine file (CanvasKit) in `build/web`, so no request leaves the origin.
- The CSP in 5.7 is enough for the CanvasKit renderer of Flutter 3.47.9 in Chrome and Firefox.
- Roboto's licence (SIL OFL 1.1) is compatible with distributing it in a GPL-3.0-or-later app.
- `flutter test --platform chrome` runs on the CI runner's preinstalled Chrome.
- Under dart2js the `on SocketException` and `on HandshakeException` clauses in `http_errors.dart` never match a
  browser error and do not throw (checked by the Chrome test in §8).
- The engine's `fontFallbackBaseUrl` setting of Flutter 3.47.9, passed by the custom `flutter_bootstrap.js`, makes
  every fallback-font fetch go to the given same-origin path.
