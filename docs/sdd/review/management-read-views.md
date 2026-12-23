# Review — management-read-views

Status: done
Reads: docs/sdd/plan/management-read-views.md

## Departures

- T13
  - Planned: "If a label does not fit, cap the bar's text scale with `MediaQuery.withClampedTextScaling`, and record
    it as a departure."
  - Done: at text scale 2 "Channels" and "Schedules" wrapped at 320 dp, so the navigation bar's text scale is capped
    at the window width divided by 320, at least 1: no enlargement at 320 dp, 1.125 at 360 dp, and Flutter's own 1.3
    from 416 dp. The rail is not capped.
  - Why: "Schedules" takes 60 of the 64 dp of a destination at 320 dp; a fixed cap that fits there would also take
    large text away on wider phones.

- T15
  - Planned: "Running them needs the engineer's fourteen-scope token; until it exists, record in the review file that
    they have not run."
  - Done: T15 was recorded without a run on the real cloud, with its assertions run only against the fake cloud, in a
    temporary harness. On 2026-12-23 the whole of `just live` ran and passed (app 23 passed and 1 skipped, proxy 1
    passed); after T18 the management and schedules tests, as T18 left them, ran and passed again (9 of 9).
  - Why: the engineer's fourteen-scope token did not exist when T15 was done.

- T18
  - Planned: "Files: `apps/mobile/test/live/supla_cloud_live_test.dart`, `docs/development-setup.md`"
  - Done: the M7b row of docs/roadmap.md changes too: the live tests of the views have run and passed.
  - Why: the row still said that they had not run.
  - Files: `docs/roadmap.md`

## Findings

- T1 code review 1 · Minor 1 — the rule that a device with `lastConnected: null` is not connected has no test, and device 3's channel state still says connected (packages/supla_fake_cloud/lib/src/state.dart:397) — noted, not fixed: a device that never connected must not show as connected, and no planned test reads that channel's state with it
- T1 code review 1 · Minor 2 — device 1's `locationId` in the fixture equals the fallback, so no test proves that the override is used (packages/supla_fake_cloud/fixtures/management.json:5) — noted, not fixed: the fallback is tested and the shipped answer is the same either way
- T3 code review 1 · Minor 1 — the adapter test reads the signal only through a power switch, so losing it for another state kind would fail no test (apps/mobile/test/integration/supla_cloud_rest_client_test.dart:1554) — noted, not fixed: the code passes it for every kind today
- T3 code review 1 · Minor 2 — `_signal` repeats the "integer 0-100, else null" rule of `_battery` (apps/mobile/lib/entry/adapters/supla_cloud_rest_client.dart:834) — noted, not fixed: T6 shares this helper and can merge the two there
- T4 code review 1 · Minor 1 — the fit test loads Roboto for the rest of its test file, so later tests there lay out differently in a full run than alone (apps/mobile/test/widget/channel_card_test.dart:957) — noted, not fixed: the tests pass both ways
- T6 code review 1 · Minor 1 — `_linked`, `_linkedDevice` and `_linkedClientApp` differ only in the keys that name the item; one helper taking the keys would do (apps/mobile/lib/entry/adapters/management_parsing.dart:167) — noted, not fixed: small and correct as it is
- T8 code review 1 · Critical 1 — the committed test file is not formatted, so `just check` fails (apps/mobile/test/unit/entry/theme_controller_test.dart:22) — fixed in T8
- T8 code review 1 · Important 2 — design change: `AnimationStyle.noAnimation` removes the theme cross-fade for the whole app life, also when the system theme changes; §10 does not declare it (apps/mobile/lib/entry/config/app.dart:327) — fixed in T8: the engineer chose to keep the cross-fade, so the design is unchanged
- T8 code review 1 · Important 3 — no test fails when the start does not wait for the stored theme (apps/mobile/test/widget/app_test.dart:396) — fixed in T8
- T8 code review 1 · Minor 4 — with overlapping `choose` calls the save that ends last sets the error, not the newest one (apps/mobile/lib/entry/flutter/settings/theme_controller.dart:32) — fixed in T8
- T8 code review 1 · Minor 5 — a comment on the stored theme is hard to parse (apps/mobile/patrol_test/app_test.dart:97) — fixed in T8
- T8 code review 2 · Minor 1 — no test covers disposing the app while the stored theme is loading (apps/mobile/lib/entry/config/app.dart:189) — noted, not fixed: the code guards it
- T8 code review 2 · Minor 2 — the comment "so none other fades into it" is hard to parse (apps/mobile/lib/entry/config/app.dart:317) — noted, not fixed: T13 changes this file and can reword it
- T9 code review 1 · Minor 1 — the Supla credit leaves out that its material is GPL-2.0-or-later, which README.md says (apps/mobile/lib/entry/flutter/about/about_screen.dart:25) — noted, not fixed: the sentence is accurate and names the owner and the parts used
- T9 code review 1 · Minor 2 — the new import is out of order (apps/mobile/test/goldens/screens_golden_test.dart:7) — noted, not fixed: order only
- T10 code review 1 · Minor 1 — `refresh()` after `Unauthorized` loads again and can call `onUnauthorized` a second time (apps/mobile/lib/entry/flutter/management/manage_list_controller.dart:39) — noted, not fixed: the app's callback ignores a second call, and the schedule list behaves the same way
- T10 code review 1 · Minor 2 — `notifyListeners()` after `onUnauthorized` does not check for a dispose inside the callback (apps/mobile/lib/entry/flutter/management/manage_list_controller.dart:50) — noted, not fixed: the app's callback disposes nothing before its first await
- T11 code review 1 · Minor 1 — design change: a notification without a title shows its body twice, as its name and as its status line; §5.5 asks for both and names no exception (apps/mobile/lib/entry/flutter/management/manage_views.dart:316) — accepted: design revision 2 (§5.5), code changed in T11
- T12 code review 1 · Minor 1 — the detail's heading is hidden when the first row repeats the name, so for a device or client app known only by its name it appears once the connection state is known (apps/mobile/lib/entry/flutter/management/manage_detail_screen.dart:69) — noted, not fixed: the name shows either way, and the connection state is rarely unknown
- T13 code review 1 · Important 1 — design change: with large text the bar's labels are now smaller on phones narrower than 416 dp; §10 says only that they are narrower (apps/mobile/lib/entry/flutter/home/home_screen.dart:134) — accepted: design revision 3 (§10), the code stays
- T13 code review 1 · Important 2 — no test fails when the Manage screens get no route observer, and then a covered list keeps polling (apps/mobile/lib/entry/config/app.dart:581) — fixed in T13
- T13 code review 1 · Important 3 — the app tests check a detail's type and title only, so a wrong link id or account id would pass (apps/mobile/test/widget/app_test.dart:596) — fixed in T13
- T13 code review 1 · Minor 1 — no test checks that wider phones keep large labels (apps/mobile/test/widget/home_screen_test.dart:854) — fixed in T13
- T13 code review 1 · Minor 2 — below about 302 dp "Schedules" wraps at the default text size (apps/mobile/lib/entry/flutter/home/home_screen.dart:135) — noted, not fixed: the design asks for 320 dp
- T13 code review 1 · Minor 3 — a second tap on "Manage" in the test does nothing, and the test goes on to a tab not shown before instead of back (apps/mobile/test/widget/home_screen_test.dart:787) — fixed in T13
- T13 code review 2 · Minor 1 — no test covers a refusal on a list screen, only on a detail (apps/mobile/lib/entry/config/app.dart:581) — noted, not fixed: the argument is required and passed the same way
- T13 code review 2 · Minor 2 — no test fails when a detail opened from its list gets no `initial` (apps/mobile/lib/entry/config/app.dart:585) — noted, not fixed: the detail screen's own tests cover `initial`
- T13 code review 2 · Minor 3 — no test checks that the rail's text is not limited (apps/mobile/lib/entry/flutter/home/home_screen.dart:135) — noted, not fixed: the code matches §10
- T13 code review 2 · Minor 4 — §10 does not say that the cap is never below 1, which matters under 320 dp only (docs/sdd/design/management-read-views.md:336) — noted, not fixed: the departure of T13 says it
- T14 code review 1 · Minor 1 — the theme test branches on the emulator's system theme, so its dark branch never runs on a light emulator (apps/mobile/patrol_test/app_test.dart:977) — noted, not fixed: the branch reads correctly, and the light one proves the change
- T14 code review 1 · Minor 2 — "Last connected" and "Settings" must be on screen without scrolling, which a short screen or large text could break (apps/mobile/patrol_test/app_test.dart:945) — noted, not fixed: the suite has one emulator, where both are on screen
- T14 code review 1 · Minor 3 — the comment of `_reveal` says "home list", but the new test uses it on other screens too (apps/mobile/patrol_test/app_test.dart:59) — noted, not fixed: wording only
- T15 code review 1 · Minor 1 — the six "read parses" tests pass also when the adapter drops every entry (apps/mobile/test/live/supla_cloud_live_test.dart:295) — fixed in T18
- T15 code review 1 · note — the older schedules test reads without the `_view` wrapper, so a network or format error of its raw read could print the host or part of the body (apps/mobile/test/live/supla_cloud_live_test.dart:54) — fixed in T18
- T16 code review 1 · Minor 1 — the roadmap's header still says "progress updated 2026-12-10" (docs/roadmap.md:3) — noted, not fixed: the M7b row itself is current
- T16 code review 1 · Minor 2 — "only read, through the six reads" leaves out the extra `GET /channels` and the raw devices read (CLAUDE.md:355) — noted, not fixed: all are GETs, so the rule holds
- T16 code review 1 · Minor 3 — the reworded safety line forbids the same things but reads less naturally (CLAUDE.md:353) — noted, not fixed: its meaning is unchanged
- T16 code review 1 · note — docs/development-setup.md:159 names only scenes, groups and schedules as what the live suite reads — fixed in T18
- Feature review 1 · Important 1 — on landscape phones the rail with five destinations overflows, and with large text "Manage" cannot be tapped (apps/mobile/lib/entry/flutter/home/home_screen.dart:91) — added as T17
- Feature review 1 · Minor 1 — the live tests would pass if the cloud named a key differently or every entry were dropped (apps/mobile/test/live/supla_cloud_live_test.dart:295) — added as T18
- Feature review 1 · Minor 2 — the setup guide does not say that the live suite also reads the management views (docs/development-setup.md:159) — added as T18
- Feature review 1 · Minor 3 — the schedule card builds "HH:mm" itself although `clockText` does it (apps/mobile/lib/entry/flutter/ui/cloud_schedule_card.dart:21) — noted, not fixed: it predates this feature
- Feature review 1 · Minor 4 — the three `_linked*` helpers differ only in their keys (apps/mobile/lib/entry/adapters/management_parsing.dart:161) — noted, not fixed: as T6 code review 1, Minor 1
- T17 code review 1 · Minor 1 — on a landscape phone with text scale 2 nothing shows that "Manage" is below the rail's visible part (apps/mobile/lib/entry/flutter/home/home_screen.dart:93) — noted, not fixed: a drag, the keyboard and a screen reader reach it
- T18 code review 1 · Minor 1 — an empty list on the real account passes with nothing checked and no skip says so (apps/mobile/test/live/supla_cloud_live_test.dart:348) — noted, not fixed: an empty list is a valid answer
- T18 code review 1 · Minor 2 — the comment says the keys are those of design §3, but `connected` is not in its key table (apps/mobile/test/live/supla_cloud_live_test.dart:290) — noted, not fixed: §3 names it as an include
- T18 code review 1 · Minor 3 — the safety rule does not say that a failure can also show our own key names (CLAUDE.md:355) — noted, not fixed: the rule that no value is shown still holds
- T18 code review 1 · Minor 4 — the T15 departure contradicts itself, and a T15 finding is still "noted, not fixed" although this task fixes it (docs/sdd/review/management-read-views.md:420) — fixed in T18
- T18 code review 1 · Minor 5 — the added sentence leaves an overlong line (docs/development-setup.md:160) — noted, not fixed: wrapping only
- Feature review 2 · Minor 1 — the M7b row reads as if the stronger live checks had not run on the real cloud (docs/roadmap.md:26) — fixed with this record; the row's `management-token` part, also out of date, was corrected too
- Consistency review 1 · Important 1 — missed annotation: the thermostat card's label also names the signal now (docs/sdd/design/thermostat-refinements.md:252) — added as T19
- Consistency review 1 · Minor 1 — design §10 does not say that in a short wide window "Manage" may need a scroll to reach (apps/mobile/lib/entry/flutter/home/home_screen.dart:91) — noted, not fixed: scrolling only makes the declared fifth destination reachable
- Consistency review 1 · note — design web-build §12 assumes that Roboto's licence is SIL OFL 1.1, but the bundled one is Apache 2.0 (docs/sdd/design/web-build.md:366) — noted, not fixed: it predates this feature, and the app shows the right licence
- T19 code review 1 · Minor 1 — the note at column 0 splits the §10 list in two (docs/sdd/design/thermostat-refinements.md:257) — noted, not fixed: it stays readable and follows the task
- T19 code review 1 · Minor 2 — the note names only the active card, but an idle card with a signal gets the same suffix (docs/sdd/design/thermostat-refinements.md:258) — noted, not fixed: the note is not false, and design §5.6 gives the whole rule
- Feature review 3 · Minor 1 — no committed record says that `just ux` passed, and the management-token summary still calls both suites "Not run yet" (docs/roadmap.md:26) — noted, not fixed: this file's Summary records the results, and the management-token pull request carries its own
- Feature review 3 · Minor 2 — T18 code review 1, Minor 4 names a line that this file does not have (docs/sdd/review/management-read-views.md:81) — noted, not fixed: the T15 departure is meant
- Consistency review 2 · Important 1 — missed annotation: the Patrol thermometer finder's label can now end in the signal (docs/sdd/design/ux-refresh.md:313) — added as T20
- Consistency review 2 · Minor 1 — the comment above that finder has the same gap (apps/mobile/patrol_test/app_test.dart:674) — added as T20
- Consistency review 3 · Minor 1 — the notes under "New navigation" name four of the bar's five tabs (docs/sdd/design/ux-refresh.md:53) — noted, not fixed: they give no count and are still true

## Summary

The signed-in home has a fifth tab, "Manage", with read-only lists and details of devices, locations, client apps, access
identifiers and notifications, the account, a theme setting and an about page. Channel cards and device details show the
signal strength. All of it works in the Android and the web build, with the stored token and without the password unlock.

Look first at:

1. `apps/mobile/lib/entry/adapters/management_parsing.dart` and `client.management` in `supla_cloud_rest_client.dart`:
   what is requested (GETs only, never `include=password`) and how odd values are read.
2. `apps/mobile/lib/entry/config/app.dart`: the theme is read before the first screen, and how a refusal on a management
   screen ends at the sign-in screen.
3. `apps/mobile/lib/entry/flutter/management/`: one controller and two screens serve every view of `manage_views.dart`.

Checks on 2026-12-23 and 2026-12-24:

- `just ux`: 29 of 29 passed, with the code of T18.
- `just live`: the whole suite passed with the code of T17, and the management and schedules tests again with T18's.
- `just web-fake`'s parts in Chrome, with the code of T17: every view, a device, its location and back; the dark theme
  stays after a reload and after sign-out; no console error, and no request beyond the page's own address.
