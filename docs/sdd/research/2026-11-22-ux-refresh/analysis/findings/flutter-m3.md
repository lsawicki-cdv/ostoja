# Findings: flutter-m3 (RQ4, Flutter means)

Category: flutter-m3 (web). Access date for every URL: 2026-11-22. Evidence only, no design decisions.
Local context read: `.flutter-version` = 3.47.9; `apps/mobile/pubspec.yaml` has `fl_chart: ^1.3.1`, `sdk: ^3.13.7`,
`uses-material-design: true`. A grep of `apps/mobile/lib` for `useMaterial3|ThemeData|ColorScheme|darkTheme`
returned no hits in the shell run (the theme inventory belongs to the `ostoja-ui` gatherer; not re-verified here).
No `matchesGoldenFile` use was found in `apps/mobile` by grep (goldens: none present; confirm in `ostoja-tests`).

Confidence key: High = official docs/pub.dev page (WebFetch summaries are machine-summarised; exact wording not
guaranteed); Medium = single secondary source; Low = forum/blog.

## 1. Flutter 3.47 and the Material library split (high relevance for pinned version)

| # | Finding | Source | Conf. |
| --- | --- | --- | --- |
| 1.1 | Flutter 3.47 posted 2026-08-12. `material_ui` and `cupertino_ui` reached 1.0 as standalone packages; opt-in available in 3.47. | https://flutter.dev/blog/whats-new-in-flutter-3-47 | High |
| 1.2 | In-framework `package:flutter/material.dart` and `cupertino.dart` are formally deprecated in Flutter 3.50 (Fall stable, November); no removal date stated. Contributions to in-framework Material were frozen from 3.44; 1.0.0 packages match that frozen code ("should not change behavior"). | https://docs.flutter.dev/release/breaking-changes/material-ui-and-cupertino-ui | High |
| 1.3 | Migration: `dart fix --apply --code=migrate_design_widgets`, or `flutter pub add material_ui`; imports become `package:material_ui/material_ui.dart`; `GlobalMaterialLocalizations.delegates` now includes Cupertino and Widgets delegates. | same as 1.2 | High |
| 1.4 | `MaterialUiCompatibilityBridge` (in `MaterialApp.builder`) keeps third-party packages that import the legacy library working for context-based reads (`Theme.of`, `MaterialLocalizations.of`); it cannot fix type mismatches where a dependency's public API takes SDK `ColorScheme`/`TextTheme` etc. | same as 1.2 | High |
| 1.5 | `material_ui` on pub.dev: BSD-3-Clause, v1.11.1, published ~5 days before access, 160 pub points, 314 likes, publisher flutter.dev. | https://pub.dev/packages/material_ui | High |
| 1.6 | pub.dev analysis of `sleek_circular_slider` (run with Flutter 3.50.0) reports INFO notices that `package:flutter/material.dart` is deprecated: evidence that unmigrated packages produce lints under 3.50. | https://pub.dev/packages/sleek_circular_slider/score | High |
| 1.7 | 3.47 release notes list accessibility items: Android high-contrast and colour-inversion detection (`MediaQueryData.highContrast`, `invertColors`), `Text.rich` semantics order, `BlockSemantics` blocks keyboard focus; stricter `isSemantics`/`matchesSemantics` checks (semantics role, children mismatch) in testing. Widget Previews stable. No 3.47.x patch notes found (page read to char 100000 of 177677 only). | https://docs.flutter.dev/release/release-notes/release-notes-3.47.0 ; https://flutter.dev/blog/whats-new-in-flutter-3-47 | Medium |

Relevance to the repo: ADR-0008's `fl_chart ^1.3.1` and `flutter_secure_storage` are third-party; whether they import
the legacy Material library was not checked (open question). Not verified: whether the pinned 3.47.9 emits any
deprecation warning (deprecation is stated for 3.50).

## 2. Material 3 in Flutter

| # | Finding | Source | Conf. |
| --- | --- | --- | --- |
| 2.1 | Material 3 is the default since Flutter 3.16 (first landed 3.13.0-4.0.pre). Opt-out: `ThemeData(useMaterial3: false)`; the page says M2 and the `useMaterial3` flag "will eventually be deprecated and removed", no date. Changes: new component themes (`segmentedButtonTheme`, `snackBarTheme`), M3 easing/duration tokens (M2 curves renamed "legacy"), some widgets rewritten (move to `NavigationBar`). | https://docs.flutter.dev/release/breaking-changes/material-3-default | High |
| 2.2 | `ColorScheme.fromSeed`: default `dynamicSchemeVariant` = `tonalSpot` (pastel, muted even for saturated seeds); `fidelity` gives palettes closer to the seed. `contrastLevel` default 0.0, range -1.0..1.0 (0.5 medium, 1.0 high). Seed may not appear unchanged. Any explicitly passed role overrides the generated one. `background`, `onBackground`, `surfaceVariant` are deprecated in favour of newer surface roles. | https://api.flutter.dev/flutter/material/ColorScheme/ColorScheme.fromSeed.html | High |
| 2.3 | Dark theme: provide `theme` and `darkTheme` with `themeMode: ThemeMode.system`; a seed scheme is built per `brightness`. (The docs page was a landing page; the snippet is the fetch tool's general-knowledge example, not page text.) | https://docs.flutter.dev/ui/design/material | Low |
| 2.4 | `CardTheme`/`DialogTheme`/`TabBarTheme` became `CardThemeData` etc. in `ThemeData` (landed 3.31, stable 3.32): `ThemeData.cardTheme` is typed `CardThemeData?`. | https://docs.flutter.dev/release/breaking-changes/material-theme-system-updates | High |
| 2.5 | `NavigationBar` (M3 persistent bar for primary destinations): `destinations` (`NavigationDestination`), `selectedIndex`, `onDestinationSelected`, `labelBehavior`, `indicatorColor/Shape`, `height`, `animationDuration`. Does not scale with `visualDensity`; `textScaler` affects only long-press tooltips, not the labels; icon and label styles ignore `DefaultTextStyle`/`IconTheme` and come from parameters or `NavigationBarThemeData`. Destination count limits not on the page. | https://api.flutter.dev/flutter/material/NavigationBar-class.html | High |
| 2.6 | `SegmentedButton<T>`: `segments`, `selected` (a `Set<T>`), `multiSelectionEnabled` default false, `emptySelectionAllowed` default false, `showSelectedIcon` default true (checkmark). Page recommends it for "only 2-5 options"; for more use `FilterChip`/`ChoiceChip`; replaces `ToggleButtons`. Null `onSelectionChanged` disables the whole control. No accessibility notes on the page. | https://api.flutter.dev/flutter/material/SegmentedButton-class.html | High |
| 2.7 | `Slider`: `year2023` flag default true (2023 M3 look); false opts into 2024 look; flag is marked deprecated and "will default to false in the future". `semanticFormatterCallback` shapes the spoken value. Keyboard/increase-decrease actions not documented on the page. | https://api.flutter.dev/flutter/material/Slider-class.html | High |
| 2.8 | Typography: M3 (2021) `TextTheme` has 15 styles (display/headline/title/body/label x L/M/S); the 2018 spec (13 styles) is the default in `Typography` per the page, `Typography.material2018` / `material2014` selectable; `TextTheme.apply(fontFamily:...)` / `copyWith` customise. M3 spec names Roboto as default typeface (page text did not give size tables). The class page does not say which platform uses which font. Contradiction to check: 2.1 says M3 is default, 2.8 says 2018 typography is the default; resolve with the pinned SDK source. | https://api.flutter.dev/flutter/material/TextTheme-class.html ; https://m3.material.io/styles/typography/type-scale-tokens | Medium |
| 2.9 | M3 colour roles page (`m3.material.io/styles/color/roles`) returned only headings via fetch; no role details gathered. | https://m3.material.io/styles/color/roles | n/a (gap) |

## 3. Dynamic colour (Android 12+)

| # | Finding | Source | Conf. |
| --- | --- | --- | --- |
| 3.1 | Android derives a source colour from the wallpaper, then five key colours (primary, secondary, tertiary, neutral, neutral variant), 13-tone palettes, and light/dark schemes. Dynamic Color added in Android 12; variants Tonal Spot (12), Neutral, Vibrant, Expressive (13). Custom/brand colours can be kept and harmonised (`HarmonizedColors`). | https://developer.android.com/develop/ui/views/theming/dynamic-colors | High |
| 3.2 | Flutter package `dynamic_color` 2.1.0: Apache-2.0, published ~3 months before access, publisher material.io (verified), 150 pub points, 639 likes, ~274k total downloads; Android, Linux, macOS, Windows. `DynamicColorBuilder` supplies nullable light/dark `ColorScheme?`; README lists "Android S+"; offers `color.harmonizeWith(primary)` and `colorScheme.harmonized()`. Fallback behaviour for unsupported devices is not documented (null schemes implied). Repo shows 9 open issues. | https://pub.dev/packages/dynamic_color ; https://github.com/material-foundation/flutter-packages/tree/main/packages/dynamic_color | High |

## 4. Dial / gauge options (licence versus Apache-2.0)

The repository's own licence is not restated here; comparison column "vs Apache-2.0" reflects whether a package licence
is a permissive licence (MIT, BSD-3) or restricted. No package page mentions accessibility/semantics unless stated.

| Option | Licence | Version / last publish | Pub points / likes / popularity | Interaction | Accessibility | Maintenance and notes | Source |
| --- | --- | --- | --- | --- | --- | --- | --- |
| `sleek_circular_slider` | MIT | 2.1.0, ~18 months before access | 140/160, 1.38k likes, 40.9k downloads; unverified uploader; 5 of 89 API elements documented | Pan drag; `onChange`, `onChangeStart`, `onChangeEnd`; min/max (defaults 0/100) | Not mentioned (README, pub page) | Repo: 80 commits, 38 open issues, not archived, MIT; pub analysis flags deprecated `material.dart` import; depends on `material_color_utilities` | https://pub.dev/packages/sleek_circular_slider ; https://pub.dev/packages/sleek_circular_slider/score ; https://github.com/matthewfx/sleek-circular-slider |
| `syncfusion_flutter_gauges` | Commercial; "Syncfusion Commercial License or Free Community License" (pub shows "unknown") | 35.2.12, ~3 days before access | 150 pts, ~1.1k likes, 91.5k downloads | Radial gauge pointers draggable at run time; linear marker pointers drag/swipe | Not mentioned | Community licence terms: under USD 1M annual revenue, max 5 developers, max 10 employees, ineligible if more than USD 3M outside funding; government/taxpayer-funded bodies excluded; Flutter offered as an add-on to the UI Component Suite; eligibility validated by ticket. A search snippet also notes a registration/key. | https://pub.dev/packages/syncfusion_flutter_gauges ; https://www.syncfusion.com/products/communitylicense |
| `circular_seek_bar` | MIT | 1.1.1, ~3 years before access | 150 pts, 70 likes, 5.81k downloads; unverified uploader | `interactive` (default true) described as tap-down to change progress; drag not stated | Not mentioned | Repo: 81 commits, 4 open issues, 2 PRs, MIT; WASM-ready | https://pub.dev/packages/circular_seek_bar ; https://github.com/seosh817/Flutter_CircularSeekBar |
| `flutter_circular_slider` | MIT | 2.5.0, ~7 years before access | 40 pts, 80 likes, 104 downloads | n/a | n/a | Page labels it "Dart 3 incompatible" with incomplete analysis; not marked discontinued | https://pub.dev/packages/flutter_circular_slider |
| `fl_chart` (already in app, ADR-0008) | MIT | 1.3.1, ~12 days before access | 150 pts, 7.21k likes, publisher flchart.dev | Chart types: Line, Bar, Pie, Scatter, Radar, Candlestick; no radial gauge type listed | Not mentioned on pub page | Page does not say whether `PieChart` can serve as a gauge | https://pub.dev/packages/fl_chart |
| `CustomPainter` + gesture (own code) | Own code | n/a | n/a | Any (pan, tap, keyboard via `Focus`/`Shortcuts`) | Needs explicit `Semantics` (see 5.4) | `CustomPaint`: painter then child then foregroundPainter; paint within `size`, no `setState` in paint; `isComplex`/`willChange` raster-cache hints; `semanticsBuilder` not covered by the fetched class page | https://api.flutter.dev/flutter/widgets/CustomPaint-class.html |
| `flex_seek_bar` | n/a | 0.0.3 | ~38 downloads | linear/range/circular with controller (search snippet only) | n/a | Very low adoption; version mismatch on page (per search snippet) | search result only; not fetched |

Not found: any package whose page documents screen-reader support for a circular slider. Queries tried: package
pages and repo READMEs above, `flutter circular seek bar thermostat dial package pub.dev`. A dedicated search for a
thermostat-style dial (target and measured marker) found no matching package.

## 5. Accessibility

| # | Finding | Source | Conf. |
| --- | --- | --- | --- |
| 5.1 | Flutter's release checklist: contrast at least 4.5:1 between controls/text and background (disabled excepted); tappable targets at least 48x48; UI must stay usable at very large text scale; screen reader must describe all controls; test with TalkBack. | https://docs.flutter.dev/ui/accessibility | High |
| 5.2 | Android design guidance: sp font sizes, body no smaller than 12 sp, text contrast 4.5:1, 3:1 between surfaces/non-text elements, targets at least 48 dp "even if this extends past the UI element visual", do not rely on gestures only (provide accessibility actions), use cues other than colour alone. | https://developer.android.com/design/ui/mobile/guides/foundations/accessibility ; https://developer.android.com/guide/topics/ui/accessibility/principles | High |
| 5.3 | WCAG 2.2 SC 1.4.3: 4.5:1 normal text, 3:1 large text (18 pt, or 14 pt bold); ratios not rounded. Non-text 1.4.11 and target size 2.5.8 were not confirmed from the fetched page. | https://www.w3.org/WAI/WCAG22/Understanding/contrast-minimum.html | High (1.4.3) / gap (others) |
| 5.4 | `Semantics` supports slider-style custom controls via `value`, `increasedValue`, `decreasedValue`, `onIncrease`, `onDecrease`, slider flag, `liveRegion`; `MergeSemantics`/`ExcludeSemantics`/`excludeSemantics` control grouping. (Slider property list came from the page footer summary.) | https://api.flutter.dev/flutter/widgets/Semantics-class.html | Medium |
| 5.5 | `flutter_test` guideline matchers: `androidTapTargetGuideline` (48), `iOSTapTargetGuideline` (44), `labeledTapTargetGuideline`, `textContrastGuideline`, used as `meetsGuideline(...)` after `tester.ensureSemantics()`. Names were supplied by the fetch tool from general knowledge (page itself only has the checklist); confirm in the API reference. | https://docs.flutter.dev/ui/accessibility | Low-Medium |
| 5.6 | `MediaQueryData.textScaler` reflects the OS preference when built from the view (nonlinear scaling and testing guidance were listed as topics but their text was not retrieved). | https://api.flutter.dev/flutter/widgets/MediaQueryData/textScaler.html | Medium |
| 5.7 | `MediaQueryData.disableAnimations`: true when the platform asks to disable/reduce animations (Android "Remove animations"); framework `AnimationController` reads the engine value directly; custom explicit animations should check it. | https://api.flutter.dev/flutter/widgets/MediaQueryData/disableAnimations.html | High |

## 6. Animation

| # | Finding | Source | Conf. |
| --- | --- | --- | --- |
| 6.1 | Docs decision order: pre-packaged implicit widgets, then `TweenAnimationBuilder` for custom implicit, then `AnimationController` + `AnimatedBuilder`/`AnimatedWidget` for explicit control; `Hero` for shared-element route transitions. | https://docs.flutter.dev/ui/animations | High |
| 6.2 | Performance tips on the page: pass `vsync` (ticker mixin), limit rebuild scope via `AnimatedBuilder`, use `RepaintBoundary` for complex subtrees, pass static children through `child:`. | same | High |
| 6.3 | M3 easing/duration tokens replace M2 curves (M2 curves renamed "legacy"). M3 motion page itself was not fetched. | https://docs.flutter.dev/release/breaking-changes/material-3-default | Medium |

## 7. Golden / widget test impact

| # | Finding | Source | Conf. |
| --- | --- | --- | --- |
| 7.1 | `matchesGoldenFile`: finder must match exactly one widget; image taken from nearest `RepaintBoundary`; update with `flutter test --update-goldens`. Tests use the Ahem font by default (glyphs as squares); custom fonts render differently across platforms and Flutter versions, so goldens may need regeneration; fonts can be loaded via `FontLoader`/`flutter_test_config.dart`. | https://api.flutter.dev/flutter/flutter_test/matchesGoldenFile.html | High |
| 7.2 | `alchemist` 0.15.0: MIT, ~4 days before access, 160 pts, 227 likes, ~384k downloads, publisher betterment.dev (Very Good Ventures and Betterment). Platform goldens (readable text, OS-dependent) versus CI goldens (Ahem squares, platform-stable). | https://pub.dev/packages/alchemist | High |
| 7.3 | `golden_toolkit` is marked discontinued (0.15.0, ~3 years old, BSD-3-Clause), no replacement named on the page. | https://pub.dev/packages/golden_toolkit | High |
| 7.4 | 3.47 testing changes: stricter `matchesSemantics`/`isSemantics` (role and children checks). Existing semantics assertions could fail after a SDK bump; not tied to this repo's tests here. | https://docs.flutter.dev/release/release-notes/release-notes-3.47.0 | Medium |
| 7.5 | Repo facts for test coupling: CLAUDE.md states widget tests use in-memory fakes and socket tests use `test()`; no `matchesGoldenFile` hit in `apps/mobile`; theme or text-scale changes affect widget finders only through text/keys/types (see `ostoja-tests`). | local grep; `/home/lsawicki/Projects/CDV/ostoja/CLAUDE.md` | Medium |

## Contradictions and open questions

- Default typography: 2.1 (M3 default since 3.16) versus 2.8 (TextTheme page: 2018 spec is default). Needs check of the pinned SDK source for `Typography` default.
- Fallback of `dynamic_color` on non-Android-12 devices is undocumented in README; nullable schemes suggest `null`.
- Syncfusion: pub.dev shows licence "unknown"; terms come from syncfusion.com plus search snippets (employee limit and government exclusion seen in marketing pages, not the licence text). Confirm against the actual licence agreement.
- Whether `fl_chart`, `flutter_secure_storage` and any chosen dial package import the legacy Material library (affects the 3.50 deprecation and the compatibility bridge).
- `year2023` Slider flag default flips to false "in the future": version not stated.

## Gaps (no evidence found)

- M3 colour roles, surface-container roles, card and navigation-bar spec pages, M3 motion and accessibility pages: fetched pages returned headings only.
- Text-scale testing details and Android 14 nonlinear scaling: topics listed, text not retrieved.
- Release notes 3.47.0 beyond char 100000 (Breaking changes section not read); no 3.47.9 patch notes.
- Flutter 3.47.9 `api.flutter.dev` pages show footer "Flutter 0.0.0", so API statements are from the live docs, not a version-pinned build.
- Last-commit dates for GitHub repos (page text omitted dates).
- WCAG 1.4.11 and 2.5.8 text; Material 3 Expressive in Flutter (not searched).

## Rejected Information

| # | Information | Source | Rejection Reason | Re-include If |
| --- | --- | --- | --- | --- |
| 1 | Windowing API renames, macOS/iOS minimums, Impeller defaults on Windows/Linux in 3.47 | 3.47 release notes | Desktop/iOS, not an Android app concern | Scope adds other platforms |
| 2 | Widget Previews and `PreviewThemeData` stable in 3.47 | https://flutter.dev/blog/whats-new-in-flutter-3-47 | Tooling, not a means for the UI itself | Design considers theme-matrix previews |
| 3 | Android adaptive icon / widget dynamic colour | https://developer.android.com/develop/ui/views/theming/dynamic-colors | Launcher/widgets outside the Flutter UI scope | Scope adds launcher icon or home-screen widgets |
| 4 | Syncfusion third-party forum posts on eligibility edge cases | search results | Low-confidence forum content; official page used instead | Syncfusion package is shortlisted |
