# Plan — management-read-views

Status: approved
Approved-by: Łukasz Sawicki · 2026-12-23
Reads: docs/sdd/design/management-read-views.md, docs/sdd/threats/management-read-views.md,
docs/sdd/pipeline-review.md

## Summary

**Context.** The user cannot see in the app what the account consists of: devices, locations, client apps, access
identifiers, notifications and account settings. The later M7b features edit these things and need screens that show
them first. This plan adds a fifth tab, "Manage", with read-only lists and details, and two small issues with it: signal
strength (#35), and settings and about (#39).

Sixteen tasks, each with its failing test first. The fake cloud comes first (T1, T2). Then the signal (T3, T4), the
domain and adapter of the views (T5, T6), settings (T7, T8) and about (T9), the controller, texts and screens (T10–T12),
the tab and its wiring (T13), and last Patrol, the live tests and the docs (T14–T16). Nothing is visible in the app
before T13, except the signal (T4). "Threat M<n>" is the threat model's number; M7–M9 are accepted. The superseded
notes of design §11 were written when the design was approved.

**Local checks** (`docs/sdd/pipeline-review.md` §2):

- Every task runs `just check` before its commit. T7–T9, T12 and T13 also run `just check-web`.
- `just goldens` regenerates images; they are committed with the task that changed them. No other image may change.
- gitleaks runs on every commit.
- Before merging: `just ux` on the emulator, and `(source ~/.config/ostoja.env; just live)` with a fourteen-scope
  token. Pull request #41 (`management-token`) must be merged first.

**Conventions:**

- Tests that open real sockets use `test()`; widget tests and goldens use in-memory fakes with made-up data.
- No test, failure text or output prints a token, host, e-mail, IP address, id or caption of the real account.
- Commits follow CLAUDE.md: subject starts with `NO_TICKET`, at most 72 characters, no attribution trailers,
  `git commit` in its own shell call. The branch is pushed after each task and the CI result reported.

## Tasks

- [x] **T1: Fake cloud: the six read routes**
  - Traces: design §3 Constraints; §5.9 Fake cloud and live suite; §8 Testing approach (Fake cloud package); §10; threats M1, M5
  - Files: `packages/supla_fake_cloud/lib/src/server.dart`, `packages/supla_fake_cloud/lib/src/state.dart`, `packages/supla_fake_cloud/fixtures/management.json`, `packages/supla_fake_cloud/test/server_test.dart`, `packages/supla_fake_cloud/README.md`
  - Test first:
    - Each of `iodevices`, `locations`, `client-apps`, `accessids`, `notifications` and `users/current` answers 200
      with the keys of design §3 when asked with the includes of §3. Without an include its keys are absent.
    - Without the scope of §3 the route gives 403; `notifications` needs none. A webapp token still gets 401.
    - An unknown `include` gives 400 on each route, and so does `password` on `locations` and `accessids`.
    - Every `locationId` and `iodeviceId` in `GET channels` exists in the new lists, and every link of one list (device,
      location, client app, access identifier) exists in the other list.
    - `locations?include=channels` leaves out a channel that inherits its device's location and holds one that was
      moved; `GET channels` gives both their effective `locationId`.
    - A linked device carries `name` and `comment` and no `caption`, as in the cloud; a linked client app carries `name`
      and `caption`.
    - `connected` follows `/_control/devices/<id>/offline`, and `reset` restores it.
    - `users/current` also holds the calling token's name and scope, as the cloud does, but no token.
  - Steps:
    1. Write the tests.
    2. Write `management.json` by hand, all values made up (addresses from 192.0.2.0/24, an `example.org` e-mail):
       details for some devices, with defaults for the other device ids of `channels.json`; two client apps; two access
       identifiers, one with active hours; two notifications; the account. Include a device that never connected, one
       disabled item, a blank caption and a null date.
    3. Load it in `CloudState.reset()`; a fixtures directory without the file has none of these items. Build devices
       and locations from the ids in `channels.json`. `management.json` gives device 1 a location; any other device, and
       device 1 when that location no longer exists, takes its first channel's. A channel is moved when its
       `locationId` differs from its device's, else inherited. Device and location details and links whose id is not in
       `channels.json` are left out, since a new recording can renumber ids.
    4. Add the routes with `_need` and one shared `include` check. Existing routes stay as lenient as they are.
    5. Describe the routes and the fixture in the README, and that `management.json` is checked after a recording.
  - Done when: the tests pass and `just check` is green.

- [x] **T2: Fake cloud: signal values in the sanitiser and the fixtures**
  - Traces: design §3 Constraints (signal keys); §5.9 Fake cloud and live suite; §8 Testing approach (Fake cloud package); §10 (fixtures carry signal values); threat M5
  - Files: `packages/supla_fake_cloud/lib/src/sanitiser.dart`, `packages/supla_fake_cloud/fixtures/channels.json`, `packages/supla_fake_cloud/fixtures/states.json`, `packages/supla_fake_cloud/test/sanitiser_test.dart`, `packages/supla_fake_cloud/README.md`
  - Test first:
    - "limits extendedState and clears userIconId" also keeps integer `wifiSignalStrength`, `wifiRSSI` and
      `bridgeNodeSignalStrength`; other types of these keys, and every other key such as `mac` and `ipv4`, are dropped.
    - The hand-made entries hold a channel with `wifiSignalStrength` and `wifiRSSI`, and another with only
      `bridgeNodeSignalStrength`. "the committed files equal the output of addHandmade" passes.
  - Steps: write the tests; extend `_extendedState`; give the hand-made switch (130) the Wi-Fi keys and the hand-made
    door sensor (100) the bridge key, in `sanitiser.dart` and, by hand, the same values in both fixture files. The
    switch is in the files twice, because the user-icon channel is made from the same entry; both get the keys.
  - Done when: `just check` is green and the fixture diff holds only these keys. `just record-fixtures` is not run.

- [x] **T3: Channel signal strength in the domain and the adapter**
  - Traces: design §5.1 Domain (`ChannelState.signalStrength`); §5.3 Adapter (signal of a channel); §8 Testing approach (Unit, Adapter); §10 (state's equality); G5
  - Files: `apps/mobile/lib/domain/entities/channel_state.dart`, `apps/mobile/lib/use_cases/apply_live_values.dart`, `apps/mobile/lib/entry/adapters/supla_cloud_rest_client.dart`, `apps/mobile/test/unit/domain/channel_state_test.dart`, `apps/mobile/test/unit/use_cases/apply_live_values_test.dart`, `apps/mobile/test/integration/supla_cloud_rest_client_test.dart`
  - Test first:
    - Two states of every kind that differ only in `signalStrength` are not equal.
    - `ApplyLiveValues` keeps the current signal for each of its four merged kinds.
    - Adapter (`MockClient`), from `listChannels` and from `channelStates`: `wifiSignalStrength` wins over
      `bridgeNodeSignalStrength`; the bridge value is used when the first is absent or unusable; 0 and 100 are kept;
      -1, 101, a string, a fraction, a null and an `extendedState` that is not an object give null, never an error.
  - Steps: write the tests; add the field to the base class, to each constructor and to each `_fields`; read it in
    `_state` with one helper next to `_battery`, and pass it to every state.
  - Done when: the tests pass, `just check` is green and no golden image changes.

- [x] **T4: Signal on the channel card**
  - Traces: design §5.6 Signal strength (Channel card); §8 Testing approach (Widget, Accessibility, Golden); §10 (channel cards can show a signal); G5; threat M4
  - Files: `apps/mobile/lib/entry/flutter/ui/channel_card.dart`, `apps/mobile/test/widget/channel_card_test.dart`, `apps/mobile/test/widget/accessibility_test.dart`, `apps/mobile/test/goldens/screens_golden_test.dart`, `apps/mobile/test/goldens/goldens/ci/signal_card.png`
  - Test first:
    - An online card with 72 shows an icon and "72 %" beside the battery; an offline card and a card without a value
      show neither.
    - One, two or three bars: 0–33, 34–66 and 67–100 %.
    - The label ends with ", signal 72 %", after the value line and after ", heating" when active. The percentage is
      not a semantics node of its own, so it is read once; the battery still is.
    - A card with a battery, a signal, a switch and an arrow does not overflow at the narrowest column.
    - Golden: online cards with a signal and with a signal and a battery, light and dark. Accessibility: one such card
      in the list test.
  - Steps: write the tests; add the icon row and the label part; run `just goldens`.
  - Done when: `just check` is green and only `signal_card.png` is new; existing images are unchanged.

- [x] **T5: Entities, port and use cases of the views**
  - Traces: design §5.1 Domain; §5.2 Use cases; §6 Architecture; §8 Testing approach (Unit); G2, G4; threats M2, M6
  - Files: `apps/mobile/lib/domain/entities/linked_item.dart`, `apps/mobile/lib/domain/entities/device.dart`, `apps/mobile/lib/domain/entities/managed_location.dart`, `apps/mobile/lib/domain/entities/client_app.dart`, `apps/mobile/lib/domain/entities/access_id.dart`, `apps/mobile/lib/domain/entities/cloud_notification.dart`, `apps/mobile/lib/domain/entities/account_details.dart`, `apps/mobile/lib/domain/repositories/management_repository.dart`, `apps/mobile/lib/use_cases/list_devices.dart`, `apps/mobile/lib/use_cases/list_locations.dart`, `apps/mobile/lib/use_cases/list_client_apps.dart`, `apps/mobile/lib/use_cases/list_access_ids.dart`, `apps/mobile/lib/use_cases/list_notifications.dart`, `apps/mobile/lib/use_cases/read_account_details.dart`, `apps/mobile/lib/use_cases/sort_by_shown_name.dart`, `apps/mobile/test/unit/use_cases/fake_management_repository.dart`, `apps/mobile/test/unit/use_cases/management_lists_test.dart`, `apps/mobile/test/unit/domain/management_entities_test.dart`
  - Test first:
    - `shownName`: a device gives its comment, else its name; a client app its caption, else its name; a notification
      its title, else its body; a location and an access identifier their caption; null when all are missing or blank.
    - Each list use case sorts by the name shown, ignoring case, then by id; items without a name come last. An error
      of the port is passed on.
    - `ReadAccountDetails` returns the port's answer.
  - Steps: write the tests and the in-memory `FakeManagementRepository` (lists, an error per call, a call count);
    write the immutable entities with exactly the fields of design §5.1 plus the getter `shownName`, which the sort and
    the screens share; write the port with its six reads and nothing that writes; write the use cases with the one
    comparison in `sort_by_shown_name.dart`.
  - Done when: the tests and `architecture_test.dart` pass and `just check` is green.

- [x] **T6: Adapter `client.management`**
  - Traces: design §3 Constraints (requests, keys); §5.3 Adapter; §7 Security-relevant surface; §8 Testing approach (Adapter, Integration); G4, G5; threats M1, M2, M3, M6
  - Files: `apps/mobile/lib/entry/adapters/supla_cloud_rest_client.dart`, `apps/mobile/lib/entry/adapters/management_parsing.dart`, `apps/mobile/test/integration/supla_cloud_management_test.dart`, `apps/mobile/test/integration/management_fake_cloud_test.dart`
  - Test first:
    - **Requests** (`MockClient`): each method sends exactly the GETs of design §3, with that path and `include`; no
      URL contains `password`.
    - **Fields:** every key of §3 lands in its §5.1 field; blank `caption` and `comment` give null.
    - **Linked names:** a linked device's `LinkedItem.caption` is its comment, else its name; a linked client app's is
      its caption, else its name; any other linked item's is its caption. Null only when all are missing or blank.
    - **Bad values:** an entry without an integer `id` is dropped, also among linked items; any other missing or
      wrongly typed field gives null, false for `enabled`, or an empty list; a list body that is not a list, and an
      account without a string `email`, give `ServerError`.
    - **IP and dates:** an IP address that is a number, a host name or text gives null; a date that does not parse
      gives null.
    - **`activeHours`:** weekdays outside 1–7 and hours outside 0–23 are dropped; null stays null.
    - **Locations:** a channel lands under the location of its `locationId`, also when the location's own answer does
      not name it; if either request fails, `listLocations` throws that error.
    - **Device signal:** taken from the first channel that has a usable `wifiSignalStrength`; the RSSI comes from the
      same channel, and is null without a percentage.
    - **Errors:** 401 and 403 give `Unauthorized`, 500 gives `ServerError`, no connection gives `NotReachable`; no
      message holds a body, host or token.
    - **Fake cloud** (`test()`): the six reads; links resolve across the lists; a location's linked device has the same
      name as that device's `shownName`; an inherited channel is under
      its location; a token without `iodevices_r` gives `Unauthorized`.
  - Steps:
    1. Write the tests.
    2. Put the pure parsing functions in `management_parsing.dart`, because the client file is already near 1000 lines;
       share the signal helper of T3.
    3. Add the getter `management` with a private `_Management` view, like `cloudSchedules`, using `_read`.
  - Done when: the tests pass and `just check` is green.

- [x] **T7: Theme choice: port, use cases and stores**
  - Traces: design §5.1 Domain (`ThemeChoice`, `SettingsStore`); §5.2 Use cases; §5.7 Settings and theme (adapters); §8 Testing approach (Unit, Web); §10 (one more value is stored); G6, G8; threat M9
  - Files: `apps/mobile/lib/domain/entities/theme_choice.dart`, `apps/mobile/lib/domain/repositories/settings_store.dart`, `apps/mobile/lib/use_cases/load_theme.dart`, `apps/mobile/lib/use_cases/save_theme.dart`, `apps/mobile/lib/entry/adapters/secure_settings_store.dart`, `apps/mobile/lib/entry/adapters/web/web_settings_store.dart`, `apps/mobile/test/unit/use_cases/theme_test.dart`, `apps/mobile/test/unit/use_cases/fake_settings_store.dart`, `apps/mobile/test/unit/entry/settings_stores_test.dart`, `apps/mobile/test/web/browser_storage_test.dart`
  - Test first:
    - `LoadTheme` returns the stored choice, and `system` when none is stored or the store throws. `SaveTheme` writes,
      and passes an error on.
    - Both stores: write and read each choice under the key `ostoja.settings.theme`; an unknown stored value gives
      null.
    - Chrome: `WebSettingsStore` over `BrowserStorage.local()` keeps the choice in local storage only.
  - Steps: write the tests, then the code, following `SecureLiveIdentityStore` and `SessionAccessTokenStore`.
  - Done when: `just check` and `just check-web` are green.

- [x] **T8: Theme controller, settings screen and wiring**
  - Traces: design §5.7 Settings and theme; §6 Architecture (Entry / config); §8 Testing approach (Unit, Widget, Accessibility, Golden); §10 (theme, first screen); G6, G8
  - Files: `apps/mobile/lib/entry/flutter/settings/theme_controller.dart`, `apps/mobile/lib/entry/flutter/settings/settings_screen.dart`, `apps/mobile/lib/entry/config/app.dart`, `apps/mobile/lib/main.dart`, `apps/mobile/lib/main_web.dart`, `apps/mobile/patrol_test/app_test.dart`, `apps/mobile/test/unit/entry/theme_controller_test.dart`, `apps/mobile/test/widget/settings_screen_test.dart`, `apps/mobile/test/widget/app_test.dart`, `apps/mobile/test/widget/accessibility_test.dart`, `apps/mobile/test/goldens/screens_golden_test.dart`, `apps/mobile/test/goldens/goldens/ci/settings.png`
  - Test first:
    - **Controller:** starts at `system`; `load()` takes the stored choice; `choose` changes the choice and notifies
      before the save ends; a failed save keeps the choice and sets an error, which the next good save clears; nothing
      is notified after `dispose`.
    - **Screen:** a section "Theme" with "Follow the system", "Light" and "Dark"; a tap selects at once; a failed save
      shows "Could not save this setting."
    - **App:** with a stored dark choice, the first sign-in or home screen is already dark on a light system; without
      one the app follows the system; a store that throws does not stop the start; the choice survives sign-out.
    - Accessibility, light and dark. Golden: the screen, light and dark.
  - Steps:
    1. Write the tests.
    2. Write the controller and the screen (radio options, `WideCap`).
    3. In `app.dart`: a required `settingsStore`; `_OstojaAppState` owns the controller, awaits `load()` in `_start`
       before it shows the first screen, and rebuilds `MaterialApp.themeMode` from it.
    4. Pass `SecureSettingsStore` in `main.dart` and in the Patrol `_launch` (which first deletes the stored key), and
       `WebSettingsStore` in `main_web.dart`.
  - Done when: `just check` and `just check-web` are green; only `settings.png` is new. The screen opens from T13 on.

- [x] **T9: About screen**
  - Traces: design §5.8 About; §8 Testing approach (Widget, Golden); G7, G8
  - Files: `apps/mobile/lib/entry/flutter/about/about_screen.dart`, `apps/mobile/lib/entry/flutter/about/font_licence.dart`, `apps/mobile/lib/main.dart`, `apps/mobile/lib/main_web.dart`, `apps/mobile/test/widget/about_screen_test.dart`, `apps/mobile/test/widget/accessibility_test.dart`, `apps/mobile/test/goldens/screens_golden_test.dart`, `apps/mobile/test/goldens/goldens/ci/about.png`
  - Test first:
    - The screen shows "Ostoja", `appVersion`, "Licence: GPL-3.0-or-later", the credit naming "AC SOFTWARE SP. Z O.O.",
      and the repository address as selectable text, which opens nothing.
    - "Open-source licences" opens Flutter's `LicensePage` with the app's name and version.
    - After `registerFontLicence()`, `LicenseRegistry.licenses` has an entry for Roboto with the Apache 2.0 text.
    - Accessibility and golden, light and dark.
  - Steps: write the tests; write the screen with the existing `appVersion`; register the licence from the asset
    `assets/fonts/Roboto_LICENSE.txt`, which `pubspec.yaml` already bundles, and call it once in both `main` files.
  - Done when: `just check` and `just check-web` are green; only `about.png` is new.

- [x] **T10: `ManageListController`**
  - Traces: design §5.5 Lists and details (`ManageListController<T>`); §8 Testing approach (Unit); §10 (more requests); G3; threats M2, M4
  - Files: `apps/mobile/lib/entry/flutter/management/manage_list_controller.dart`, `apps/mobile/test/unit/entry/manage_list_controller_test.dart`
  - Interface: `ManageListController<T>({required Future<List<T>> Function() load, required void Function(String reason)
    onUnauthorized, List<T>? initial})`; `PollController poll`; `List<T>? items`; `bool loaded` (a load has succeeded);
    `String? banner`; `Future<void> refresh()`; `dispose()`.
  - Test first (fake-async):
    - Nothing loads before the screen is on top; then once at once and every 60 s; not while covered or paused.
    - `initial` shows before the first load, with `loaded` false.
    - `NotReachable` and `ServerError` set the banners of the other lists and keep the items; the next good load clears
      the banner.
    - `Unauthorized` stops the poll and calls `onUnauthorized` once.
    - After `dispose` a late answer or error changes nothing, notifies nobody and signs nobody out.
  - Steps: write the tests; write the class like `CloudScheduleListController`, with `poll.slow = true` from the start.
  - Done when: the tests pass and `just check` is green.

- [x] **T11: Texts, rows and links of each view**
  - Traces: design §5.5 Lists and details (`manage_views.dart`, Texts); §5.6 Signal strength (Device screen); §8 Testing approach (Widget); G2, G4, G5; threat M4
  - Files: `apps/mobile/lib/entry/flutter/management/manage_views.dart`, `apps/mobile/lib/entry/flutter/ui/date_texts.dart`, `apps/mobile/lib/entry/flutter/ui/cloud_schedule_card.dart`, `apps/mobile/test/unit/entry/manage_views_test.dart`, `apps/mobile/test/unit/entry/date_texts_test.dart`
  - Interface: `ManageView<T>` with `title`, `emptyText`, `icon`, `id(T)`, `name(T)`, `status(T)` (nullable), `rows(T)`
    (label and value pairs) and `sections(T)` (a title and its `ManageLink`s: kind, id, icon and caption; a channel's
    link has no kind, so it is not tappable). `enum ManageKind { device, location, clientApp, accessId }`. One constant
    per view: `devicesView`, `locationsView`, `clientAppsView`, `accessIdsView`, `notificationsView`, `accountView`.
  - Test first:
    - Names, with "Unnamed device" and the same for each kind, also for a link without a caption.
    - Status lines: every case of design §5.5, "Off in Supla" first; none when `connected` or `activeNow` is unknown.
    - A field without a value has no row, except "Last connected: never". The disabled state shows in the details too.
    - Dates as "23 Dec 2026 07:30", local time. Active hours as "Mon 08:00-12:00, 14:00-16:00", ranges merged, an end
      at midnight as "24:00", under "Active hours (account's time zone)".
    - "Adding devices" and "Adding client apps": "on until …" or "off".
    - The Wi-Fi row "72 % (-61 dBm)", or "72 %" without the RSSI, only when `connected` is true.
  - Steps: write the tests; move the weekday and month names from `cloud_schedule_card.dart` to `date_texts.dart` and
    use them in both; write the views, with only characters that Roboto has.
  - Done when: the tests pass, the schedule card's tests and images are unchanged, and `just check` is green.

- [x] **T12: List and detail screens**
  - Traces: design §5.5 Lists and details; §8 Testing approach (Widget, Accessibility, Golden); G2, G3, G8; threats M3, M4
  - Files: `apps/mobile/lib/entry/flutter/management/manage_list_screen.dart`, `apps/mobile/lib/entry/flutter/management/manage_detail_screen.dart`, `apps/mobile/test/widget/manage_list_screen_test.dart`, `apps/mobile/test/widget/manage_detail_screen_test.dart`, `apps/mobile/test/widget/accessibility_test.dart`, `apps/mobile/test/goldens/screens_golden_test.dart`, `apps/mobile/test/goldens/goldens/ci/manage_devices.png`, `apps/mobile/test/goldens/goldens/ci/manage_device.png`, `apps/mobile/test/goldens/goldens/ci/manage_access_id.png`, `apps/mobile/test/goldens/goldens/ci/manage_account.png`
  - Interface: both screens take `view`, `load`, `onUnauthorized` and `routeObserver`, create their
    `ManageListController` and dispose it. The list also takes `onOpen(T item, List<T> items)`; the detail takes `id`,
    `initial` and `onOpenLink(ManageLink)`.
  - Test first:
    - **List:** a spinner, then rows with icon, name, status and arrow; the empty sentence; a banner that keeps the
      rows; the "Refresh" button and a pull each load once, also on an empty list; at most 720 dp in a wide window.
    - **Detail:** rows and sections; with `initial` the item shows at once; without it a spinner, or only the banner
      when the load fails; "This item is no longer in the account." only after a load that succeeded; an item that
      changes at the cloud changes on screen; tapping a link calls `onOpenLink`; a channel is not a button.
    - A covered screen stops polling and loads again when it is back on top. A closed screen disposes its controller.
    - Long names and texts wrap without overflow at 320 dp and text scale 2; markup in a name shows as typed.
    - Accessibility: a list and a detail, light and dark. Goldens: device list, device, access identifier and account.
  - Steps: write the tests, then the two screens; share the banner, refresh and body frame between them; subscribe to
    the route observer as `CloudScheduleListScreen` does; run `just goldens`.
  - Done when: `just check` and `just check-web` are green and only the four named images are new.

- [x] **T13: The Manage tab and its wiring**
  - Traces: design §5.4 Manage tab and navigation; §5.5 Lists and details; §6 Architecture (Entry / config); §8 Testing approach (Widget, Accessibility, Golden); §10 (five tabs, `manage` widget, more requests); G1, G2, G8; threats M2, M7
  - Files: `apps/mobile/lib/entry/flutter/management/manage_screen.dart`, `apps/mobile/lib/entry/flutter/home/home_screen.dart`, `apps/mobile/lib/entry/config/app.dart`, `apps/mobile/test/widget/manage_screen_test.dart`, `apps/mobile/test/widget/home_screen_test.dart`, `apps/mobile/test/widget/app_test.dart`, `apps/mobile/test/widget/accessibility_test.dart`, `apps/mobile/test/goldens/screens_golden_test.dart`, `apps/mobile/test/goldens/goldens/ci/manage.png`, `apps/mobile/test/goldens/goldens/ci/home_channels.png`, `apps/mobile/test/goldens/goldens/ci/home_groups.png`, `apps/mobile/test/goldens/goldens/ci/home_scenes.png`, `apps/mobile/test/goldens/goldens/ci/home_schedules.png`, `apps/mobile/test/goldens/goldens/ci/home_unlocked.png`, `apps/mobile/test/goldens/goldens/ci/home_unlocked_wide.png`, `apps/mobile/test/goldens/goldens/ci/home_wide.png`
  - Test first:
    - **`ManageScreen`:** eight rows in the order of G1, each opening its screen; "Sign out" in the app bar.
    - **`HomeScreen`:** "Manage" is the fifth destination in the bar and in the rail; while it is shown no poll runs,
      and going back starts the tab's poll; the unlock banner still shows.
    - **App** (in-memory fakes): Manage, Devices, a device, its location, and back through each; a cloud refusal on a
      view ends at the sign-in screen with the reason and no Manage route left; "Sign out" on the tab ends at the
      sign-in screen; nothing is requested before a view is opened; Settings and About open.
    - The five labels are drawn on one line each at 320 dp, also at text scale 2. Accessibility: the tab, light and
      dark. Golden: the tab, light and dark.
  - Steps:
    1. Write the tests; pass a `manage` widget in every test that builds `HomeScreen`, and a `management` port in every
       `CloudClient`.
    2. Add the destination and the required `manage` widget; the fifth tab has no poll.
    3. In `app.dart`: `CloudClient.management` from `client.management`; push the list, detail, settings and about
       screens from `_SignedInState`; a link opens the detail of its kind without `initial`.
    4. If a label does not fit, cap the bar's text scale with `MediaQuery.withClampedTextScaling`, and record it as a
       departure. Run `just goldens`.
  - Done when: `just check` and `just check-web` are green; besides `manage.png` only the seven named home images
    changed, and only by the fifth destination.

- [x] **T14: Patrol flows**
  - Traces: design §8 Testing approach (Patrol); G1, G2, G6
  - Files: `apps/mobile/patrol_test/app_test.dart`
  - Test first: the two tests are the deliverable: open Manage, Devices, a device and its location, then go back to the
    tab; open Settings and choose "Dark", and the app's theme is dark. Items are found through the fake cloud's
    answers, never by a fixed id. The theme test sets the choice back to the system in a tear-down.
  - Steps: write the tests in the file's style (`_launch`, `_signIn`, `_openTab`); run `just ux` on the emulator.
  - Done when: `just check` is green and the whole `just ux` suite passes; its result is reported.

- [x] **T15: Live read-only tests**
  - Traces: design §5.9 Fake cloud and live suite (Live, read-only); §12 Assumptions; §10 (`just live` reads six more routes); threats M1, M5, M6
  - Files: `apps/mobile/test/live/supla_cloud_live_test.dart`
  - Test first: the tests are the deliverable, through `client.management` only: the six reads parse; every linked
    device, location, client app and access identifier exists in its own list; every channel in the devices answer
    appears under the location that its `locationId` names there, read from the raw answer. Failures give only the
    view, a count or the error's type. No write and no password request.
  - Steps: write the tests in the file's style, with a raw read of the devices as `_rawSchedules` does. Running them
    needs the engineer's fourteen-scope token; until it exists, record in the review file that they have not run.
  - Done when: `just check` is green (it analyses the file and skips the tests). The `just live` run itself is a
    before-merge check.

- [x] **T16: Documentation**
  - Traces: design §5.10 Documentation; G1, G5, G6, G7
  - Files: `CLAUDE.md`, `README.md`, `apps/mobile/README.md`, `docs/roadmap.md`
  - Test first: no code changes, so the check is two greps, before and after:
    - **Stale:** `grep -nE "four (list )?tabs|four built tab|only lists scenes, groups|follow(s|ing) the system"` over
      the four files finds the stale places in `CLAUDE.md` and `apps/mobile/README.md` before; after, only text that is
      still true.
    - **Present:** `CLAUDE.md` names `ManagementRepository`, `ManageListController`, `SettingsStore`, `signalStrength`,
      `management.json`, `GET /iodevices`, `GET /locations`, `GET /client-apps`, `GET /accessids`, `GET /notifications`
      and `GET /users/current`; none before.
  - Steps:
    1. `CLAUDE.md`: the fifth tab and its screens; the port and `client.management`; the two requests for locations and
       why; the rule never to send `include=password`; the signal keys and where they show; the settings store, its
       key and that it survives sign-out; about and the font licence; the fake cloud's routes and fixture; the live
       suite's six reads and the safety rule on them.
    2. Both READMEs: what the Manage tab shows, the theme setting and the about page. `apps/mobile/README.md` says
       "light and dark theme following the system"; it follows the system by default.
    3. Roadmap: `management-read-views` implemented in the M7b row, with issues #35 and #39.
  - Done when: both greps give the results above, `just check` is green, and the docs hold no real host, id or
    credential.

- [x] **T17: The navigation rail scrolls when it does not fit**
  - Traces: feature review
  - Files: `apps/mobile/lib/entry/flutter/home/home_screen.dart`, `apps/mobile/test/widget/home_screen_test.dart`
  - Test first: with the bundled Roboto and the insets of a phone (24 dp top and bottom), windows of 880x360 at text
    scale 1 and 2 and 854x384 at text scale 1.3 and 2 show no overflow, and "Manage" can be reached and tapped.
  - Steps: write the test and see it fail; set `scrollable: true` on the `NavigationRail`. The rail's text stays
    unlimited, as design §10 says.
  - Done when: `just check` and `just check-web` are green and no golden image changes.

- [x] **T18: Stronger live checks of the management reads**
  - Traces: feature review
  - Files: `apps/mobile/test/live/supla_cloud_live_test.dart`, `docs/development-setup.md`
  - Test first: the tests are the deliverable. For each of the five lists the parsed count equals the raw answer's count,
    and each raw entry has the keys that design §3 names for it; the account's raw answer has its keys. Failures give
    only the view, a count or a key's name. Proved against the fake cloud, with an entry dropped and a key renamed.
  - Steps: write the tests with the file's raw read; GET only and no password request. `docs/development-setup.md` says
    that the live suite also reads devices, locations, client apps, access identifiers, notifications and the account,
    with their IP addresses and the e-mail, and prints none of them.
  - Done when: `just check` is green. The `just live` run itself stays a before-merge check.

- [x] **T19: Note the longer card label in thermostat-refinements §10**
  - Traces: consistency review
  - Files: `docs/sdd/design/thermostat-refinements.md`
  - Statement: §10, "Thermostat card semantics label": "Now: the same, then ", heating" or ", cooling" while active."
  - Holds now: when the card shows a signal, the label continues with ", signal NN %".
  - Steps: add the plan-task note (`references/templates/common.md`, "Superseded statements") after that list item with
    the Edit or Write tool, never a shell command. If the claim guard refuses the write, stop and report it, without
    retrying or getting around it.
  - Done when: the note is there, the approved text is unchanged and the static part of `just check` is green.

- [x] **T20: Note the longer card label in ux-refresh §5.7**
  - Traces: consistency review
  - Files: `docs/sdd/design/ux-refresh.md`, `apps/mobile/patrol_test/app_test.dart`
  - Statement: §5.7, "Patrol never uses ids": "its thermometer finder matches a semantics label ending in a single
    temperature (`RegExp(r', -?\d+\.\d °C$')`), which a thermostat's label (ending in its target text) does not match."
  - Holds now: a card that shows a signal ends its label with ", signal NN %", so the finder matches only a thermometer
    without a signal, and it still never matches a thermostat.
  - Steps: add the plan-task note (`references/templates/common.md`, "Superseded statements") after that list item,
    indented like the other note of that list, with the Edit or Write tool, never a shell command. If the claim guard
    refuses the write, stop and report it, without retrying or getting around it. Correct the comment above the finder
    in `app_test.dart` in the same way; the finder itself does not change.
  - Done when: the note and the comment are there, the approved text is unchanged and the static part of `just check`
    is green.

Feature review: PASS — 5319099c5b73893701a2c0cfafcc41a1005ca633
Consistency review: PASS — 5319099c5b73893701a2c0cfafcc41a1005ca633

## Verification

1. `just check` and `just check-web` are green on the branch, and CI is green after the last push.
2. `just ux` passes on the emulator, including the two new flows.
3. `just web-fake` in Chrome: open each view, a detail, a link and the way back; change the theme and reload the page;
   sign out. The theme stays, and the console shows no Content-Security-Policy violation.
4. `just live` with the fourteen-scope token passes, which confirms design §12's first assumption. It changes nothing
   on the account; as before, the safe channel gets only `STOP`.
