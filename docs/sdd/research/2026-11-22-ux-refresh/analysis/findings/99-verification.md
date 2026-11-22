# Cross-verification — ux-refresh

Checks made by the orchestrator on 2026-11-22 across findings files and against local sources.

## Verified by the orchestrator against local sources

- **V1 Material library split (flutter-m3 §1).** The pinned SDK (Flutter 3.47.9, `bin/cache/flutter.version.json`,
  revision `c197ca5199e9`) ships a data-driven fix "Migrate from flutter/material.dart to
  material_ui/material_ui.dart" dated 2026-07-08 (`packages/flutter/lib/fix_data/fix_material/fix_material.yaml:30-35`).
  `packages/flutter/lib/material.dart` carries no `@Deprecated` in 3.47.9, and no `material_ui` package is bundled in
  the SDK's `packages/` (it is on pub.dev). Result: the split and migration path are confirmed; the deprecation is not
  yet active in the pinned version, consistent with "deprecated in 3.50". Confidence High.
- **V2 `fl_chart` and the legacy import (flutter-m3 open question).** `fl_chart` 1.3.1 imports
  `package:flutter/material.dart` (`~/.pub-cache/hosted/pub.dev/fl_chart-1.3.1/lib/src/utils/utils.dart`, `lerp.dart`).
  `flutter_secure_storage` does not import it (grep). Confidence High.
- **V3 Default typography (flutter-m3 contradiction 2.1 vs 2.8).** `theme_data.dart:505-506`: with `useMaterial3` (default
  true, ostoja-ui §7b) the default is `Typography.material2021`. The "2018 spec" statement applies to Material 2 only.
  Resolved. Confidence High.

## Agreements across files

| # | Claim | Sources | Result |
| --- | --- | --- | --- |
| A1 | tado's phone room control is a slider, not a dial | tado-official §3; tado-reception §5, §7 | Agree (two categories, several pages) |
| A2 | Home screen order Quick Actions → rooms → Skills; bottom bar Home/Settings/More | tado-official §1; tado-reception §3 (same help page) | Agree, but one underlying source (single-source) |
| A3 | Tiles colour-coded by setting; large current, small target; humidity optional | tado-official §2; tado-reception §3, §7 | Agree (two sources) |
| A4 | Ostoja sets no theme; default M3 light; no dark | ostoja-ui §7a-b; ostoja-tests §6 | Agree |
| A5 | No goldens, no semantics, no animation in Ostoja | ostoja-ui §7f; ostoja-tests §3, §6, §9 | Agree |
| A6 | Open notes: x axis, `_channel()`, post-frame `onTopRoute` duplicated | ostoja-ui §9; ostoja-tests §7 | Agree |
| A7 | `ErrorBanner` used on four screens, not two | ostoja-ui (contradiction); ostoja-tests §2g | Agree; CLAUDE.md is stale |
| A8 | Thermostat (420) has no cloud history | feature-fit §4; sensor-history design §2 non-goals | Agree |

## Contradictions

| # | Contradiction | Sources | Status |
| --- | --- | --- | --- |
| X1 | "Total formatting duplicated across history, meter and thermostat" (research brief, review note) vs code: `historySummary` once in `channel_texts.dart`, a second copy in the history screen's tooltip `_format`, a different "Total cost" string on the meter, none on the thermostat | ostoja-ui §9; ostoja-tests §7.4, contradiction 2 | Partly supported: duplicated within history only |
| X2 | tado praised as simple vs criticised as dated and confusing | tado-reception §8 | Unresolved; likely different versions and hardware generations |
| X3 | Press describes a new polished look (2026-10) vs store notes naming no redesign; the release's year is not on the official page | tado-official §8; tado-reception §8 | Unresolved |
| X4 | Tile colours called helpful vs unclear meaning and weak dark-mode contrast | tado-reception §5, §8 | Both reported; colour-only state is an accessibility question |
| X5 | Research K9 (2026-11-17) "thermostats are loggable" vs sensor-history design "cloud does not log thermostats" | feature-fit §7 | Resolved by code: loggable are 400/410; 420 is not |
| X6 | Plan expected a dial in the tado app | research-plan; tado-official §3 | Resolved: no dial in the phone app (A1) |

## Single-source or low-confidence claims to treat with care

- Orange brand colour / trade dress (unofficial guide only).
- Quick Actions as tado-distinctive.
- iOS App Store rating; no Android rating or review text was obtained.
- Fixture counts per location and per function (direct reads, but fixtures change on re-recording).
