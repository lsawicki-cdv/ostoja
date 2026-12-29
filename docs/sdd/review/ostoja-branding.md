# Review — ostoja-branding

Status: done
Reads: docs/sdd/plan/ostoja-branding.md

## Departures

- T1
  - Planned: "**If a label of the bottom bar needs two lines, or a card overflows, stop and report:** design §10 sends
    that back to the design. Do not change a size or a limit."
  - Done: the task stopped ("Schedules" took two lines at 320 and 360 dp with Inter); after design revision 2 was
    approved, `theme.dart` takes the letter spacing out of the bottom bar's labels, tested in `theme_test.dart`.
  - Why: design §5.3, revision 2.
- T1
  - Planned: the `Files:` line, which does not list the error banner.
  - Done: `ErrorBanner` gives `MaterialBanner` the `bodyMedium` style in the error colour, tested in `theme_test.dart`.
  - Why: the banner replaces the ambient text style, so a colour-only style drew its text outside Inter (G3).
  - Files: `apps/mobile/lib/entry/flutter/error_banner.dart`
- T1
  - Planned: the `Files:` line, with paths relative to `apps/mobile/`, shortened names and wrapped over several lines.
  - Done: the same files, as full paths on one line; no file beyond the task's list is added by this entry.
  - Why: the plan-sync hook matched none of the plan's forms and refused the commit.
  - Files: `apps/mobile/assets/fonts/Inter-Medium.ttf`, `apps/mobile/assets/fonts/Inter-Regular.ttf`, `apps/mobile/assets/fonts/Inter_LICENSE.txt`, `apps/mobile/assets/fonts/README.md`, `apps/mobile/assets/fonts/Roboto-Bold.ttf`, `apps/mobile/assets/fonts/Roboto-Medium.ttf`, `apps/mobile/assets/fonts/SpaceGrotesk-Bold.ttf`, `apps/mobile/assets/fonts/SpaceGrotesk-Medium.ttf`, `apps/mobile/assets/fonts/SpaceGrotesk_LICENSE.txt`, `apps/mobile/lib/entry/flutter/about/font_licence.dart`, `apps/mobile/lib/entry/flutter/ui/theme.dart`, `apps/mobile/pubspec.yaml`, `apps/mobile/test/app_fonts.dart`, `apps/mobile/test/goldens/goldens/ci/about.png`, `apps/mobile/test/goldens/goldens/ci/confirm_dialog.png`, `apps/mobile/test/goldens/goldens/ci/cover.png`, `apps/mobile/test/goldens/goldens/ci/error_banner.png`, `apps/mobile/test/goldens/goldens/ci/group_card.png`, `apps/mobile/test/goldens/goldens/ci/groups.png`, `apps/mobile/test/goldens/goldens/ci/history.png`, `apps/mobile/test/goldens/goldens/ci/history_chart.png`, `apps/mobile/test/goldens/goldens/ci/home_channels.png`, `apps/mobile/test/goldens/goldens/ci/home_groups.png`, `apps/mobile/test/goldens/goldens/ci/home_scenes.png`, `apps/mobile/test/goldens/goldens/ci/home_schedules.png`, `apps/mobile/test/goldens/goldens/ci/home_unlocked.png`, `apps/mobile/test/goldens/goldens/ci/home_unlocked_wide.png`, `apps/mobile/test/goldens/goldens/ci/home_wide.png`, `apps/mobile/test/goldens/goldens/ci/light.png`, `apps/mobile/test/goldens/goldens/ci/list.png`, `apps/mobile/test/goldens/goldens/ci/manage.png`, `apps/mobile/test/goldens/goldens/ci/manage_access_id.png`, `apps/mobile/test/goldens/goldens/ci/manage_account.png`, `apps/mobile/test/goldens/goldens/ci/manage_device.png`, `apps/mobile/test/goldens/goldens/ci/manage_devices.png`, `apps/mobile/test/goldens/goldens/ci/meter.png`, `apps/mobile/test/goldens/goldens/ci/open_close.png`, `apps/mobile/test/goldens/goldens/ci/rename_dialog.png`, `apps/mobile/test/goldens/goldens/ci/scene_card.png`, `apps/mobile/test/goldens/goldens/ci/scenes.png`, `apps/mobile/test/goldens/goldens/ci/schedule.png`, `apps/mobile/test/goldens/goldens/ci/schedule_card.png`, `apps/mobile/test/goldens/goldens/ci/schedules.png`, `apps/mobile/test/goldens/goldens/ci/set_hours_dialog.png`, `apps/mobile/test/goldens/goldens/ci/setpoint_dialog.png`, `apps/mobile/test/goldens/goldens/ci/settings.png`, `apps/mobile/test/goldens/goldens/ci/sign_in.png`, `apps/mobile/test/goldens/goldens/ci/sign_in_email.png`, `apps/mobile/test/goldens/goldens/ci/signal_card.png`, `apps/mobile/test/goldens/goldens/ci/thermostat.png`, `apps/mobile/test/goldens/goldens/ci/thermostat_card.png`, `apps/mobile/test/goldens/goldens/ci/unlock_dialog.png`, `apps/mobile/test/unit/entry/theme_test.dart`, `apps/mobile/test/unit/font_asset_test.dart`, `apps/mobile/test/widget/about_screen_test.dart`, `apps/mobile/test/widget/channel_card_test.dart`, `apps/mobile/test/widget/home_screen_test.dart`
- T2
  - Planned: the `Files:` line, with paths relative to `apps/mobile/` and shortened names.
  - Done: the same files, as full paths on one line; no file beyond the task's list is added by this entry.
  - Why: the plan-sync hook did not match the plan's forms and refused the commit.
  - Files: `apps/mobile/lib/entry/flutter/thermostat/schedule_screen.dart`, `apps/mobile/test/contrast.dart`, `apps/mobile/test/unit/entry/temperature_tint_test.dart`, `apps/mobile/test/widget/schedule_screen_test.dart`
- T4
  - Planned: the `Files:` line, with paths relative to `apps/mobile/`.
  - Done: the same files, as full paths on one line; no file beyond the task's list is added by this entry.
  - Why: the plan-sync hook did not match the plan's forms and refused the commit.
  - Files: `apps/mobile/lib/entry/flutter/home/home_screen.dart`, `apps/mobile/test/widget/home_screen_test.dart`
- T5
  - Planned: the `Files:` line, with paths relative to `apps/mobile/`, directories and wildcards.
  - Done: the same files, as full paths on one line; no file beyond the task's list is added by this entry.
  - Why: the plan-sync hook did not match the plan's forms and refused the commit.
  - Files: `apps/mobile/android/app/src/main/res/mipmap-anydpi-v26/ic_launcher.xml`, `apps/mobile/android/app/src/main/res/mipmap-hdpi/ic_launcher.png`, `apps/mobile/android/app/src/main/res/mipmap-hdpi/ic_launcher_foreground.png`, `apps/mobile/android/app/src/main/res/mipmap-mdpi/ic_launcher.png`, `apps/mobile/android/app/src/main/res/mipmap-mdpi/ic_launcher_foreground.png`, `apps/mobile/android/app/src/main/res/mipmap-xhdpi/ic_launcher.png`, `apps/mobile/android/app/src/main/res/mipmap-xhdpi/ic_launcher_foreground.png`, `apps/mobile/android/app/src/main/res/mipmap-xxhdpi/ic_launcher.png`, `apps/mobile/android/app/src/main/res/mipmap-xxhdpi/ic_launcher_foreground.png`, `apps/mobile/android/app/src/main/res/mipmap-xxxhdpi/ic_launcher.png`, `apps/mobile/android/app/src/main/res/mipmap-xxxhdpi/ic_launcher_foreground.png`, `apps/mobile/android/app/src/main/res/values/ic_launcher_background.xml`, `apps/mobile/assets/branding/2.0x/mark.png`, `apps/mobile/assets/branding/2.0x/mark_reversed.png`, `apps/mobile/assets/branding/3.0x/mark.png`, `apps/mobile/assets/branding/3.0x/mark_reversed.png`, `apps/mobile/assets/branding/4.0x/mark.png`, `apps/mobile/assets/branding/4.0x/mark_reversed.png`, `apps/mobile/assets/branding/mark.png`, `apps/mobile/assets/branding/mark_reversed.png`, `apps/mobile/branding/icons.sh`, `apps/mobile/branding/mark.svg`, `apps/mobile/pubspec.yaml`, `apps/mobile/test/unit/icon_asset_test.dart`, `apps/mobile/web/favicon.png`, `apps/mobile/web/icons/Icon-192.png`, `apps/mobile/web/icons/Icon-512.png`, `apps/mobile/web/icons/Icon-maskable-192.png`, `apps/mobile/web/icons/Icon-maskable-512.png`, `apps/mobile/web/index.html`, `apps/mobile/web/manifest.json`, `justfile`
- T6
  - Planned: the `Files:` line, which does not list the app's widget test.
  - Done: `app_test.dart` scrolls to the sign-in screen's buttons before tapping them.
  - Why: the logo is taller than the old heading, so the buttons start below the 800 x 600 test window.
  - Files: `apps/mobile/test/widget/app_test.dart`
- T6
  - Planned: the `Files:` line, with paths relative to `apps/mobile/`.
  - Done: the same files, as full paths on one line; no file beyond the task's list is added by this entry.
  - Why: the plan-sync hook did not match the plan's forms and refused the commit.
  - Files: `apps/mobile/lib/entry/flutter/about/about_screen.dart`, `apps/mobile/lib/entry/flutter/sign_in/sign_in_screen.dart`, `apps/mobile/lib/entry/flutter/ui/ostoja_logo.dart`, `apps/mobile/test/goldens/goldens/ci/about.png`, `apps/mobile/test/goldens/goldens/ci/sign_in.png`, `apps/mobile/test/goldens/goldens/ci/sign_in_email.png`, `apps/mobile/test/goldens/screens_golden_test.dart`, `apps/mobile/test/widget/about_screen_test.dart`, `apps/mobile/test/widget/ostoja_logo_test.dart`, `apps/mobile/test/widget/sign_in_screen_test.dart`
- T8
  - Planned: "`just web-fake` in Chrome"
  - Done: the recipe built the app, but port 8080 was taken by another program; the fake cloud and the proxy were
    started with the recipe's own commands, the proxy on port 18080.
  - Why: the other program is not part of this work.

## Findings

- T1 code review 1 · Minor 1 — the bar's label style has no branch for a disabled destination, `theme.dart:45-53` — noted, not fixed: the app has no disabled destination
- T1 code review 1 · Minor 2 — the glyph test takes all fonts together, so Roboto would hide a gap in Inter or Space Grotesk, `font_asset_test.dart:112-117` — noted, not fixed: design §8 asks for the fonts together, and the files are pinned
- T2 code review 1 · Important 1 — the typography was built without the colour scheme, so primary text was pure black or white instead of `onSurface` (Ink), `theme.dart:23` — fixed in T2
- T2 code review 1 · Minor 1 — `primary` was not checked on `surfaceContainerHigh`, where dialog buttons sit, `theme_test.dart:131-132` — fixed in T2
- T3 code review 1 · Minor 1 — in the dark theme the pressed ripple of a switch that is on is nearly invisible (1.05:1), because Flutter derives it from the thumb's colour, `theme.dart:92-98` — noted, not fixed: the thumb still grows while pressed, focus and hover are unchanged, and the design does not ask for it
- T4 code review 1 · Minor 1 — the strip's comment gives a reason that holds only in the light theme, `home_screen.dart:108-109` — noted, not fixed: wording only
- T4 code review 1 · Minor 2 — the strip's `IgnorePointer` is not needed, since nothing under it can be tapped, `home_screen.dart:117` — noted, not fixed: harmless
- T5 code review 1 · Minor 1 — `icons.sh` depends on how `mark.svg` is written (line breaks, spelling of the green, view box), and would make wrong pictures without a message, `icons.sh:19-37` — noted, not fixed: today's pictures are right, and a redrawn mark is looked at before it is committed
- T5 code review 1 · Minor 2 — the icon test reads only sizes, not transparency or content, `icon_asset_test.dart:36-58` — noted, not fixed: design §8 asks for sizes, and the reviewer checked the pictures by hand
- T6 code review 1 · Minor 1 — with the keyboard open on a phone the taller logo pushes the "Sign in" button below the fold, `sign_in_screen.dart:248` — noted, not fixed: it stays reachable by scrolling and follows from design §5.4; the engineer sees it in T8
- T7 code review 1 · Minor 1 — `apps/mobile/README.md` still names ADR-0010 for the UI kit, now superseded by ADR-0028 — noted, not fixed: outside the task's files, left to the branch check
- feature review 1 · Minor 1 — `hue_track.dart:4` still cites ADR-0010, like `apps/mobile/README.md:65` (T7 Minor 1) — added as T9, both together
- consistency review 1 · Minor 1 — the same comment calls the hue colours the only ones outside the theme besides the temperature scale, but `ostoja_logo.dart` takes white and Ostoja Green directly — added as T9

## Summary

Ostoja has its House-O brand (GitHub issue #40): the kit's mark as the Android and web icons, its colours in both
themes, Space Grotesk for headings and big values and Inter for the rest, and the logo on the sign-in and About screens.
No screen, flow, port or use case changed.

Look first at:

1. `apps/mobile/lib/entry/flutter/ui/theme.dart`: the brand constants, the roles the kit names, the app bar, the amber
   switches and the text theme. The contrast tests are in `test/unit/entry/theme_test.dart`.
2. `apps/mobile/branding/mark.svg` and `icons.sh` (`just icons`): every icon and picture of the mark comes from them.
3. `apps/mobile/assets/fonts/README.md`: where each font file comes from, with its SHA-256.
4. The golden images: nearly all change, because colours and fonts do.

Checks on 2026-12-29:

- `just check` passed with the code of T9; `just check-web` with that of T8 (T9 changes a comment and a document).
- `just ux`: 29 of 29 passed, with the code of T7.
- The app in both themes on the emulator and in Chrome: `docs/sdd/evidence/ostoja-branding/look.md`. The engineer
  accepted the mark and the look, including that the "Sign in" button is behind the keyboard until the user scrolls.
- The Inter and Space Grotesk files and their licence texts are byte-identical to those of the official release archives
  (compared by the coordinator in T1).
- `just live` was not run: no request to the cloud changes.
