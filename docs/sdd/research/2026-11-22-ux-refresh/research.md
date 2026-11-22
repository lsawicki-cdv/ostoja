# Research — ux-refresh

Status: draft
Feature: ux-refresh · Tier: L1 (`docs/sdd/psp.md`) · Type: mixed · Date: 2026-11-22
Reads: `planning/research-brief.md`, `planning/research-plan.md`, `planning/sources.md`, `analysis/findings/*`

## Question

The engineer wants to "improve the UX of the app, take as a reference
https://play.google.com/store/apps/details?id=com.tado&hl=en, but I don't want a copy paste, just something similar".
How does the tado app present a smart-home heating app, which of its patterns are generic and transferable versus
tado's own, what do Ostoja's screens, theme and tests look like today, which Flutter / Material 3 means fit, and which
tado-like features does Supla data already support?

## Scope

- In: the Ostoja repository (`apps/mobile`, `packages/supla_fake_cloud`, `docs/`), the local Flutter 3.47.9 SDK and pub
  cache, the local supla-cloud checkout (`099f50f`), public pages about the tado app (tado.com, support pages, press,
  store and review sites, forums, a trademark record), Material 3 and Flutter documentation, pub.dev; accessed
  2026-11-22.
- Out: design decisions, code, the tado API, the tado APK, downloading or committing tado images or text.
- No live cloud requests; no token, host, caption or id recorded.

## Sources consulted

6 categories, 6 findings files (`analysis/findings/00-summary.md`): 3 local (Ostoja UI, Ostoja tests, feature fit)
and 3 web (tado official, tado reception, Flutter / Material 3). Cross-checks in `99-verification.md` (three checks
against the local SDK); excluded material in `98-rejected.md`.

## Key findings

| # | Finding | Confidence | Evidence |
| --- | --- | --- | --- |
| K1 | **tado home screen**: Quick Actions (Home/Away, all off, boost, resume schedule), then one tile per room, then feature tiles ("Skills"); bottom bar Home / Settings / More; tiles can be reordered and hidden. | Medium (one underlying help page, seen by two gatherers) | `tado-official.md` §1; `tado-reception.md` §3 |
| K2 | **tado room tile**: large measured temperature, small target, optional humidity with a droplet, tile colour by setting (green energy-saving, yellow to orange warmer, grey off), manual-override and open-window symbols. | Medium (two sources) | `tado-official.md` §2; `tado-reception.md` §3, §7 |
| K3 | **tado room control is a large slider, not a dial**, with 0.5 °C steps and a separate duration control (timer up to 12 h, until next block, until resumed). Users found the slider too big, far from its value and imprecise. A dial exists only on tado's newer hardware. | Medium-High (both web categories) | `tado-official.md` §3; `tado-reception.md` §5, §7; `99-verification.md` A1 |
| K4 | **tado history**: per-room report with room, outside and weather curves, a setting line and heating shading; mostly paid, free history one day. | Medium | `tado-official.md` §5 |
| K5 | **Reception**: praised for the simple single home screen, per-room schedules, geofencing, humidity on tiles, customisable home screen; criticised for paywalls, redesigns that move or coarsen controls, slow schedule editing, battery shown only as a low alert, weak status contrast in dark mode, unclear colour meaning. | Medium-Low (forums as snippets; no Android reviews) | `tado-reception.md` §5, §8 |
| K6 | **tado visual language** (palette, fonts, icons, motion, illustration) is not described by any public source found; the orange trade dress comes from an unofficial guide only. | High (absence), Low (orange) | `tado-official.md` §9; `tado-reception.md` §6 |
| K7 | **Generic vs tado-own**: generic — room tiles, large current temperature beside a smaller target, humidity on the tile, bottom navigation, colour by state as a concept, time-block schedules, dark mode following the system. tado-own or protected — the name and degree-sign logo (trademark record), "Skills" naming, the exact green / yellow-orange / grey mapping by target, the orange trade dress (low confidence), Quick Actions as a concept (low). | Medium | `tado-reception.md` §7 |
| K8 | **Ostoja structure**: nine UI units; flat `Navigator.push` navigation (list → thermostat; list → meter → history; climate tile → history); no bottom bar, tabs or drawer; only app-bar action is sign-out. | High | `ostoja-ui.md` §1-2 |
| K9 | **Ostoja theme**: `MaterialApp` sets no `theme`, `darkTheme` or `themeMode`; the app renders Flutter's default seedless Material 3 light scheme (primary `0xFF6750A4`) and `Typography.material2021`, stays light in system dark mode; splash always white; no custom fonts; two hard-coded font sizes (18, 10). | High | `ostoja-ui.md` §7; `99-verification.md` V3 |
| K10 | **Ostoja controls**: tiles are `ListTile`s per state kind (switch, shutter buttons, chevron for thermostat, tap to meter or history); offline dims via `Opacity`; thermostat is a +/− stepper (0.5 °C, default 5-30 °C) with Confirm; history uses `ChoiceChip` ranges and a `SegmentedButton`. No dial, no animation, no `Semantics`, one tooltip. | High | `ostoja-ui.md` §3, §5, §6, §7f |
| K11 | **Ostoja test coupling**: widget and Patrol tests find mostly exact strings from `channel_texts.dart` and screen files, plus `Switch`, `ListTile`, `Image` (user icon), `Opacity`, `ChoiceChip`, `AppBar` types, keys `target-up/down/confirm` and `error-banner`, and vertical order in the list. No goldens, no theme, text-scale or semantics tests. Rewording texts or replacing tile widgets breaks many widget tests and several Patrol checks. | High (inventory), Medium (impact) | `ostoja-tests.md` §2, §6, §8, §9 |
| K12 | **Open review notes** confirmed: history chart x axis has no `minX`/`maxX`, so it spans only the data; `_channel()` and the post-frame `onTopRoute` block are copied in thermostat, meter and history screens; "Total" text is duplicated only inside history (summary vs tooltip), not across screens. | High | `ostoja-ui.md` §9; `ostoja-tests.md` §7; `99-verification.md` X1 |
| K13 | **Material 3 means in Flutter 3.47.9**: M3 default; `ColorScheme.fromSeed` (tonal spot, `contrastLevel`), `NavigationBar` (labels ignore `textScaler`), `SegmentedButton` (2-5 options), `CardThemeData`; `dynamic_color` 2.1.0 (Apache-2.0, Android 12+, fallback undocumented). | High | `flutter-m3.md` §2-3 |
| K14 | **Material library split**: Material is moving to the standalone `material_ui` package (opt-in in 3.47, legacy import deprecated in 3.50). The pinned SDK ships the migration fix but does not yet deprecate `material.dart`; `fl_chart` 1.3.1 still imports the legacy library, `flutter_secure_storage` does not. | High | `flutter-m3.md` §1; `99-verification.md` V1, V2 |
| K15 | **Dial options**: MIT packages are old or barely maintained (`sleek_circular_slider` ~18 months, `circular_seek_bar` ~3 years, `flutter_circular_slider` Dart-3 incompatible) and none documents screen-reader support; `syncfusion_flutter_gauges` needs a commercial or community licence (revenue, team-size and registration limits); a `CustomPainter` dial needs explicit `Semantics` and gesture accessibility actions; `fl_chart` has no radial gauge. | High (metadata), Medium (features) | `flutter-m3.md` §4 |
| K16 | **Accessibility and tests**: 4.5:1 text and 3:1 non-text contrast, 48 dp touch targets, ≥ 12 sp text, slider semantics (`value`, `increasedValue`, `onIncrease`), `MediaQueryData.disableAnimations`; 3.47 adds stricter `matchesSemantics`. Goldens: `alchemist` 0.15.0 (MIT) maintained, `golden_toolkit` discontinued; default goldens render the Ahem font. | High (docs), Low-Medium (test guideline names) | `flutter-m3.md` §5-7 |
| K17 | **Supla data present in the app**: thermostat target, measured temperature, range, online state, battery level; locations (rooms); temperature, humidity and meter history; pending feedback; icons. | High | `feature-fit.md` §5 rows 1-3, 11-12, 16-18, 20, 23-24 |
| K18 | **Sent by the cloud, not read by the app**: thermostat `heating`, `cooling`, `mode`, `manual`, `temperatureCool`, `humidityMain`, fault flags; all 20 thermostats also advertise `TURN_ON`, `TURN_OFF`, program/manual mode actions the app does not offer. In the fixtures `heating` is false and `humidityMain` null in all samples; fault flags are not kept by the sanitiser. | High (code) | `feature-fit.md` §2-3, §5 rows 4-10, 13 |
| K19 | **Later milestones or no counterpart**: mode, on/off and schedule control M3; schedule list M4; live values M5; notifications M6. No Supla counterpart found for away/home/geofencing, open-window detection or HVAC thermostat (420) history. | High (roadmap), Medium (absence by grep) | `feature-fit.md` §4-5; `docs/roadmap.md` |

## Contradictions

- **Total formatting** (`99-verification.md` X1): the brief and the sensor-history review note say "Total" formatting is
  duplicated across screens; in code it is duplicated only within history (summary and tooltip). The meter's
  "Total cost" is a different text.
- **CLAUDE.md is stale** (A7): it says `ErrorBanner` is shared by the list and thermostat screens; four screens use it.
- **tado reception** (X2, X4): simple vs dated; colour tiles helpful vs unclear and low-contrast in dark mode.
- **tado's latest redesign** (X3): press describes a more polished look in 2026-10; store notes and official pages do
  not confirm its scope; the official release page gives no year.
- **Thermostat logging** (X5): research K9 of 2026-11-17 vs the sensor-history design; resolved by code (400/410
  loggable, 420 not).

## Open questions for the design

1. Which generic patterns to adopt (room-style cards, large current temperature, bottom navigation, state colours,
   dark mode) and which to leave out; how to keep a recognisably own look given K6-K7.
2. Thermostat control: keep the stepper, a slider, or a dial (K3, K15) — with its accessibility and test cost (K11,
   K16) and the users' complaints about tado's slider (K5).
3. Whether the refresh should show data the cloud already sends but the app ignores (K18: heating now, mode,
   humidity on thermostats, fault flags) — a data and adapter change, not only UI — or stay strictly within data the
   app reads today.
4. Grouping: keep the location list, or group a thermostat with its room's sensors into one card (K17 row 17;
   fixtures have locations with several thermostats and thermometers).
5. Theme: own seed colour or dynamic colour (K13), dark theme, contrast level; and whether to migrate to
   `material_ui` now or later (K14).
6. Tests: how far to keep texts stable versus rewriting finders; whether to add goldens (`alchemist`) and
   accessibility checks (K11, K16).
7. Which open review notes to fix as part of the refresh (K12).
