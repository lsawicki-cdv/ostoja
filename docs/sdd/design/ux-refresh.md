# Design — ux-refresh

Status: approved
Approved-by: Łukasz Sawicki · 2026-11-22
Revision: 2 (revision 1 approved 2026-11-22; revision 2 settles offline versus alarm on a card, from plan T7)
Reads: docs/sdd/psp.md, docs/sdd/research/2026-11-22-ux-refresh/research.md,
docs/sdd/design/mobile-app-foundation.md, docs/sdd/design/sensors-meters-icons.md, docs/sdd/design/sensor-history.md,
docs/sdd/review/sensor-history.md, docs/adr/0003-test-strategy-fake-cloud-live-suite-patrol.md,
docs/adr/0005-flutter-app-structure-and-rest-client.md, docs/adr/0008-fl-chart-as-chart-library.md

## 1. Problem

The app works but looks like a debugging tool: one long list of `ListTile`s, Flutter's default purple theme, no dark
mode, a thermostat that is a row of +/− buttons, and small text values with no hierarchy. The engineer wants a UX
"similar to" the tado app, without copying it. tado's own pages and reviews show what such an app does well — a room
view of cards, a large current temperature with a smaller target, clear state, a single home screen — and what users
dislike (research K1–K7). The sensor-history review also left four small notes for this feature (research K12).

## 2. Goals and non-goals

Goals:

- G1 An own look: a theme built from one Ostoja seed colour, light and dark, following the system setting.

  > Superseded by ostoja-branding design §11 · 2026-12-29: the seed is Ostoja Green, with the House-O brand kit's
  > colours set for the roles it names (ostoja-branding design §5.2).
- G2 Home screen: channels grouped by location (room), each room a section with a grid of cards; each card shows the
  icon, caption, a large primary value and a small secondary line, and its controls.
- G3 Temperature tint: thermometer, humidity-and-temperature and thermostat cards tinted on an own cool-to-warm scale
  from the measured temperature; cards that need attention (offline, alarm, sensor error) styled distinctly, always
  with text as well as colour.
- G4 Thermostat screen: a circular dial for the target temperature, with the +/− buttons kept and Confirm kept.
- G5 Meter, history and sign-in screens restyled to the same theme and card language; the history chart's x axis
  spans the chosen range.
- G6 The sensor-history notes: one shared helper for the channel lookup and the post-frame `onTopRoute` call of
  channel screens, and one shared formatter for history totals.
- G7 Tests follow the redesign: value texts and labels stay; new keys and semantics replace widget-type finders;
  accessibility guideline checks and golden images for the main screens in light and dark.

> Superseded by management-read-views design §11 · 2026-12-23: G1 — the theme follows the system until the user chooses
> light or dark (management-read-views design §5.7).

Non-goals:

- Any new data or action: thermostat heating state, mode, humidity, fault flags, on/off and schedules stay out (M3);
  no adapter, domain or use-case change.

  > Superseded by thermostat-modes design §11 · 2026-11-30: thermostat mode, on/off and the schedule (read-only) are
  > now shown and controlled (thermostat-modes design §2).
  >
  > Superseded by thermostat-refinements design §11 · 2026-12-13: the heating and cooling state is now read and shown
  > on the thermostat card and screen (thermostat-refinements design §2 G1, G2).

- New navigation: no bottom bar, tabs or room screen; the push routes stay.

  > Superseded by scenes-groups-schedules design §11 · 2026-12-06: the signed-in home has a navigation bar with
  > Channels, Groups and Scenes; the push routes stay (scenes-groups-schedules design §5.3).
  >
  > Superseded by cloud-schedules design §11 · 2026-12-08: the bar also holds Schedules (cloud-schedules design
  > §5.3); the push routes stay.
  >
  > Superseded by web-build design §11 · 2026-12-14: in a window at least 840 dp wide a navigation rail with the
  > same destinations replaces the bar (web-build design §5.8).
- Wallpaper-based dynamic colour, custom fonts, illustrations, and animation beyond Flutter's defaults.

  > Superseded by ostoja-branding design §11 · 2026-12-29: the fonts Inter and Space Grotesk are bundled
  > (ostoja-branding design §5.3).
- The `material_ui` migration (research K14); it waits until the Flutter upgrade that deprecates the old import.
- Anything of tado's: name, logo, orange colouring, its green / yellow-orange / grey mapping, "Skills", Quick Actions
  (research K7).

## 3. Constraints

- Flutter 3.47.9 (`.flutter-version`), Material 3 via `package:flutter/material.dart`; `fl_chart` 1.3.1 (ADR-0008).
- Clean Architecture approach B (ADR-0005): only `lib/entry/flutter/` and `lib/entry/config/app.dart` change; the
  architecture test keeps `domain/` and `use_cases/` free of Flutter.
- Accessibility targets from the research (K16): text contrast at least 4.5:1, non-text 3:1, touch targets at least
  48 dp, every gesture also available as a semantics action.
- No tado asset or text in the repository (research brief constraints).
- Patrol runs locally only (ADR-0006); goldens must be stable on the CI's Linux runner and on developer machines.
- Tier L1.

> Superseded by channel-writes design §11 · 2026-12-03: accepted exception on the schedule screen: the grid's quarter
> cells are touch targets below 48 dp and left out of semantics, runs under 16 logical pixels show no program number,
> and program fills are not checked for 3:1 against each other; every grid edit is also offered by the 48 dp
> "Set hours…" button and each day column's "Set hours" semantics action (channel-writes design §5.6).

## 4. Options considered

**Scope.** Visual only (chosen); visual plus reading the thermostat state the cloud already sends (research K18); and
also adding mode and on/off actions (part of M3). Visual only keeps the adapter and domain untouched; the extra state
fits M3, where it is also controlled.

**Home layout.** Room sections with a card grid (chosen); one card per room opening a room screen (a new route and
screen); a card grid plus a bottom navigation bar with a separate energy tab (new navigation for three meters).

**Thermostat control.** A large readout with the existing stepper (simplest); an own circular dial with the stepper as
fallback (chosen by the engineer); a Material `Slider`. The dial is the most tado- and Nest-like control; no maintained
dial package with screen-reader support exists (research K15), so it is drawn with `CustomPainter` and given explicit
semantics. Sending stays on Confirm (chosen) rather than sending automatically after a pause or on release, so no
request is sent while dragging and M1's pending rules and keyed tests hold.

**Theme.** Own seed, light and dark (chosen); dynamic colour from the wallpaper with the seed as fallback (a new
package; the app's colours would differ per phone); own seed, light only.

**Card colour.** Tint by measured temperature (chosen by the engineer); colour only for attention states (the simplest);
no state colour.

**Tests.** Keep texts and add keys and accessibility checks, plus golden images (chosen); the same without goldens
(simplest); rewrite texts and finders freely.

**Structure.** A small shared UI kit under `lib/entry/flutter/ui/` that the screens compose (chosen: the simplest way to
keep cards consistent and to remove the copied channel-screen code); restyling each screen in place; the UI kit plus
the `material_ui` migration now.

## 5. Chosen design

Diagram in [docs/sdd/diagrams/ux-refresh/][diagrams] (`.puml` source beside the SVG):

- Components: ![components][d-components] ([source][s-components])

The flows (load, poll, act, history sync) are unchanged; their diagrams in the earlier features still hold.

ADRs:

- [ADR-0010][adr10] Ostoja UI kit and theme in `lib/entry/flutter/ui/`. Later milestones (M3 controls, M7 widgets)
  build their screens from it.
- [ADR-0011][adr11] Golden tests with `alchemist`. Extends the test strategy of ADR-0003 with image checks.

### 5.1 Theme (`ui/theme.dart`)

- `ostojaTheme(Brightness)` returns `ThemeData` from `ColorScheme.fromSeed(seedColor: 0xFF2E7D74, brightness: …)`
  (a deep teal; the engineer may change the seed), with `CardThemeData` (12 dp corners, no elevation, surface
  container colour), `SegmentedButtonThemeData`, `ChipThemeData` and the default `Typography.material2021`.
- `OstojaApp` sets `theme`, `darkTheme` and `themeMode: ThemeMode.system`.
- The Android launch screen is unchanged: `drawable-v21/launch_background.xml` (minSdk ≥ 21) draws
  `?android:colorBackground`, and the night `LaunchTheme` uses `Theme.Black`, so the splash already follows the system
  mode (research K9 read only `drawable/`).
- Icons in dark mode: built-in Material icons take `onSurface` from the theme. User icons are the cloud's light PNGs
  (the app uses only `images`, not `imagesDark`, sensors-meters-icons §5.3); in dark mode `ChannelIcon` draws them on
  a small light rounded backdrop so they stay legible. The colour comes from `iconBackdrop()` in `ui/theme.dart`, which
  returns `ostojaTheme(Brightness.light).colorScheme.surfaceBright`, so no colour literal leaves `ui/`. Dark icon
  variants stay out of scope.
- The two hard-coded font sizes (meter phase heading 18, chart axis 10) become text theme styles (`titleMedium`,
  `bodySmall`, 12 sp, the research K16 minimum).

> Superseded by management-read-views design §11 · 2026-12-23: `themeMode` comes from the user's stored choice, by
> default `system` (management-read-views design §5.7).
>
> Superseded by ostoja-branding design §11 · 2026-12-29: the seed is Ostoja Green, with the brand kit's colours set for
> the roles it names; cards keep their corners and also have a thin outline, and the text theme uses Inter and Space
> Grotesk (ostoja-branding design §5.2, §5.3).

### 5.2 Temperature tint (`ui/temperature_tint.dart`)

- `temperatureTint(double? celsius, ColorScheme)` returns a colour on an own five-stop scale: 16 °C or below blue,
  19 °C teal, 21 °C neutral (no tint), 24 °C amber, 27 °C or above red, interpolated between stops; null gives no
  tint.
- The tint is blended over the card surface at a fixed strength (light 22 %, dark 28 %), and card text keeps
  `onSurface`. A unit test checks that every stop in both brightnesses keeps text contrast at or above 4.5:1.
- Applied to `ClimateState` cards with a temperature (40, 45; not 42 humidity-only) and `ThermostatState` cards, from
  the measured temperature. The target plays no part (unlike tado, which colours by setting).

### 5.3 Home screen (`channels/channel_list_screen.dart`, `ui/channel_card.dart`)

- Each location is a section: its caption as a header (`titleMedium`), then a grid of `ChannelCard`s, two columns below
  600 dp width and three from 600 dp. Order of locations and channels is unchanged.

  > Superseded by web-build design §11 · 2026-12-14: in a window at least 840 dp wide the grid has as many 240 dp
  > columns as fit, 3 to 6; in a narrower window two below 600 dp and three from 600 dp of list width, as before
  > (web-build design §5.8).
- `ChannelCard` (replaces `ChannelTile`'s `ListTile`) shows, top to bottom: the icon (`ChannelIcon`, unchanged in
  light mode; §5.1 for dark) and the battery level when present; the caption (two lines at most); a primary value
  in `headlineSmall`; a secondary line in `bodySmall`; then the state lines "offline", "pending" or "Not confirmed
  by the device" and an action error, as today; then controls.
- Primary and secondary values per kind come from `channel_texts.dart`, built from the existing formatters, so each
  part is the same text as the matching part of today's tile:

  | Kind | Primary | Secondary |
  | --- | --- | --- |
  | Thermostat | measured temperature (`formatTemperature`) | "target T" or "no target set" |
  | Humidity-and-temperature | temperature | humidity (`formatHumidity`) |
  | Electricity meter | total energy ("3.75 kWh") | total power ("150 W") |
  | Impulse counter | `formatImpulseCounter` (value with its unit) | none |
  | Every other kind | today's single value text | none |

- Each card's `Semantics` label is the caption, a comma, and today's tile value line (for example
  "Living room, 21.0 °C, target 21.5 °C"); the primary and secondary `Text`s are excluded from semantics so TalkBack
  does not read the value twice, and tests that matched a combined string match the label instead. The state lines
  (offline, pending, error) and the battery stay their own text nodes, as today. Controls are separate semantics
  nodes: the `Switch` is labelled with the caption, the shutter buttons with their texts, so
  `labeledTapTargetGuideline` holds.
- Controls: a `Switch` at the card's top right for switches; for roller shutters the card spans the full row and shows
  the "Reveal", "Shut", "Stop" buttons as today; every card that opens a screen on tap (thermostat, meter, and climate
  when `onOpenHistory` is set) shows a chevron; today only thermostats have one.
- Attention styles: offline cards use the `surfaceContainerLowest` colour, their value greyed in `onSurfaceVariant`,
  their controls disabled, and the "offline" text (M1 design §5.3 Offline still holds). `errorContainer` is used
  exactly for: a flood, no-liquid or container-level sensor whose `hi` is true ("Alarm"), and a tank whose `alarm` or
  `invalidSensor` is set. `tertiaryContainer` is used for a tank whose `warning` is set without an alarm. No other
  binary state (alarm armament, motion, mail, openings, hotel card) gets an attention style. Temperature tint and
  attention styles never combine: attention wins. An offline card whose last known state is an alarm or sensor error
  keeps `errorContainer` (a tank warning keeps `tertiaryContainer`) and shows the "offline" line, so an alarm is never
  muted (threats U3); only offline cards with no attention state get the muted style (revision 2).
- Each card has `Key('channel-card-<id>')`; the controls keep their widget types.

> Superseded by cover-controls design §11 · 2026-11-30: a switch (130, 140) shows the `Switch` only when the channel
> offers `turnOn` and `turnOff` (cover-controls design §5.3, ADR-0012).
>
> Superseded by cover-controls design §11 · 2026-11-30: a card spans the row when the channel offers `stop`, which
> covers all seven cover functions, and shows Reveal, Shut and Stop for the actions offered (cover-controls design
> §5.3).
>
> Superseded by cover-controls design §11 · 2026-11-30: cover cards that offer `shutPartially` also open a screen and
> show the chevron; a thermostat card does so only when it offers `setTemperature` (cover-controls design §5.3).
>
> Superseded by lighting-controls design §11 · 2026-11-30: the `Switch` also shows for lights and the staircase
> timer when they offer `turnOn` and `turnOff` (lighting-controls design §5.3).
>
> Superseded by lighting-controls design §11 · 2026-11-30: a light card that offers `setLight` also opens a screen
> (the light screen) and shows the chevron, besides the cover cards from cover-controls (lighting-controls design
> §5.3).
>
> Superseded by thermostat-modes design §11 · 2026-11-30: the `Switch` also shows for thermostats (420, 422) when
> they offer `turnOn` and `turnOff` (thermostat-modes design §5.3).
>
> Superseded by thermostat-modes design §11 · 2026-11-30: a thermostat card opens its screen, with the chevron, when
> it offers `setTemperature` or `setTemperatures` (thermostat-modes design §5.3).
>
> Superseded by thermostat-modes design §11 · 2026-11-30: the thermostat secondary line is "off" when off, has
> "schedule, " in front while the schedule runs, and for 422 shows the targets its mode uses ("heat T", "cool T" or
> "heat T, cool T") (thermostat-modes design §5.3).
>
> Superseded by open-close-controls design §11 · 2026-12-03: a valve's secondary line is its first true flag ("Flood
> alarm", "Closed by hand", "Motor problem"), or none (open-close-controls design §5.4).
>
> Superseded by open-close-controls design §11 · 2026-12-03: every card with a button row spans the full row; gates,
> garage doors, locks and valves show Open, Close, Open/close for the actions offered, 950 Open, Close, Stop
> (open-close-controls design §5.4).
>
> Superseded by open-close-controls design §11 · 2026-12-03: `errorContainer` is also used for a valve whose
> `flooding` is true (open-close-controls design §5.4).
>
> Superseded by thermostat-refinements design §11 · 2026-12-13: an active thermostat card's label adds ", heating" or
> ", cooling" after the tile value line (thermostat-refinements design §5.3).
>
> Superseded by management-read-views design §11 · 2026-12-23: next to the battery level, the card also shows the signal
> strength of an online channel that has one, and its `Semantics` label then ends with it (management-read-views design
> §5.6).

### 5.4 Thermostat screen (`thermostat/thermostat_screen.dart`, `ui/temperature_dial.dart`)

- `TemperatureDial` draws a 270° arc from the channel's range minimum to maximum (`temperatureRange`, else 5–30 °C), a
  filled part up to the chosen target, a handle at the target and a small marker at the measured temperature. In its
  centre: "Target T" (or "no target set") in `displaySmall` and "Current T" below it, the same texts as today.
- Dragging the handle or tapping the arc moves the chosen target to the nearest 0.5 °C inside the range, like the
  stepper. The dial is disabled (drawn with reduced contrast, no gestures) when the channel is offline or has no target.
- Below the dial: the − and + buttons (keys `target-down`, `target-up`, 48 dp) and the Confirm button (key
  `target-confirm`), unchanged in behaviour; then pending and error lines. Nothing is sent before Confirm.
- Semantics: the dial is a slider with value "Target T", increased and decreased values, and increase/decrease actions
  of 0.5 °C, so TalkBack users can set the target without dragging.
- The card behind the dial uses the temperature tint of §5.2, or the offline style of §5.3 when the channel is offline;
  the "offline" line moves from above the stepper to just below the dial.

> Superseded by thermostat-modes design §11 · 2026-11-30: the dial is also disabled while the thermostat is off
> (`isOn` not true) (thermostat-modes design §5.4).
>
> Superseded by thermostat-modes design §11 · 2026-11-30: still for 420, except that −, + and Confirm are also
> disabled while the thermostat is off; the screen also has a state line, an on/off switch, a schedule/manual
> selector and a schedule button, and a 422 shows heat and cool rows instead of the dial (thermostat-modes design
> §5.4).
>
> Superseded by thermostat-refinements design §11 · 2026-12-13: drag and tap still snap to 0.5 °C, but the stepper
> now steps 0.1 °C (thermostat-refinements design §5.5).
>
> Superseded by thermostat-refinements design §11 · 2026-12-13: the − and + buttons step 0.1 °C, snapped to the
> 0.1 °C grid; Confirm's rule is unchanged (thermostat-refinements design §5.5).
>
> Superseded by thermostat-refinements design §11 · 2026-12-13: the dial's semantics increase and decrease actions
> step 0.1 °C (thermostat-refinements design §5.5).

### 5.5 Meter, history and sign-in screens

- Meter: the per-phase values and the counter details become cards (one per phase; one for price and cost); the texts
  are unchanged; the "History" button becomes a full-width tonal button.
- History: chips and the series toggle unchanged; the chart sits in a card; the summary line below it in
  `titleMedium`. The x axis spans the chosen range, so sparse data no longer stretches it:
  - `HistoryChartView` gains a `now` parameter, passed by `HistoryScreen` from `HistoryController`'s injected clock,
    so the axis is reproducible in widget and golden tests; nothing in the chart reads `DateTime.now()`.
  - Line chart: `minX = now − range`, `maxX = now`, labels at quarters of the range.
  - Bar chart (fl_chart's `BarChartData` places bars by index and has no `minX`/`maxX`): `history_chart.dart` lays out
    every bucket of the range: the local hour (24 h) or local day (7 d, 30 d) starts from the one containing
    `now − range` to the one containing `now`, stepped with local calendar arithmetic, so the partial first slot is
    included (25 hours or 8 / 31 days) and DST days get 23 or 25 hour slots. These are the bucket starts
    `BuildHistoryChart` uses; the buckets it returned are drawn at their slot and empty slots have no bar. Labels at
    quarters of the slots. `BuildHistoryChart` is unchanged.
- One amount formatter, `formatHistoryAmount(double value, HistoryKind kind, {String? unit})` in `channel_texts.dart`,
  gives "2.25 kWh" for energy, "0.500 m³" for a counter with a unit and "0.500" without one. The summary is
  "Total " followed by it; the bar tooltip shows it without "Total". It replaces the energy and counter branches of
  `_format` in `history_screen.dart` and of `historySummary`.
- Sign-in: the token field, host confirmation and errors inside one card, centred, with the app name above; texts and
  field labels unchanged.
- `ErrorBanner` keeps its key and texts; it uses the `errorContainer` colours.

> Superseded by email-sign-in design §11 · 2026-12-06: the sign-in card opens on e-mail, password and server, with
> the token form one tap away; the footer names the `Ostoja · <id>` token (email-sign-in design §5.5).
>
> Superseded by ostoja-branding design §11 · 2026-12-29: the logo stands above the sign-in card; its wordmark is the
> app's name (ostoja-branding design §5.4).

### 5.6 Channel screen helper (`ui/channel_screen.dart`)

- A mixin `ChannelScreenState<T extends StatefulWidget> on State<T>` with two abstract getters,
  `ChannelListController get list` and `int get channelId`, which each screen implements from its widget
  (`widget.controller` in thermostat and meter, `widget.list` in history). It gives `Channel? get channel` (the
  channel with that id in `list.channels`, or null) and overrides `initState` to call `list.poll.onTopRoute()` after
  the first frame. The three copies (`_channel()` and the post-frame block) are removed.

### 5.7 Tests

- Finders that move, by kind:
  - Combined strings (`'3.75 kWh, 150 W'`, `'—, —'`, `'20.0 °C, —'`, `'—, no target set'` in
    `channel_list_screen_test.dart`; `', target '` and `' kWh, '` in Patrol) match the card's semantics label with
    `find.bySemanticsLabel`.
  - Widget-test finders on `ListTile` and `Opacity` move to `Key('channel-card-<id>')` and the attention style (widget
    tests build their own channels, so ids are known).
  - Patrol never uses ids: its `ListTile` scope for the user-icon check moves to `find.byType(ChannelCard)`, and its
    thermometer finder matches a semantics label ending in a single temperature
    (`RegExp(r', -?\d+\.\d °C$')`), which a thermostat's label (ending in its target text) does not match.
  - All other text and key finders stay.

  > Superseded by cover-controls plan T10 · 2026-11-30: Patrol finds a card by `Key('channel-card-<id>')`, with the
  > id read at runtime from the fake cloud's `GET /api/3/channels` by function name ("stop a shutter", "set a
  > cover's position"); it still never uses a recorded id.
  >
  > Superseded by management-read-views plan T20 · 2026-12-24: a card that shows a signal ends its semantics label with
  > ", signal NN %", so the thermometer finder matches only a thermometer without a signal; it still never matches a
  > thermostat.
- Accessibility: widget tests run `androidTapTargetGuideline`, `labeledTapTargetGuideline` and
  `textContrastGuideline` on the list, thermostat, meter, history and sign-in screens in light and dark; a dial test
  checks its semantics value and actions.
- Goldens (ADR-0011): `alchemist` CI goldens for the list (a section with each card kind, one offline, one alarm),
  thermostat (target set, no target, offline), meter, history (line and bars) and sign-in, each in light and dark,
  committed under `apps/mobile/test/goldens/`; `just check` runs them, and `just goldens` (new) updates them.

## 6. Architecture

Approach B (Clean Architecture), as in M1 and ADR-0005. Only the Framework and Config layers change:

| Layer | Directory | Elements |
| --- | --- | --- |
| Entry / Framework | `lib/entry/flutter/ui/` (new) | `theme.dart`, `temperature_tint.dart`, `channel_card.dart`, `temperature_dial.dart`, `channel_screen.dart` |
| Entry / Framework | `lib/entry/flutter/` | `history/history_chart.dart` (`now` parameter, fixed axis, bar slots); `channels/channel_list_screen.dart` (sections and grid), `channels/channel_tile.dart` (removed, replaced by `ChannelCard`), `thermostat/thermostat_screen.dart`, `meters/meter_screen.dart`, `history/history_screen.dart`, `sign_in/sign_in_screen.dart`, `error_banner.dart`, `icons/channel_icon.dart` (light backdrop for user icons in dark mode), `channel_texts.dart` (primary/secondary value helpers and `formatHistoryAmount`) |
| Entry / Config | `lib/entry/config/app.dart` | `theme`, `darkTheme`, `themeMode` |
| Tooling | `justfile` | `check` also runs `test/goldens/`; new `goldens` recipe updates them |
| Tests | `test/widget/`, `test/goldens/`, `patrol_test/` | finders, accessibility checks, goldens |

Domain, use cases and adapters are unchanged; `architecture_test.dart` still applies.

## 7. Security-relevant surface

- Inputs, trust boundaries, secrets, network exposure: unchanged; no new request, storage or permission.
- PSP §3 data: unchanged; goldens use in-memory fakes with made-up captions and values, never fixture captions or the
  engineer's data.
- Supply chain: one new dev dependency (`alchemist`, MIT), not shipped in the app; covered by `pubspec.lock` and Trivy.
- PSP §2 context unchanged.

## 8. Testing approach

| Level | What | Where |
| --- | --- | --- |
| Unit | `temperatureTint` stops, interpolation, null; contrast of text over every stop in light and dark ≥ 4.5:1; dial angle ↔ temperature mapping and 0.5 °C snapping inside the range | `test/unit/entry/` |
| Widget | Cards: primary/secondary texts per kind, semantics label is the caption, a comma and today's tile value line, attention styles, tint only for temperature kinds, grid columns at 360 and 600 dp, shutter card spans the row; dial: drag and tap set the chosen target, disabled offline and without target, semantics actions, Confirm sends once; `ChannelScreenState` lookup and `onTopRoute`; history x axis equals the range; theme light/dark and `ThemeMode.system`; existing behaviour tests kept with updated finders | `test/widget/` |
| Accessibility | Tap target, labelled tap target and text contrast guidelines on five screens, light and dark | `test/widget/` |
| Golden | Five screens, light and dark (ADR-0011) | `test/goldens/` |
| UX | Patrol suite passes with updated finders; one new test drags the dial and confirms; the suite is run once with the emulator in dark mode (`adb shell cmd uimode night yes`) | `patrol_test/` |

> Superseded by thermostat-refinements design §11 · 2026-12-13: an active thermostat card's semantics label adds
> ", heating" or ", cooling" after the tile value line (thermostat-refinements design §5.3, §8).
>
> Superseded by management-read-views design §11 · 2026-12-23: the semantics label ends with the signal when the card
> shows one (management-read-views design §5.6).

## 9. Open questions

- The seed colour `0xFF2E7D74` is a proposal; the engineer can pick another at approval.

## 10. Behaviour changes and consequences

- **Theme and dark mode.** The app used Flutter's default purple light theme in every system mode; it now uses the
  Ostoja teal theme and follows the system light/dark setting. Relied on by
  sensors-meters-icons §2, whose non-goal "dark icon variants" gave "the app has no dark theme" as its reason;
  consequence: built-in icons follow the theme, user icons get a light backdrop in dark mode (§5.1), dark variants
  stay out of scope, and the goldens show both modes; §11 row. No test relies on the colours (research K9, K11).

  > Superseded by management-read-views design §11 · 2026-12-23: the app follows the system setting by default; the user
  > can choose light or dark (management-read-views design §5.7).
  >
  > Superseded by ostoja-branding design §11 · 2026-12-29: the theme is the House-O brand kit's green one
  > (ostoja-branding design §5.2).
- **Home layout.** Channels were `ListTile`s in one column; they are now cards in a two- or three-column grid per
  location, with the value split into a large primary and a small secondary line. Relied on by
  `channel_list_screen_test.dart` (finders on `ListTile`, `Opacity`, combined value strings, vertical order) and
  Patrol (`', target '`, `' kWh, '`, the `ListTile` scope of the user-icon check, the thermometer regex, scrolling);
  consequence: those finders move as §5.7 lists, and the order test compares sections.
  Relied on by sensors-meters-icons §5.2 ("Tiles otherwise keep M1's layout"); consequence: §11 row.
- **Chevrons.** Only thermostat tiles had a chevron; every card that opens a screen now has one. Relied on by no
  test (tests tap tiles by text).
- **Card colours.** Cards had no colour; temperature cards are now tinted by measured temperature, and attention
  states use error, tertiary or muted containers. Relied on by no spec or test.
- **Thermostat control.** The target was set only with − / + and Confirm; it can now also be set by dragging or
  tapping a dial, or with TalkBack actions; the dial's card takes the offline style when offline, and the "offline"
  line moves from above the stepper to just below the dial. Sending, pending and the keys are unchanged. Relied on by
  `thermostat_screen_test.dart` and Patrol (keys, texts); consequence: unchanged finders, new dial tests.
- **History axis.** The x axis spanned only the data; it now spans the chosen range. Relied on by no test (research
  K12).
- **Copied channel-screen code removed.** Thermostat, meter and history screens share `ChannelScreenState`; behaviour
  unchanged. Relied on by the polling tests of the thermostat and meter screens; consequence: they keep passing.
- **Tests and tooling.** `just check` also runs goldens and accessibility guidelines; a new `just goldens` updates the
  golden images. Relied on by ADR-0008's "the drawing is checked in the Patrol suite and by eye"; consequence: §11 row.
  Relied on by M1 design §5.5's target "`just check` … < 1 min" (G5); consequence: the goldens and guideline checks
  must keep `just check` under a minute (A4); if they do not, the plan moves goldens to their own recipe and §11 gains
  a row.

## 11. Effect on existing specs

| Artifact | Section | Statement | Kind | What holds now |
| --- | --- | --- | --- | --- |
| docs/sdd/design/sensors-meters-icons.md | 5.2 Display | "Tiles otherwise keep M1's layout: caption, value, offline greying." | stale | Channels are cards in a grid per location with a primary and a secondary value; offline cards use a muted style and the "offline" text (ux-refresh design §5.3) |
| docs/sdd/design/sensors-meters-icons.md | 5.2 Display | "Every tile gains a leading icon" | stale | Every card shows its icon at the top left (ux-refresh design §5.3) |
| docs/sdd/design/sensors-meters-icons.md | 2. Goals and non-goals | "Built-in icon variants chosen by `altIcon`, and dark icon variants (the app has no dark theme)." | assumption | The app has a dark theme; dark icon variants are still not used: built-in icons follow the theme and user icons are drawn on a light backdrop in dark mode (ux-refresh design §5.1) |
| docs/adr/0008-fl-chart-as-chart-library.md | Consequences | "Widget tests check the texts around a chart (summary, empty state), not its pixels; the drawing is checked in the Patrol suite and by eye." | stale | Golden images also check the chart's drawing (ux-refresh design §5.7, ADR-0011) (ADR, not annotated) |

## 12. Assumptions

- A1: `alchemist` 0.15.0 works with Flutter 3.47.9 and `fl_chart` 1.3.1 and gives identical CI goldens on the Linux
  CI runner and a developer's Linux machine. Checked by the first plan task.
- A2: A 22 % / 28 % tint keeps text contrast at or above 4.5:1 on every stop; checked by the unit test of §5.2, and the
  strength is lowered if not.
- A3: Two columns of cards fit a 360 dp wide phone with 48 dp touch targets and two-line captions at the default text
  scale; checked by the tap-target guideline test.
- A4: `just check` with the goldens and guideline checks still runs in under a minute locally (M1 design §5.5);
  measured in the plan task that adds the goldens.

[diagrams]: ../diagrams/ux-refresh/
[d-components]: ../diagrams/ux-refresh/components.svg
[s-components]: ../diagrams/ux-refresh/components.puml
[adr10]: ../../adr/0010-ostoja-ui-kit-and-theme.md
[adr11]: ../../adr/0011-golden-tests-with-alchemist.md
