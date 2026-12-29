# Design — ostoja-branding

Status: approved
Approved-by: Łukasz Sawicki · 2026-12-29
Revision: 2 (revision 1 approved 2026-12-29 by Łukasz Sawicki; revision 2 takes the letter spacing out of the bottom
bar's labels, because "Schedules" did not fit in Inter at 320 dp, found in T1)
Reads: docs/sdd/psp.md, docs/roadmap.md, GitHub issue #40 with its attachment "House-O brand kit" (v1, one page),
docs/adr/0010-ostoja-ui-kit-and-theme.md, docs/adr/0023-web-build-keeps-session-only-state-on-one-origin.md,
docs/sdd/design/ux-refresh.md, docs/sdd/design/web-build.md, docs/sdd/design/management-read-views.md

## 1. Problem

Ostoja has no brand of its own on screen: the Android and web icons are Flutter's default ones, the colours come from a
teal picked as a placeholder, and the font is Roboto. The engineer has a brand kit, "House-O", and wants the app to use
it (issue #40).

## 2. Goals and non-goals

Goals:

- **G1: icons.** The Android launcher icon, the favicon and the installed web app's icons show the House-O mark.
- **G2: colours.** The light theme shows the kit's exact colours in the roles that the kit names; the dark theme belongs
  to the same family.
- **G3: type.** Space Grotesk for the logo, app bar titles, big headings and big readings; Inter for the rest, section
  headers included, on Android and the web.
- **G4: logo in the app.** The sign-in and About screens show the mark with the wordmark "ostoja".
- **G5: still readable.** Text keeps a contrast of at least 4.5:1, and signs and controls that carry meaning 3:1, in
  both themes. Text that had to fit in one line still does.

Non-goals: a new layout or new screens; the app's name, which stays "Ostoja" in text; iOS icons (there is no iOS build);
Android's themed (one-colour) icon; the Android launch screen's own background; the temperature colours, which carry a
meaning of their own; a logo in the README, on the own server's pages or on devices.

## 3. Constraints

- The kit's PDF is one flat picture with a text layer. There is no vector file, so the mark is redrawn (engineer,
  2026-12-29) and compared with the kit.
- The kit has no dark theme beyond "Green Dark: pressed, dark surfaces". Ostoja Green on Ink has a contrast of 1.7:1.
- Contrast on white: Amber 2.0:1, Amber Dark 3.8:1, Stone 6.3:1. White on Ostoja Green 9.6:1, Amber on it 4.8:1.
- The web build loads nothing from another origin and its CSP stays as it is (ADR-0023). Flutter's web engine requests
  Roboto by itself when no bundled family has that name.
- Lowest Android version: API 24. Adaptive icons exist from API 26.
- The fonts are under the SIL Open Font Licence 1.1, which allows bundling with a GPL app; the licence text must go with
  them. Downloading them needs the engineer's yes.

## 4. Options considered

Scope, chosen by the engineer: the whole kit, rather than icons, logo and colours without fonts, or icons only. All
reference images change once instead of twice.

Colours:

| Option | For | Against |
| --- | --- | --- |
| **A. Kit colours where the kit names a role, the rest derived from Ostoja Green (chosen)** | The kit's look, with sensible values for the roles it does not name | Pairs set by hand need contrast tests |
| B. Only a new seed colour | One line | Material softens the seed: no exact green, no paper, no amber. Misses G2 |
| C. Both schemes written by hand | Full control | About 45 colours per theme, most of them invented |

The mark in the app: a picture made from the one SVG (chosen); an SVG package, a new dependency for one picture; or a
`CustomPainter`, a second drawing of the same shape to keep in step.

## 5. Chosen design

ADRs: [ADR-0028](../../adr/0028-house-o-brand-in-the-ui-kit.md), which supersedes ADR-0010. No diagrams: no runtime
structure or flow changes.

### 5.1 The mark and the icons

- `apps/mobile/branding/mark.svg` is the one source: the house in Ostoja Green, the O cut out, the amber dot. Its
  proportions are measured from the kit.
- `just icons` makes every picture from it with `rsvg-convert`: the reversed mark by turning the green white, an icon by
  placing the reversed mark on an Ostoja Green square. The pictures are committed; CI does not make them.

| Output | What |
| --- | --- |
| `mipmap-anydpi-v26/ic_launcher.xml` | adaptive icon: background colour Ostoja Green, the reversed mark as foreground |
| `mipmap-*/ic_launcher_foreground.png` | the foreground, five densities, inside Android's 66 dp safe circle |
| `mipmap-*/ic_launcher.png` | API 24 and 25: green square with rounded corners, five densities |
| `web/icons/Icon-192.png`, `Icon-512.png` | green square with rounded corners |
| `web/icons/Icon-maskable-192.png`, `-512.png` | full green square, the mark inside the safe circle of 80 % |
| `web/favicon.png` | 64 × 64, as in the kit; the browser scales it down |
| `assets/branding/mark.png`, `mark_reversed.png` | for the app, with 2x, 3x and 4x variants |

- `manifest.json`: `theme_color` Ostoja Green, `background_color` Paper. `apple-touch-icon` points to the maskable 192
  px icon, because iOS fills transparent corners with black.

### 5.2 Colours (`ui/theme.dart`)

Both schemes start as `ColorScheme.fromSeed(seedColor: Ostoja Green)`. In the light one these roles are then set:

| Role | Colour | Used for |
| --- | --- | --- |
| `primary` / `onPrimary` | Ostoja Green / White | buttons, links, chart line |
| `secondaryContainer` / `onSecondaryContainer` | Green Soft / Green Dark | selection, chips, the management banner |
| `surface` / `onSurface` | Paper / Ink | app background, primary text |
| `onSurfaceVariant` | Stone | secondary text |
| `surfaceContainerLow`, `surfaceContainer`, `surfaceContainerHigh` | White | cards, bottom bar, sheets, dialogs |
| `surfaceContainerLowest` | Paper | the card of an offline or disabled item, which falls back into the background |

- App bar: Ostoja Green with white text and icons; in the dark theme Green Dark with white. It keeps its colour when the
  list scrolls under it. The schedule screen's "Save" in the app bar is white, and white at 60 % while disabled, as it
  is when the screen opens; a normal text button would be green, or dark grey, on green.
- Wide layout: the green app bar makes the status bar's icons white, also above the navigation rail, which is Paper. The
  strip behind the status bar above the rail therefore gets the app bar's colour.
- Cards get a thin outline (`outlineVariant`), since white on Paper is only 1.1:1 and an offline card has the
  background's colour. The red or blue border of a heating or cooling thermostat replaces it, as today.
- Switches that are on: Amber track with an Ostoja Green thumb (4.8:1), the mark's own colours. In the light theme the
  track also has an Ostoja Green outline, because amber, and Amber Dark too, is too weak on a card tinted by its
  temperature. The thumb's place still tells on from off without colour. A disabled switch, on or off, keeps Material's
  grey, so the last known "on" of an offline device is not amber. Off is unchanged.
- Green Soft is a faint fill (1.1:1 on Paper), as the kit wants it. Selection also shows by a check mark, a filled icon
  or the label, as today.
- Dark theme: only the app bar and the switches are set. The rest, such as lighter green buttons, is derived.
- Unchanged: the temperature tint's colours and strengths (in the light theme they now lie over White), the heating and
  cooling accents, error colours, the warning colour and the colours of the schedule programs, which follow the scheme.

### 5.3 Type

- Bundled in `assets/fonts/`: Inter 400 and 500; Space Grotesk 500 and 700; Roboto 400. Roboto 500 and 700 go. The kit
  also allows Inter 600, but no text of the app uses it.
- Theme: Inter for the whole text theme, then Space Grotesk 500 for the display and headline styles and `titleLarge`
  (the app bar title). Section headers (`titleMedium`) are small and stay Inter. Sizes stay Material's. Fallback for
  both: Inter, then Roboto.
- The bottom bar's labels have no letter spacing (Material's is 0.5 dp). Font, weight, size, colours and the limit on
  large text stay. With the spacing, "Schedules" is 64.6 dp wide at 320 dp and has room for 64.0; without it, 60.1.
  The rail and all other labels keep Material's spacing.
- Roboto Regular stays for two reasons: the web engine then makes no request for it, and it may draw a character that
  the other two lack.
- The files come from the projects' own releases, unchanged, with version and SHA-256 noted beside them. The licence
  page lists all three fonts with their licences (`registerFontLicence`).

### 5.4 Logo in the app (`ui/ostoja_logo.dart`)

- `OstojaLogo` shows the mark and the wordmark: "ostoja" in Space Grotesk 700, lower case as in the kit. Light theme:
  mark and text in Ostoja Green. Dark theme: reversed mark and white text. The mark keeps a clear space of a quarter of
  its width. The wordmark follows the system's text size, the mark does not.
- One screen-reader label, "Ostoja"; the picture itself has none.
- Sign-in uses it stacked instead of the text "Ostoja": mark 72 dp, wordmark `headlineMedium`. About uses it in one row
  instead of its heading: mark 40 dp, wordmark `headlineSmall`.

### 5.5 Errors

A missing picture or font is a build mistake, not a run-time state: tests check that each file exists, has the right
size and is declared. There is no new error handling.

## 6. Architecture

Approach B (Clean Architecture, ADR-0005). Everything is in the framework layer: `entry/flutter/ui/` (`theme.dart`, new
`ostoja_logo.dart`), `entry/flutter/about/` (font licences, logo), `sign_in/sign_in_screen.dart` (logo),
`home/home_screen.dart` (the strip above the rail), `thermostat/schedule_screen.dart` ("Save"), and files outside
`lib/`. `domain/`, `use_cases/` and the adapters do not change, and there is no new UseCase, port or package.

## 7. Security-relevant surface

No new input, secret, network request or permission. The web build's CSP and its same-origin rule stay. No PSP §3 data
is touched and the PSP §2 security context does not change. New third-party files: two font families, taken from their
official releases and pinned by SHA-256.

## 8. Testing approach

| What | How |
| --- | --- |
| Colours (G2) | Unit: each role of §5.2 has the kit's value in the light theme; the app bar and switches in both |
| Contrast (G5) | Unit, both themes: text pairs of §5.2, the app bar and the tinted card at least 4.5:1; "Save" in the app bar when disabled, the outline (light) or track (dark) of a switch that is on against a plain card and every temperature tint, and its thumb against the track, at least 3:1 |
| Fonts (G3) | Unit: files, weights and licences declared; text styles name the right family. The bundled fonts together have the Polish letters and "°", "²", "³", "·", "—", "–", "…" and "’" |
| Fit (G5) | Widget, with Inter and Space Grotesk loaded instead of Roboto: the bottom bar's labels take one line at 320, 360 and 416 dp with large text, as today for Roboto; no overflow on a channel card |
| Icons (G1) | Unit: each file has its size; the adaptive icon names existing resources |
| Status bar (G5) | Widget, wide window: with a top inset the strip above the rail has the app bar's colour in both themes; without one, as on the web, there is no strip |
| Logo (G4) | Widget: one label "Ostoja", the right picture per theme, on both screens |
| Look | All reference images made again and looked at; they draw text as blocks, so they show colours and layout but not the fonts. The engineer compares the mark with the kit and sees the app in both themes before the merge |
| Web | `just check-web`; in Chrome no request leaves the origin, none asks for a font under `/font-fallback/` on a normal screen, and there is no CSP message |
| Android | `just ux`; on the emulator the icon, round and square, and the status bar in the phone and the wide layout |

## 9. Open questions

None.

## 10. Behaviour changes and consequences

- **App icon.** Was Flutter's logo, is the House-O mark. On an installed app the icon changes with the update; an
  installed web app may keep the old one for a while.
- **Colours.** Were derived from teal, are the kit's. In the light theme the app bar is solid green, cards and dialogs
  are white on Paper, and cards have a thin outline. In the dark theme the app bar is Green Dark. A switch that is on
  and can be used is amber in both. The status bar's icons become white, and in the wide layout the strip above the rail
  has the app bar's colour. The installed web app's title bar and start screen are Ostoja Green and Paper. Users have to
  get used to it once; nothing moves.
- **Offline and disabled cards.** In the light theme they were lighter than the others and now have the background's
  colour; in the dark theme they stay darker than the others. All get the outline. Nobody depends on the colour: a
  channel says "offline", a scene "Disabled", a schedule "Off", and a group's summary tells that no member is online.
- **Font.** Was Roboto, is Inter with Space Grotesk headings, on all platforms. Inter is a little wider, so some texts
  wrap earlier. The bottom bar's labels are set a little tighter and stay on one line from 320 dp, as today.
- **Sign-in and About.** The heading "Ostoja" becomes the logo. The screen reader still says "Ostoja".
- **Size.** The app and the web build grow by up to 1 MB for the fonts.
- **Licence page.** Lists Inter and Space Grotesk besides Roboto.
- **Reference images.** Nearly all change, once. Branches with their own new images must make them again.
- **Development.** `just icons` needs `rsvg-convert` (librsvg), only when the mark changes.

## 11. Effect on existing specs

| Artifact | Section | Statement | Kind | What holds now |
| --- | --- | --- | --- | --- |
| docs/sdd/design/ux-refresh.md | 2 Goals and non-goals, G1 | "a theme built from one Ostoja seed colour" | stale | Seed Ostoja Green, with the brand kit's colours set for the roles it names (ostoja-branding §5.2) |
| docs/sdd/design/ux-refresh.md | 2 Goals and non-goals, non-goals | "custom fonts" are left out | stale | Inter and Space Grotesk are bundled (ostoja-branding §5.3) |
| docs/sdd/design/ux-refresh.md | 5.1 Theme | "`ColorScheme.fromSeed(seedColor: 0xFF2E7D74, brightness: …)` (a deep teal; the engineer may change the seed)" | stale | Seed Ostoja Green, with the kit's colours set for the roles it names; cards keep their corners and also have a thin outline, and the text theme uses Inter and Space Grotesk (ostoja-branding §5.2, §5.3) |
| docs/sdd/design/ux-refresh.md | 5.5, sign-in | "with the app name above" | stale | The logo, whose wordmark is the app's name (ostoja-branding §5.4) |
| docs/sdd/design/ux-refresh.md | 10 Behaviour changes, Theme and dark mode | "it now uses the Ostoja teal theme" | stale | The House-O brand kit's green theme (ostoja-branding §5.2) |
| docs/sdd/plan/ux-refresh.md | Opening paragraph | "an own teal theme in light and dark" | stale | The House-O brand kit's green theme (ostoja-branding §5.2) |
| docs/sdd/design/thermostat-refinements.md | 5.3 Card | "Offline cards keep today's offline style with no icon or border." | stale | No red or blue border; every card has a thin outline (ostoja-branding §5.2) |
| docs/sdd/design/web-build.md | 5.7 Same origin | "Roboto (regular, medium, bold) is bundled as the font family `Roboto`" | stale | Only Roboto Regular, as the last fallback; Inter and Space Grotesk are bundled too (ostoja-branding §5.3) |
| docs/sdd/design/web-build.md | 5.7 Same origin | "For a character outside Roboto (an emoji in a caption) the engine looks for a fallback font." | stale | For a character outside all three bundled fonts |
| docs/sdd/design/web-build.md | 10 Behaviour changes, Font | "the bundled `Roboto` in three static weights … is used on all platforms now" | stale | Inter and Space Grotesk are used on all platforms, Roboto Regular as fallback |
| docs/sdd/design/management-read-views.md | 3 Constraints | "UI text keeps to Roboto's glyphs (web build)." | stale | UI text keeps to the glyphs of the bundled fonts |
| docs/sdd/design/management-read-views.md | 5.8 About | "The app adds the licence of the bundled Roboto font" | stale | It adds the licences of Inter, Space Grotesk and Roboto |
| docs/adr/0023-web-build-keeps-session-only-state-on-one-origin.md | Consequences | "characters outside Roboto show as empty boxes" | stale | Characters outside the three bundled fonts (ADR, not annotated) |

ADR-0010 is superseded by ADR-0028 and has no row. Living documents that change with the code: `CLAUDE.md` (theme,
fonts, `just icons`), `README.md` (font credits), `docs/development-setup.md` (librsvg), `docs/roadmap.md` (#40).

## 12. Assumptions

- ADR numbers 0026 and 0027 are taken by the open branch `own-server-aws`, hence 0028.
- Inter and Space Grotesk have static TrueType files for these weights in their official releases, with the characters
  of §8.
- The two font files of Inter are about 0.4 MB each, those of Space Grotesk about 0.1 MB.
