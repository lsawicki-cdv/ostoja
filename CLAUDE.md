# CLAUDE.md

This file provides guidance to Claude Code (claude.ai/code) when working with code in this repository.

Ostoja is an own implementation of SUPLA, built as one monorepo. M1 (done) is a Flutter Android app that talks to
Supla Cloud over REST API v3 with a personal access token. Later milestones add a Rust cloud, Rust devices and a Mill
integration (`docs/roadmap.md`). Environment setup is in `docs/development-setup.md`.

## Commands

All entry points are in the root `justfile` (ADR-0001). Flutter's version is pinned in `.flutter-version`; the root
`pubspec.yaml` is a Dart workspace over `apps/mobile`, `apps/proxy` and `packages/supla_fake_cloud`, with a single root
`pubspec.lock` (committed).

- `just check`: format check of git-tracked Dart files, `flutter analyze`, `just lint-ci`, then the app's unit, widget,
  golden and integration tests, the fake-cloud package tests and the proxy's (format, analyse and test). Run it before
  every commit; CI runs the same via `just ci`.
- `just goldens`: regenerates the golden images in `apps/mobile/test/goldens/` (alchemist, ADR-0011); commit them with
  the change. `just check` runs them too, with `TZ=Europe/Warsaw`. Goldens use only in-memory fakes with made-up data,
  never the fake cloud or its fixtures (`golden_fixture_guard_test.dart` enforces it).
- `just icons`: makes every icon of the app and the web and the in-app mark from `apps/mobile/branding/mark.svg`
  (`branding/icons.sh`); needs `rsvg-convert` (librsvg). Run it only when the mark changes and commit the pictures;
  neither `just check` nor CI runs it.
- `just proxy`: runs the local web proxy (`apps/proxy`) on `127.0.0.1:8080`, serving `apps/mobile/build/web`. Extra
  flags: `dart run apps/proxy/bin/proxy.dart --port <p> --web-dir <dir> --dev-upstream <url>`.
- `just ux`: Patrol suite on a running emulator against a freshly started fake cloud. Needs `just setup-patrol` once.
  CI does not run it (`ux.yml` is manual only, ADR-0006); run it before merging and put the result in the PR. It
  parses the e-mail and password that `serve.dart` prints and passes them as `FAKE_CLOUD_EMAIL` and
  `FAKE_CLOUD_PASSWORD` `--dart-define`s.
- `just live`: contract tests against the real cloud; needs `OSTOJA_LIVE_TOKEN` and `OSTOJA_LIVE_SAFE_CHANNEL_ID`;
  the recipe does not read `~/.config/ostoja.env`, so run `(source ~/.config/ostoja.env; just live)`. Tests tagged
  `live` are skipped everywhere else (`apps/mobile/dart_test.yaml`).
  Optional `OSTOJA_LIVE_EMAIL` and `OSTOJA_LIVE_PASSWORD` enable the e-mail sign-in test, which creates and deletes
  `Ostoja · live-test` PATs on the account, and the unlock test, which revokes its own session (five password POSTs per
  run; three wrong passwords lock sign-in for 20 minutes). With a wrong `OSTOJA_LIVE_PASSWORD`, one live run now sends
  enough wrong passwords (three) to lock sign-in for 20 minutes. They also enable the live SRPC test (see Safety rules).
  `just live` also runs the proxy's live test (`apps/proxy/test/live`), one read-only `GET /api/3/token-info` through
  the proxy.
- `just record-fixtures`: re-records and sanitises the fake-cloud fixtures from the real cloud; needs a fourteen-scope
  token.
- `just web`: builds the web app (`flutter build web -t lib/main_web.dart --no-web-resources-cdn --release`) into
  `apps/mobile/build/web`. `just check-web`: `just web`, then the Chrome-only tests in `apps/mobile/test/web`
  (`flutter test --platform chrome`; needs Chrome, or `CHROME_EXECUTABLE`). `just ci` runs it after `just check`, with its
  own JSON report (`results-web.json`) converted to `junit-web.xml` and uploaded with the others; `just check` does not
  run it, so run both after a change to web code. `just web-fake`: builds the web app, starts the fake cloud
  (`--advertise-url` a made-up `*.supla.org` name) and the proxy on `127.0.0.1:8080` with `--dev-upstream`, prints the
  fake's token, e-mail and password and the proxy URL, and stops both on exit.
- `just lint-ci`: fails if any workflow `uses:` is not pinned to a 40-character commit SHA.
- `just server-check`: checks the own server's compose file (with `.env.example`) and Caddyfile. `just server-test`:
  starts that stack under the project `ostoja-server-test`, checks it and removes it (about three minutes). Both need
  Docker with the compose plugin (2.24 or newer) and are not part of `just check`; run them after a change in `server/`.
- `just server-aws-check`: checks `server/aws/` without an AWS account: Terraform format, validate and tests (mocked
  provider), the host programs' tests and a search of the source for account numbers, addresses and private names. Needs
  Terraform 1.16, Python 3, git and `systemd-analyze`; not part of `just check`; run it after a change in `server/aws/`.
- `just setup-hooks`: installs the gitleaks pre-commit hook.

A single test file or test:

```bash
cd apps/mobile && flutter test test/widget/app_test.dart
cd apps/mobile && flutter test test/unit/use_cases/decode_cloud_account_test.dart \
  --plain-name 'decodes the https URL from the last token segment'
cd packages/supla_fake_cloud && dart test test/server_test.dart
```

Emulator (AVD `ostoja_api34`, API 34): it must start with `-gpu swiftshader` on this machine (`-gpu host` segfaults,
`swiftshader_indirect` is invalid in emulator 37):
`~/Android/Sdk/emulator/emulator -avd ostoja_api34 -gpu swiftshader -no-snapshot-save`.
From the emulator, the host's loopback is `10.0.2.2`.

## Architecture

The app (`apps/mobile/lib`) follows Clean Architecture (approach B, ADR-0005), with no DI library and no state
library beyond `ChangeNotifier`:

- `domain/`: immutable entities, the sealed `ChannelAction`, the sealed `ChannelState` (one subtype per kind, chosen
  by the channel's function, ADR-0007), the seven domain errors (`Unauthorized`, `NotReachable`, `ServerError`,
  `ActionRejected`, `Conflict`, `LiveRefused`, `LiveProtocolError`) and the ports (`ChannelRepository`, whose
  `channelStates` takes the channels' functions, `CloudAccountVerifier`, `AccessTokenStore` (with `installId()`),
  `UserIconRepository`, `PasswordSignIn`). The `PasswordSignIn` port file also declares `SignInRefused`, `WrongAccount`
  and `CloudMismatch`, which are not domain errors.
- `use_cases/`: one class per use case over the ports. `DecodeCloudAccount` turns a token
  into a `CloudAccount` before any request (the token's last `.`-segment is base64 of the cloud URL); it refuses user-info addresses and,
  unless cleartext is allowed, `http://`. `SignInWithPassword` signs in with e-mail and password. It checks
  first that the default cloud's session is on `*.supla.org`, then creates the PAT `Ostoja · <installId>` with the
  required scopes, decodes it and compares its cloud with the session's (`CloudMismatch` when they differ), saves it
  through `SaveAccessToken` (deleting the PAT if that fails), then deletes the install's earlier PATs.
  `UnlockManagement` trades e-mail and password for a `WebappSession` of the signed-in account. It first reads the
  account id with the PAT (so no password is sent when the PAT is refused), signs in on the account's own cloud, and
  refuses another cloud or another user id (`WrongAccount`) and a lifetime missing or of 60 s or less. A session it
  refuses on the account's own cloud is revoked; one of another cloud is only dropped. `Unauthorized` from it always
  means the PAT.
- `entry/adapters/`: `SuplaCloudRestClient` (hand-written `package:http`, base `<url>/api/3/`), which implements
  `ChannelRepository`, `CloudAccountVerifier` and `UserIconRepository` and maps every failure to a domain
  error. Any 2xx body that cannot be decoded or parsed becomes `ServerError`.
  `SecureAccessTokenStore` wraps `flutter_secure_storage`. `SuplaPasswordSignInClient` implements the
  `PasswordSignIn` port (`signIn`, `createPersonalToken`, `personalTokens`, `deletePersonalToken`, `accountId`,
  `revoke`, `close`) for one sign-in or unlock attempt, or one revoke; it throws `SignInRefused` (wrong credentials,
  locked, not confirmed) or a domain error, and no exception carries a body or credential.
- `entry/flutter/`: screens and controllers. `PollController` refreshes every 10 s while the app is resumed and the
  route is on top, and backs off to 60 s after 3 consecutive errors. `PendingTracker` shows "pending"
  and "Not confirmed by the device" until a refresh matches the requested state; each session has two, one for channels
  (shared by the list and the channel screens) and one for the Groups tab, so group ids never meet channel ids.
  `HomeScreen` (`entry/flutter/home/`) is the signed-in screen: Channels, Groups, Scenes, Schedules and Manage tabs,
  Channels first. It takes the five built tab widgets (`manage` last), the `PollController`s of the first four and the
  session's `ManagementLock`, and each of those four polls only while shown (`shown` flag; channel screens keep the
  default). In the bottom bar, large text is capped at max(1, window width / 320), so the usual 1.3 applies from 416 dp;
  the rail is not capped. `SceneListController` and `GroupListController` follow
  `ChannelListController` over the `SceneRepository` and `ChannelGroupRepository` ports and the use cases `ListScenes`,
  `RunScene`,
  `InterruptScene`, `ListChannelGroups` and `ExecuteGroupAction`, which take the whole `Scene` or `ChannelGroup` and
  refuse before any request (`canRun`, `canStop`, `offers`). `confirmSubject` (`ui/confirm_action.dart`) asks for
  confirmation keyed by kind and id; `confirmAction` wraps it for channels.
  `SuplaCloudRestClient` exposes the two new ports as `client.scenes` and `client.groups` (Dart has no overloading,
  so one class cannot implement three `execute` methods); `CloudClient.scenes` and `.groups` take them.
  The fourth tab lists the cloud's schedules (`CloudScheduleRepository` port, use cases `ListCloudSchedules`,
  `EnableCloudSchedule` and `DisableCloudSchedule`, `CloudScheduleListController`, `CloudScheduleListScreen`,
  `ui/cloud_schedule_card.dart`; `SuplaCloudRestClient` exposes it as `client.cloudSchedules`, taken by
  `CloudClient.cloudSchedules`). It only turns schedules on and off, with a confirmation; `confirmSubject` takes an
  optional `message` shown under the question.
  `ErrorBanner` is shared by the channel, group, scene and schedule lists, the channel screens (cover, light,
  thermostat, schedule, meter and history), the management lists and details, and Settings. The channel list shows
  `ChannelCard`s in room sections; `MeterScreen` (`entry/flutter/meters/`) is opened
  from meter cards. A card (channel, group or scene) shows a leading icon (`entry/flutter/icons/`): a built-in one per
  kind, or the user's icon. Each list controller (channels, groups, scenes) runs `LoadUserIcons` once after its first
  load, retries once after its next successful poll, and never shows its errors. `SignInScreen` and `SignInController`
  (`entry/flutter/sign_in/`) open in e-mail mode (server shown, "Other server" optional); the token form is one tap
  away. The user confirms the sign-in server, not the account's cloud.
- Manage tab (design `docs/sdd/design/management-read-views.md`), read-only and without the unlock: `ManageScreen`
  (`entry/flutter/management/`) lists Devices, Locations, Client apps, Access identifiers, Notifications, Account,
  Settings and About; it loads nothing itself. The `ManagementRepository` port (`client.management`, taken by
  `CloudClient.management`; parsing in `management_parsing.dart`) reads with the PAT, so 401 and 403 sign out. The use
  cases `ListDevices`, `ListLocations`, `ListClientApps`, `ListAccessIds` and `ListNotifications` sort by the name shown;
  `ReadAccountDetails` reads the account. Each view is a `ManageView` in `manage_views.dart` (texts, rows, links) over
  `ManageListScreen`, `ManageDetailScreen` and `ManageListController`; Account opens as a detail. A screen loads when
  opened, every 60 s while on top and on "Refresh" or pull. A detail finds its item by id in the whole list. Related
  devices, locations, client apps and access identifiers are tappable, channels are not. A notification without a title
  takes its body as its name and has no status line. Listing locations takes two requests, the second `GET /channels`,
  because a location's own `channels` leaves out those that inherit it from their device; a channel's `locationId` is
  the location that applies. Never send `include=password`: the cloud would answer with plain-text passwords.
- Signal: `ChannelState.signalStrength` (0–100) is `extendedState.wifiSignalStrength`, else `bridgeNodeSignalStrength`;
  `ApplyLiveValues` keeps it. An online channel's card shows it and ends its screen-reader label with it. A connected
  device's detail shows "Wi-Fi signal" in % and dBm (`wifiRSSI`), from its first channel with a Wi-Fi signal.
- Theme (`entry/flutter/settings/`): `SettingsScreen` offers the system's, light or dark through `ThemeController`,
  `LoadTheme`, `SaveTheme` and the `SettingsStore` port (`SecureSettingsStore` on Android, `WebSettingsStore` over
  `localStorage`), under the key `ostoja.settings.theme`. It survives sign-out. `OstojaApp` draws nothing until the
  stored choice is read; later changes cross-fade. The Android launch screen still follows the system.
- About (`entry/flutter/about/`): name, `appVersion`, licence, credit to Supla, repository address and Flutter's licence
  page, to which `registerFontLicence` (both `main`s) adds those of Inter, Space Grotesk and Roboto
  (`assets/fonts/*_LICENSE.txt`). Its heading is the logo.
- Management unlock (`entry/flutter/management/`, ADR-0024; design `docs/sdd/design/management-token.md`):
  `ManagementLock`, one per signed-in session, holds at most one `WebappSession` in memory, until its lifetime minus
  60 s counted from before the request. `lock()` and `dispose()` (sign-out, lost access) drop it, then revoke it best
  effort; a killed app or closed tab leaves it valid at the cloud until it expires. An unlock that ends with
  `Unauthorized` signs the user out. `ensureUnlocked(context, lock)` returns the current session or shows
  `UnlockDialog`; no screen calls it yet. While unlocked, `HomeScreen` shows `ManagementBanner` ("Management
  unlocked" with "Lock"), above the navigation bar or, in a wide window, at the bottom beside the rail. Rule for later
  features: a management request that the cloud answers with 401 calls `lock()` and shows its error; it does not sign
  the user out, because the PAT may still be valid.
- UI kit (`entry/flutter/ui/`, ADR-0028): `ostojaTheme(Brightness)` builds the light and dark themes (`OstojaApp` picks
  the mode from the theme setting). Both schemes are seeded from Ostoja Green; the light one then takes the brand kit's
  colours (constants in `theme.dart`: green, green dark, green soft, ink, stone, paper, amber) for the roles the kit
  names. The app bar is Ostoja Green (dark theme: Green Dark) with white, and `HomeScreen` gives the strip behind the
  status bar above the rail the same colour. Cards have a thin outline, and an enabled switch that is on has an amber
  track and a green thumb. Text is Inter; display, headline and `titleLarge` styles are Space Grotesk 500; the bottom
  bar's labels have no letter spacing, so that "Schedules" fits at 320 dp. `OstojaLogo` (`ostoja_logo.dart`) is the mark
  and the wordmark, stacked on the sign-in screen and in one row on About, with the screen-reader label "Ostoja".
  `temperatureTint` / `tintedSurface` colour thermometer, humidity-and-temperature and thermostat cards by the measured
  temperature; a thermostat card also shows a flame or snowflake icon and a red or blue border while
  `ThermostatState.activity` (`heating` or `cooling`, from the flags and the mode; heating wins) is set. `ChannelCard`
  is the list's card, `TemperatureDial` is the thermostat's target dial (`stepTemperature` steps 0.1 °C, `dialSnapStep`
  is the 0.5 °C drag snap), and the `ChannelScreenState` mixin gives a channel screen its `channel` and the `onTopRoute`
  call.
- History: `HistoryScreen` (`entry/flutter/history/`, `HistoryController`, fl_chart) opens from climate cards and from
  the meter screen's "History" button, and shows a chart for a range. `FileHistoryStore` keeps `<app support
  dir>/history/<channelId>.json`, one file per channel, 30 days. `SignOut` clears it (so does losing access), and
  `PruneHistory` runs after the first channel load to drop files of gone channels and samples older than 30 days.
- `entry/config/app.dart` (`OstojaApp`) wires everything per account: one HTTP client per account, reused from
  verification to the signed-in screens (the tabs and management screens) and closed on sign-out. `main.dart` registers
  the font licences, picks the production stores (with `settingsStore`, which `OstojaApp` requires) and the
  `restClientFactory`, sets `allowCleartext: kDebugMode`, and resolves the app support directory for
  `historyStoreFactory`. `OstojaApp` also requires `passwordSignInFactory` (a new `PasswordSignIn` per attempt, closed
  by the controller) and takes `defaultSignInServer` (default `suplaCloud`). `AccessTokenStore.installId()` returns a
  random id kept in secure storage under `ostoja.installId`, which survives sign-out. Each signed-in session also gets
  a `ManagementLock`, which uses `passwordSignInFactory` for every unlock and revoke.

Web proxy (`apps/proxy`, ADR-0022; design `docs/sdd/design/cloud-proxy.md`): a plain Dart program (no dependencies
beyond the SDK) that lets the web build talk to Supla Cloud, whose hosted cloud sends CORS headers only to its own web
hosts. It listens on `127.0.0.1` only and refuses a `Host` or `Origin` that is not loopback. `/cloud/<host>/api/...`
is forwarded to `https://<host>/api/...` when `<host>` is `cloud.supla.org` or a valid `*.supla.org` name (the
allow-list, `CloudHostRule`); only GET, POST, PUT, PATCH and DELETE pass, only `Authorization`, `Content-Type` and
`Accept` go upstream, redirects are not followed (3xx becomes 502) and bodies are capped at 1 MiB. Every `/cloud/`
answer carries `Cache-Control: no-store`, and nothing is logged per request. Any other path is a static file from
`--web-dir` (GET and HEAD, symbolic links may not leave the directory; `just proxy` passes the web build's directory).
`--dev-upstream http://127.0.0.1:<port>` (or `localhost`) sends every forwarded request to the fake cloud instead and
prints `dev-upstream:`. Start lines: `listening: http://127.0.0.1:<port>`, `serving: <dir>`. Exit codes: 64 for a
refused argument, 1 when `--web-dir` does not exist ("web dir not found") or the port cannot be bound. Layers as in
the app: `domain/` (`CloudHostRule`, `ProxyRoute`) and `use_cases/` (`RouteRequest`) import no `dart:io`
(`architecture_test.dart`). `ProxyServer` gets `req.uri.path` already normalised by `dart:io` (dot segments removed,
`%2e` decoded), writes `/cloud/` answers on the detached socket with a hand-written head, and ends bodies by closing
the connection (no chunk framing), so a cut answer looks complete to the client.

Web build (`apps/mobile/lib/main_web.dart`, `apps/mobile/web/`, ADR-0023; design `docs/sdd/design/web-build.md`): the
same app built for the browser, served by the web proxy so that every request is same-origin. `main_web.dart` is its
composition root, and the adapters in `entry/adapters/web/` are the only web-specific code. `ProxyRoutingClient` wraps
the HTTP client and rewrites `https://<host>/...` to `<page origin>/cloud/<host>/...`; it refuses, with a
`ClientException`, any URL the proxy would not forward (not https, user info, a port other than 443, or a host that
`CloudHostRule` refuses; the app depends on `ostoja_proxy` by path for that rule). `SessionAccessTokenStore` keeps the
account in the tab's `sessionStorage`, so it ends with the tab, and the install id in `localStorage`; a second tab's
e-mail sign-in signs the first out (the tabs share the install id, so the second sign-in deletes the install's
earlier PAT and the first tab's next request gets `Unauthorized`). Both go through `KeyValueStorage`, and only `browser_storage.dart` imports
`package:web`. `MemoryHistoryStore` keeps history in memory (no files), and `NoLiveIdentityStore` with no SRPC factories
means no live updates: the web app polls. `allowOtherServer: false` hides "Other server" on the sign-in screen, and
`allowCleartext` is false. `web/index.html` carries a Content-Security-Policy (`default-src 'self'`, `connect-src 'self'`,
no inline script), so the page can reach only its own origin; the web build uses no CDN and no fallback fonts (the
fallback-font fetch is same-origin and 404s, so a glyph none of the bundled fonts has, such as an emoji, shows as an
empty box: keep UI text to their glyphs). The layout is wide from `wideWindow` = 840 dp (`ui/layout.dart`): `HomeScreen`
shows a navigation rail instead of the bottom bar, the card lists use 3 to 6 columns, and the Schedules list, channel
screens, Manage screens, Settings and About are capped at 720 dp; Android tablets and landscape phones that wide get it
too. Below 840 dp the layout is unchanged. The sign-in help text reads "Security > Personal access tokens" on every
platform. The bundled fonts are Inter (regular, medium), Space Grotesk (medium, bold), both OFL 1.1, and Roboto Regular
(Apache-2.0) as the last fallback (`fonts:` in `apps/mobile/pubspec.yaml`; files, versions and hashes in
`apps/mobile/assets/fonts/`; README credits them). Android uses them too, so goldens and the web render the same
typefaces. Browser tests are in `test/web` (Chrome only); the other new adapters are tested on the VM.

Live updates (SRPC, ADR-0020 and ADR-0021): `SuplaSrpcClient` (`entry/adapters/srpc/`, with `srpc_frame.dart`,
`srpc_values.dart` and `srpc_proto.dart`, a port of `supla-core`'s `proto.h`) implements `LiveRegistration` and
`LiveChannelSource` over TLS on the account's cloud host, port 2016, trusting only the bundled `SUPLA.ORG CA`
(`assets/certs/supla_org_ca.crt`; system roots are not loaded, the host name is still checked). The use cases are
`RegisterLiveUpdates` (run once by the e-mail sign-in; a failure does not fail sign-in), `WatchLiveValues` and
`ApplyLiveValues`. `SecureLiveIdentityStore` keeps the identity (host, e-mail, GUID, AuthKey) in secure storage under
`ostoja.live.host`, `.email`, `.guid` and `.authKey`; `SignOut` clears it. `LiveController`
(`entry/flutter/live_controller.dart`) keeps one subscription while the app is resumed and calls
`ChannelListController.applyLive`; it reconnects with a back-off from 2 s, doubling to a 60 s cap. While SRPC is
connected and every listed channel is covered it sets `PollController.slow`, so the list polls every 60 s instead of
10 s. The covered functions are 130, 140, 300, 110, 950, 40, 42, 45 and 180; thermostats are not covered and keep
polling. `OstojaApp` requires `liveIdentityStore`; `liveRegistrationFactory` and `liveSourceFactory` are optional, both or
neither (without them no sign-in registers and no `LiveController` runs); `main.dart` loads
the CA asset and builds both with one `SuplaSrpcClient.suplaContext`. A refused login (`LiveRefused`, e.g. the client
app was deleted in the web UI) keeps SRPC off until sign-out and a new e-mail sign-in; only TLS and protocol failures
retry after an app restart. `architecture_test.dart` also forbids `dart:io` in `domain/` and `use_cases/`.

`test/unit/architecture_test.dart` enforces the layer rule: `domain/` and `use_cases/` may not import Flutter,
`package:http` or `entry/`, and `domain/` may not import `use_cases/`.

`packages/supla_fake_cloud` is a Dart `HttpServer` bound to 127.0.0.1. It serves `/api/3/*` from sanitised recorded
fixtures plus hand-made entries (`"_handmade": true`). Its `measurement-logs` route returns synthetic rows (every
10 minutes, 31 days), generated on request and never recorded; it reads only `afterTimestamp` and `limit`
(ignores `order`, rows are always ascending, a `limit` above 10000 gets 400).
It also has test controls under `/_control/` (`reset`, `revoke-token`, `fail` with `{status}` or `{delayMs}`,
`devices/<id>/offline`, `GET actions`, `account-disabled`, `GET personal-tokens`). Tests find channels by function,
never by recorded id. `start` also takes `email`, `password` and `advertiseUrl`: with an e-mail and password it serves
`POST /api/webapp-auth` (3 wrong passwords give 429; `account-disabled` makes a right one give 409; `target_url` is
`advertiseUrl`) and `/api/3/oauth-personal-tokens` (GET, POST, DELETE; webapp token only), and a minted PAT is then
accepted like the start token. A webapp token also gets `GET /api/3/token-info` (every scope the fake knows but
`offline_access`, the fixture's user id) and `POST /api/3/logout` (204, then the token is refused); on other routes it
gets 401. `logout` refuses the start token and PATs with 403.
It also serves `GET` and `PATCH /api/3/scenes` and `/api/3/channel-groups` (`EXECUTE`/`INTERRUPT` for scenes; a group
action reaches every online member; 400 when the action is not in the group's `possibleActions`; no valve 409). The
routes answer 403 without `scenes_r` / `channelgroups_r` (GET) or `scenes_ea` / `channelgroups_ea` (PATCH), but only for
a token whose scopes are known (started with `scopes:`, or a minted PAT); `start(token:)` without `scopes:` is not
restricted and reports the fixture's fourteen. `/_control/scenes/<id>/running` with `{ms}` makes a scene run (409 on a
second `EXECUTE`) or, with 0, idle. `GET /_control/actions` returns `{channelId, action}` for channels and `{subject:
'scene' or 'group', id, action}` for scenes and groups.
`bin/serve.dart --port <p> --advertise-url <url>` prints the start token it accepts, then `email:`, `password:` and
`listening:` lines.
It also serves the schedules: `GET /api/3/schedules` and `/schedules/{id}` (`include=subject,closestExecutions` adds
`subject` and `closestExecutions`; 404 for an unknown id; `schedules_r`), `PATCH /api/3/schedules` with
`{enable: [ids]}` (204; 400 for a device-disabled schedule) and `PUT /api/3/schedules/{id}` (both need `schedules_rw`).
The fixture `schedules.json` is hand-made, with fake-only keys `_past`, `_noFutureRun`, `_deviceDisabled` and
`_putRejected`.
`/_control/actions` also returns `{subject: 'schedule', id, action: 'ENABLE' or 'DISABLE'}`.
It serves the management reads `GET /api/3/iodevices`, `/locations`, `/client-apps`, `/accessids`, `/notifications` and
`/users/current`, with the scopes the cloud asks for (none for notifications); an unknown `include`, `password` among
them, gets 400. Devices and locations are built from `channels.json`, with made-up details, client apps, access
identifiers, notifications and account in the hand-made `management.json`; `just record-fixtures` records none of
these routes (they return IP addresses and an e-mail). The sanitiser keeps the three signal keys of `extendedState`.

With `srpc: true` (`bin/serve.dart --srpc`) the fake also serves SRPC over TLS on a free port, with certificates that
`openssl` generates at start (`srpcCerts`; `openssl` is needed for the tests). `serve.dart` then prints `srpc: <port>`
and `srpc-ca: <path>` lines. It registers clients (e-mail and password as for sign-in), accepts a login by GUID and
AuthKey, sends the channel list, and pushes value changes as call 171; the real server pushes call 401 (value pack B)
at protocol 23, and the client handles both. `start` also takes `srpcActivityTimeout`, `srpcUnregisteredTimeout` and
`srpcRefusalHold`. Controls: `POST /_control/srpc/value` with `{channelId, state}` (merges the state and pushes it),
`drop`, `refuse` with `{code}`, `registration` with `{open}` and `GET clients`; hooks `sendRawSrpc(callId)` and
`srpcPingsReceived`. `just ux` starts the fake without `--srpc`, so the app polls there.

Own server (`server/stack/`, ADR-0025; design `docs/sdd/design/own-server-stack.md`): the compose configuration of
Supla's official images behind Caddy, with its settings, upgrade order and limits in `server/stack/README.md`. It holds
no application code, and nothing in `apps/` or `packages/` depends on it. By itself it is not for a public address.

Own server on AWS (`server/aws/`, ADR-0027; design `docs/sdd/design/own-server-aws.md`): Terraform for one server in an
Auto Scaling group that runs that stack, with its data on a separate disk (the file `release` on it names the commit in
use), nightly snapshots kept 30 days, alarms by e-mail and mail through SES. `host/` holds what runs on the server:
`setup.sh` and `claim.py` (in the user data, at every boot), `update.sh`, and `watch.py` every 5 minutes. `state/` makes
the bucket of the Terraform state. First start, restore, update and removal are in `server/aws/README.md`. `.tfvars`,
`backend.hcl`, state and saved plans are private and ignored by git.

Android config: `allowBackup="false"` with backup and extraction exclusions; the main network config forbids
cleartext, and the debug one allows it only to `10.0.2.2`; `android_config_test.dart` checks these.

## Test conventions

- Tests that open real sockets (fake cloud, integration) use `test()`, never `testWidgets()`: the widget binding
  answers every HTTP request with 400. Widget tests use in-memory fakes, not HTTP.
- Adapter edge cases (bad bodies, status codes) are tested with `package:http/testing.dart` `MockClient`.
- `apps/mobile/patrol_test/test_bundle.dart` is generated by Patrol and gitignored; `just ux` deletes it on exit.

## Supla Cloud facts

- Endpoints used: `GET /token-info`, `GET /channels?include=location,state`, `GET /channels/states`,
  `GET /channels/{id}/measurement-logs`, `PATCH /channels/{id}` with `{"action": ...}`, which answers 202, and
  `PUT /channels/{id}` for the caption and `config.weeklySchedule` (200; 409 with `configBefore` when the schedule
  changed meanwhile), `GET /scenes?include=location,state`, `PATCH /scenes/{id}`,
  `GET /channel-groups?include=location,state` and `PATCH /channel-groups/{id}`, `GET /schedules?include=subject,closestExecutions`, `GET /schedules/{id}`,
  `PATCH /schedules` and `PUT /schedules/{id}`, and for the management unlock `GET /token-info` and `POST /logout`.
  The management views use `GET /iodevices?include=channels,location,connected,state`,
  `GET /locations?include=iodevices,accessids` with `GET /channels`, `GET /client-apps?include=accessId,connected`,
  `GET /accessids?include=locations,clientApps,activeNow`, `GET /notifications?include=accessIds` and
  `GET /users/current`.
- `GET /user-icons?ids=&include=images` returns icons as base64 PNG; a channel points to one by `userIconId`.
- Binary sensors report their state under the `hi` key.
- Meter values arrive already scaled; a phase's `powerActive` is in kW when support bit `0x100000` is set, and the
  adapter converts it to W. The battery level is only in `extendedState.batteryLevel`. A temperature of -273 or a
  humidity of -1 means no reading.
- The sanitiser replaces meter numbers with fixed values and clears `userIconId`; a recorded
  `weeklySchedule` is replaced with a made-up one.
- `POST /api/webapp-auth` (public, under `/api/`, not `/api/3/`) takes `{username, password}`: 401 wrong credentials,
  409 account not confirmed or disabled, 429 locked (three wrong passwords, 20 minutes). It returns `access_token`
  (about 1200 s, no refresh) and `target_url`, the account's own cloud. That token has every scope except
  `offline_access`, `state_webhook` and `mqtt_broker`. At e-mail sign-in the app uses it only for
  `/api/3/oauth-personal-tokens` (GET, `POST {name, scope}` returning `id` and `token`, `DELETE /{id}`), then keeps
  only the PAT it created. A management unlock holds one in memory and so far uses it only for `token-info` and
  `logout`; the cloud would accept it on almost every route.
- Read from the supla-cloud source, not probed as such: `POST /api/3/logout` revokes the calling webapp token (204);
  `GET /api/3/token-info` needs no scope and returns `userShortUniqueId`, the same for every token of one user;
  `PUT /accessids/{id}` checks no scope, so any token of the account can change an access ID.
- SRPC (native protocol): TLS on port 2016 of the account's cloud host, verified against Supla's own CA only. The
  app registers as a client app with e-mail and password (register D) and then logs in by GUID and AuthKey; Supla sends
  one e-mail per new client app, and client apps are not cleaned up (the user removes them in the web UI). The server
  pushes value changes as call 401 at protocol 23.
- Required token scopes: exactly `channels_r`, `channels_rw`, `channels_ea`, `locations_r`, `scenes_r`, `scenes_ea`,
  `channelgroups_r`, `channelgroups_ea`, `schedules_r`, `schedules_rw`, `iodevices_r`, `clientapps_r`, `accessids_r`
  and `account_r` (ADR-0024). A token with fewer than fourteen fails the start check.
- Schedules: `PATCH /schedules` with `{enable: [ids]}` answers 204; there is no disable call, so the app reads the schedule and PUTs it back with `enabled: false`; enabling can
  leave a schedule off when it has no future run, and a disabled device gives 400. `PUT /schedules/{id}` is a full
  replace: omitted fields reset, so that PUT carries every key the cloud reads. `closestExecutions` looks only 2-5 days ahead,
  and its `plannedTimestamp` is an ISO-8601 string with a UTC offset. An unknown id answers 404 (`GET schedules/0`).
- Scenes: `PATCH /scenes/{id}` takes `EXECUTE`, `INTERRUPT` or `INTERRUPT_AND_EXECUTE` and answers 202 with an empty
  body; 409 when the scene is running or outside its activity window; the cloud never checks `enabled`. The list is
  unpaginated, includes hidden and disabled scenes, and has no bulk state call. State is `{executing:false}`, or
  with `millisecondsFromStart` and `millisecondsToEnd` while running.
- Channel groups: a group has one function, taken from its members, and lists that function's default action names.
  Its `state` is a map of member channel id to that channel's state (`{connected:false}` for an offline member); the
  cloud gives no aggregate and `/channels/states` excludes groups, so the app computes the summary. `PATCH` answers
  202 with no per-member result (a partial failure shows only in a later read); a refused action is 400. A group
  `OPEN` on a valve skips the flooding and manual-close 409 guard that a single valve gets, so the app confirms it.
- Shutters use `REVEAL`/`SHUT`/`STOP` and `SHUT_PARTIALLY` (`percentage`; `tilt` only for 900/940). `HVAC_SET_TEMPERATURE` takes only `temperature`, limited by
  `config.temperatureConstraints`. Thermostat state: `temperatureMain` is measured, `temperatureHeat` is the
  (nullable) target. Thermostats (420, 422) also take `TURN_ON`/`TURN_OFF`, `SWITCH_TO_PROGRAM_MODE` and
  `SWITCH_TO_MANUAL_MODE`; the 422 takes `HVAC_SET_TEMPERATURES` (`temperatureHeat`,
  `temperatureCool`; heat at most cool minus `config.temperatureConstraints.heatCoolOffsetMin`). State keys: `mode`,
  `manual`, `weeklyScheduleTemporalOverride`, `temperatureCool`, `heating` and `cooling` (HVAC flags, raw, absent
  offline). The cloud rounds setpoints to 0.01 °C with no step check; the app steps 0.1 °C and the dial drags 0.5 °C.
  `config.weeklySchedule` has 672 quarters from Monday (0 off, else a `programSettings` key).
- `GET /channels/{id}/measurement-logs?afterTimestamp=&order=ASC&limit=10000` returns rows with `date_timestamp`.
  Temperature and humidity rows carry `temperature`/`humidity`; electricity meters give `phase1_fae`..`phase3_fae` in
  kWh x 100000 (the adapter sums the non-null ones and divides); impulse counters give `calculated_value`.
- Functions 960/970 (pump, heat-or-cold-source switch) are read-only: `possibleActions` is empty and `state.on` may be
  absent.
- Gateway lock 10 and door lock 90 take `OPEN`. Gate 20 and garage door 30 take `OPEN`, `CLOSE` and `OPEN_CLOSE` and
  report only the paired sensor's `hi` (none without a sensor, so the app shows "—"). Valve 500 takes `OPEN`/`CLOSE`;
  state `closed`, `manuallyClosed`, `flooding`, `motorProblem`. The cloud refuses `OPEN` (409) while the valve is
  flooded or closed by hand, treating a missing flag as set. Roller garage door 950 uses the cover actions. The app
  confirms every action on these six except `STOP` (ADR-0013).
- Lights (180, 185, 190, 200, 205) use `TURN_ON`/`TURN_OFF` and `SET_RGBW_PARAMETERS` (`brightness`,
  `white_temperature` 0–100, `hue` 0–359 with `color_brightness` 0–100); the staircase timer (300) is a switch.

## Safety rules

- The live safe channel is a real roller shutter: live tests send only `STOP` to it, never `SHUT` or `REVEAL`.
- With scenes, groups and schedules the live suite only lists: it never runs a scene, acts on a group or turns a schedule
  on or off.
- The live suite's management tests only read, through the six reads (devices, locations, client apps, access
  identifiers, notifications, account); the answers are personal, so a failure shows a view, a count or an error's type,
  never a value.
- The live SRPC test (`apps/mobile/test/live/supla_srpc_live_test.dart`) only reads: it sends no action and no
  SET_VALUE. It needs `OSTOJA_LIVE_EMAIL` and `OSTOJA_LIVE_PASSWORD` and keeps its identity in
  `~/.config/ostoja-live-srpc.json` (mode 600); its first run registers one client app on the account, so Supla sends
  one e-mail.
- Never print or commit the token, the cloud host, channel captions or ids. Fixtures go through the sanitiser, and
  the token lives only in `~/.config/ostoja.env` (mode 600).
- Never print or commit the account's e-mail or password. They live only in `~/.config/ostoja.env` as
  `OSTOJA_LIVE_EMAIL` and `OSTOJA_LIVE_PASSWORD`.
- The repository is public: never commit the own server's domain, address, account e-mail or secrets. Documents use
  `supla.example.org` or say "the server's domain"; the settings live in `server/stack/.env`, which git ignores, and for
  AWS in the ignored input files of `server/aws/` (no AWS account number in the repository either).

## Process and commits

- Licence: GPL-3.0-or-later (ADR-0019), because `srpc_proto.dart` is ported from `supla-core`'s `proto.h` and the CA
  asset comes from `supla-android`; `README.md` credits Supla.
- Work follows the WizzDev SDD process (tier L1, `docs/sdd/psp.md`). Each feature's design, threats, plan and review
  are under `docs/sdd/<kind>/<feature>.md`, and ADRs are in `docs/adr/`. Approved artifacts and accepted ADRs are not
  rewritten; changes go through a new design revision, superseded notes or a new ADR.
- Commits: author `lsawicki-cdv <lukasz.sawicki@cdv.pl>` (repo-local config), unsigned. The subject starts with
  `NO_TICKET` and is at most 72 characters, with no AI attribution trailers (the commit hook rejects them). Run
  `git commit` in its own shell call, not chained with other commands.
- CI (`.github/workflows/ci.yml`, on push) runs `just ci`, then gitleaks and Trivy (HIGH/CRITICAL), which run even when
  tests fail. `.github/workflows/server.yml` runs on pushes that change `server/`, the workflow itself or the
  `justfile`: `just server-check` and `just server-test` on x86_64 and arm64, and `just server-aws-check`, with no AWS
  access. Every action is pinned by SHA.
