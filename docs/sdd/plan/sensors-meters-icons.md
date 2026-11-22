# Plan — sensors-meters-icons

Status: approved
Approved-by: Łukasz Sawicki · 2026-11-17
Reads: docs/sdd/design/sensors-meters-icons.md, docs/sdd/threats/sensors-meters-icons.md,
docs/adr/0007-channel-state-sealed-per-kind.md, docs/sdd/pipeline-review.md

Build milestone M2 without history charts, as the approved design says: current values of the read-only sensors and
meters, battery level, a meter detail screen and user icons, on a sealed `ChannelState` (ADR-0007). The threat notes
add one change: the sanitiser replaces every recorded meter number with a fixed synthetic value (threats S3). Local
checks come from `docs/sdd/pipeline-review.md` §2: every task runs `just check` (format, `flutter analyze`,
`just lint-ci`, unit, widget, integration and fake-cloud package tests, including `architecture_test.dart`) before its
commit; T13 also runs `just live` and T14 runs `just ux`; gitleaks runs on every commit. Order: confirm the live facts,
domain types, the sealed state and the poll port, sanitiser and fixtures, the adapter, icons, the UI, then the live
and UX suites and the docs.

Conventions for every task: tests that open real sockets use `test()`, never `testWidgets()`; widget tests use fakes,
not HTTP; tests find channels by function, never by recorded id; never print or commit the token, the cloud host,
captions or ids; live tests send only `STOP` to the safe roller shutter. Commits follow CLAUDE.md (subject starts with
`NO_TICKET`, at most 72 characters, `git commit` in its own shell call).

- [x] **T1: Check the live state facts behind A1–A3**
  - Traces: design §5.5 Fixtures, fake cloud and live checks (live check first); §12 Assumptions (A1, A2, A3);
    §9 Open questions
  - Files: `docs/sdd/evidence/sensors-meters-icons/live-state-check.md`
  - Test first: none (no code); the check is the evidence file answering A1, A2 and A3.
  - Steps:
    1. With `OSTOJA_LIVE_TOKEN` from `~/.config/ostoja.env`, `curl` `GET /api/3/channels?include=state` and
       `GET /api/3/channels/states` into the scratchpad (never into the repo); only GETs. (`include=state` without
       `location` on purpose: locations are not needed for these facts.)
    2. Record, without captions, ids, host or token: the count of channels per function name; the state key names
       per function in each reply; whether `extendedState.batteryLevel` appears and in which reply (A1, A3); each
       electricity meter's `support` bits and its number of phases with a non-zero value; the count of channels with
       a `userIconId`; the order of magnitude of any rain `value` (A2); whether any function id 1030–1050 (smoke, CO,
       gas) appears (§9).
    3. If A1 or A3 fails, or the meter `phases` differ from design §5.1, stop and tell the engineer before T2 (a
       design change may be needed). A2 without a rain sensor stays an assumption.
  - Done when: the evidence file answers A1–A3 and §9's questions and holds no token, host, caption or id.

- [x] **T2: Channel functions and state kinds**
  - Traces: design §5.1 State kinds; §2 G1, G2; §10 Newly supported functions
  - Files: `apps/mobile/lib/domain/entities/channel_function.dart`, `apps/mobile/lib/domain/entities/state_kind.dart`,
    `apps/mobile/lib/entry/flutter/channels/channel_tile.dart`,
    `apps/mobile/test/unit/domain/channel_function_test.dart`
  - Test first: `channel_function_test.dart`: `fromId` maps every id in design §2 G1 and G2 to its function and
    `kind` returns the kind of the §5.1 table for each; 290 maps to `unsupported` with kind `unsupported` (the
    "any other id" case moves from 100 to 290); `isControllable` and `offers` are unchanged for M1 functions.
  - Steps:
    1. Add `StateKind` (`switchKind`, `shutter`, `thermostat`, `climate`, `scalar`, `binary`, `tank`,
       `electricityMeter`, `impulseCounter`, `unsupported`).
    2. Add the new `ChannelFunction` values with their cloud ids and a `kind` getter per the §5.1 table.
    3. Keep `ChannelTile._value()`'s exhaustive switch compiling: the new functions show "unsupported in this
       version" until T10.
  - Done when: `just check` passes.

- [x] **T3: Sealed `ChannelState`, poll by function, `userIconId`; M1 behaviour unchanged**
  - Traces: design §5.1 State kinds; §5.3 User icons (`Channel.userIconId`); §5.4 Pending, polling and actions;
    §6 Architecture; §10 `ChannelState` is sealed, State refresh needs the functions; ADR-0007
  - Files:
    - `apps/mobile/lib/domain/entities/channel_state.dart`, `apps/mobile/lib/domain/entities/channel.dart`,
      `apps/mobile/lib/domain/repositories/channel_repository.dart`,
      `apps/mobile/lib/use_cases/refresh_channel_states.dart`
    - `apps/mobile/lib/entry/adapters/supla_cloud_rest_client.dart`,
      `apps/mobile/lib/entry/flutter/channels/channel_tile.dart`,
      `apps/mobile/lib/entry/flutter/thermostat/thermostat_screen.dart`,
      `apps/mobile/lib/entry/flutter/pending_tracker.dart`
    - new `apps/mobile/test/unit/domain/channel_state_test.dart`; changed:
      `test/unit/use_cases/fake_channel_repository.dart`, `test/unit/use_cases/refresh_channel_states_test.dart`,
      `test/unit/use_cases/list_channels_test.dart`, `test/unit/entry/pending_tracker_test.dart`,
      `test/widget/channel_list_screen_test.dart`, `test/widget/thermostat_screen_test.dart`,
      `test/widget/app_test.dart`, `test/integration/supla_cloud_rest_client_test.dart`,
      `test/live/supla_cloud_live_test.dart` (all under `apps/mobile/`)
  - Test first: `channel_state_test.dart`: each subtype of §5.1 exists with its fields and `batteryLevel`, with value
    equality. `refresh_channel_states_test.dart`: the repository receives the function of every loaded channel and
    the rebuilt channels keep `userIconId` and `temperatureRange`. Integration: `channelStates(functions)` parses each
    state with the given function and ignores ids not in the map; with `MockClient`, `userIconId` is read as an int
    or null and a wrongly typed `userIconId` is `ServerError`. The M1 tests, rewritten to build subtype states and to
    pass functions, keep their expectations.
  - Steps:
    1. Make `ChannelState` sealed with `batteryLevel` and the subtypes of §5.1 (`ElectricityMeterPhase` for phases).
    2. Add `userIconId` to `Channel` and parse it in the adapter's channel mapping.
    3. Change the port to `channelStates(Map<int, ChannelFunction> functions)`; `RefreshChannelStates` passes the
       functions and keeps every non-state field.
    4. In the adapter, build the subtype from `function.kind` in both replies; M1 kinds keep today's parsing exactly;
       every other function gets `UnsupportedState` for now.
    5. Switch the tile, thermostat screen and `PendingTracker` to exhaustive `switch` on the subtypes; the new
       subtypes show "unsupported in this version" on the tile until T10.
  - Done when: `just check` passes with no M1 test expectation changed.

- [x] **T4: Sanitiser keeps the new state keys and hides meter numbers**
  - Traces: design §5.5 Fixtures, fake cloud and live checks (Sanitiser); threats S3 (meter numbers replaced)
  - Files: `packages/supla_fake_cloud/lib/src/sanitiser.dart`, `packages/supla_fake_cloud/test/sanitiser_test.dart`
  - Test first: `sanitiser_test.dart`: the new keys of §5.5 are kept; `flooded` is dropped; `phases` keeps only the
    §5.1 keys plus `frequency`; `extendedState` keeps only `batteryLevel` and `batteryPowered`; `userIconId` becomes
    null; `currency` is kept only as three capital letters; `unit` only as `kWh`, `m³`, `GJ` or a match of
    `^[A-Za-z0-9³²/ ]{1,8}$`, else `unit`; every number in an electricity meter or impulse counter state (energy,
    power, voltage, current, frequency, counter, calculated value, price, cost) is replaced by a fixed synthetic value
    while the key stays, and the `support` bits are kept; no recorded meter number appears in the output.
  - Steps:
    1. Extend `_stateKeys` and add nested handling for `phases` and `extendedState`.
    2. Replace meter numbers by fixed values chosen per key (for example voltage 230.0, current 1.0, power 100.0,
       energy 1000.0, counter 1000, calculated value 10.0, price 0.5, cost 5.0); keep zeros as zeros, so a phase the
       meter does not use stays all-zero.
    3. Clear `userIconId` on recorded channels; apply the `unit` and `currency` patterns.
  - Done when: `just check` passes.

- [x] **T5: Hand-made entries for every kind and fixtures re-recorded**
  - Traces: design §5.5 (hand-made entries, re-recorded fixtures); §10 Sanitiser output
  - Files: `packages/supla_fake_cloud/lib/src/sanitiser.dart` (`addHandmade`),
    `packages/supla_fake_cloud/test/sanitiser_test.dart`, `packages/supla_fake_cloud/fixtures/channels.json`,
    `packages/supla_fake_cloud/fixtures/states.json`, `apps/mobile/test/integration/supla_cloud_rest_client_test.dart`
    (only if step 3 applies)
  - Test first: `sanitiser_test.dart`: `addHandmade` adds one channel with matching state for each kind and function
    group the recording lacks (taking T1's counts), each `"_handmade": true`, plus one channel with `userIconId` 1;
    hand-made meter states use the same fixed values as T4.
  - Steps:
    1. Extend `addHandmade` so the fixtures hold, where the recording lacks them: humidity (42); one scalar per
       unit group (wind, pressure, rain, weight, depth or distance); one binary sensor per label group of design §5.2
       (an opening sensor, flood / no-liquid / container level, motion, mail, hotel card, alarm armament, binary); a
       tank with warning set; an impulse counter with a unit and price; an electricity meter with one used phase; a
       channel with `extendedState.batteryLevel`; and one channel of function 290 that stays unsupported.
    2. Run `just record-fixtures`; review the diff (no captions, ids, host, real meter numbers or icon ids) and commit.
    3. If a test in `apps/mobile/test/integration/supla_cloud_rest_client_test.dart` expected `unsupported` for a
       fixture channel whose function is now supported, move it to a function that stays unsupported (290 or 500).
  - Done when: `just check` passes and the reviewed fixtures cover every kind.

- [x] **T6: Parse the new state kinds**
  - Traces: design §5.1 State kinds (parsing rules); §10 "No reading" temperatures and humidity, Wrongly typed keys
    of other kinds, Battery
  - Files: `apps/mobile/lib/entry/adapters/supla_cloud_rest_client.dart`,
    `apps/mobile/test/integration/supla_cloud_rest_client_test.dart`
  - Test first: integration tests against the fake cloud (each kind parsed from the fixtures, found by function) and
    with `MockClient`: missing keys give null fields; a wrongly typed key of the channel's own kind or a `state` that is
    not an object or `phases` that is not a list gives `ServerError`, a wrongly typed key of another kind is ignored;
    `temperatureMain` / `humidityMain` fallbacks; temperature ≤ −273 and humidity < 0 give null, for thermometers and
    thermostats too; `batteryLevel` only as an int 0–100, any other value null without an error; `ScalarState` reads
    `depth` for 210 and `distance` for 220; `phases` drops all-zero phases; `POWER_ACTIVE_KW` multiplies `powerActive`
    by 1000; an empty or null `currency` both mean no price; impulse counter `unit` null stays null.
  - Steps:
    1. Parse each kind from the keys in design §5.1.
    2. Apply the sentinel, battery, phase and kW rules.
  - Done when: `just check` passes.

- [x] **T7: Fake cloud serves user icons**
  - Traces: design §5.5 (user_icons.json, `/user-icons`); §5.3 User icons; ADR-0005 (fixture and contract test per
    endpoint)
  - Files: `packages/supla_fake_cloud/fixtures/user_icons.json`, `packages/supla_fake_cloud/lib/src/server.dart`,
    `packages/supla_fake_cloud/lib/src/state.dart`, `packages/supla_fake_cloud/test/server_test.dart`
  - Test first: `server_test.dart`: `GET /api/3/user-icons?ids=1&include=images` returns icon 1 with `id`,
    `functionId` and `images` (base64 PNGs); unknown ids are left out; without `include=images` no images are
    returned; the bearer check and `/_control/fail` apply as for other routes.
  - Steps:
    1. Write `user_icons.json` with hand-made icons whose images are small generated PNGs (no real icons).
    2. Load it on reset and serve the route.
  - Done when: `just check` passes.

- [x] **T8: User icon port and adapter with validation**
  - Traces: design §5.3 User icons; §7 Security-relevant surface; threats S1
  - Files: `apps/mobile/lib/domain/entities/user_icon.dart`,
    `apps/mobile/lib/domain/repositories/user_icon_repository.dart`,
    `apps/mobile/lib/entry/adapters/supla_cloud_rest_client.dart`,
    `apps/mobile/test/integration/supla_cloud_rest_client_test.dart`
  - Test first: integration: `userIcons({1})` against the fake cloud returns icon 1 with its images; with
    `MockClient`: more than 50 ids are split into several requests; one failed request among them fails the call
    with its domain error and no partial result; an icon with more than 4 images, an image over 256 KiB, a non-PNG,
    an IHDR over 1024 × 1024 or bad base64 is dropped; a body that is not a list is `ServerError`.
  - Steps:
    1. Add `UserIcon` (`dart:typed_data`, no Flutter) and the `UserIconRepository` port.
    2. Implement it in `SuplaCloudRestClient` with the M1 error mapping and the validation of §5.3.
  - Done when: `just check` passes, including `architecture_test.dart`.

- [x] **T9: Load user icons once per session with one retry**
  - Traces: design §5.3 User icons; §3 Constraints (request budget); §10 User icons on all channels; threats S4, S8
  - Files: `apps/mobile/lib/use_cases/load_user_icons.dart`,
    `apps/mobile/lib/entry/flutter/channels/channel_list_controller.dart`, `apps/mobile/lib/entry/config/app.dart`,
    new `apps/mobile/test/unit/use_cases/load_user_icons_test.dart`,
    new `apps/mobile/test/unit/entry/channel_list_controller_test.dart`; changed (they build the controller or the
    `CloudClient` record): `apps/mobile/test/widget/channel_list_screen_test.dart`,
    `apps/mobile/test/widget/thermostat_screen_test.dart`, `apps/mobile/test/widget/app_test.dart`
  - Test first: `load_user_icons_test.dart`: asks for the distinct non-null `userIconId`s, makes no request when there
    are none, propagates a failure. `channel_list_controller_test.dart` (use cases faked by classes that `implements`
    them over a fake repository; the poll driven by `refreshNow`): icons load after the first successful load; after a
    failure they load once more after the next successful poll and never again; an icon error shows no banner and never
    calls `onUnauthorized`; the icons are dropped with the controller.
  - Steps:
    1. Add `LoadUserIcons`.
    2. Hold the icon map and the one-retry flag in `ChannelListController`.
    3. Add `UserIconRepository` to the `CloudClient` record and wire `LoadUserIcons` in `app.dart`.
  - Done when: `just check` passes.

- [x] **T10: Tile values, labels, units and battery per kind**
  - Traces: design §5.2 Display; §2 G1, G2, G3; §10 Newly supported functions, Battery, "No reading" temperatures and
    humidity; threats S5
  - Files: `apps/mobile/lib/entry/flutter/channels/channel_tile.dart`,
    `apps/mobile/lib/entry/flutter/channel_texts.dart`,
    `apps/mobile/lib/entry/flutter/thermostat/thermostat_screen.dart`,
    `apps/mobile/test/widget/channel_list_screen_test.dart`, `apps/mobile/test/widget/thermostat_screen_test.dart`
  - Test first: widget tests: a tile per kind shows its value with the unit and decimals of §5.2; humidity-only shows
    only humidity; binary labels per function for `hi` true and false; tank warning, alarm and "Sensor error"; meter
    totals in kWh and W, impulse counter value and unit (none when null); a null value of a new kind shows "—", while a
    switch without `on` still shows "unknown" and a thermostat without target "no target set"; battery shown only when
    present; offline greying for the new kinds. "No reading" for M1 kinds (design §10, engineer's choice 2026-11-17): a
    thermometer, humidity-and-temperature sensor or thermostat whose state holds a null temperature or humidity (as T6
    produces from −273 °C or −1 %) shows "—" for that value on the tile, and the thermostat screen shows "Current —";
    this replaces M1's "unknown" for a null temperature or humidity (`formatTemperature(null)`); M1's other texts stay:
    "unknown" for a switch without `on` or a shutter without a position, "no target set" for a thermostat without a
    target.
  - Steps:
    1. Add units, decimals and binary labels to `channel_texts.dart`.
    2. Render each kind in `ChannelTile`.
  - Done when: `just check` passes.

- [x] **T11: Leading icons: built-in per kind and user icons**
  - Traces: design §5.2 Display (leading icon); §5.3 User icons (`ChannelIcon`, index rule); §2 G4; §10 Leading icon
    on every tile; threats S1
  - Files: `apps/mobile/lib/entry/flutter/icons/channel_icon.dart`,
    `apps/mobile/lib/entry/flutter/channel_texts.dart`, `apps/mobile/lib/entry/flutter/channels/channel_tile.dart`,
    `apps/mobile/lib/entry/flutter/channels/channel_list_screen.dart`,
    new `apps/mobile/test/unit/entry/channel_icon_test.dart`, `apps/mobile/test/widget/channel_list_screen_test.dart`
  - Test first: unit: the image index per kind and state of §5.3 (switch on 1, binary hi 1, shutter fully shut 1,
    tank 0 / 1 / 2 at fill 0 or null / between / 100, humidity-and-temperature 1, thermostat 0, others 0; index beyond
    the images falls back to 0). Widget: every tile has a leading icon; the built-in Material icon per kind of §5.2;
    a channel with a loaded user icon shows it, decoded through `ResizeImage` at tile size; an undecodable image
    falls back to the built-in icon.
  - Steps:
    1. Add the built-in icon per kind to `channel_texts.dart`.
    2. Add `ChannelIcon` with the index rule and fallback.
    3. Pass the controller's icon map to the tiles.
  - Done when: `just check` passes.

- [x] **T12: Meter detail screen**
  - Traces: design §5.2 Display (`MeterScreen`); §2 G2; §10 Meter tiles open a screen
  - Files: `apps/mobile/lib/entry/flutter/meters/meter_screen.dart`,
    `apps/mobile/lib/entry/flutter/channels/channel_tile.dart`,
    `apps/mobile/lib/entry/flutter/channels/channel_list_screen.dart`, `apps/mobile/lib/entry/config/app.dart`,
    new `apps/mobile/test/widget/meter_screen_test.dart`
  - Test first: widget: tapping an electricity meter or impulse counter tile opens `MeterScreen`; it shows per kept
    phase voltage, current, power and energy, or the counter's value, unit and raw counter; price and cost with the
    currency only when a price is set; the shared `ErrorBanner`; values update when the controller refreshes; polling
    stays at 10 s across push and pop of `MeterScreen` (as `thermostat_screen_test.dart` "polling stays at 10 s across
    push and pop").
  - Steps:
    1. Add `onOpenMeter` to `ChannelTile` and `ChannelListScreen`.
    2. Build `MeterScreen` on the list controller; like `ThermostatScreen`, it calls `poll.onTopRoute()` in a
       post-frame callback from `initState`.
    3. Push it from `app.dart`.
  - Done when: `just check` passes.

- [x] **T13: Live contract for the new kinds and icons (read-only)**
  - Traces: design §8 Testing approach (Live); threats S6
  - Files: `apps/mobile/test/live/supla_cloud_live_test.dart`
  - Test first: tagged `live`: every channel's state parses into the kind of its function with no `ServerError`,
    through both `listChannels` and `channelStates`; `userIcons` for the account's icon ids returns icons that pass
    validation (skipped when the account has none). GET only; the `STOP` test is unchanged.
  - Steps:
    1. Add the tests; print only kinds and counts on failure.
    2. Run `just live`.
  - Done when: `just check` and `just live` pass.

- [x] **T14: Patrol coverage of sensors, meter screen and icons**
  - Traces: design §8 Testing approach (UX); §2 G5
  - Files: `apps/mobile/patrol_test/app_test.dart`
  - Test first: Patrol against the fake cloud: the list shows a binary sensor label, a tank fill level and a meter
    value; tapping the meter opens its screen; the hand-made user icon is shown on its channel.
  - Steps:
    1. Add the cases, finding channels by their visible texts and the fixtures' functions.
    2. Run `just ux` on the emulator and note the result for the pull request.
  - Done when: `just check` and `just ux` pass.

- [x] **T15: Project docs follow the new ports and routes**
  - Traces: housekeeping: CLAUDE.md and the fake-cloud README describe the ports and routes that design §6
    Architecture and §5.5 change; no design behaviour
  - Files: `CLAUDE.md`, `packages/supla_fake_cloud/README.md`
  - Test first: none (documentation); checked by reading against the code.
  - Steps:
    1. CLAUDE.md Architecture: list `UserIconRepository` among the ports, the sealed `ChannelState`, `MeterScreen`
       and the icon load; Supla Cloud facts: `GET /user-icons`, the `hi` key, meter scaling and the `extendedState`
       battery.
    2. Fake cloud README: the `/user-icons` route and `user_icons.json`.
  - Done when: `just check` passes and both files match the code.

- [x] **T16: Hide price and cost when no currency is set**
  - Traces: feature review; design §5.1 State kinds (empty or null `currency` means no price); §5.2 Display
    (`MeterScreen` price and cost only when a price is set)
  - Files: `apps/mobile/lib/entry/flutter/meters/meter_screen.dart`, `apps/mobile/test/widget/meter_screen_test.dart`
  - Test first: widget: an electricity meter and an impulse counter whose state has `pricePerUnit` 0, `totalCost` 0 and
    `currency` null (the shape the cloud sends for an unpriced meter) show no price and no cost line; with a currency
    set, both show as before.
  - Steps:
    1. In `MeterScreen`, show price and cost only when `currency` is non-null; drop the then-dead `currency.isEmpty`
       check.
  - Done when: `just check` passes.

- [x] **T17: Keep the aspect ratio of user icons**
  - Traces: feature review; design §5.3 User icons (`ResizeImage` at tile size); §12 A4 (icons are 210 × 156)
  - Files: `apps/mobile/lib/entry/flutter/icons/channel_icon.dart`,
    `apps/mobile/test/widget/channel_list_screen_test.dart`
  - Test first: widget: a non-square user icon (21 × 16) is decoded through `ResizeImage` with
    `ResizeImagePolicy.fit` inside the 40 × 40 box, so its aspect ratio is kept; the test no longer pins a square
    decode size.
  - Steps:
    1. Use `ResizeImagePolicy.fit` and `BoxFit.contain` in `ChannelIcon`; update the test.
  - Done when: `just check` passes.

Feature review: PASS — ccb481d
Consistency review: PASS — 342bca1
