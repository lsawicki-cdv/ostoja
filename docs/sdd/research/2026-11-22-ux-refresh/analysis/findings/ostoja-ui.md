# Findings: ostoja-ui (local)

Category: `ostoja-ui` · Research question: RQ3 (Ostoja today) · Layers: Modeling, Implementation
Access date: 2026-11-22. Source root: `/home/lsawicki/Projects/CDV/ostoja`. All paths below are relative to
`apps/mobile/lib/` unless shown otherwise. Evidence only: no design decisions are made here.

Method: read every file under `lib/entry/flutter/`, `lib/entry/config/app.dart`, `lib/main.dart`, the
relevant domain entities and use cases, `pubspec.yaml`, the Android resources, and grepped `lib/` for theme,
colour, key, semantics and widget-type usage. Flutter SDK facts come from the local SDK checkout (git tag 3.47.9,
matching `.flutter-version`).

Confidence: **High** for every `file:line` citation (read directly). Items marked *inferred* are conclusions
from several citations.

---

## 1. Screen and route inventory

| # | Screen / widget | File:lines | Entered from | Purpose and visible content |
| --- | --- | --- | --- | --- |
| S1 | `SignInScreen` | `entry/flutter/sign_in/sign_in_screen.dart:6-120` | Start (no saved token), revoke/sign-out (`entry/config/app.dart:125-143`) | AppBar "Sign in" (l.45); explanatory text (l.53-55); obscured token field (l.57-64); "Paste token" outlined button (l.66-72); cloud URL field only when `needsUrl` (l.73-82); "Continue" (l.84-88); host confirmation block with `titleLarge` (l.89-101); error text in `colorScheme.error` (l.102-108); revoke hint (l.110-113) |
| S2 | `ChannelListScreen` | `entry/flutter/channels/channel_list_screen.dart:10-124` | Root after sign-in (`app.dart:281-301`) | AppBar "Channels" (l.65); sign-out `IconButton` with `Icons.logout` and tooltip "Sign out" (l.67-72); `ErrorBanner` above the list (l.79); channels grouped by location in insertion order (l.92-95); location header `titleMedium` with padding 16/16/16/4 (l.99-105); one `ChannelTile` per channel keyed by `ValueKey(ch.id)` (l.106-119); a `ListView` (l.96) |
| S3 | `ChannelTile` | `entry/flutter/channels/channel_tile.dart:12-140` | Inside S2 | One `ListTile` per channel (l.45); details in §3 below |
| S4 | `ThermostatScreen` | `entry/flutter/thermostat/thermostat_screen.dart:12-148` | Tile tap on a thermostat (`channel_tile.dart:63-68`, `app.dart:285-290`) | AppBar with caption or "Thermostat" (l.59); `ErrorBanner` (l.62); "Current x" text (l.97-99); "offline" text (l.100); `-` `IconButton` key `target-down` (l.104-112), "Target x" or "no target set" (l.113-117), `+` `IconButton` key `target-up` (l.118-124), in an `Opacity` 1 / 0.5 (l.102-103); `FilledButton` "Confirm" key `target-confirm` (l.128-134); pending text (l.135); action error (l.136-140) |
| S5 | `MeterScreen` | `entry/flutter/meters/meter_screen.dart:11-118` | Tile tap on an electricity or impulse-counter meter (`channel_tile.dart:63-64`, `app.dart:291-299`) | AppBar with caption or "Meter" (l.57); `ErrorBanner` (l.60); "offline" (l.67); per-phase block: `TextStyle(fontSize: 18)` title "Phase n" (l.90), Voltage, Current, Power, Energy lines (l.91-94); impulse counter lines "Value", "Counter" (l.100-101); price lines (l.107-117); "History" `OutlinedButton` (l.69-76) |
| S6 | `HistoryScreen` | `entry/flutter/history/history_screen.dart:14-150` | Tile tap on a climate tile (`channel_tile.dart:64-66`, `channel_list_screen.dart:116-118`), "History" on S5 (`meter_screen.dart:69-76`, `app.dart:296`) | AppBar with caption or "History" (l.58); `ErrorBanner` from history or list (l.56, 61); 24 h / 7 d / 30 d `ChoiceChip`s in a `Wrap` (l.79-89); `SegmentedButton` Temperature / Humidity only for climate kind (l.90-101); spinner (l.103-104); "No history for this period" (l.105-106); chart in a `SizedBox` of height 240 (l.108-115); summary text (l.117-124) |
| S7 | `HistoryChartView` | `entry/flutter/history/history_chart.dart:8-125` | Inside S6 | `fl_chart` `LineChart` or `BarChart` (l.26-29); see §6 |
| S8 | `ErrorBanner` / `LoadingUnlessBanner` | `entry/flutter/error_banner.dart:4-29` | Shown by S2, S4, S5, S6 | `MaterialBanner` with `Key('error-banner')` default key (l.4-17); one `SizedBox.shrink()` action, so no dismiss control (l.15); spinner unless a banner is shown (l.20-28) |
| S9 | Root placeholder | `entry/config/app.dart:195-200` | App start while the saved token loads | `Scaffold` with a centred `CircularProgressIndicator` as `home` |

Count: 9 visible units (6 full screens S1, S2, S4, S5, S6 plus the chart S7, banner S8, root S9); S3 is a tile widget.

## 2. Navigation structure

- No `routes:`, no `onGenerateRoute`, no named routes. Navigation is `Navigator.push(MaterialPageRoute)` from
  `entry/config/app.dart:285-287` (thermostat), `:291-298` (meter), `:320-331` (history, wrapped in `_Owner`).
- Sign-in and sign-out replace the whole stack with `pushAndRemoveUntil` (`app.dart:118-123`).
- Tree (from the call sites above): S2 list -> S4 thermostat; S2 list -> S5 meter -> S6 history;
  S2 list -> S6 history (climate tile).
- No `NavigationBar`, `BottomNavigationBar`, `TabBar`, `Drawer` or `NavigationRail` in `lib/` (grep, no hits).
- The only app-bar action is the sign-out `IconButton` on S2 (`channel_list_screen.dart:66-72`). S4-S6 have no
  actions.
- Titles come from the channel caption when the channel is loaded, otherwise a fixed word:
  "Thermostat" (`thermostat_screen.dart:59`), "Meter" (`meter_screen.dart:57`), "History"
  (`history_screen.dart:58`). The caption is looked up from `_c.channels` by id (see §9, duplicated `_channel()`).
- `RouteObserver` is passed from `app.dart:81` and `:198`; the list subscribes to it
  (`channel_list_screen.dart:49-53`).

## 3. Channel tile (`ChannelTile`, one per state kind)

Leading: `ChannelIcon` (`channel_tile.dart:46`). Title: `Text(c.caption)` (l.47). Subtitle lines, in order
(l.48-61): value line (faded to 0.5 when offline, l.51), "offline" when offline (l.42), pending text (l.43),
battery (l.53), action error in `colorScheme.error` (l.54-58), shutter buttons (l.59).

### 3a. Value text by state kind (`channel_tile.dart:72-97`)

| State subtype (`domain/entities/channel_state.dart`) | Text shown | Source line |
| --- | --- | --- |
| `ClimateState` | temperature (`formatTemperature`), humidity (`formatHumidity`), or both joined by ", " for `humidityAndTemperature` | l.73-79 |
| `SwitchState` | "on", "off", or "unknown" when `on` is null | l.80-84 |
| `ShutterState` | "Shut n %" or "unknown" | l.85-86 |
| `ThermostatState` | "<temp>, no target set" or "<temp>, target <target>" | l.87-90 |
| `ScalarState` | `formatScalar` (m, m/s, hPa, mm, g/kg by function) | l.91, `channel_texts.dart:26-38` |
| `BinaryState` | `formatBinary`: "Alarm/OK", "Motion/No motion", "Mail/Empty", "Card in/No card", "Armed/Disarmed", "On/Off", default "Closed/Open" | l.92, `channel_texts.dart:41-55` |
| `TankState` | `formatTank`: "Sensor error", or "<n> %" with ", Alarm" or ", Warning" | l.93, `channel_texts.dart:57-66` |
| `ElectricityMeterState` | "<kWh>, <W>" | l.94, `channel_texts.dart:72-77` |
| `ImpulseCounterState` | "<value> <unit>" | l.95, `channel_texts.dart:79-85` |
| `UnsupportedState` | "unsupported in this version" | l.96 |

### 3b. Battery, trailing control, tap target

- Battery: `c.state.batteryLevel` shown as `Icons.battery_full` (size 16) plus "<n> %" (`channel_tile.dart:53`, `:99-106`).
- Trailing (`channel_tile.dart:108-127`):
  - not controllable (`isControllable`, `channel_function.dart:108-111`): none;
  - power or light switch (offers `TurnOn`): a `Switch`, disabled when offline (l.118-126);
  - thermostat (offers `SetTemperature`): `Icons.chevron_right` (l.114-116);
  - roller shutter: none (controls are in the subtitle instead).
- Shutter controls (`channel_tile.dart:129-139`): three `TextButton`s "Reveal", "Shut", "Stop", disabled when
  offline (l.130-131).
- Tap target (`channel_tile.dart:63-68`): meter states open S5; `ClimateState` opens S6; anything else opens S4
  when the function offers `SetTemperature`, otherwise no tap action.
- Offline effect: value text faded (l.51), switch and shutter buttons disabled (l.123, l.131); tap actions are not
  disabled.

### 3c. Tile observations (facts only)

- The tile has no `enabled`/`onTap` gating for offline on the `ListTile` itself (l.45-68).
- Meter tiles show no trailing chevron (`channel_tile.dart:110-112` returns null), while thermostat tiles do
  (l.114-116). The review notes this (`docs/sdd/review/sensors-meters-icons.md`, feature review 2, Minor 4).
- Shutter tiles put three text buttons in the subtitle column (l.59, l.129-139), which makes the tile height vary
  with the subtitle.

## 4. Icons (`ChannelIcon`, built-in icons)

- `ChannelIcon`: `entry/flutter/icons/channel_icon.dart:30-58`; size constant 40 (l.33).
- Image choice: `userIconImageIndex` (l.10-27) maps state to image index: switch on = 1, binary hi = 1, shutter
  100 % = 1, tank 0 -> 0, 100 -> 2, other -> 1, humidity-and-temperature climate -> 1, default 0; out of range -> 0.
- User icon drawn with `ResizeImage(MemoryImage(...))` at device pixel ratio (l.44-52), `BoxFit.contain` (l.54),
  falls back to the built-in icon on decode error (l.56).
- Built-in icons (`channel_texts.dart:94-114`): humidity `water_drop`, wind `air`, pressure `speed`, rain
  `umbrella`, weight `scale`, gas and heat meters `local_fire_department`, water meter `water`; otherwise per
  `StateKind`: `power_settings_new` (switch), `blinds` (shutter), `thermostat` (thermostat and climate),
  `straighten` (scalar), `sensors` (binary), `propane_tank` (tank), `bolt` (electricity and impulse counter),
  `help_outline` (unsupported).
- `domain/entities/user_icon.dart:16` documents user icons as "PNG images in the cloud's order (light theme only)".
  The app does not use a dark theme (§7), so this comment is relevant to any future dark rendering.

## 5. Thermostat control (`ThermostatScreen`)

- Step 0.5 °C (`thermostat_screen.dart:27`); default range 5-30 °C (l.28) used when the channel has no
  `temperatureRange` (l.76).
- Snap to 0.5 step and clamp: `_snap` (l.146-147).
- The user's choice is reset when the device's target changes (l.79-83).
- Minus is disabled at the minimum, plus at the maximum; both are disabled when offline or when no target is
  known (l.109, l.121).
- Confirm is enabled only when the chosen target differs from the current target (l.130) and the channel is online
  (l.85).
- A post-frame callback marks the list's poll as top route (l.37-41).
- No dial, slider, gauge or custom painter exists in `lib/` (grep for `Slider`, `CustomPaint`, `CustomPainter`
  found none in `entry/flutter`; only `fl_chart` in history).

## 6. History screen and chart

### 6a. Controls (`history_screen.dart`)

- Range chips: `ChoiceChip` per `HistoryRange`, labels "24 h", "7 d", "30 d" (l.79-89; labels
  `channel_texts.dart:119-123`).
- Series `SegmentedButton`: "Temperature" / "Humidity", only for climate kind (l.90-101; labels
  `channel_texts.dart:125-128`).
- Humidity flag (l.73-75).
- Empty state: "No history for this period" (`channel_texts.dart:117`, shown l.105-106); loading spinner while empty
  and loading (l.103-104).
- Summary line under the chart (l.117-124), built by `historySummary` (`channel_texts.dart:134-151`).

### 6b. Chart (`history_chart.dart`)

- Line: `LineChart`; line colour `colorScheme.primary` (l.22); tooltip text colour `colorScheme.onInverseSurface`
  (l.23-25); `barWidth: 2` (l.44); dots only when fewer than two points (l.42); gaps as `FlSpot.nullSpot` (l.35).
- Bars: `BarChart`, one group per bucket at its index (l.58-81); the axis maps back to bucket start (l.69).
- **Open note, x axis spans only the data (confirmed still open):** `LineChartData` sets no `minX` or `maxX`
  (l.32-55). The axis interval is `range.length.inSeconds / 4` (l.85), so the label step follows the range while the
  axis extent follows the data. Source of the note: `docs/sdd/review/sensor-history.md:93`, which defers it to this
  feature.
- Bottom titles: reserved size 28 (l.92); label font size 10 (l.103); label "HH:mm" for the day range, "d.MM" for
  7 d and 30 d (l.112-115). Tooltip: "d.MM HH:mm" newline value (l.117-122, l.51, l.75).
- Top and right titles hidden (l.89-90).
- Bar axis interval `ceil(bars/4)` clamped to at least 1 (l.86) and labels skip non-integer or out-of-range x
  (l.96).

## 7. Theme, colour, type, dark mode

### 7a. Ostoja's own theme

- `MaterialApp` has no `theme`, `darkTheme`, `themeMode`, `colorSchemeSeed` or `useMaterial3` (`entry/config/app.dart:195-200`).
  A grep of `lib/` for `ThemeData`, `useMaterial3`, `colorScheme`, `ColorScheme`, `colorSchemeSeed`, `darkTheme`,
  `themeMode`, `theme:` finds only *uses* of `Theme.of(context)` (see 7c), no definitions.
- `main.dart:10-22` and `entry/config/app.dart` set nothing theme-related beyond `allowCleartext`.
- No `Color(`, `Colors.` or `ColorScheme.from...` literal exists anywhere in `lib/` (grep). All colour comes from
  the default theme.

### 7b. What the default theme is (Flutter 3.47.9 SDK, local checkout)

- `MaterialApp` docs: `ThemeData.light()` is used when both `theme` and `darkTheme` are null
  (`packages/flutter/lib/src/material/app.dart:436-437`). With no `darkTheme`, the app stays light even when the
  OS is in dark mode, although `themeMode` defaults to `ThemeMode.system` (SDK `material/app.dart:247`, `:298`).
- `ThemeData` defaults to Material 3: `useMaterial3 ??= true` (`theme_data.dart:413`, same SDK tree).
- Without `colorSchemeSeed`, the light M3 scheme is used: `colorScheme ??= ... _colorSchemeLightM3`
  (`theme_data.dart:444`), whose `primary` is `Color(0xFF6750A4)` (`theme_data.dart:3380-3382`). Seeded generation
  (`ColorScheme.fromSeed`) runs only when a seed is given (`theme_data.dart:437-443`).
- `primarySwatch ??= Colors.blue` (`theme_data.dart:461`) is set even under M3; the M3 path uses `colorScheme`.
- Conclusion (*inferred*): the app renders with Flutter's built-in Material 3 light scheme with the default purple
  primary, no custom typography and no dark variant.

### 7c. Theme-derived values used by Ostoja's widgets

| Use | File:line |
| --- | --- |
| `textTheme.titleMedium` (location headers) | `channels/channel_list_screen.dart:103` |
| `textTheme.titleLarge` (host confirmation) | `sign_in/sign_in_screen.dart:92` |
| `colorScheme.error` (action errors, sign-in errors, thermostat error) | `channels/channel_tile.dart:57`, `sign_in/sign_in_screen.dart:106`, `thermostat/thermostat_screen.dart:139` |
| `colorScheme.primary` (chart line) | `history/history_chart.dart:22` |
| `colorScheme.onInverseSurface` (chart tooltip text) | `history/history_chart.dart:24` |

### 7d. Hard-coded typography and sizes

- `TextStyle(fontSize: 18)` phase title: `meters/meter_screen.dart:90`.
- `TextStyle(fontSize: 10)` axis labels: `history/history_chart.dart:103`.
- Opacity 0.5 for offline: `channel_tile.dart:51`, `thermostat_screen.dart:103`.
- Icon sizes: 16 (battery, `channel_tile.dart:102`), 40 (channel icon, `channel_icon.dart:33`), default elsewhere.
- Padding and gaps used as literals: 16 (list header `channel_list_screen.dart:100`; sign-in list `sign_in_screen.dart:51`;
  thermostat `thermostat_screen.dart:93`; meter `meter_screen.dart:65`; history `history_screen.dart:77`); SizedBox
  heights 8, 12, 16, 24 (`sign_in_screen.dart:56,65,74,83,109`; `thermostat_screen.dart:101`; `history_screen.dart:102,116`;
  `meter_screen.dart:95`); chart height 240 (`history_screen.dart:109`); `Wrap` spacing 8 (`history_screen.dart:80`);
  `Padding` top 8 (`history_screen.dart:92`).
- No custom font or font asset: `pubspec.yaml` `flutter:` section lists only `uses-material-design: true`.
- Icons: Material icon font only (`Icons.*` throughout); no `assets:` entry.

### 7e. Dark mode and platform surfaces

- No dark theme in Dart (§7a, §7b).
- Android launch window: `AndroidManifest.xml:16` uses `@style/LaunchTheme`. `values/styles.xml` uses
  `Theme.Light.NoTitleBar`; `values-night/styles.xml` uses `Theme.Black.NoTitleBar`, but both point to the same
  `drawable/launch_background.xml`, a solid `@android:color/white` (`launch_background.xml:3`). There is no
  `drawable-night`, so the splash is white in both modes.
- Launcher icons: `mipmap-{m,h,xh,xxh,xxxh}dpi/ic_launcher.png` (five densities, `android/app/src/main/res/mipmap-*`).
- App label "Ostoja" (`AndroidManifest.xml:4`); `MaterialApp.title` is also 'Ostoja' (`app.dart:196`).

### 7f. Accessibility-related code

- `Semantics`, `MergeSemantics`, `ExcludeSemantics`, `Tooltip` widgets: none in `lib/` (grep). The one tooltip is
  the sign-out `IconButton` (`channel_list_screen.dart:70`).
- Text scaling: no `textScaler`, `textScaleFactor` or `MediaQuery` text-scale use in `lib/` (grep for `textScale`
  finds none). `MediaQuery.devicePixelRatioOf` is used only for image resizing (`channel_icon.dart:44`).
- Touch targets: default Material `IconButton`, `TextButton`, `OutlinedButton`, `FilledButton`; no explicit
  `minimumSize` or `materialTapTargetSize` in `lib/` (grep).
- `ChoiceChip`, `SegmentedButton`, `Switch` are used with default sizes (`history_screen.dart:83-99`,
  `channel_tile.dart:118-126`).
- Colour-only signalling: the offline state is shown by opacity plus the text "offline" (`channel_tile.dart:42,51`);
  alarm and warning are text only (`channel_texts.dart:57-66`).

## 8. User-facing strings and where they live

Strings are inline in widgets unless listed as "shared".

| Area | Strings | File:line |
| --- | --- | --- |
| Shared texts (`channel_texts.dart`) | "Cannot reach the Supla Cloud. Showing the last known state."; "The Supla Cloud had a server error. Will retry."; "—" (no value); "No history for this period" | `channel_texts.dart:10-15`, `:117` |
| Pending (shared) | "pending"; "Not confirmed by the device" | `channel_texts.dart:88-92` |
| Units and formats | "°C", "%", "m", "m/s", "hPa", "mm", "kg", "g", "kWh", "W", "V", "A", "unsupported in this version" | `channel_texts.dart:18-85`, `channel_tile.dart:96`, `meter_screen.dart:91-94` |
| Binary labels | Alarm, OK, Motion, No motion, Mail, Empty, Card in, No card, Armed, Disarmed, On, Off, Closed, Open | `channel_texts.dart:41-55` |
| List | "Channels"; "Sign out" (tooltip) | `channel_list_screen.dart:65,70` |
| Tile | "offline"; "on", "off", "unknown"; "Shut n %"; "no target set"; "target"; "Reveal", "Shut", "Stop" | `channel_tile.dart:42,80-90,134-136` |
| Thermostat | "Thermostat" (fallback title); "Current"; "offline"; "no target set"; "Target"; "Confirm" | `thermostat_screen.dart:59,98,100,114-116,129-133` |
| Meter | "Meter"; "offline"; "Phase n"; "Voltage", "Current", "Power", "Energy"; "Value", "Counter"; "Price per unit ... <cur>"; "Total cost ... <cur>"; "History" | `meter_screen.dart:57,67,90-94,100-101,111-113,74` |
| History | "History"; "24 h", "7 d", "30 d"; "Temperature", "Humidity"; "Min", "Max", "Latest"; "Total" | `history_screen.dart:58,84,96`, `channel_texts.dart:119-151` |
| Sign-in | "Sign in"; "Paste a personal access token from your Supla Cloud account."; "Access token"; "Paste token"; "Cloud URL"; "Continue"; "Sign in to <host>?"; "The token will be sent to:"; "Confirm and sign in"; "To revoke a token, open the Supla Cloud web UI under Security → Personal access tokens." | `sign_in_screen.dart:45,53-55,62,68-70,79,87,91,94,99,111-112` |
| Sign-in errors | "Paste your access token first."; "This token's address looks suspicious"; "This token carries no cloud address. Enter the cloud URL."; "Enter a valid cloud URL starting with https://"; "Only https:// cloud URLs are accepted."; "The token lacks required scopes: ..."; "Could not sign in"; "Could not read the saved sign-in. Sign in again." | `sign_in/sign_in_controller.dart:50,61,66-67,70,90-91,96`, `entry/config/app.dart:102` |

Observation: the banner strings and the "offline" / "pending" / "no target set" words are reused across screens
through `channel_texts.dart` (shared) or are repeated inline (e.g. "offline" in `channel_tile.dart:42`,
`meter_screen.dart:67`, `thermostat_screen.dart:100`; "Total" in `channel_texts.dart:147-150` and
`meter_screen.dart:112-114`).

## 9. Open notes from the prior review (status in code now)

| Note (source) | Status in code | Evidence |
| --- | --- | --- |
| History chart x axis spans only the data (`review/sensor-history.md:93`, T10 Minor 4) | **Open** | `history_chart.dart:32-55` sets no `minX`/`maxX`; interval from range at l.85 |
| `_channel()` copied from `MeterScreen` and `ThermostatScreen` into `HistoryScreen` (`review/sensor-history.md:108`, feature review 1 Minor 6) | **Open**, present in three screens | `meter_screen.dart:42-47`, `thermostat_screen.dart:44-49`, `history_screen.dart:43-48`; the history copy reads `widget.list.channels` (l.44) while the other two read `_c.channels` |
| Post-frame `onTopRoute` block duplicated (same note) | **Open**, present in three screens, plus a non-deferred variant on the list | `meter_screen.dart:33-40` (post-frame l.37-39); `thermostat_screen.dart:34-42` (l.37-41, with comment l.37-38); `history_screen.dart:34-41` (l.37-40, also calls `_h.start()` l.36); list calls `_c.poll.onTopRoute()` directly in `initState` at `channel_list_screen.dart:42-43` without a post-frame callback |
| "Total" formatting exists twice (same note) | **Open**; three sites format totals or the energy/counter value | `channel_texts.dart:145-150` (historySummary, "Total kWh" and "Total <unit>"); `history_screen.dart:140-149` (tooltip `_format`, energy and counter values via `formatMeasure`); `meter_screen.dart:111-115` ("Total cost" with `toStringAsFixed(2)`); also `channel_texts.dart:72-77` repeats `formatMeasure` inline (feature review, `review/sensors-meters-icons.md:146`) |

## 10. Contradictions found

1. `CLAUDE.md` (project file, lines 57-58) says `ErrorBanner` is shared by the list and
   thermostat screens. Code: `ErrorBanner` is used on four screens: `channel_list_screen.dart:79`,
   `thermostat_screen.dart:62`, `meter_screen.dart:60`, `history_screen.dart:61`. The review records this
   (`review/sensors-meters-icons.md:149`), not fixed.
2. `user_icon.dart:16` says user icons are "light theme only", and the app has no dark theme (§7). These do not
   contradict each other, but any dark rendering would meet icons designed for light only.
3. The Android splash theme differs by night mode (`values-night/styles.xml` uses a black parent), but the splash
   drawable is always white (`launch_background.xml:3`). This is a visible mismatch in dark mode at launch only.

## 11. Gaps and things not established

- No screenshots or golden images exist in the repository (`find apps/mobile -name "*golden*"` finds none; the test
  directory holds `test/widget`, `test/integration`, `test/unit`, `test/live` only), so the visual result of the
  default theme is inferred from the SDK code, not observed.
- The effective colour of the chart tooltip background is fl_chart's default and was not read (fl_chart source is
  outside this category; the `onInverseSurface` text colour is cited at `history_chart.dart:23-25`).
- Widget and Patrol test finder details are covered by the `ostoja-tests` category; only the coupling counts below
  are taken here.

### 11a. Test finder coupling (counts from grep of `apps/mobile/test/widget` and `apps/mobile/patrol_test`)

Per widget test file, finder types used (counts of matching lines):

- `channel_list_screen_test.dart`: `find.text` 43, `find.byType` 13, `find.textContaining` 6, `find.byKey` 5 (including `error-banner`, lines 615-648), `find.byIcon` 4 (l.203, 233, 255).
- `sign_in_screen_test.dart`: `find.text` 33, `find.textContaining` 5, `find.byWidgetPredicate` 2.
- `thermostat_screen_test.dart`: `find.text` 21, `find.byKey` 6 (`target-up`, `target-down`, `target-confirm`, `error-banner`, l.120-196).
- `meter_screen_test.dart`: `find.text` 21, `find.textContaining` 7, `find.byType` 2, `find.byKey` 1 (`error-banner`, l.243); `find.text('History')` at l.271.
- `history_screen_test.dart`: `find.text` 16, `find.textContaining` 6, `find.byType` 4.
- `app_test.dart`: `find.text` 11, `find.byType` 6, `find.byTooltip('Sign out')` 3 (l.212, 226, 277).
- Patrol `patrol_test/app_test.dart`: `$('Channels')` (l.86, 179, 200), `$(const Key('target-up'))` and `target-confirm` (l.141-142), `$('History')` (l.239), `find.textContaining` 14, `find.byType` 4.

Coupling facts a layout or text change would hit (detail in `ostoja-tests`):
- Keys in use: `target-down`, `target-up`, `target-confirm` (`thermostat_screen.dart:107,119,129`), `error-banner`
  (`error_banner.dart:6`), `ValueKey(ch.id)` (`channel_list_screen.dart:108`).
- Tooltip in use: "Sign out" (`channel_list_screen.dart:70`).
- Exact texts in use: "Channels", "History", and tile values such as "on", "off", "unknown", "Confirm", "Target ...".
- Icon finders: `Icons.power_settings_new` (`channel_list_screen_test.dart:233,255`), i.e. the built-in icon
  mapping in §4.

## 12. Rejected Information

| # | Information | Source | Rejection reason | Re-include if |
| --- | --- | --- | --- | --- |
| 1 | Poll cadence 10 s and 60 s backoff after 3 failures, and `LoadUserIcons` retry rules | `entry/flutter/poll_controller.dart:14-16`, `channels/channel_list_controller.dart:57-60` | Refresh behaviour, not screen or widget structure; the controller's job, covered by the unit tests | Scope adds refresh cadence or a "last updated" indicator on the list |
| 2 | Pending timeout of 30 s and tracker matching rules | `entry/flutter/pending_tracker.dart:14-89` | Logic behind the "pending" text, not presentation; the text itself is recorded in §8 | Scope adds a per-tile progress or spinner state |
| 3 | REST adapter, body parsing and endpoints | `entry/adapters/supla_cloud_rest_client.dart` | Data layer, outside the UI scope | Scope adds a new data field to a screen |
| 4 | History file store, pruning and sync rules (30-day window, 10-minute freshness) | `entry/adapters/file_history_store.dart`, `use_cases/sync_channel_history.dart`, `use_cases/prune_history.dart` | Storage and sync, not UI | Scope adds offline history or a sync status indicator |
| 5 | Clipboard clearing after paste (threat T1) | `sign_in/sign_in_screen.dart:28-40` | Security behaviour of the sign-in flow; the UI element is recorded in §1 | Scope changes the sign-in flow |
| 6 | Host-confirmation and URL-decoding rules (suspicious addresses, cleartext) | `sign_in/sign_in_controller.dart:46-73`, `use_cases/decode_cloud_account.dart` | Security logic; the messages are recorded in §8 | Scope changes sign-in wording or flow |
| 7 | Live-check and fixture facts for function ids and values | `CLAUDE.md` "Supla Cloud facts", `packages/supla_fake_cloud` | Belongs to `feature-fit` and `ostoja-tests` categories | Scope asks which data each screen can show |
| 8 | Electricity-meter total computed from phases (`totalForwardActiveEnergy`, `totalPowerActive`) | `domain/entities/channel_state.dart` (getters, sum over phases) | Domain rule; the displayed text is recorded in §3a | Scope changes meter tiles or totals |
| 9 | Prior review notes unrelated to layout (import order, wildcard branches, DST key, `pad2` visibility, `_bars` predecessor rule) | `docs/sdd/review/sensors-meters-icons.md`, `docs/sdd/review/sensor-history.md` | Code-quality items, not screens | Scope is a code-quality pass |
| 10 | `ErrorBanner` key default `error-banner` and tests that use it | `error_banner.dart:6` | Already recorded in §11a | - |
