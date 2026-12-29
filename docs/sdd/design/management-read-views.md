# Design — management-read-views

Status: approved
Approved-by: Łukasz Sawicki · 2026-12-23
Revision: 3 (revision 1 approved 2026-12-23 by Łukasz Sawicki; revision 2 leaves out a notification's status line when
its title is missing, from the review of T11, approved 2026-12-23 by Łukasz Sawicki; revision 3 limits large text in the
bar's labels on narrow phones, from the review of T13)
Reads: docs/sdd/psp.md, docs/roadmap.md, docs/sdd/research/2026-12-13-web-and-management/research.md,
docs/sdd/research/2026-12-13-web-and-management/work-breakdown.md,
docs/sdd/research/2026-12-13-web-and-management/analysis/findings/inv-organisation.md,
docs/sdd/research/2026-12-13-web-and-management/analysis/findings/inv-devices-channels.md,
docs/sdd/design/management-token.md, docs/sdd/threats/management-token.md, docs/sdd/design/cloud-schedules.md,
docs/sdd/design/web-build.md, docs/sdd/design/ux-refresh.md, docs/sdd/design/sensors-meters-icons.md,
docs/adr/0010-ostoja-ui-kit-and-theme.md,
docs/adr/0024-read-scopes-in-pat-password-unlock-for-management-writes.md, GitHub issues #24, #35 and #39

## 1. Problem

The app controls channels, but the user cannot see what the account consists of: which devices are connected and what
firmware they run, which phones may connect, who has access to which location. That needs Supla's own web page. The
later M7b features edit these things, so they need screens that show them first.

Two small issues belong in the same place: the app shows no radio signal strength (#35), and it has no settings or
about page (#39).

## 2. Goals and non-goals

Goals:

- **G1: a "Manage" tab.** A fifth tab lists the views: Devices, Locations, Client apps, Access identifiers,
  Notifications and Account; below them Settings and About.
- **G2: list and detail.** Each view except Account is a list; a tap opens a detail screen with the item's fields and
  its related items. Account is one screen.
- **G3: fresh enough.** A view loads when opened, every 60 s while on top, and on request (button or pull).
- **G4: no secrets shown.** Detail screens show IP addresses. The app never asks the cloud for location or access
  identifier passwords.
- **G5: signal strength (#35).** The device screen shows Wi-Fi signal in % and dBm, and an online channel's card shows
  its radio signal in %, when the cloud has them.
- **G6: settings (#39).** The user chooses a system, light or dark theme; the choice is kept on the device and
  survives sign-out.
- **G7: about (#39).** The version, the licence, the credit to Supla and the licences of the libraries used.
- **G8: Android and web alike.** The same screens in both builds.

Non-goals:

- Any write to the cloud, and any use of the management unlock. The next features add them to these screens.
- Direct links, reactions, the sign-in audit, account limits, integrations, and device settings.
- Controlling a channel from a device or location; the Channels tab does that.
- Search and filters.
- Settings other than the theme; the theme does not sync between devices.
- Signal strength over SRPC, on groups, or for thermostat and other channel screens.
- Issues #36, #37, #38 and #40.

## 3. Constraints

From the `supla-cloud` source at 099f50f73, read and not run:

- Read routes, all allowed by the fourteen scopes of ADR-0024:

  | View | Request | Scope |
  | --- | --- | --- |
  | Devices | `GET iodevices?include=channels,location,connected,state` | `iodevices_r` |
  | Locations | `GET locations?include=iodevices,accessids` and `GET channels` | `locations_r`, `channels_r` |
  | Client apps | `GET client-apps?include=accessId,connected` | `clientapps_r` |
  | Access identifiers | `GET accessids?include=locations,clientApps,activeNow` | `accessids_r` |
  | Notifications | `GET notifications?include=accessIds` | none (any token) |
  | Account | `GET users/current` | `account_r` |

- The answers' keys, where they differ from the names in §5.1:

  | Entity | Keys |
  | --- | --- |
  | `Device` | `lastConnected`, `lastIpv4`, `regDate`, `regIpv4`, `location`, `channels` |
  | `ManagedLocation` | `ioDevices`, `accessIds` (the includes are lower case) |
  | `ClientApp` | `lastAccessDate`, `lastAccessIpv4`, `regDate`, `regIpv4`, `accessId` |
  | `AccessId` | `activeFrom`, `activeTo`, `activeHours`, `activeNow`, `locations`, `clientApps` |
  | `CloudNotification` | `title`, `body`, `accessIds` |
  | `AccountDetails` | `email`, `timezone`, `locale`, `ioDevicesRegistrationEnabled`, `clientsRegistrationEnabled` (dates) |
  | `LinkedChannel` | `id`, `caption`, `functionId`; in `GET channels` also `locationId` |

- A location's own `channels` holds only channels moved there one by one. A channel that inherits its device's location
  is missing from it. A channel's `locationId`, in every answer, is the location that applies.
- An `include` that the route does not know answers 400. `include=password` returns plain-text passwords.
- The lists are complete (no paging). For `connected`, the cloud asks its server about each device or client app; with
  `channels` it reads each channel's state anyway, so adding `state` costs it no further queries.
- Dates are ISO-8601 strings; `lastConnected` may be null. IP addresses are dotted strings at this API version.
- An access identifier's `activeHours` is null or a map of weekday (1 is Monday, 7 Sunday) to a list of hours (0 to
  23), in the account's time zone.
- `notifications` returns only notifications with at least one recipient.
- `users/current` also returns details of the calling token (name, scope), not the token itself.
- Signal is in a channel's `state.extendedState`, the last state the server stored: `wifiSignalStrength` (%),
  `wifiRSSI` (dBm) and `bridgeNodeSignalStrength` (%, for a device behind a radio bridge). It is present only for
  channels that report an extended state.
- The cloud's default request limit is 1000 per hour per user; the cloud logs but does not block by default.
- Material 3 allows three to five destinations in a navigation bar, so this tab is the last that fits.
- UI text keeps to Roboto's glyphs (web build).

  > Superseded by ostoja-branding design §11 · 2026-12-29: UI text keeps to the glyphs of the bundled fonts, Inter, Space
  > Grotesk and Roboto (ostoja-branding design §5.3).

## 4. Options considered

**Entry point** (the engineer's choice, 2026-12-23): a fifth tab (chosen); a menu in the app bar, harder to find; or a
tab only in wide windows, two routes to build and test.

**Depth** (the engineer's choice): list plus detail screen (chosen), which later editing needs; expandable rows, less
work but no links between items; or a detail screen for devices only.

**Sensitive fields** (the engineer's choice): IP addresses but no passwords (chosen); neither; or passwords after an
unlock.

**Loading** (the engineer's choice): each view loads its own list and repeats it every 60 s (chosen); only on opening,
the simplest, but "connected" goes stale; or all six lists together, six requests to look at one.

**Issues** (the engineer's choice): #35 on the device screen and on channel cards, and #39 with both pages. The other
open issues change unrelated parts of the app.

**Where the theme is stored:** the stores the app already has: secure storage on Android and `localStorage` on the web
(chosen, no new dependency); or `shared_preferences`, a new dependency for one value.

## 5. Chosen design

![Open a view, then a detail screen](../diagrams/management-read-views/open-view.svg)

Diagram source: [open-view.puml](../diagrams/management-read-views/open-view.puml).

ADRs: none. The structure follows ADR-0005 and ADR-0010, and the token rule is ADR-0024.

### 5.1 Domain

New immutable entities in `domain/entities/`. Every nullable field means the cloud gave no usable value.

- **`LinkedItem`** (`linked_item.dart`): `id`, `caption` (`String?`). A related item as another item's answer names it.
- **`LinkedChannel`** (`linked_item.dart`): `id`, `caption` (`String?`), `function` (`ChannelFunction`).
- **`Device`** (`device.dart`): `id`, `name`, `comment` (`String?`, the user's own name for it), `enabled`,
  `connected` (`bool?`), `softwareVersion`, `lastConnected`, `lastIp`, `registered`, `registrationIp`, `location`
  (`LinkedItem?`), `channels` (`List<LinkedChannel>`), `wifiSignal` (`int?`, 0–100) and `wifiRssi` (`int?`, dBm).
- **`ManagedLocation`** (`managed_location.dart`): `id`, `caption`, `enabled`, `devices` and `accessIds`
  (`List<LinkedItem>`), `channels` (`List<LinkedChannel>`). The existing `Location` (id and caption of a channel's
  room) is unchanged.
- **`ClientApp`** (`client_app.dart`): `id`, `name`, `caption`, `enabled`, `connected` (`bool?`), `softwareVersion`,
  `lastAccess`, `lastIp`, `registered`, `registrationIp`, `accessId` (`LinkedItem?`).
- **`AccessId`** (`access_id.dart`): `id`, `caption`, `enabled`, `activeNow` (`bool?`), `activeFrom`, `activeTo`,
  `activeHours` (`Map<int, List<int>>?`, weekday to hours), `locations` and `clientApps` (`List<LinkedItem>`).
- **`CloudNotification`** (`cloud_notification.dart`): `id`, `title`, `body`, `recipients` (`List<LinkedItem>`, access
  identifiers).
- **`AccountDetails`** (`account_details.dart`): `email`, `timezone`, `locale`, `devicesRegistrationUntil` and
  `clientAppsRegistrationUntil` (`DateTime?`, null when adding is off).
- **`ThemeChoice`** (`theme_choice.dart`): enum `system`, `light`, `dark`.
- **`ChannelState.signalStrength`** (`int?`, 0–100), in the base class next to `batteryLevel` and handled like it: part
  of equality, and kept from the current state by `ApplyLiveValues`, because an SRPC push does not carry it.

Ports in `domain/repositories/`:

- **`ManagementRepository`**: `listDevices()`, `listLocations()`, `listClientApps()`, `listAccessIds()`,
  `listNotifications()`, `accountDetails()`. One port, because one screen family uses it and one adapter serves it.
- **`SettingsStore`**: `loadTheme()` returns `ThemeChoice?`, `saveTheme(ThemeChoice)`.

### 5.2 Use cases

- `ListDevices`, `ListLocations`, `ListClientApps`, `ListAccessIds`, `ListNotifications`: each calls the port and
  sorts by the name shown, ignoring case, then by id.
- `ReadAccountDetails`: calls the port.
- `LoadTheme`: returns the stored choice, or `system` when none is stored or the store fails.
- `SaveTheme`: writes the choice.

### 5.3 Adapter

`SuplaCloudRestClient` exposes `client.management`, a `ManagementRepository` view like `client.cloudSchedules`, and
`CloudClient` gains `management`. It sends exactly the requests of §3 and keeps only the fields of §5.1.

- **Channels of a location:** `listLocations()` sends both requests and gives each location the channels whose
  `locationId` is its id. If either request fails, the view fails as a whole.
- An entry without an integer `id` is dropped. Any other missing or wrongly typed field becomes null, false for
  `enabled`, or an empty list. A body that is not a list (or, for the account, an object with a string `email`) is
  `ServerError`, as today.
- `caption` and `comment` that are blank become null.
- A date that does not parse is null. An IP address is kept only when it is a string that `Uri.parseIPv4Address`
  accepts, so nothing else can appear as one.
- `activeHours`: weekdays outside 1–7 and hours outside 0–23 are dropped.
- **Signal of a device:** `wifiSignalStrength` and `wifiRSSI` of its first channel that has the former; the RSSI is
  shown only with it.
- **Signal of a channel** (`listChannels`, `channelStates`): `wifiSignalStrength`, else `bridgeNodeSignalStrength`,
  as an integer 0–100; otherwise null, never an error.
- 401 and 403 are `Unauthorized`, as on every PAT route: the start check has confirmed the scopes, so a refusal means
  that the token is no longer valid.

### 5.4 Manage tab and navigation

- `HomeScreen` gains a fifth destination, "Manage" (`Icons.tune`), after Schedules, and a required `manage` widget. The
  tab itself polls nothing; `HomeScreen` skips the poll calls for it. The four polls stop while it is shown, as for any
  hidden tab.
- `ManageScreen` (`entry/flutter/management/manage_screen.dart`): an app bar with "Sign out", as on the other tabs, and
  a list of eight rows with an icon each, in the order of G1. A row pushes its screen.
- The management banner of an unlock stays where it is, on the home screen.

### 5.5 Lists and details

Two generic screens and one controller serve the five list views, since they differ only in data and texts:

- **`ManageListController<T>`** (`manage_list_controller.dart`): takes the load function, `onUnauthorized` and an
  optional initial list. It holds the items, the banner text and a `PollController` with `slow` set from the start, so
  the poll runs every 60 s. Errors are handled as in `CloudScheduleListController`: a failed refresh keeps the last
  items and sets the banner, and `Unauthorized` stops the poll and signs out.
- **`ManageListScreen<T>`**: an app bar with "Refresh", `ErrorBanner`, pull-to-refresh and one row per item (icon,
  name, a status line, an arrow). An empty list shows a sentence. In a wide window it is capped at 720 dp (`WideCap`).
- **`ManageDetailScreen<T>`**: the same frame around one item found by id in the refreshed list. The body is a column
  of label and value rows, then a section per kind of related item. If the item has gone, it says "This item is no
  longer in the account."
- Each screen owns its controller and disposes it with its route. A detail opened from its list starts with that
  list's items, so it shows at once. One opened from a related item loads first: it shows a spinner, or only
  the banner when that load fails. "No longer in the account" appears only after a load that succeeded.
- `manage_views.dart` holds, per view, the texts, the rows and the links.
- The account screen uses the same controller with a list of one.

Tapping a related device, location, client app or access identifier opens its detail screen. Related channels show
their icon and caption and are not tappable.

Texts:

- **Names.** Device: comment, else name. Client app: caption, else name. Location, access identifier: caption.
  Notification: title, else body. When all are missing: "Unnamed" and the kind, for example "Unnamed device".
- **Status line.** "Off in Supla" when disabled; else for devices and client apps "Connected" or "Not connected"
  (nothing when unknown), and for access identifiers "Active now" or "Not active now". Locations show the number of
  devices and channels. Notifications show the body, or nothing when the title is missing and the body is the name.
- **Missing values.** A field without a value has no row, except "Last connected: never" for a device.
- **Dates** use local time with the year ("23 Dec 2026 07:30").
- **Active hours**: one line per weekday with its ranges ("Mon 08:00-12:00, 14:00-16:00"), under the heading
  "Active hours (account's time zone)". Dates are in the phone's or browser's time zone.
- **Registration windows** on the account screen: "Adding devices: on until …" or "off", and the same for client apps.

### 5.6 Signal strength

- **Device screen:** a "Wi-Fi signal" row, for example "72 % (-61 dBm)", only when `connected` is true. Otherwise the
  stored value is old or of unknown age, and there is no row.
- **Channel card:** an icon with one to three bars and the percentage, next to the battery level, when the channel is
  online and has a value. An offline channel's stored value is old, so it is not shown. The card's screen-reader label
  ends with ", signal 72 %", after the value line and any ", heating" or ", cooling". The visible icon and percentage
  are excluded from semantics, so the signal is read once. The battery stays its own text node.
- Cards of channels without a value look as they do today.

### 5.7 Settings and theme

- `ThemeController` (`entry/flutter/settings/theme_controller.dart`), a `ChangeNotifier` owned by `OstojaApp`'s state,
  holds the current `ThemeChoice` and saves changes through `SaveTheme`. The choice applies at once; if saving fails,
  it holds until the app restarts and the screen says "Could not save this setting."
- `OstojaApp` takes a required `settingsStore`, loads the theme before it shows the first screen, and passes the
  choice to `MaterialApp.themeMode`.
- `SettingsScreen` has one section, "Theme", with the options "Follow the system", "Light" and "Dark".
- Adapters: `SecureSettingsStore` (Android, `flutter_secure_storage`, key `ostoja.settings.theme`) and
  `WebSettingsStore` (over `KeyValueStorage` on `localStorage`, same key). An unknown stored value counts as none.
- `SignOut` does not touch it.

### 5.8 About

`AboutScreen` (`entry/flutter/about/about_screen.dart`) shows the app's name and version, "Licence:
GPL-3.0-or-later", the credit to Supla that `README.md` gives, `https://github.com/lsawicki-cdv/ostoja` as
selectable text, and "Open-source licences", which opens Flutter's `showLicensePage`.

- The version is the existing `appVersion` (`entry/config/app_version.dart`), which a test already compares with
  `pubspec.yaml`.
- Flutter collects the packages' licences. The app adds the licence of the bundled Roboto font, which becomes an asset.

  > Superseded by ostoja-branding design §11 · 2026-12-29: the app adds the licences of Inter, Space Grotesk and Roboto
  > (ostoja-branding design §5.3).

### 5.9 Fake cloud and live suite

- The fake cloud serves the six routes with the scope checks of §3 and answers 400 for an unknown `include`. It also
  answers 400 for `password`, so a test fails if the app ever asks for it.
- Devices and locations are built from the ids in `channels.json`, so links between them hold. Some fixture channels
  inherit their device's location. As in the cloud, `locations?include=channels` leaves those out, so a test fails if
  the app ever goes back to that include. A hand-made fixture (`management.json`) adds their details, the client apps,
  the access identifiers, the notifications and the account, all made up. `just record-fixtures` does not record these
  routes, because they return IP addresses and an e-mail.
- `extendedState` keeps the three signal keys in the sanitiser, and hand-made channels carry them.
- **Live, read-only:** the six new reads parse (Locations also reads `GET channels`), every linked id in one list exists
  in the other, and every channel in the devices answer appears under the location that its `locationId` names there. A
  failure names the view and the error's type only.

### 5.10 Documentation

`CLAUDE.md` (architecture, routes, fake cloud, live suite), `README.md`, `apps/mobile/README.md`, and the roadmap's M7b
row.

## 6. Architecture

Approach B (Clean Architecture), as ADR-0005; no deviation.

| Layer | Directory in `apps/mobile` | New or changed |
| --- | --- | --- |
| Domain / Entities | `lib/domain/entities/` | the entities of §5.1; `ChannelState.signalStrength` |
| Domain / Repositories (ports) | `lib/domain/repositories/` | `ManagementRepository`, `SettingsStore` |
| UseCases | `lib/use_cases/` | `ListDevices`, `ListLocations`, `ListClientApps`, `ListAccessIds`, `ListNotifications`, `ReadAccountDetails`, `LoadTheme`, `SaveTheme`; `ApplyLiveValues` keeps the signal |
| Entry / adapters | `lib/entry/adapters/`, `web/` | `SuplaCloudRestClient.management`; `SecureSettingsStore`, `WebSettingsStore` |
| Entry / flutter | `lib/entry/flutter/management/`, `settings/`, `about/`, `home/`, `ui/` | `ManageScreen`, `ManageListController`, `ManageListScreen`, `ManageDetailScreen`, `manage_views.dart`; `ThemeController`, `SettingsScreen`; `AboutScreen`; fifth destination; signal on `ChannelCard` |
| Entry / config | `lib/entry/config/`, `lib/main.dart`, `lib/main_web.dart` | wiring |

Outside the app: `packages/supla_fake_cloud`. `apps/proxy` is unchanged; it forwards these GETs already.

## 7. Security-relevant surface

- **Inputs.** The cloud's answers to six more routes. Names, comments and notification texts are free text from devices
  and users; they are shown as plain text only. The stored theme value.
- **Trust boundaries.** No new host. The requests use the stored PAT, on the web through the local proxy.
- **Data shown.** The account's e-mail, IP addresses of devices and phones, and the names of phones that may connect:
  personal data, on screen for whoever holds the unlocked phone or browser tab. The app keeps it in memory only, while
  the screen is open, and logs none of it.
- **Secrets.** The app never requests passwords (§3). It ignores the token details in `users/current` and everything
  else it does not show.
- **No writes.** `ManagementRepository` has no method that changes anything, and only GETs are sent.
- **Test data.** Fixtures are made up; live tests print no value.
- **Network exposure.** None added.
- **PSP.** The §3 table is still empty. This feature shows personal data that the app did not read before. The §2
  context does not change.

## 8. Testing approach

| Level | What |
| --- | --- |
| Unit | Use cases: sorting, `LoadTheme` falls back to `system`. `ManageListController`: 60 s cadence, initial items, banner keeps items, sign-out on refusal, nothing after dispose. `ThemeController`. `ApplyLiveValues` keeps the signal |
| Adapter (`MockClient`) | Exact path and `include` of each request, and none contains `password`; missing, wrong and hostile field values; dropped entries; a location's inherited channels; IP and date rules; signal keys and ranges, also from `channels/states`; 401, 403, 500 and a bad body |
| Integration (fake cloud, `test()`) | The six reads; links resolve across lists; a token without a scope is refused |
| Fake cloud package | Routes, scopes, unknown `include`, `password` refused, sanitiser keeps the signal keys |
| Widget | The tab's rows and navigation, polls stopped while it is shown; list, empty list, banner, refresh and pull; detail rows, missing values, item gone, link to another detail and back; card signal online, offline and absent, read once by a screen reader; device signal hidden when not connected; a linked detail whose first load fails; settings change the theme at once; a failed save; about page and licences; wide layout |
| Accessibility | The tab, a list, a detail and settings, light and dark; five labels fit at 320 dp and large text |
| Golden | Manage tab; device list and detail; access identifier detail; account; settings; about; cards with a signal. Existing home images change by the fifth destination; card images without a signal do not |
| Web (`just check-web`) | The build compiles; `WebSettingsStore` over the browser's storage |
| Live (manual) | §5.9 |
| Patrol (`just ux`) | Open Manage, Devices, a device, its location, and go back; switch the theme to dark |

## 9. Open questions

None. Settled with the engineer on 2026-12-23: the choices in §4.

## 10. Behaviour changes and consequences

- **The signed-in home has five tabs.**
  - Before: four. Now: "Manage" is the fifth, in the bar and in the rail.
  - Relied on by the `HomeScreen` widget tests, goldens and Patrol flows. Consequence: labels in the bar are narrower;
    the home images are regenerated; no further tab fits.
- **Labels in the bar grow less with large text on narrow phones.** Before: up to 1.3 times on every phone. Now: at most
  the window's width divided by 320 (1.0 at 320 dp, 1.125 at 360 dp), and 1.3 from 416 dp. The rail and the rest of the
  app are not limited.
- **`HomeScreen` needs a `manage` widget, `CloudClient` a `management` port and `OstojaApp` a `settingsStore`.** Every
  test that builds them passes one.
- **Channel cards can show a signal.** Before: battery only. Now: online channels with a value also show the signal,
  and it is part of the screen-reader label. Relied on by users and by tests that match the label. Consequence: cards
  with a battery, a signal and a switch have less room; the row wraps, as it does today.
- **The signal is part of a channel state's equality.** `ChannelListController.applyLive` compares whole states to skip
  pushes that change nothing. Consequence: none, because `ApplyLiveValues` keeps the current signal. The pending
  tracker compares requested fields only, so confirmation does not change.
- **The theme can differ from the system's.** Before: the app always followed the system. Now: it does until the user
  chooses otherwise. The Android launch screen still follows the system, so the first frame can differ.
- **One more value is stored, and it outlives the session.** Before: only the install id outlived sign-out, and on the
  web the tab. Now: the theme choice does too, in secure storage on the phone and in `localStorage` in the browser. It
  is not secret. Relied on by the web build's rule that nothing else is kept. Uninstalling the app or clearing the
  site's data removes it.
- **The first screen waits for the theme to load.** Before: only for the saved token. The extra read is local, and a
  failure falls back to the system theme.
- **More requests while a management view is open.** One GET per minute per open view, or two for Locations. The tabs'
  own polls (one to six per minute) stop meanwhile.
- **The fake cloud answers six more routes.** Before: 404.
- **Fixtures carry signal values.** Before: the sanitiser kept two `extendedState` keys. Now: five. Relied on by the
  sanitiser's test "limits extendedState and clears userIconId" and by tests that read the channel fixtures.
  Consequence: they change, and the next `just record-fixtures` keeps the account's real signal values, which identify
  nothing.
- **`just live` reads six more routes.** It needs the fourteen-scope token, as since management-token. It still
  changes nothing.

## 11. Effect on existing specs

| Artifact | Section | Statement | Kind | What holds now |
| --- | --- | --- | --- | --- |
| docs/sdd/design/cloud-schedules.md | 8 Testing approach | Widget and Golden rows: "`HomeScreen` four tabs"; "the `HomeScreen` goldens with four tabs" | stale | Five tabs |
| docs/sdd/design/cloud-schedules.md | 10 Behaviour changes | "The signed-in home has four tabs." | stale | It has five; the fifth is Manage |
| docs/sdd/design/scenes-groups-schedules.md | 2 (G3), 5.3, 9 and 10, notes | Notes: the home has four tabs, Channels, Groups, Scenes and Schedules | stale | Five tabs, with Manage last (management-read-views §5.4) |
| docs/sdd/design/web-build.md | 5.8 Wide layout, `HomeScreen` | The rail has "the same four destinations, order and `shown` handling" | stale | Both have five destinations; Manage has no poll, so no `shown` handling |
| docs/sdd/design/ux-refresh.md | 2 Goals and non-goals, G1 | "light and dark, following the system setting" | stale | Follows the system until the user chooses light or dark (management-read-views §5.7) |
| docs/sdd/design/ux-refresh.md | 5.1 Theme | "`OstojaApp` sets `theme`, `darkTheme` and `themeMode: ThemeMode.system`." | stale | `themeMode` comes from the user's stored choice, by default `system` |
| docs/sdd/design/ux-refresh.md | 10 Behaviour changes, Theme and dark mode | "follows the system light/dark setting" | stale | By default; the user can choose light or dark |
| docs/sdd/design/ux-refresh.md | 5.3 Home screen | "the icon (…) and the battery level when present" | stale | Also the signal strength of an online channel that has one (management-read-views §5.6) |
| docs/sdd/design/ux-refresh.md | 5.3 Home screen; 8 Testing approach, Widget row | "Each card's `Semantics` label is the caption, a comma, and today's tile value line" (§5.3); "semantics label is the caption, a comma and today's tile value line" (§8) | stale | The label then ends with the signal, when the card shows one (management-read-views §5.6) |
| docs/sdd/design/thermostat-refinements.md | 5.3 | The label is "the caption, a comma, the tile value line, then ", heating" or ", cooling"" | stale | The signal follows that, when the card shows one |
| docs/sdd/design/sensors-meters-icons.md | 5.1, Parsing rules | "This is the one exception to the wrong-type rule above" (`batteryLevel`) | stale | The signal keys of `extendedState` are read the same way (management-read-views §5.3) |
| docs/sdd/design/thermostat-modes.md | 10 Behaviour changes | "the battery level stays the exception: an odd value gives null" | stale | So does the signal |
| docs/sdd/design/live-updates.md | 5.2 Use cases, and 5.4 Covered kinds, column "Kept from REST" | `ApplyLiveValues` "keeps `batteryLevel` and any field §5.4 marks as REST-kept" | stale | It also keeps `signalStrength`, for every covered kind |
| docs/sdd/design/mobile-app-foundation.md | 5.3 Flows, Poll, note | "each tab of the home screen has its own `PollController`" | stale | Every tab but Manage, whose screens each have one that runs every 60 s (management-read-views §5.4, §5.5) |
| docs/sdd/design/scenes-groups-schedules.md | 5.3 Navigation and polling | "Each tab's controller has its own `PollController`" | stale | Every tab but Manage |
| docs/sdd/plan/scenes-groups-schedules.md | Summary, note | "the home has four tabs, with Schedules" | stale | Five tabs, with Manage |
| docs/sdd/design/web-build.md | 2 Goals and non-goals, G3 | "The only thing kept longer is the install id, which is not secret." | contradiction | The theme choice is kept longer too, also not secret (management-read-views §5.7) |
| docs/sdd/threats/web-build.md | Introduction | "local storage (the install id)" | stale | Local storage also holds the theme choice |
| docs/sdd/design/web-build.md | 8 Testing approach, Same origin | "go through the four tabs" | stale | Five tabs |
| docs/sdd/design/sensors-meters-icons.md | 5.5 Fixtures, fake cloud and live checks | "`extendedState` limited to `batteryLevel` and `batteryPowered`" | stale | The sanitiser also keeps `wifiSignalStrength`, `wifiRSSI` and `bridgeNodeSignalStrength` |
| docs/adr/0007-channel-state-sealed-per-kind.md | Decision | "Fields common to all kinds (today `batteryLevel`) live on the base class." | stale | `signalStrength` is there too (ADR, not annotated) |
| docs/adr/0010-ostoja-ui-kit-and-theme.md | Decision | "`theme.dart` (light and dark `ThemeData` from one seed colour, `ThemeMode.system`)" | stale | The mode is the user's choice, by default the system's (ADR, not annotated) |

## 12. Assumptions

- The six answers have the fields and nesting that the source shows. Read, not run; the live test checks it once the
  engineer has a fourteen-scope token.
- The account's devices store the Wi-Fi signal under the keys that Supla's web page reads. If none does, the app shows
  no signal and nothing else changes.
- `iodevices` with `channels` and `state` answers within the client's 10 s timeout for the account's size; today's
  `channels?include=location,state` reads the same states.
