# Plan — ux-refresh

Status: approved
Approved-by: Łukasz Sawicki · 2026-11-22
Reads: docs/sdd/design/ux-refresh.md, docs/sdd/threats/ux-refresh.md, docs/adr/0010-ostoja-ui-kit-and-theme.md,
docs/adr/0011-golden-tests-with-alchemist.md, docs/sdd/pipeline-review.md

Build the approved UX refresh: an own teal theme in light and dark, room sections with a card grid, a temperature tint,
a circular thermostat dial with Confirm kept, restyled meter, history and sign-in screens, the history axis over the
chosen range, the shared channel-screen helper, and tests with keys, semantics, accessibility guidelines and `alchemist`
goldens (ADR-0010, ADR-0011). Only `lib/entry/flutter/`, `lib/entry/config/app.dart`, tests, the `justfile` and docs
change; domain, use cases and adapters stay as they are. The threat notes add one change: a test fails if a golden test
imports the fake-cloud fixtures or `package:supla_fake_cloud` (threats U1). Local checks come from
`docs/sdd/pipeline-review.md` §2: every task runs `just check` (format, `flutter analyze`, `just lint-ci`, unit, widget,
integration, golden and fake-cloud tests, including `architecture_test.dart`) before its commit; T8 and T16 also run
`just ux`; gitleaks runs on every commit. Order: tooling for goldens first (A1), then the kit (theme, tint, texts,
helper, icon, card, dial), then each screen, then accessibility, goldens, Patrol and docs.

> Superseded by ostoja-branding design §11 · 2026-12-29: the theme is the House-O brand kit's green one (ostoja-branding
> design §5.2).

Conventions for every task: widget tests use in-memory fakes, never HTTP, files or fixtures; tests find widgets by
text, keys or semantics, not by recorded ids; value texts and labels stay as they are unless a task says otherwise;
colours and text styles come only from the theme, with no colour literal outside `lib/entry/flutter/ui/` (ADR-0010);
time-dependent widgets take `now` from an injected clock; golden tests use only made-up captions and values; every
task that changes how a widget with a golden looks runs `just goldens` and commits the new images with the code
(ADR-0011); tests that find by semantics label call `tester.ensureSemantics()` (Patrol: `semanticsEnabled`). Commits
follow CLAUDE.md (subject starts with `NO_TICKET`, at most 72 characters, `git commit` in its own shell call).

- [x] **T1: Golden tooling, the fixture guard and the A1 check**
  - Traces: design §5.7 Tests (goldens); §6 Architecture (Tooling); §12 A1, A4; ADR-0011; threats U1
  - Files: `apps/mobile/pubspec.yaml`, `pubspec.lock`, `apps/mobile/test/goldens/flutter_test_config.dart`,
    `apps/mobile/test/goldens/error_banner_golden_test.dart`, `apps/mobile/test/goldens/history_chart_golden_test.dart`,
    `apps/mobile/test/goldens/goldens/`,
    `apps/mobile/test/unit/golden_fixture_guard_test.dart`, `justfile`,
    `docs/sdd/evidence/ux-refresh/goldens-check.md`
  - Test first: `golden_fixture_guard_test.dart` scans every `.dart` file under `test/goldens/` and fails if one
    imports `package:supla_fake_cloud`, or contains any string literal with the fake cloud's `fixtures` path, so a
    `File('…/fixtures/…')` read fails too (U1); the check function passes on an empty list and fails on such sources
    (tested with in-memory strings, not committed files). `error_banner_golden_test.dart`: an `alchemist` CI golden of
    `ErrorBanner` with a made-up message, in the default `ThemeData` (T2 and T13 regenerate it).
    `history_chart_golden_test.dart`: CI goldens of today's `HistoryChartView` with fixed made-up line and bar data,
    so A1 covers `fl_chart` before any work builds on it.
  - Steps:
    1. Add `alchemist` 0.15.0 (design A1; if it does not resolve, the closest 0.15.x, recorded as the A1 answer) as a
       dev dependency; `flutter pub get` at the root updates the root `pubspec.lock`.
    2. `flutter_test_config.dart` sets `AlchemistConfig` with CI goldens only (platform goldens off).
    3. `justfile`: `check` also runs `test/goldens`; a new `goldens` recipe runs
       `flutter test --update-goldens test/goldens` in `apps/mobile`. Both run the app tests with
       `TZ=Europe/Warsaw`, so local-time buckets, axis labels and DST tests are the same on CI (UTC) and locally.
    4. Generate the first golden, run `just check` twice and compare (identical images); push and confirm the CI job
       passes on its Linux runner (A1).
    5. Record in the evidence file: the alchemist version, that the images matched locally and on CI, and the wall
       time of `just check` before and after (baseline for A4).
  - Done when: `just check` passes locally and in CI with the golden; the evidence answers A1 and gives the A4
    baseline. If A1 fails, stop and tell the engineer (ADR-0011 would need revisiting).

- [x] **T2: Ostoja theme, light and dark**
  - Traces: design §5.1 Theme; §2 G1; §10 Theme and dark mode; ADR-0010
  - Files: `apps/mobile/lib/entry/flutter/ui/theme.dart`, `apps/mobile/lib/entry/config/app.dart`,
    `apps/mobile/lib/entry/flutter/meters/meter_screen.dart`,
    `apps/mobile/lib/entry/flutter/history/history_chart.dart`,
    `apps/mobile/test/unit/entry/theme_test.dart`, `apps/mobile/test/widget/app_test.dart`, `apps/mobile/test/goldens/`
  - Test first: `theme_test.dart`: `ostojaTheme(Brightness.light)` and `(Brightness.dark)` use Material 3, a scheme
    from seed `0xFF2E7D74` with the given brightness, card corners 12 dp and elevation 0, and `Typography.material2021`;
    `iconBackdrop()` equals the light scheme's `surfaceBright`. `app_test.dart`: `MaterialApp` has `theme`,
    `darkTheme` and `themeMode: ThemeMode.system`.
  - Steps:
    1. Write `ostojaTheme` and `iconBackdrop` with `CardThemeData`, `SegmentedButtonThemeData` and `ChipThemeData` as
       design §5.1 says.
    2. Set the three theme fields in `OstojaApp`.
    3. Replace `fontSize: 18` in `meter_screen.dart` with `titleMedium` and `fontSize: 10` in `history_chart.dart`
       with `bodySmall`.
    4. Switch the T1 goldens to `ostojaTheme` (light and dark) and regenerate them with `just goldens`.
  - Done when: `just check` passes.

- [x] **T3: Temperature tint**
  - Traces: design §5.2 Temperature tint; §2 G3; §12 A2; threats U3
  - Files: `apps/mobile/lib/entry/flutter/ui/temperature_tint.dart`,
    `apps/mobile/test/unit/entry/temperature_tint_test.dart`, `docs/sdd/evidence/ux-refresh/goldens-check.md`
  - Test first: `temperatureTint(double? celsius) → Color?` returns the stop colours, defined as constants in
    `temperature_tint.dart` (inside `ui/`, ADR-0010): blue `0xFF1E88E5` at or below 16 °C, teal `0xFF26A69A` at
    19 °C, amber `0xFFFFB300` at 24 °C, red `0xFFE53935` at or above 27 °C; `Color.lerp` between 16–19 and 24–27;
    between 19 and 21 the teal's alpha falls linearly to 0 and between 21 and 24 the amber's alpha rises from 0; null
    at exactly 21 °C and for null. `tintedSurface(ColorScheme, double? celsius) → Color` blends the tint over
    `surfaceContainer` at 22 % (light) or 28 % (dark) and returns `surfaceContainer` itself when the tint is null. For
    every stop and both brightnesses the contrast of `onSurface` over the result is at least 4.5:1 (WCAG
    relative-luminance formula in the test).
  - Steps:
    1. Implement the constants, the interpolation and the blend. Design §5.2 gives `temperatureTint` a `ColorScheme`
       parameter; the stops are fixed constants, so it is dropped and the executor logs this as a departure in
       review.md.
    2. If a stop fails the contrast test, lower the strength for that brightness, change the test's expected
       strength to match, and record the value in `docs/sdd/evidence/ux-refresh/goldens-check.md` (A2).
  - Done when: `just check` passes.

- [x] **T4: Card value texts and the history amount formatter**
  - Traces: design §5.3 Home screen (primary and secondary table, semantics label); §5.5 (`formatHistoryAmount`); §2
    G6
  - Files: `apps/mobile/lib/entry/flutter/channel_texts.dart`,
    `apps/mobile/lib/entry/flutter/history/history_screen.dart`,
    `apps/mobile/test/unit/entry/channel_texts_test.dart`
  - Test first: `channel_texts_test.dart`: `cardPrimary` and `cardSecondary` per kind follow design §5.3's table
    (thermostat "21.0 °C" / "target 21.5 °C" or "no target set"; humidity-and-temperature temperature / humidity;
    electricity "3.75 kWh" / "150 W"; impulse counter `formatImpulseCounter` / none; every other kind today's value /
    none); `tileValueText` returns today's tile value line unchanged for each kind (the strings the existing list tests
    assert); `formatHistoryAmount` gives "2.25 kWh", "0.500 m³" and "0.500"; `historySummary` for meters equals
    "Total " + `formatHistoryAmount`.
  - Steps:
    1. Move today's `ChannelTile._value()` logic into `tileValueText(Channel)` in `channel_texts.dart`, and add
       `cardPrimary` and `cardSecondary` built from the same formatters.
    2. Add `formatHistoryAmount(double value, HistoryKind kind, {String? unit})`; use it in `historySummary` and in
       the energy and counter branches of `_format` in `history_screen.dart`.
  - Done when: `just check` passes (existing list and history tests unchanged and green).

- [x] **T5: `ChannelScreenState` helper**
  - Traces: design §5.6 Channel screen helper; §2 G6; §10 Copied channel-screen code removed
  - Files: `apps/mobile/lib/entry/flutter/ui/channel_screen.dart`,
    `apps/mobile/lib/entry/flutter/thermostat/thermostat_screen.dart`,
    `apps/mobile/lib/entry/flutter/meters/meter_screen.dart`,
    `apps/mobile/lib/entry/flutter/history/history_screen.dart`, `apps/mobile/test/widget/channel_screen_test.dart`
  - Test first: `channel_screen_test.dart`: a test screen using the mixin gets the channel with its id from
    `list.channels`, null when absent, and calls `list.poll.onTopRoute()` once after the first frame.
  - Steps:
    1. Write the mixin with abstract `list` and `channelId` getters, `channel`, and the post-frame call in `initState`.
    2. Use it in the three screens and remove their `_channel()` and post-frame blocks.
  - Done when: `just check` passes, including the existing polling tests of thermostat and meter screens.

- [x] **T6: `ChannelIcon` backdrop in dark mode**
  - Traces: design §5.1 Theme (icons in dark mode); §10 Theme and dark mode
  - Files: `apps/mobile/lib/entry/flutter/icons/channel_icon.dart`, `apps/mobile/test/unit/entry/channel_icon_test.dart`
  - Test first: in a dark `ostojaTheme`, a channel with a user icon renders the `Image` inside a rounded container
    coloured `iconBackdrop()`; in light mode and for built-in icons there is no backdrop; the fallback to the built-in
    icon on a decode error is unchanged.
  - Steps:
    1. Wrap the user-icon `Image` in a rounded `DecoratedBox` with `iconBackdrop()` when the theme is dark.
  - Done when: `just check` passes.

- [x] **T7: `ChannelCard`**
  - Traces: design §5.3 Home screen; §2 G2, G3; §10 Home layout, Chevrons, Card colours; threats U3
  - Files: `apps/mobile/lib/entry/flutter/ui/channel_card.dart`, `apps/mobile/test/widget/channel_card_test.dart`
  - Test first: `channel_card_test.dart`, one card per kind in light and dark themes: icon, caption, primary in
    `headlineSmall` and secondary in `bodySmall` per T4; battery when present; offline, pending and error lines;
    `Semantics` label "caption, " + `tileValueText` with the value `Text`s excluded; the `Switch` labelled with the
    caption; shutter card exposes "Reveal", "Shut", "Stop"; a chevron exactly on thermostat cards (function offers
    `SetTemperature`), electricity meter and impulse counter cards, and climate cards when `onOpenHistory` is set; tint
    only on thermometer, humidity-and-temperature and thermostat cards with a temperature; `errorContainer` exactly for
    flood, no-liquid and container-level with `hi` true and for a tank with `alarm` or `invalidSensor`;
    `tertiaryContainer` for a tank warning without alarm; offline muted style with value in `onSurfaceVariant` and
    controls disabled; attention wins over tint; `Key('channel-card-<id>')`.
  - Steps:
    1. Build `ChannelCard` from `ChannelIcon`, the T4 texts, `tintedSurface` and the theme.
    2. Keep the tile's callbacks (`onAction`, `onOpenThermostat`, `onOpenMeter`, `onOpenHistory`) and tap rules.
  - Done when: `just check` passes.

- [x] **T8: Home screen with room sections and the card grid**
  - Traces: design §5.3 Home screen; §5.7 Tests (finders); §2 G2; §10 Home layout
  - Files: `apps/mobile/lib/entry/flutter/channels/channel_list_screen.dart`,
    `apps/mobile/lib/entry/flutter/channels/channel_tile.dart` (deleted),
    `apps/mobile/test/widget/channel_list_screen_test.dart`, `apps/mobile/patrol_test/app_test.dart`
  - Test first: `channel_list_screen_test.dart`: one section per location in order, each with its header and cards in
    order; two columns at 360 dp and three at 600 dp; shutter cards span the row; the combined-string asserts
    (`'3.75 kWh, 150 W'`, `'—, —'`, `'20.0 °C, —'`, `'—, no target set'`) move to `find.bySemanticsLabel`; the
    single-text asserts that now match several `Text`s (for example `find.text('—')` at
    `channel_list_screen_test.dart:467` and `:518`) are scoped with `find.descendant` to `Key('channel-card-<id>')`;
    `ListTile` and `Opacity` finders move to the card key and the offline style; all other existing behaviour tests
    (actions, pending, icons, banner, tap callbacks) keep passing.
  - Steps:
    1. Lay out each section as a header and rows of `ChannelCard`s: cards are chunked into rows of 2 (below 600 dp)
       or 3 columns, each row an `IntrinsicHeight` `Row` of `Expanded` cards; a shutter card takes a row of its own.
       Columns come from `LayoutBuilder` width.
    2. Delete `ChannelTile` and move its remaining logic into the card or `channel_texts.dart`.
    3. Update the widget-test finders as above and the Patrol finders as design §5.7 lists, so the UX suite is not
       left broken until T16: `', target '` and `' kWh, '` use the card semantics label, the user-icon check scopes to
       `find.byType(ChannelCard)`, and the thermometer finder matches a label ending in one temperature
       (`RegExp(r', -?\d+\.\d °C$')`).
  - Done when: `just check` passes and `just ux` passes with the moved Patrol finders.

- [x] **T9: `TemperatureDial`**
  - Traces: design §5.4 Thermostat screen (dial); §2 G4; threats U2
  - Files: `apps/mobile/lib/entry/flutter/ui/temperature_dial.dart`,
    `apps/mobile/test/unit/entry/temperature_dial_test.dart`, `apps/mobile/test/widget/temperature_dial_test.dart`
  - Test first: the dial is `TemperatureDial({required double? target, required ({double min, double max}) range,
    required double? current, required bool enabled, required ValueChanged<double> onChanged})`; the caller passes
    the channel's range or 5–30 °C. Unit: angle ↔ temperature over a 270° arc for the range, snapping to 0.5 °C,
    clamping to the range.
    Widget: centre texts "Target T" / "no target set" and "Current T"; a drag and a tap on the arc call `onChanged`
    with the snapped value and never anything else (no send); disabled offline or without a target (no callbacks);
    semantics: slider with value "Target T", increased and decreased values, increase and decrease actions of 0.5 °C
    that call `onChanged`.
  - Steps:
    1. Paint the arc, filled part, handle and measured-temperature marker with `CustomPainter`, colours from the theme.
    2. Handle pan and tap gestures; expose `Semantics` slider properties and actions.
  - Done when: `just check` passes.

- [x] **T10: Thermostat screen with the dial**
  - Traces: design §5.4 Thermostat screen; §10 Thermostat control
  - Files: `apps/mobile/lib/entry/flutter/thermostat/thermostat_screen.dart`,
    `apps/mobile/test/widget/thermostat_screen_test.dart`
  - Test first: the dial sets the chosen target and Confirm (`target-confirm`) sends it once; − / + (`target-down`,
    `target-up`) still step by 0.5 °C; nothing is sent before Confirm; the card uses the tint, or the offline style when
    offline, with the "offline" line just below the dial; pending and error lines unchanged; all existing thermostat
    tests keep passing with their keys and texts; a thermostat without `temperatureRange` gets a 5–30 °C dial.
  - Steps:
    1. Replace the stepper row's centre text with the dial in a card; keep the buttons, keys and Confirm below it.
  - Done when: `just check` passes.

- [x] **T11: Meter screen restyle**
  - Traces: design §5.5 Meter, history and sign-in screens (meter)
  - Files: `apps/mobile/lib/entry/flutter/meters/meter_screen.dart`, `apps/mobile/test/widget/meter_screen_test.dart`
  - Test first: one card per phase and one for price and cost; all texts unchanged; "History" is a full-width tonal
    button that still calls `onOpenHistory`; existing meter tests keep passing.
  - Steps:
    1. Group the existing lines into `Card`s and switch the button to `FilledButton.tonal`.
  - Done when: `just check` passes.

- [x] **T12: History screen: card, fixed axis and bar slots**
  - Traces: design §5.5 Meter, history and sign-in screens (history); §10 History axis
  - Files: `apps/mobile/lib/entry/flutter/history/history_chart.dart`,
    `apps/mobile/lib/entry/flutter/history/history_screen.dart`, `apps/mobile/test/widget/history_screen_test.dart`,
    `apps/mobile/test/unit/entry/history_chart_test.dart`, `apps/mobile/test/goldens/`
  - Test first: unit: `historyBarSlots(HistoryRange range, DateTime now) → List<int>` (Unix seconds of slot starts,
    in `history_chart.dart`) for 24 h, 7 d and 30 d (25 hour slots or 8 / 31 day slots, partial first slot, 23 and 25
    hour days at the Europe/Warsaw DST changes, under the recipes' `TZ`) equals the bucket starts `BuildHistoryChart`
    uses; returned buckets map to their slot, empty slots have no bar; axis labels sit at quarters of the range (line)
    and of the slots (bars). Widget: the line chart's `minX` / `maxX` equal
    `now − range` / `now`; the chart is in a card; the summary uses `titleMedium`; the tooltip shows
    `formatHistoryAmount` without "Total"; existing history tests keep passing.
  - Steps:
    1. Add a `now` parameter to `HistoryChartView`, passed from `HistoryController`'s clock by `HistoryScreen`.
    2. Set `minX`/`maxX` for lines; build the slot list for bars with local calendar arithmetic and draw returned
       buckets at their slot.
  - Done when: `just check` passes.

- [x] **T13: Sign-in screen and error banner restyle**
  - Traces: design §5.5 Meter, history and sign-in screens (sign-in, `ErrorBanner`)
  - Files: `apps/mobile/lib/entry/flutter/sign_in/sign_in_screen.dart`,
    `apps/mobile/lib/entry/flutter/error_banner.dart`,
    `apps/mobile/test/widget/sign_in_screen_test.dart`, `apps/mobile/test/goldens/`
  - Test first: the sign-in content sits in one centred card under the app name; all texts and field labels
    unchanged; `ErrorBanner` keeps `Key('error-banner')` and uses `errorContainer` / `onErrorContainer`; existing
    sign-in and banner tests keep passing.
  - Steps:
    1. Wrap the existing sign-in widgets in a centred `Card` with the app name above.
    2. Set the banner's colours from the scheme and regenerate the banner golden with `just goldens`.
  - Done when: `just check` passes.

- [x] **T14: Accessibility guideline tests**
  - Traces: design §5.7 Tests (accessibility); §8 Accessibility; §12 A3; threats U3
  - Files: `apps/mobile/test/widget/accessibility_test.dart`; a fix goes in the widget file concerned and its existing
    test
  - Test first: for the list (every card kind, one offline, one alarm), thermostat, meter, history and sign-in screens
    in light and dark: `androidTapTargetGuideline`, `labeledTapTargetGuideline` and `textContrastGuideline` pass.
  - Steps:
    1. Add the tests with in-memory fakes; fix any failure in the widget concerned, within design §5 (A3: if two
       columns cannot meet the tap targets at 360 dp, stop and tell the engineer).
  - Done when: `just check` passes.

- [x] **T15: Screen goldens and the A4 check**
  - Traces: design §5.7 Tests (goldens); §8 Golden; §12 A4; ADR-0011; threats U1
  - Files: `apps/mobile/test/goldens/screens_golden_test.dart`, `apps/mobile/test/goldens/goldens/`,
    `docs/sdd/evidence/ux-refresh/goldens-check.md`
  - Test first: `alchemist` CI goldens, light and dark, for the list (a section with each card kind, one offline, one
    alarm), thermostat (target set, no target, offline), meter, history (line and bars, fixed `now`) and sign-in, all
    from in-memory fakes with made-up captions and values; the T1 fixture guard passes.
  - Steps:
    1. Write the scenarios, generate the images with `just goldens`, and check them by eye.
    2. Time `just check` and add it to the evidence (A4). If it exceeds one minute, move the screen goldens to the
       `goldens` recipe only and tell the engineer before committing (design §10 Tests and tooling).
  - Done when: `just check` passes locally and in CI; the evidence records A4.

- [x] **T16: Patrol dial flow and a dark-mode run**
  - Traces: design §5.4 Thermostat screen; §8 UX
  - Files: `apps/mobile/patrol_test/app_test.dart`
  - Test first: Patrol: a new test drags the thermostat dial, taps Confirm and sees "pending" then the new target; the
    finders updated in T8 and all other Patrol tests pass.
  - Steps:
    1. Add the dial test.
    2. Run `just ux`; then set the emulator to dark mode (`adb shell cmd uimode night yes`), run `just ux` again, reset
       it (`night no`), and record both results for the PR.
  - Done when: `just check` passes and both `just ux` runs pass.

- [x] **T17: Documentation**
  - Traces: design §5, §6 Architecture; §10 Tests and tooling; ADR-0010, ADR-0011
  - Files: `CLAUDE.md`, `docs/roadmap.md`
  - Test first: none (documentation).
  - Steps:
    1. CLAUDE.md: the UI kit under `lib/entry/flutter/ui/` (theme from one seed, light and dark, temperature tint,
       `ChannelCard`, `TemperatureDial`, `ChannelScreenState`); `ErrorBanner` is shared by the list, thermostat, meter
       and history screens; `just check` also runs goldens and `just goldens` updates them; goldens use only in-memory
       fakes.
    2. `docs/roadmap.md` (draft): add a row after M2b, `| M2c | ux-refresh | Own theme (light and dark), room card
       grid, temperature tint, thermostat dial, goldens (design docs/sdd/design/ux-refresh.md) | M2b |`.
  - Done when: `just check` passes.

- [x] **T18: Fix stale and historical comments; correct CLAUDE.md**
  - Traces: feature review; design §5.3 Home screen
  - Files: `apps/mobile/lib/entry/flutter/channel_texts.dart`,
    `apps/mobile/lib/entry/flutter/channels/channel_list_controller.dart`, `CLAUDE.md`
  - Test first: none (comments and documentation).
  - Steps:
    1. `channel_texts.dart:18`: the shared texts are for the channel card and the thermostat screen, not the tile.
    2. `channel_list_controller.dart:108`: cards, not tiles, keep their built-in icons.
    3. `channel_texts.dart:156`: drop "as before"; the comment states what the value is (the card's semantics value:
       primary and secondary joined by a comma).
    4. CLAUDE.md: the history screen opens from climate cards (line ~69); `tintedSurface` colours thermometer,
       humidity-and-temperature and thermostat cards (line ~66); the `just check` bullet also names the golden tests.
  - Done when: `just check` passes.

- [x] **T19: Share the duplicated UI kit helpers**
  - Traces: feature review; design §5.2 Temperature tint, §5.3 Home screen, §5.4 Thermostat screen; ADR-0010
  - Files: `apps/mobile/lib/entry/flutter/ui/temperature_tint.dart`, `apps/mobile/lib/entry/flutter/ui/channel_card.dart`,
    `apps/mobile/lib/entry/flutter/ui/temperature_dial.dart`, `apps/mobile/lib/entry/flutter/ui/theme.dart`,
    `apps/mobile/lib/entry/flutter/thermostat/thermostat_screen.dart`,
    `apps/mobile/lib/entry/flutter/channels/channel_list_screen.dart`, `apps/mobile/lib/entry/flutter/channel_texts.dart`,
    `apps/mobile/test/unit/entry/temperature_tint_test.dart`, `apps/mobile/test/unit/entry/channel_texts_test.dart`
  - Test first: `temperature_tint_test.dart`: a shared `cardSurface(ColorScheme, {required bool online, double?
    celsius})` returns `surfaceContainerLowest` when offline and `tintedSurface(scheme, celsius)` when online;
    `channel_texts_test.dart`: for an electricity meter `tileValueText` equals `cardPrimary` + ", " + `cardSecondary`.
    All existing widget, accessibility and golden tests pass unchanged (no visual change).
  - Steps:
    1. Add `cardSurface` and use it for the thermostat card and for `ChannelCard`'s untinted/offline case (attention
       colours stay in the card).
    2. The thermostat screen uses `snapTemperature`, the 0.5 °C step and the `TemperatureRange` typedef from
       `temperature_dial.dart` instead of its own `_snap` / `_step` / record type.
    3. One `isShutter(Channel)` helper (in `channel_card.dart`) used by the card and the list screen.
    4. The electricity meter branch of `tileValueText` joins `cardPrimary` and `cardSecondary`, like the thermostat
       branch.
    5. `iconBackdrop()` computes the light scheme once (a top-level `final`).
  - Done when: `just check` passes with no golden image changed.

- [x] **T20: Annotate the offline-card note in sensors-meters-icons design §5.2**
  - Traces: consistency review; design §5.3 Home screen (revision 2)
  - Files: `docs/sdd/design/sensors-meters-icons.md`
  - Test first: none (documentation).
  - Steps:
    1. In `docs/sdd/design/sensors-meters-icons.md` §5.2 Display, directly after the existing note "> Superseded by
       ux-refresh design §11 · 2026-11-22: channels are cards in a grid per location with a primary and a secondary
       value; offline cards use a muted style and the "offline" text (ux-refresh design §5.3).", add with the Edit
       tool (never a shell command): "> Superseded by ux-refresh plan T20 · 2026-11-22: offline cards with no
       attention state use a muted style; an offline alarm or sensor-error card keeps `errorContainer` and an
       offline tank warning keeps `tertiaryContainer`, each with the "offline" line and the value in
       `onSurfaceVariant` (ux-refresh design §5.3, revision 2)." If the claim guard refuses the write, stop and
       report it without retrying.
    2. This task text is also the record that ux-refresh design §11's row for that statement reads as above since
       revision 2, and that `just check` and `just goldens` run the app tests with `TZ=Europe/Warsaw` (plan T1).
  - Done when: `just check` passes.

Feature review: PASS — deed7f2
Consistency review: PASS — 4f3588f
