# Design — web-build

Status: draft
Reads: docs/sdd/psp.md, docs/sdd/research/2026-12-13-web-and-management/research.md,
docs/sdd/research/2026-12-13-web-and-management/work-breakdown.md, docs/sdd/design/cloud-proxy.md,
docs/sdd/design/email-sign-in.md, docs/sdd/design/sensor-history.md, docs/sdd/design/live-updates.md,
docs/sdd/design/ux-refresh.md, docs/adr/0002-mobile-app-uses-supla-cloud-rest-with-pat.md,
docs/adr/0005-flutter-app-structure-and-rest-client.md, docs/adr/0009-on-device-history-store-file-per-channel.md,
docs/adr/0010-ostoja-ui-kit-and-theme.md, docs/adr/0011-golden-tests-with-alchemist.md,
docs/adr/0015-email-sign-in-creates-own-pat.md, docs/adr/0022-web-build-through-local-same-origin-proxy.md

## 1. Problem

The engineer wants the web UI before the self-hosted cloud (M8): "first proxy then own cloud but it will come later
and I want the web UI earlier". `cloud-proxy` gives a same-origin route to the hosted cloud (ADR-0022), but the app
has no web target. `apps/mobile/web/` does not exist, `main.dart` wires the SRPC client, a file history store and
`flutter_secure_storage`, and the app calls `https://<host>/api/...` directly, which the browser blocks (research
K1, K9). The layout is a phone layout: a bottom bar and one column of cards (GitHub #28).

## 2. Goals and non-goals

Goals:

- **G1: today's app in a browser.** `flutter build web` produces a build of today's app (channels, groups, scenes,
  schedules, history, e-mail and token sign-in) that works when served by `just proxy` and opened at
  `http://127.0.0.1:8080`.
- **G2: every request through the proxy.** Each cloud request goes to `<page origin>/cloud/<host>/api/...`; the app's
  domain and use cases still see the account's real cloud URL.
- **G3: nothing beyond the session.** The token and the history live only as long as the browser session. The only
  thing kept longer is the install id, which is not secret.
- **G4: one origin.** The page loads nothing from another origin and its Content-Security-Policy allows only
  `'self'`.
- **G5: a wide layout.** From 840 px wide the app shows a navigation rail and a card grid; below that it looks as
  today.
- **G6: checked like the rest.** The web build and its browser-only adapters are built and tested by `just check` and
  CI, and `just web-fake` runs the web build against the fake cloud.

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
- Licence GPL-3.0-or-later (ADR-0019); a bundled font must have a GPL-compatible licence.

## 4. Options considered

Storage of the token (asked one by one; chosen in **bold**):

- **Session storage** (survives reloads, gone with the browser session), memory only (sign in after every reload), or
  `flutter_secure_storage` on the web (survives restarts; its encryption key sits next to the ciphertext).

History store: **memory only**, IndexedDB (kept across sessions, new dependency), or local storage (about 5 MB).

Wide layout: width cap only, **rail and card grid from 840 px**, or rail, grid and a detail pane.

Browser-only code: build check and manual run, **plus `flutter test --platform chrome` tests**, or plus an end-to-end
browser test with chromedriver.

Third-party requests: **same origin only** (CanvasKit served locally, Roboto bundled, CSP `'self'`), allow Google's
CDN in the CSP, or no CSP.

Wiring (chosen: **1**):

1. **A separate web entry point and a rewriting HTTP client.** `lib/main_web.dart` wires web adapters and passes both
   cloud adapters an `http.Client` that rewrites the URL. No domain change; the web build never imports the SRPC
   client or the file store.
2. One `main.dart` with conditional imports: one entry point, but stub files that are harder to read and test.
3. A transport URL in `CloudAccount`: explicit, but changes the domain and every sign-in check for the web only.

## 5. Chosen design

ADRs: [ADR-0023](../../adr/0023-web-build-keeps-session-only-state-on-one-origin.md) (proposed).
Diagram: [web-wiring](../diagrams/web-build/web-wiring.svg) (C4 component, source `web-wiring.puml`).

### 5.1 Web entry point (`lib/main_web.dart`)

`flutter build web -t lib/main_web.dart --no-web-resources-cdn --release` builds it (`just web`). It runs
`OstojaApp` with:

- `store`: `SessionAccessTokenStore` (5.3);
- `clientFactory`: `restClientFactory` with `httpClient: ProxyRoutingClient(...)` (5.2), one per account as now;
- `passwordSignInFactory`: `SuplaPasswordSignInClient(httpClient: ProxyRoutingClient(...), allowCleartext: false)`;
- `historyStoreFactory`: `MemoryHistoryStore.new` (5.4);
- no live-update factories and no live identity store (5.5);
- `allowCleartext: false` and `allowOtherServer: false` (5.6).

`main.dart` is unchanged apart from passing the live factories under their new optional names, so the Android build
behaves as before.

### 5.2 URL rewriting (`ProxyRoutingClient`)

An `http.BaseClient` in `entry/adapters/web/proxy_routing_client.dart` wrapping an inner `http.Client` (the browser
client in the web build). For each request:

- An `https` URL whose host passes the proxy's `CloudHostRule` (the same class, imported from `ostoja_proxy`, so the
  rule has one copy) and has no user info and no explicit port other than 443 becomes
  `<origin>/cloud/<host><path>?<query>`, with path and query copied unchanged (still encoded). `<origin>` is
  `Uri.base`'s origin, given at construction.
- Any other URL is refused before a request with `http.ClientException`, which the adapters already map to
  `NotReachable` ("The cloud is not reachable.").
- Method, headers and body are copied; `http_errors.dart` is unchanged (a browser network failure is an
  `http.ClientException`, a timeout a `TimeoutException`).

Domain, use cases, `DecodeCloudAccount`, the "Sign in to <host>?" confirmation and `sameCloud` checks see the real
`https://<host>` URL. `SuplaCloudRestClient` gains an optional `httpClient` in `restClientFactory`'s path (it already
takes one in its constructor).

### 5.3 Token and install id (`SessionAccessTokenStore`)

`entry/adapters/web/session_access_token_store.dart` implements `AccessTokenStore` over a small `KeyValueStorage`
interface (`read`, `write`, `delete`), with two implementations in `entry/adapters/web/browser_storage.dart` over
`package:web`: `window.sessionStorage` and `window.localStorage`.

- The base URL and token go to session storage under the same keys as the phone (`ostoja.baseUrl`,
  `ostoja.token`); sign-out deletes them.
- `installId()` reads or creates `ostoja.installId` in local storage (random, as on the phone), so it survives the
  session and sign-out, and each e-mail sign-in in this browser still deletes the earlier `Ostoja · <install id>` PAT
  (ADR-0015).
- A failing storage call (storage disabled, quota) becomes the store's existing failure, so `SaveAccessToken` deletes
  the new PAT as on the phone.

A PAT whose session ended without sign-out stays on the account until the next e-mail sign-in in the same browser, or
until the user revokes it in the Supla web UI.

### 5.4 History (`MemoryHistoryStore`)

`entry/adapters/web/memory_history_store.dart` implements `HistoryStore` with a map per channel id, keeping the
function with the samples. `read` returns null for an unknown channel or another function; `retain` drops other
channels; `clear` empties the map and ignores later writes, as `FileHistoryStore` does. Sync, pruning and the
30-day window stay in the use cases, so a chart opened in a new session downloads that channel's logs again.

### 5.5 No live updates

`OstojaApp`'s `liveIdentityStore`, `liveRegistrationFactory` and `liveSourceFactory` become optional together (an
assertion refuses a partial set). Without them, the e-mail sign-in does not run `RegisterLiveUpdates`, no
`LiveController` is created, `SignOut` has no live identity to clear, and every list polls at 10 s as it does today
when SRPC is not connected.

### 5.6 Sign-in on the web

`OstojaApp` takes `allowOtherServer` (default true). With false, the sign-in screen shows no "Other server" choice:
the e-mail form signs in at `cloud.supla.org` and the token form takes any token, whose cloud then has to pass 5.2.
A token for a non-`supla.org` cloud ends in `NotReachable` on the verification step.

### 5.7 Same origin (`apps/mobile/web/`)

- `flutter create --platforms web` adds `apps/mobile/web/` (index.html, manifest, icons); the manifest gets the app
  name and colours, and the default service worker is not registered.
- `index.html` carries a CSP `<meta>`: `default-src 'self'; script-src 'self' 'wasm-unsafe-eval'; style-src 'self'
  'unsafe-inline'; img-src 'self' data: blob:; font-src 'self' data:; connect-src 'self'; object-src 'none';
  base-uri 'self'; form-action 'none'` (`frame-ancestors` cannot be set by `<meta>`; the proxy's
  `X-Frame-Options: DENY` covers it). The exact list is fixed in the plan by running the build in Chrome with no CSP
  violation in the console.
- `--no-web-resources-cdn` puts CanvasKit in the build. Roboto (regular, medium, bold) is bundled as the font family
  `Roboto` in `pubspec.yaml`, so the web engine does not fetch it; characters outside Roboto show as empty boxes
  instead of a download from `fonts.gstatic.com`.

### 5.8 Wide layout

- `HomeScreen` uses a `LayoutBuilder`: from 840 px wide a `NavigationRail` on the left replaces the bottom
  `NavigationBar`, with the same four destinations, order and `shown` handling.
- The four list tabs lay their cards in a grid within each room section: columns of at least 320 px and at most
  420 px, as many as fit; the room headers span the width. Below 840 px they stay one column.
- Channel screens (cover, light, thermostat, schedule, meter, history) are centred at most 720 px wide.
- The widths are constants in `entry/flutter/ui/layout.dart`.

### 5.9 Commands

- `just web`: `cd apps/mobile && flutter build web -t lib/main_web.dart --no-web-resources-cdn --release`.
- `just web-fake`: builds the web app, starts the fake cloud with `--advertise-url https://fake.supla.org` and the
  proxy with `--web-dir apps/mobile/build/web --dev-upstream http://127.0.0.1:<fake port>`, prints the fake's e-mail,
  password and the proxy URL, and stops both on exit. The fake cloud is unchanged.
- `just check` adds the web build (`just web`) and `flutter test --platform chrome test/web`; `just ci` adds the
  Chrome tests to its JUnit reports.

## 6. Architecture

Approach B (clean), as ADR-0005.

| Element | Layer and directory |
| --- | --- |
| `main_web.dart` | entry point, `apps/mobile/lib/` |
| `ProxyRoutingClient`, `SessionAccessTokenStore`, `KeyValueStorage` and its browser implementations, `MemoryHistoryStore` | adapters, `lib/entry/adapters/web/` |
| `OstojaApp` optional live wiring, `allowOtherServer` | config, `lib/entry/config/app.dart` |
| "Other server" hidden | Flutter, `lib/entry/flutter/sign_in/` |
| `HomeScreen` rail, list grids, `layout.dart` | Flutter, `lib/entry/flutter/home/`, the list screens, `lib/entry/flutter/ui/` |
| `apps/mobile/web/` | web shell (index.html with CSP, manifest) |
| `ostoja_proxy` dependency for `CloudHostRule` | `apps/mobile/pubspec.yaml` (path, workspace) |

No domain entity, port or use case changes. `MemoryHistoryStore` uses no browser API and could be used anywhere;
only `browser_storage.dart` imports `package:web`, and only `main_web.dart` imports it.

## 7. Security-relevant surface

- **Token in the browser.** The PAT (ten scopes) sits in session storage of the `127.0.0.1:8080` origin. Any script
  running in that origin can read it; the CSP (5.7) keeps scripts to the build's own files and `connect-src 'self'`
  keeps a script from sending it anywhere but the proxy, which forwards only to `*.supla.org`.
- **Password.** Typed into the page, sent once to `/cloud/cloud.supla.org/api/webapp-auth` over loopback HTTP to the
  proxy, and never stored, as on the phone.
- **Session end.** Closing the browser drops the token but not the PAT on the account (5.3).
- **Install id** in local storage: not secret; it names the PAT.
- **History** in memory only; channel captions and values are not written to browser storage.
- **Other origins.** None are contacted (5.7), so no third party learns that the app was opened.
- **PSP data:** the token, the password and the account's channel data, as for the phone; the PSP §2 context gains a
  browser on the user's machine as a client.

## 8. Testing approach

| What | How |
| --- | --- |
| `ProxyRoutingClient` | Unit (VM) with `MockClient`: allowed host rewritten with path and encoded query kept; method, headers and body copied; `http`, another host, user info, port 444 refused before any request |
| `MemoryHistoryStore` | Unit (VM): read, other function, retain, clear and late write, as `FileHistoryStore`'s tests |
| `SessionAccessTokenStore` | Unit (VM) over an in-memory `KeyValueStorage`: save, read, delete, install id kept after delete, storage failure |
| Browser storage | `flutter test --platform chrome test/web`: session and local storage round trip, sign-out deletes the token and keeps the install id |
| Optional live wiring | Widget: `OstojaApp` without live factories signs in by e-mail without registration and polls at 10 s; a partial set fails the assertion |
| No "Other server" | Widget: hidden with `allowOtherServer: false`, shown by default |
| Wide layout | Widget and golden: rail from 840 px, bottom bar below; grid columns at 900 and 1400 px; channel screen capped at 720 px |
| Web build | `just web` in `just check` and CI; `architecture_test.dart` still passes |
| Same origin | Manual in the plan: `just web-fake`, open in Chrome, sign in by e-mail, open a channel and a chart; no CSP violation and no request to another origin in the network panel |
| Android | `just check` and `just ux` unchanged |

## 9. Open questions

None.

## 10. Behaviour changes and consequences

- **Live-update wiring in `OstojaApp`.** Required before, optional as a set now. Relied on by `main.dart` and widget
  tests; they pass the same three, so the Android build behaves as before.
- **Layout from 840 px wide.** One column and a bottom bar before; a rail and a card grid now. Relied on by Android
  tablets and phones in landscape wider than 840 px, which now get the wide layout too; golden tests add the wide
  sizes.
- **Font.** Material's `Roboto` came from the system on Android; the bundled `Roboto` is used now on all platforms.
  The typeface is the same; golden images are regenerated if they change.
- **`just check` and CI.** They also build the web app and run the Chrome tests, adding about a minute, and need
  Chrome on the machine (`CHROME_EXECUTABLE` if it is not found).
- **App package dependencies.** `apps/mobile` depends on `ostoja_proxy` (path) for `CloudHostRule` and on
  `package:web`; the root `pubspec.lock` changes.

## 11. Effect on existing specs

| Artifact | Section | Statement | Kind | What holds now |
| --- | --- | --- | --- | --- |
| docs/adr/0002-mobile-app-uses-supla-cloud-rest-with-pat.md | Consequences | the PAT is a long-lived secret on the phone, stored in Keystore-backed secure storage | stale | On the web build the PAT is in session storage for the browser session (ADR-0023) (ADR, not annotated) |
| docs/adr/0009-on-device-history-store-file-per-channel.md | Decision | history is stored by `FileHistoryStore`, one file per channel | stale | The web build keeps history in memory for the session (`MemoryHistoryStore`, ADR-0023) (ADR, not annotated) |
| docs/sdd/design/live-updates.md | 5.5 Flutter: `LiveController` and polling | "`LiveController` …: one per signed-in session, created by `OstojaApp` next to the `ChannelListController`" | stale | Only when `OstojaApp` has the live wiring; the web build has none and creates no `LiveController` (web-build §5.5) |
| docs/sdd/design/scenes-groups-schedules.md | 5.3 Navigation and polling | "It has a Material 3 `NavigationBar` with Channels, Groups and Scenes, and an `IndexedStack` of the three tab screens." | stale | Below 840 px wide; from 840 px a `NavigationRail` with the same destinations replaces the bar (web-build §5.8) |

## 12. Assumptions

- Bundling a font family named `Roboto` stops the web engine from fetching Roboto from `fonts.gstatic.com`.
- `--no-web-resources-cdn` puts every engine file (CanvasKit) in `build/web`, so no request leaves the origin.
- The CSP in 5.7 is enough for the CanvasKit renderer of Flutter 3.47.9 in Chrome and Firefox.
- Roboto's licence (SIL OFL 1.1) is compatible with distributing it in a GPL-3.0-or-later app.
- `flutter test --platform chrome` runs on the CI runner's preinstalled Chrome.
