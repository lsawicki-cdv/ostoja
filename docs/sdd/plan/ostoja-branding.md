# Plan — ostoja-branding

Status: approved
Approved-by: Łukasz Sawicki · 2026-12-29
Reads: docs/sdd/design/ostoja-branding.md, docs/sdd/threats/ostoja-branding.md,
docs/adr/0028-house-o-brand-in-the-ui-kit.md, docs/sdd/pipeline-review.md

## Summary

**Context.** Ostoja still has Flutter's default icons, a placeholder teal theme and Roboto. The engineer's House-O brand
kit (GitHub issue #40) gives it a mark, colours and two typefaces. This plan puts them into the app for Android and the
web. No screen, flow, port or use case changes.

**Order.** Fonts first, because they carry the one risk that would send the work back to the design: the five labels of
the bottom bar must still fit at 320 dp. Then colours, switches and the strip above the rail; then the mark, its icons
and the logo in the app; then documents and a look at the running app.

**Downloads.** Accepting this plan includes two files from the projects' official GitHub releases, fetched by the
coordinator into a temporary folder: `Inter-4.1.zip` (34 MB, `rsms/inter`, release v4.1) and `SpaceGrotesk-2.0.0.zip`
(0.7 MB, `floriankarsten/space-grotesk`, release 2.0.0). Only four font files and two licence texts go into the
repository.

**Local checks** (`docs/sdd/pipeline-review.md` §2): `just check` before every commit; `just goldens` when a picture
changes, with the images in the same commit; `just check-web` in T1, T5 and T6; `just ux` in T8. gitleaks runs on every
commit. The branch is pushed after each task and the CI result reported.

**Conventions for every task:** colour literals only in `apps/mobile/lib/entry/flutter/ui/` (ADR-0028); paths below are
relative to `apps/mobile/` unless they start with `docs/` or name a file of the root; tests use made-up data only.

**Names the tasks share:**

| What | Name |
| --- | --- |
| Font families | `Inter` (400, 500), `SpaceGrotesk` (500, 700), `Roboto` (400) |
| Brand colours, constants in `lib/entry/flutter/ui/theme.dart` | `ostojaGreen` 0xFF1F4D3A, `greenDark` 0xFF163828, `greenSoft` 0xFFDCE8E1, `amber` 0xFFF2A93B, `ink` 0xFF1B1F1D, `stone` 0xFF5B625E, `paper` 0xFFF4F2EC |
| Test helper that loads the real fonts | `loadAppFonts()` in `test/app_fonts.dart` |
| Test helper for contrast | `contrast(Color, Color)` in `test/contrast.dart` |
| Source of the mark | `branding/mark.svg` |
| Pictures of the mark in the app | `assets/branding/mark.png`, `assets/branding/mark_reversed.png`, with `2.0x/`, `3.0x/`, `4.0x/` |

## Tasks

- [x] **T1: Inter and Space Grotesk**
  - Traces: design §5.3 Type; §8 Testing approach (Fonts, Fit, Web); §10 Behaviour changes and consequences (Font); §12
    Assumptions; G3, G5; threats B1, B3, B4
  - Files: `assets/fonts/Inter-Regular.ttf`, `Inter-Medium.ttf`, `Inter_LICENSE.txt`, `SpaceGrotesk-Medium.ttf`,
    `SpaceGrotesk-Bold.ttf`, `SpaceGrotesk_LICENSE.txt`, `assets/fonts/README.md` (new); `Roboto-Medium.ttf`,
    `Roboto-Bold.ttf` (deleted); `pubspec.yaml`, `lib/entry/flutter/ui/theme.dart`,
    `lib/entry/flutter/about/font_licence.dart`, `test/app_fonts.dart` (new), `test/unit/font_asset_test.dart`,
    `test/unit/entry/theme_test.dart`, `test/widget/about_screen_test.dart`, `test/widget/home_screen_test.dart`,
    `test/widget/channel_card_test.dart`, `test/goldens/goldens/ci/`
  - Test first:
    - `font_asset_test.dart`: the three families with exactly these weights are declared, and each file exists with a
      TrueType header; each licence file holds its licence's text (OFL 1.1 twice, Apache 2.0); together the fonts have
      the Polish letters in both cases and "°", "²", "³", "·", "—", "–", "…", "’" (read from the fonts' `cmap` table).
    - `theme_test.dart`: display, headline and `titleLarge` styles are `SpaceGrotesk` 500, every other style is `Inter`;
      all have the fallback `Inter`, `Roboto`; sizes are Material's.
    - `about_screen_test.dart`: the licence page gets three entries, one per font.
    - `home_screen_test.dart` and `channel_card_test.dart`: the groups that load Roboto load the real fonts with
      `loadAppFonts()`, and their present checks (one line per label at 320, 360 and 416 dp, no overflow) still pass.
  - Steps:
    1. The coordinator downloads the two archives, notes their SHA-256, unpacks them into an own empty folder, and hands
       the implementer the static TrueType files and licence texts. If an archive has no licence text, it is taken from
       the same tag of the same repository.
    2. Write the tests. Add the files unchanged; `assets/fonts/README.md` lists for each font file its project, version,
       address and SHA-256. Roboto Regular is already there, from the Flutter SDK's `material_fonts`; its SHA-256 is in
       `docs/sdd/review/web-build.md`. The list is not bundled.
    3. Declare the fonts and licences; build the text theme in `theme.dart`; extend `registerFontLicence`.
    4. **If a label of the bottom bar needs two lines, or a card overflows, stop and report:** design §10 sends that
       back to the design. Do not change a size or a limit.
    5. `just goldens`; `just check-web`.
  - Done when: `just check` and `just check-web` pass, and the coordinator has checked the committed font files against
    the archives.

- [x] **T2: The kit's colours, app bar and card outline**
  - Traces: design §5.2 Colours; §8 Testing approach (Colours, Contrast); §10 Behaviour changes and consequences
    (Colours, Offline and disabled cards); G2, G5; threat B2
  - Files: `lib/entry/flutter/ui/theme.dart`, `lib/entry/flutter/thermostat/schedule_screen.dart`, `test/contrast.dart`
    (new), `test/unit/entry/theme_test.dart`, `test/unit/entry/temperature_tint_test.dart`,
    `test/widget/schedule_screen_test.dart`, `test/goldens/goldens/ci/`
  - Test first:
    - `theme_test.dart`, light: each role of the table in design §5.2 has its colour; roles it does not name equal those
      of `ColorScheme.fromSeed(ostojaGreen)`. Dark: the whole scheme equals `fromSeed`.
    - Both: the app bar's background (Ostoja Green, Green Dark) and white foreground, unchanged when scrolled under; the
      card's 12 dp corners, no elevation and an `outlineVariant` outline.
    - Contrast at least 4.5:1, both themes: `onPrimary`, `onSecondaryContainer`, `onSurface` and `onSurfaceVariant` on
      the surfaces they are used on, `primary` on `surface` and `surfaceContainer`, and the app bar's text; the existing
      test of the tinted card keeps passing.
    - `schedule_screen_test.dart`: "Save" is white when enabled and white at 60 % when disabled, in both themes, at
      least 3:1 on the app bar.
  - Steps: 1. Move the contrast function of `temperature_tint_test.dart` to `test/contrast.dart`. 2. Write the tests,
    then the scheme, app bar theme and card theme. 3. "Save" takes its colours from the app bar theme.
    4. `just goldens`; look at each changed image, above all dialogs, the schedule grid, chips and offline cards.
  - Done when: `just check` passes and the report names what the images show.

- [x] **T3: Amber switches**
  - Traces: design §5.2 Colours (Switches that are on); §8 Testing approach (Contrast); §10 Behaviour changes and
    consequences (Colours); G2, G5; threat B2
  - Files: `lib/entry/flutter/ui/theme.dart`, `test/unit/entry/theme_test.dart`, `test/widget/channel_card_test.dart`,
    `test/goldens/goldens/ci/`
  - Test first:
    - `theme_test.dart`: on and enabled: Amber track, Ostoja Green thumb, in the light theme an Ostoja Green outline;
      off, or disabled on or off: the theme gives no colour, so Material's own apply.
    - Contrast at least 3:1: the thumb on the track; the outline (light) and the track (dark) on `tintedSurface` without
      a tint and at 10, 16, 17.5, 19, 20, 22, 24, 25.5, 27 and 35 °C.
    - `channel_card_test.dart`: the switch of an offline channel whose last state is on is disabled and not amber.
  - Steps: 1. Write the tests, then a `SwitchThemeData` whose properties answer only for selected and not disabled.
    2. `just goldens`.
  - Done when: `just check` passes. If a dark tint gives less than 3:1, stop and report; the design has no outline
    there.

- [x] **T4: The strip above the navigation rail**
  - Traces: design §5.2 Colours (Wide layout); §6 Architecture; §8 Testing approach (Status bar); §10 Behaviour changes
    and consequences (Colours); G5
  - Files: `lib/entry/flutter/home/home_screen.dart`, `test/widget/home_screen_test.dart`
  - Test first (880 × 360 dp, both themes): with a top inset of 24 dp, a strip as wide as the rail and 24 dp high has
    the app bar's colour; without an inset there is no strip; the five destinations can still be tapped, and a narrow
    window has no strip.
  - Steps: write the test, then lay the strip over the rail's top inset. The rail keeps its own safe area.
  - Done when: `just check` passes with no changed golden image.

- [x] **T5: The mark and the icons**
  - Traces: design §5.1 The mark and the icons; §5.5 Errors; §8 Testing approach (Icons); §10 Behaviour changes and
    consequences (App icon, Colours); G1
  - Files: `branding/mark.svg`, `branding/icons.sh`, `assets/branding/` (eight pictures; all new), `pubspec.yaml`,
    `android/app/src/main/res/mipmap-anydpi-v26/ic_launcher.xml` (new),
    `android/app/src/main/res/values/ic_launcher_background.xml` (new),
    `android/app/src/main/res/mipmap-*/ic_launcher_foreground.png` (new) and `ic_launcher.png`, `web/favicon.png`,
    `web/icons/*.png`, `web/manifest.json`, `web/index.html`, root `justfile`, `test/unit/icon_asset_test.dart` (new)
  - Test first (`icon_asset_test.dart`, sizes read from the PNG header): foregrounds 108, 162, 216, 324 and 432 px;
    launcher icons 48, 72, 96, 144 and 192 px; web icons 192 and 512 px, favicon 64 px; marks 72, 144, 216 and 288 px
    wide, declared in `pubspec.yaml`. The adaptive icon names a colour and a picture that exist, and the colour is
    Ostoja Green. `manifest.json` has the two new colours, and `apple-touch-icon` names the maskable 192 px icon.
  - Steps:
    1. The coordinator gives the implementer a picture of the kit's mark at full resolution. Draw `mark.svg` with plain
       shapes only (no script, no link, no embedded picture), with proportions measured from it.
    2. `icons.sh` makes every picture of design §5.1 from `mark.svg`, and `just icons` runs it. A second run changes no
       file. It says so when `rsvg-convert` is missing.
    3. Run it, write the Android and web files, then `just check-web`.
    4. The coordinator lays the mark over the kit's, and shows the engineer both side by side with the icons (round,
       square, favicon at 16 px). **The engineer says whether the mark is right before T6 starts.**
  - Done when: `just check` and `just check-web` pass and the engineer has accepted the mark.

- [x] **T6: The logo on the sign-in and About screens**
  - Traces: design §5.4 Logo in the app; §8 Testing approach (Logo); §10 Behaviour changes and consequences (Sign-in and
    About); G4, G5
  - Files: `lib/entry/flutter/ui/ostoja_logo.dart` (new), `lib/entry/flutter/sign_in/sign_in_screen.dart`,
    `lib/entry/flutter/about/about_screen.dart`, `test/widget/ostoja_logo_test.dart` (new),
    `test/widget/sign_in_screen_test.dart`, `test/widget/about_screen_test.dart`,
    `test/goldens/screens_golden_test.dart`, `test/goldens/goldens/ci/`
  - Test first:
    - `ostoja_logo_test.dart`: stacked and in one row; the mark's picture and the text colour per theme; "ostoja" in
      Space Grotesk 700; the wordmark grows with the system's text size and the mark does not; the space around the mark
      is a quarter of its width; with the real fonts (`loadAppFonts()`), no overflow at 320 dp with text scale 2.
    - Both screens: exactly one semantics label "Ostoja"; mark 72 dp on sign-in, above the card, and 40 dp on About.
  - Steps: write the tests, then the widget, then use it in place of the two texts. The golden tests of sign-in (both
    forms) and About load pictures first (alchemist's `precacheImages`); otherwise the mark's place stays empty and no
    test notices. `just goldens`, then look at the three images: the mark is there in both themes. `just check-web`.
  - Done when: `just check` and `just check-web` pass.

- [x] **T7: Documents**
  - Traces: design §11 Effect on existing specs (living documents); §10 Behaviour changes and consequences
    (Development); threat B4
  - Files: `CLAUDE.md`, `README.md`, `docs/development-setup.md`, `docs/roadmap.md`, `docs/sdd/pipeline-review.md`
  - Test first: a grep before and after: `just icons` and "Space Grotesk" in `CLAUDE.md`, "Space Grotesk" in
    `README.md`, `librsvg` in `docs/development-setup.md`; none before.
  - Steps: 1. `CLAUDE.md`: `just icons`, the theme and its colours, the logo, the fonts and the rule that UI text keeps
    to their glyphs. 2. `README.md`: credit and licence of each font. 3. `docs/development-setup.md`: librsvg, only for
    `just icons`. 4. `docs/roadmap.md`: #40 implemented, not yet merged. 5. `docs/sdd/pipeline-review.md`: `just icons`
    is a manual recipe, not a check; correct the `justfile:` line numbers of the recipes below it.
  - Done when: the greps give the results above and `just check` passes.

- [x] **T8: A look at the running app**
  - Traces: design §8 Testing approach (Look, Web, Android); G1, G2, G3, G4, G5; threats B2, B3
  - Files: `docs/sdd/evidence/ostoja-branding/look.md`
  - Test first: none; this task runs checks that no automatic test covers.
  - Steps (coordinator, with the fake cloud's made-up data only):
    1. `just ux` on the emulator.
    2. On the emulator: the launcher icon, round and square; the status bar in the phone and the wide layout; sign-in,
       channels, a thermostat, Manage and About in both themes.
    3. `just web-fake` in Chrome: the same screens in both themes; favicon; no request to another origin, none for
       `/font-fallback/` on these screens, no CSP message.
    4. Show the engineer the pictures. What they want changed goes back through implementer and reviewer, or to the
       design if it differs from it.
  - Done when: the evidence file has a result for each point and the engineer has seen the app in both themes.

- [x] **T9: Two references to the superseded ADR-0010**
  - Traces: feature review; consistency review; ADR-0028
  - Files: `apps/mobile/README.md`, `apps/mobile/lib/entry/flutter/ui/hue_track.dart`
  - Test first: none (docs and a comment). The check is a grep: no `ADR-0010` outside `docs/`.
  - Steps: 1. The "Code structure" table names ADR-0028 for the UI kit. 2. `hueColor`'s comment names ADR-0028 and no
    longer says that these are the only colours outside the theme besides the temperature scale, because the logo in
    `ui/ostoja_logo.dart` takes its colours directly too. No code changes.
  - Done when: `just check` passes with no changed golden image.

Feature review: PASS — bdb2dd05a66b0a78653bde72c01ae69376df31a1
Consistency review: PASS — bdb2dd05a66b0a78653bde72c01ae69376df31a1

## Verification

1. `just check` and `just check-web` pass here and in CI; `just ux` passes on the emulator.
2. Every row of design §8 has a result, in a test or in `docs/sdd/evidence/ostoja-branding/look.md`.
3. The engineer has compared the mark with the kit (T5) and seen the app (T8).
4. `just live` is not needed: no request to the cloud changes.
