# Findings summary — ux-refresh

Merged by the orchestrator from six findings files (2026-11-22). Evidence only; no design decisions.

| File | Category | Kind | Research questions | Confidence |
| --- | --- | --- | --- | --- |
| [tado-official.md](tado-official.md) | tado's own public pages | web | RQ1 | Medium (Play listing unreadable; summarising fetcher) |
| [tado-reception.md](tado-reception.md) | press, store, forums, brand records | web | RQ1, RQ2 | Medium-Low (two-source rule met for five items only) |
| [flutter-m3.md](flutter-m3.md) | Material 3 and Flutter means | web | RQ4 | High (docs, pub.dev), Medium for summarised pages |
| [ostoja-ui.md](ostoja-ui.md) | Ostoja screens, theme, strings | local | RQ3 | High (direct reads) |
| [ostoja-tests.md](ostoja-tests.md) | Ostoja test coupling | local | RQ3, RQ4 | High (finders), Medium (impact) |
| [feature-fit.md](feature-fit.md) | Supla data versus tado-like features | local | RQ5 | High (code), Medium (absence by grep) |

## By research question

**RQ1 — tado app UX.** Home screen: Quick Actions, then a tile per room, then "Skills"; bottom bar Home / Settings /
More; tiles reorderable and hideable (tado-official §1, tado-reception §3). Room tile: large measured temperature,
small target, optional humidity with a droplet, colour by setting, override and open-window symbols
(tado-official §2). Room control is a large slider with 0.5 °C steps and a separate duration slider (timer, until next
block, until resumed); no dial in the phone app (tado-official §3, tado-reception §5). History: per-room report with
room, outside and weather curves and heating shading; mostly paid, free history one day (tado-official §5). Users
praise the simple home screen, per-room schedules, geofencing and humidity on tiles; they complain about paywalls,
redesigns that move or coarsen controls, slow schedule editing, battery shown only as an alert, and weak dark-mode
status contrast (tado-reception §5). Visual language (palette, fonts, motion, illustration) is not described by any
public source (tado-official §9, tado-reception §6).

**RQ2 — what not to copy.** Generic: room tiles, large current temperature beside a smaller target, humidity on the
tile, bottom navigation, colour by state as a concept, time-block schedules, dark mode following the system.
Distinctive or protected: the tado name and degree-sign logo (trademark record), the orange trade dress (low
confidence), "Skills" naming, the exact green / yellow-orange / grey mapping by target temperature, Quick Actions as a
concept (low) (tado-reception §7).

**RQ3 — Ostoja today.** Nine UI units, flat `Navigator.push` navigation, no bottom bar or tabs (ostoja-ui §1-2).
`MaterialApp` sets no theme: the app renders Flutter's default Material 3 light scheme (seedless, primary
`0xFF6750A4`) and stays light in system dark mode; splash always white (ostoja-ui §7). Thermostat is a +/− stepper
with Confirm (ostoja-ui §5). No `Semantics`, almost no tooltips, no animation (ostoja-ui §7f, ostoja-tests §9). Tests
bind mostly to exact texts from `channel_texts.dart`, plus `Switch`, `ListTile`, `Image`, `Opacity`, `ChoiceChip`
types and five keys; no goldens (ostoja-tests §2, §6, §8). The four open review notes are confirmed (ostoja-ui §9,
ostoja-tests §7).

**RQ4 — Flutter means.** Pinned Flutter 3.47.9 is Material 3 by default with `Typography.material2021`;
`ColorScheme.fromSeed` (tonal spot, `contrastLevel`), `dynamic_color` (Apache-2.0, Android 12+), `NavigationBar`,
`SegmentedButton`, `CardThemeData` are available (flutter-m3 §2-3). Material is moving to the standalone
`material_ui` package (opt-in in 3.47, legacy import deprecated in 3.50) (flutter-m3 §1; verified in
99-verification V1). Dial options: unmaintained MIT packages, Syncfusion (commercial / community licence), or own
`CustomPainter` with explicit semantics (flutter-m3 §4). Accessibility: 4.5:1 text contrast, 3:1 non-text, 48 dp
targets, slider semantics actions, `disableAnimations` (flutter-m3 §5). Goldens: `alchemist` maintained,
`golden_toolkit` discontinued (flutter-m3 §7).

**RQ5 — feature fit.** Present: target and measured temperature, range, offline, battery level, locations as rooms,
temperature / humidity / meter history, pending feedback, icons. Sent by the cloud but not read: heating now,
cooling, mode, manual vs program, humidity on the thermostat, fault flags. Needs later milestones: mode, on/off and
schedule control (M3), schedule list (M4), live values (M5), notifications (M6). No Supla counterpart found:
away/home/geofencing, open-window detection, thermostat (420) history (feature-fit §5).
