# Research plan: ux-refresh

Status: draft. Research type: **mixed** (internal: Ostoja app, tests, fixtures, docs; external: public tado pages,
Material 3 / Flutter docs, pub.dev). Tier L1 (`docs/sdd/psp.md`). Branch `ux-refresh` (from `sensor-history`).

## Research overview

Gather evidence for an app-wide UX refresh of the Ostoja Android app that takes the tado app (Google Play `com.tado`)
as a reference for feel and patterns, not as something to copy. Five research questions (RQ1-RQ5) are in
`research-brief.md`:

- RQ1 tado UX as publicly described (structure, room card, thermostat control, history, notifications, visual language)
- RQ2 what not to copy (tado brand and IP versus generic smart-home / Material patterns)
- RQ3 Ostoja today (screens, widgets, theme, test coupling, open notes)
- RQ4 Flutter means (Material 3 in the pinned Flutter, dial/gauge options, animation, accessibility, test impact)
- RQ5 feature fit with Supla data (what the app already has, what needs M3/M6 or is impossible)

Findings are evidence only. No pattern is adopted, rejected or designed here (design phase).

## Scope

### In Scope
- `apps/mobile` (`lib/entry/flutter/**`, `lib/entry/config/app.dart`, `lib/domain/**`, `test/widget`, `test/integration`,
  `patrol_test/`), `packages/supla_fake_cloud` fixtures (what data exists), `docs/` (roadmap, ADRs 0005, 0007, 0008,
  0009, designs and reviews of `sensors-meters-icons` and `sensor-history`).
- Public web pages about the tado app: Play Store listing, tado.com product and help/support pages, public reviews,
  articles, design write-ups.
- Flutter and Material 3 documentation for the pinned Flutter 3.47.9 (`.flutter-version`), pub.dev pages and
  repositories of dial/gauge packages.
- Prior research `docs/sdd/research/2026-11-17-sensors-and-history/` (reuse; do not re-gather).

### Out of Scope
- Design decisions (which patterns to adopt), any code.
- The tado API, reverse engineering or installing the tado APK.
- Downloading, copying or committing tado screenshots, icons, logos, fonts or text.
- Live requests to any Supla cloud.

### Source Restrictions
- Every finding cites a URL with access date (2026-11-22 or later) or `file:line`. Training-data memory is not a finding.
- tado: public pages only. Describe patterns in our own words; short quotes of reviews only if attributed and under
  15 words, preferably paraphrase. Record store ratings/dates, label reviews and forums as lower confidence.
- No token, cloud host, channel captions or ids (use function ids and fixture positions). Fixture facts come only from
  the sanitised fixtures.
- Skip `build/`, `.dart_tool/`, `vendor/`, generated `patrol_test/test_bundle.dart`.
- Libraries: pub.dev plus the repository (two sources); blogs lower confidence.

## Success Criteria

### Concrete Deliverables
- [ ] RQ1: description of tado's structure/navigation, room card, thermostat control, schedules/presets/away, history,
      notifications and visual language, each with source and confidence; list of user praise and complaints.
- [ ] RQ2: table "generic pattern versus tado-distinctive element" with evidence; list of tado IP items to avoid.
- [ ] RQ3: inventory of every Ostoja screen/widget with `file:line`, the current theme (M2/M3, colours, dark mode),
      text and key coupling of widget/Patrol tests, list of tests a layout or text change would touch, status of the
      open notes (history x axis, duplicated `_channel()`, post-frame `onTopRoute`, "Total" formatting).
- [ ] RQ4: Material 3 means in Flutter 3.47.9 (seed colour, dynamic colour, dark theme, `NavigationBar`, cards,
      `SegmentedButton`, typography); comparison of at least three dial/gauge options (packages and `CustomPainter`)
      with licence versus Apache-2.0, last release, pub points, maintenance, accessibility; animation and
      accessibility guidance (contrast, text scale, semantics, 48 dp targets); golden/widget test impact.
- [ ] RQ5: table tado-like feature -> Supla data present in the app (domain field, fixture function id) / needs M3 /
      M6 / not available.
- [ ] Contradictions between sources and open questions for the design.

### Information Quality Requirements
- Public tado claims: at least two independent sources (Play Store or tado.com plus a review or article) per pattern,
  else marked single-source/low confidence.
- Code claims confirmed at `file:line`; library claims from pub.dev plus repository.
- Gaps stated as "no evidence found" with the queries tried.

## Actors

Actor-agnostic for the research. Users of the app: the engineer and household members controlling heating, shutters
and switches and reading sensors. The tado reference is about the household user; no per-actor sections.

## Information Layers

### Big Picture
- RQ1/RQ2: what makes tado feel simple and premium; its structure; generic versus branded elements; praise and
  complaints. RQ5: which tado features fit the roadmap milestones (`docs/roadmap.md`).

### Modeling
- RQ3/RQ5: the app's screen and state-kind model (`ChannelState` per function, ADR-0007) versus tado's room/zone model;
  which Supla fields feed which UI element (target, measured, humidity, battery, offline, pending).

### Implementation
- RQ3: widgets, theme, test finders, duplication notes. RQ4: Flutter 3.47.9 APIs, dial/gauge packages, accessibility,
  golden-test impact.

## Methodology

Primary: parallel evidence gathering, two local gatherers (code/tests and docs/data) and four web gatherers (tado
public, tado reception, Flutter/M3, dial and accessibility). Fallback: if a tado page is blocked or JS-only, use the
Play Store text, search snippets and Wayback copies of public pages; mark confidence low. Analysis: pattern
description in own words, then generic-versus-distinctive classification, then Ostoja coverage mapping.

## Gathering Strategy

### Instances: 6

| # | Category ID | Local/Web | Focus Area | Layers | Output (under `analysis/findings/`) |
| --- | --- | --- | --- | --- | --- |
| 1 | ostoja-ui | local | Screens, widgets, theme, texts, icons, open notes (RQ3) | Modeling, Implementation | `ostoja-ui.md` |
| 2 | ostoja-tests | local | Widget/integration/Patrol/unit tests coupled to layout and text; fake-cloud fixtures (RQ3, RQ4 test impact) | Implementation | `ostoja-tests.md` |
| 3 | tado-official | web | tado's own public description of the app (RQ1) | Big Picture | `tado-official.md` |
| 4 | tado-reception | web | Reviews, articles, UX write-ups; generic vs distinctive (RQ1, RQ2) | Big Picture | `tado-reception.md` |
| 5 | flutter-m3 | web | Material 3, theme, navigation, dial/gauge packages, animation, accessibility (RQ4) | Implementation | `flutter-m3.md` |
| 6 | feature-fit | local | Supla data in the app versus tado-like features; roadmap, ADRs, prior research (RQ5) | Big Picture, Modeling | `feature-fit.md` |

### Per-gatherer scope

1. **ostoja-ui (local)**. Sources: `apps/mobile/lib/entry/flutter/**`, `lib/entry/config/app.dart`, `lib/main.dart`,
   `pubspec.yaml`, `android/app/src/main/res/` (launcher, themes, colours). Questions: list every screen and widget
   with purpose and `file:line`; current `ThemeData` (`useMaterial3`, seed/colours, dark theme, text styles); how each
   `ChannelState` kind renders in `ChannelTile`; thermostat control widgets; `ChannelIcon` and user icons; navigation
   structure (routes, app bar, no bottom nav?); `ErrorBanner`, pending state; `channel_texts.dart` strings; open
   notes: history chart x axis spans only the data, `_channel()`, post-frame `onTopRoute` and "Total" formatting
   duplicated across history, meter, thermostat screens (cite each copy).
2. **ostoja-tests (local)**. Sources: `apps/mobile/test/widget/*`, `test/integration/*`, `test/unit/entry/**`,
   `patrol_test/app_test.dart`, `test/unit/architecture_test.dart`, `packages/supla_fake_cloud/**`. Questions: for each
   test, which finders (`find.text`, keys, types, icons, semantics) and strings it uses; which break on layout, text,
   icon or navigation changes; goldens present or not; Patrol selectors; what the architecture test forbids for new
   widgets/theme files; how tests find channels (by function); fixture functions available for a redesign.
3. **tado-official (web)**. Sources: Play Store `https://play.google.com/store/apps/details?id=com.tado&hl=en` (text,
   rating, what's-new, data-safety), tado.com app/product pages (Smart Thermostat, Smart Radiator Thermostat, app
   features, Auto-Assist, Geofencing, Open Window Detection, Energy IQ), tado help/support pages (rooms and zones,
   schedules, manual control and "until next change", away/home, history/Energy IQ reports, notifications), blog
   or release-note posts about app redesigns. Questions: RQ1 items, using only text of public pages; navigation
   tabs, room cards, thermostat control, modes, history, notifications, visual language where described; record URL,
   access date, and what is not stated.
4. **tado-reception (web)**. Sources: Play Store review text and rating summary, Reddit/forums, Trustpilot,
   tech-press reviews (e.g. The Verge, TechRadar, Stuff, Wired), design write-ups/case studies/UX critiques of the tado
   app, Home Assistant or competing-app comparisons. Questions: what users praise and complain about in the app UX
   (dial, rooms, schedule editing, history, dark mode, subscription gating); descriptions of the visual language;
   RQ2: which elements are generic (room cards, large temperature readout, circular dial, bottom navigation, colour
   coded heat state) versus distinctive (orange/warm-cool colour use, logo, illustrations, icon set, fonts,
   specific layouts), citing a source for each classification; tado trademark/brand guideline pages if public.
5. **flutter-m3 (web)**. Sources: `docs.flutter.dev` (Material 3 migration, theming, accessibility, adaptive,
   animations, testing/golden), `api.flutter.dev` for Flutter 3.47.9 (`ColorScheme.fromSeed`, `NavigationBar`,
   `SegmentedButton`, `Card`, `Semantics`, `MediaQuery.textScaler`), `m3.material.io` (color roles, typography, cards,
   navigation bar, accessibility, motion), Android dynamic colour docs, pub.dev `dynamic_color`, dial/gauge packages
   (e.g. `sleek_circular_slider`, `syncfusion_flutter_gauges`, `flutter_circular_slider` variants, `fl_chart` radial
   options already in ADR-0008) with their repositories, and a `CustomPainter` slider/`GestureDetector` approach.
   Questions: RQ4 items; per package: licence (vs Apache-2.0 and Syncfusion community licence limits), last release,
   pub points/popularity, null-safety, accessibility (semantics, keyboard/TalkBack), test friendliness; WCAG 2.2
   contrast and Android 48 dp target guidance; changes to the pinned Flutter relevant to theming.
6. **feature-fit (local)**. Sources: `docs/roadmap.md`, `docs/adr/*`, `docs/sdd/design/*`, `docs/sdd/review/*`,
   `docs/sdd/research/2026-11-17-sensors-and-history/research.md`, `apps/mobile/lib/domain/**`, fixtures in
   `packages/supla_fake_cloud`, CLAUDE.md "Supla Cloud facts". Questions: RQ5 table: target temperature, measured
   temperature, humidity, heating on/off state, battery level, offline, history (temperature/humidity/meters), pending
   state, icons, locations versus tado rooms/zones; which Supla fields exist per function; what needs M3 (modes,
   heat/cool, weekly schedule), M5 (live), M6 (notifications), or has no Supla counterpart (geofencing/away, open
   window detection, weather); constraints from ADRs (0005, 0007, 0008, 0009) on new UI code.

Rationale: two local gatherers split code from tests because test coupling is a success criterion and large; one local
gatherer covers data/roadmap fit; tado is split into official versus reception so that source type and bias stay
separate; Flutter/Material is a single web category because dial packages and accessibility share pub.dev/docs.

## Analysis framework

- Pattern description (own words) -> classification generic / distinctive / unknown with cited evidence.
- Coverage mapping: tado-like pattern -> Ostoja screen and Supla data present / absent.
- Impact mapping: widget -> tests touched.
- Contradictions table across sources; confidence per finding (high: official + code; medium: two public sources;
  low: single review/forum).

## Expected Outputs

- `analysis/findings/*.md` per gatherer, then `research.md` synthesis with: RQ1-RQ5 answers, generic-versus-distinctive
  table, widgets/tests-touched list, feature-fit table, contradictions, open questions for the design.
- No design or code.
