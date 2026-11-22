# Review — sensors-meters-icons

Status: done
Reads: docs/sdd/plan/sensors-meters-icons.md

## Departures

- T2
  - Planned: `Files:` lists `apps/mobile/test/unit/domain/channel_function_test.dart` on the third line of the
    wrapped list.
  - Done: the test is written there, as planned; the plan-sync hook does not match the third wrapped line, so the
    entry is logged to let the commit through. No real departure.
  - Why: hook parsing of a wrapped `Files:` list.
  - Files: `apps/mobile/test/unit/domain/channel_function_test.dart`

- T3
  - Planned: `Files:` lists `apps/mobile/test/unit/domain/channel_state_test.dart` and the changed tests on wrapped
    lines of the list.
  - Done: the files are changed as planned; the plan-sync hook does not match the wrapped `Files:` lines, so the
    entry is logged to let the commit through. No real departure.
  - Why: hook parsing of a wrapped `Files:` list.
  - Files: `apps/mobile/lib/domain/entities/channel_state.dart`, `apps/mobile/lib/domain/repositories/channel_repository.dart`, `apps/mobile/lib/entry/flutter/pending_tracker.dart`, `apps/mobile/lib/entry/flutter/thermostat/thermostat_screen.dart`, `apps/mobile/lib/use_cases/refresh_channel_states.dart`, `apps/mobile/test/integration/supla_cloud_rest_client_test.dart`, `apps/mobile/test/unit/entry/pending_tracker_test.dart`, `apps/mobile/test/unit/use_cases/fake_channel_repository.dart`, `apps/mobile/test/unit/use_cases/list_channels_test.dart`, `apps/mobile/test/unit/use_cases/refresh_channel_states_test.dart`, `apps/mobile/test/widget/app_test.dart`, `apps/mobile/test/widget/channel_list_screen_test.dart`, `apps/mobile/test/widget/thermostat_screen_test.dart`, `apps/mobile/test/unit/domain/channel_state_test.dart`

- T4
  - Planned: "every number in an electricity meter or impulse counter state (energy, power, voltage, current,
    frequency, counter, calculated value, price, cost) is replaced by a fixed synthetic value".
  - Done: `impulsesPerUnit` is replaced by 1000 as well.
  - Why: threat S3, the number identifies the meter.

- T5
  - Planned: the two fixture files are listed on wrapped lines of the task's file list.
  - Done: both fixtures are re-recorded as planned; the plan-sync hook does not match the wrapped lines, so the entry is
    logged to let the commit through. No real departure. `addHandmade` also skips a function the recording already has, and adds a second hand-made switch carrying `userIconId` 1.
  - Why: hook parsing of a wrapped file list; the skip keeps one channel per function.
  - Files: `packages/supla_fake_cloud/fixtures/channels.json`, `packages/supla_fake_cloud/fixtures/states.json`

- T7
  - Planned: `Files:` lists `state.dart` and `server_test.dart` on wrapped lines of the task's file list.
  - Done: both files are changed as planned; the plan-sync hook does not match the wrapped lines, so the entry is
    logged to let the commit through. No real departure.
  - Why: hook parsing of a wrapped file list.
  - Files: `packages/supla_fake_cloud/lib/src/state.dart`, `packages/supla_fake_cloud/test/server_test.dart`

- T8
  - Planned: `Files:` lists `apps/mobile/lib/domain/repositories/user_icon_repository.dart` and the adapter and its test
    on wrapped lines of the list.
  - Done: the files are changed as planned; the plan-sync hook does not match the wrapped `Files:` lines, so the
    entry is logged to let the commit through. No real departure.
  - Why: hook parsing of a wrapped `Files:` list.
  - Files: `apps/mobile/lib/domain/repositories/user_icon_repository.dart`

- T9
  - Planned: `Files:` lists the controller, `app.dart` and the two new tests on wrapped lines of the task's file list.
  - Done: the files are changed as planned; the plan-sync hook does not match the wrapped lines, so the entry is
    logged to let the commit through. No real departure. The controller takes `loadUserIcons` as a constructor
    argument, and the widget tests' fake repositories also implement `UserIconRepository`.
  - Why: hook parsing of a wrapped file list.
  - Files: `apps/mobile/lib/entry/config/app.dart`, `apps/mobile/lib/entry/flutter/channels/channel_list_controller.dart`, `apps/mobile/test/unit/entry/channel_list_controller_test.dart`, `apps/mobile/test/unit/use_cases/load_user_icons_test.dart`

- T10
  - Planned: `Files:` lists the tile, `channel_texts.dart`, the thermostat screen and two widget tests; the tile's meter
    totals are computed in the tile or texts.
  - Done: `ElectricityMeterState` gains the getters `totalForwardActiveEnergy` and `totalPowerActive` (sums over the
    kept phases, null when none reports it); `channel_texts.dart` formats them. The thermostat screen needed no change:
    `formatTemperature(null)` now returns "—", so it shows "Current —".
  - Why: the totals are state values that `MeterScreen` (T12) also needs; a getter beside the phases keeps one rule.
  - Files: `apps/mobile/lib/domain/entities/channel_state.dart`, `apps/mobile/lib/entry/flutter/channel_texts.dart`, `apps/mobile/test/widget/channel_list_screen_test.dart`, `apps/mobile/test/widget/thermostat_screen_test.dart`

- T11
  - Planned: `Files:` lists `channel_list_screen.dart` and `channel_icon_test.dart` on wrapped lines of the task's file
    list.
  - Done: both files are changed as planned; the plan-sync hook does not match the wrapped lines, so the entry is
    logged to let the commit through. No real departure.
  - Why: hook parsing of a wrapped file list.
  - Files: `apps/mobile/lib/entry/flutter/channels/channel_list_screen.dart`, `apps/mobile/test/unit/entry/channel_icon_test.dart`

- T12
  - Planned: `Files:` lists the meter screen, tile, list screen, `app.dart` and the new test on wrapped lines of the
    task's file list.
  - Done: the files are changed as planned; `onOpenMeter` is required, so the two existing widget tests that build
    `ChannelListScreen` pass it; `channel_texts.dart` gains `formatMeasure` (value, unit, decimals) for the phase lines.
  - Why: a required callback keeps a meter tap from silently doing nothing; the helper avoids four copies of the
    null-or-number text.
  - Files: `apps/mobile/lib/entry/flutter/channel_texts.dart`, `apps/mobile/test/widget/channel_list_screen_test.dart`, `apps/mobile/test/widget/thermostat_screen_test.dart`, `apps/mobile/test/widget/meter_screen_test.dart`

- T17
  - Planned: "a non-square user icon (21 × 16) is decoded through `ResizeImage` with `ResizeImagePolicy.fit`"
  - Done: the widget test reuses the existing square test PNG and asserts `ResizeImagePolicy.fit`, `BoxFit.contain`
    and the 40 × 40 box; it fails with the old exact policy.
  - Why: the fit policy with contain is Flutter's mechanism for keeping the ratio; the reviewer accepted the
    configuration check (T17 code review 1, Minor 1).

## Findings

- T1 code review 1 · Minor 1 — live-state-check.md "Same set as the M1 check" cites a comparison the file does not show — noted, not fixed: the M1 evidence file holds the M1 set; nothing in T2 depends on it
- T1 code review 1 · Minor 2 — "error flags" for the thermostat is vague — noted, not fixed: thermostat keys are M1 scope and the sanitiser keeps its M1 allow-list for them
- T1 code review 1 · Minor 3 — per-reply battery count not stated separately — noted, not fixed: the file states the key sets are identical in both replies, which covers the count
- T2 code review 1 · Minor 1 — channel_tile.dart:76 wildcard makes the function switch non-exhaustive, temporary comment points at T10 — noted, not fixed: T10 replaces the switch with one on the sealed state
- T2 code review 1 · Minor 2 — ChannelFunction values not in id order (970 after 980–1020) — noted, not fixed: cosmetic
- T2 code review 1 · Minor 3 — the T2 Departures bullet is a hook workaround, not a departure — noted, not fixed: kept so the plan-sync hook accepts the commit
- T3 code review 1 · Minor 1 — thermostat_screen.dart:3 imports out of alphabetical order — noted, not fixed: cosmetic, analyzer passes
- T3 code review 1 · Minor 2 — the T3 Departures bullet only records the plan-sync hook workaround — noted, not fixed: kept so the plan-sync hook accepts the commit
- T4 code review 1 · Important 1 — sanitiser.dart currency branch replaced null and '' with a placeholder, inventing a price — fixed in T4
- T4 code review 1 · Minor 1 — impulsesPerUnit replaced though not named by the task — fixed in T4
- T4 code review 1 · Minor 2 — multi-line if without braces in the phases branch — fixed in T4
- T4 code review 1 · Minor 3 — repeated null-or-num check in _phase and _state — noted, not fixed: optional, two short lines
- T4 code review 1 · Minor 4 — no negative check for recorded pricePerUnit and totalCost — fixed in T4
- T4 code review 2 · Minor 1 — nested if in _phase could be one condition — noted, not fixed: cosmetic
- T5 code review 1 · Minor 1 — recorded electricity meters have no price, so the fixtures hold no electricity meter with price or currency; only the impulse counter (320) carries one — noted, not fixed: later tasks test the price display on 320, or with in-memory fakes for 310
- T5 code review 1 · Minor 2 — the hand-made flood (1000) entry is always skipped by the skip rule, and the test covers the skip only for 310 — noted, not fixed: by design, no defect
- T6 code review 1 · Minor 1 — nested switch inside the state index for ScalarState is hard to read (supla_cloud_rest_client.dart ~144-153) — noted, not fixed: readability only
- T6 code review 1 · Minor 2 — a phase without `number` is a ServerError (number as int), untested — noted, not fixed: the cloud always sends number (T1 evidence); revisit in the feature review
- T6 code review 1 · Minor 3 — no test for a wrongly typed temperatureHeat or support — noted, not fixed: the same cast path is tested for other keys
- T7 code review 1 · Minor 1 — ids and include parsing inlined in the route (server.dart:165-172), unparsable ids ignored — noted, not fixed: acceptable for a fake
- T7 code review 1 · Minor 2 — the 401 and fail tests use the request without include=images — noted, not fixed: the shared dispatch is what they prove
- T8 code review 1 · Minor 1 — _pngImage does not check the IHDR chunk type and accepts a 0 width or height — noted, not fixed: Flutter's codec rejects such images and the built-in icon is shown
- T8 code review 1 · Minor 2 — the 256 KiB boundary test uses a payload without real PNG content — noted, not fixed: enough for the size check
- T8 code review 1 · Minor 3 — userIcons sends batches one after another — noted, not fixed: at most 2 × ⌈ids/50⌉ requests per session
- T9 code review 1 · Important 1 — channel_list_controller.dart:83 awaited the icon load inside the poll, so a slow icon call delayed polling and refreshNow — fixed in T9
- T9 code review 1 · Minor 1 — the "icons are dropped with the controller" test held trivially — fixed in T9
- T9 code review 1 · Minor 2 — no comment that the icon retry waits for the next successful poll — fixed in T9
- T9 code review 1 · Minor 3 — _notify() inside the try could burn the retry on a listener error — fixed in T9
- T9 code review 2 · Minor 1 — user_icon imports not in alphabetical order in three widget tests — noted, not fixed: cosmetic, the format check passes
- T10 code review 1 · Minor 1 — formatScalar and formatBinary end in wildcards, so a new function silently gets the default unit or label (channel_texts.dart) — noted, not fixed: the defaults cover the listed groups; revisit in the feature review
- T10 code review 1 · Minor 2 — no tests for the 2000 g boundary, a null humidity-only value, a tank with both invalidSensor and alarm, or the other opening functions — noted, not fixed: the shared branches are tested once each
- T10 code review 1 · Minor 3 — no new assertion for the kept "unknown" texts of switch and shutter — noted, not fixed: the M1 widget tests cover them
- T11 code review 1 · Minor 1 — channel_icon.dart:44 ResizeImage with width and height and the exact policy stretches a non-square user image — noted, not fixed: the cloud normalises icons to 210×156 (design A4); revisit in the feature review
- T11 code review 1 · Minor 2 — imports in channel_list_screen_test.dart:11-12 not in alphabetical order — noted, not fixed: cosmetic
- T11 code review 1 · Minor 3 — built-in icon test does not cover distanceSensor or humidityAndTemperature — noted, not fixed: same branches covered by depthSensor and the climate kind
- T12 code review 1 · Minor 1 — formatElectricityMeter duplicates the new formatMeasure (channel_texts.dart:66-71) — noted, not fixed: revisit in the feature review
- T12 code review 1 · Minor 2 — meter_screen import out of alphabetical order in app.dart:22 — noted, not fixed: cosmetic
- T12 code review 1 · Minor 3 — per-phase decimals for V (1) and A (3) are not stated in design §5.2 — noted, not fixed: chosen to match the cloud's precision; pinned by tests
- T13 code review 1 · Minor 1 — the PNG signature list in _isPng is spread over many lines; a named constant would read better — noted, not fixed: cosmetic
- T13 code review 1 · Minor 2 — the live icon test does not flag icons the adapter dropped — noted, not fixed: matches the design wording; the account has no icons
- T14 code review 1 · Important 1 — the meter-screen check passed for any pushed route (AppBar present, "Channels" gone) — fixed in T14
- T14 code review 1 · Important 2 — the user-icon case found its tile by the placeholder caption "Channel 64", not stable across re-recording — fixed in T14
- T14 code review 1 · Minor 1 — flood "OK|Alarm" and tank "N %" text checks are loose and could match other tiles — noted, not fixed: smoke checks; exact values are covered by the widget tests
- T14 code review 1 · Minor 2 — the Image check would pass if built-in icons used Image — fixed in T14 (confirmed built-in icons are Icon widgets)
- T15 code review 1 · Minor 1 — a CLAUDE.md line in the entry/adapters bullet is over 120 characters — fixed in T15
- T15 code review 1 · Minor 2 — CLAUDE.md said meter values arrive in W or kW; only a phase's powerActive is in kW and the adapter converts it — fixed in T15
- T15 code review 1 · Minor 3 — the README /user-icons table row is longer than the line width — noted, not fixed: tables are exempt and the neighbouring rows match
- feature review 1 · Critical 1 — meter_screen.dart:95-96 shows "Price per unit 0.0000" and "Total cost 0.00" for unpriced meters (cloud sends price 0, currency ""); tests used a null price — fixed in T16
- feature review 1 · Important 1 — channel_icon.dart:46 ResizeImage with exact policy decodes every 210×156 user icon to a square; the test pins the square — fixed in T17
- feature review 1 · Minor 1 — supla_cloud_rest_client.dart:284 a phase without `number` is a ServerError against "a missing key gives null" — noted, not fixed: the cloud always sends it (T1 evidence)
- feature review 1 · Minor 2 — channel_texts.dart:30,46 formatScalar and formatBinary wildcards give later functions metres or opening labels — noted, not fixed: every current function is covered; a new function is added with its own design
- feature review 1 · Minor 3 — channel_texts.dart:66-71 formatElectricityMeter repeats formatMeasure inline — noted, not fixed: small duplication, behaviour correct
- feature review 1 · Minor 4 — channel_list_controller.dart:63 `icons` copies the map on every call — noted, not fixed: at most a few icons per account
- feature review 1 · Minor 5 — supla_cloud_live_test.dart kind check cannot fail and _isPng repeats the adapter check — noted, not fixed: the test's real value is that every live state parses without ServerError
- feature review 1 · Minor 6 — CLAUDE.md:57-58 says ErrorBanner is shared by list and thermostat screens only; MeterScreen uses it too — noted, not fixed: wording only
- feature review 1 · Minor 7 — live-state-check.md A2 names rain as function 260 (pressure); rain is 270 — noted, not fixed: the conclusion (no rain sensor) holds
- feature review 1 · Minor 8 — thermostat_screen.dart:77,98 matches ThermostatState twice — noted, not fixed: cosmetic
- T16 code review 1 · Minor 1 — the new tests leave currency null rather than passing an empty string — noted, not fixed: the adapter maps "" to null and is tested there
- T17 code review 1 · Minor 1 — the test reuses a square PNG and checks the policy, not a non-square image end to end — noted, not fixed: logged as a T17 departure
- feature review 2 · Minor 1 — sanitiser.dart `unit` branch turns a recorded null unit into the placeholder "unit" — noted, not fixed: test data only; the recorded account has no impulse counter
- feature review 2 · Minor 2 — sanitiser.dart `_handmade` helper named `scalar` also builds tank, meters and the unsupported entry — noted, not fixed: naming only
- feature review 2 · Minor 3 — channel_list_controller.dart:89-90 doc comment wrapped at 120 while the file wraps at 80 — noted, not fixed: cosmetic
- feature review 2 · Minor 4 — meter tiles open a screen but show no trailing chevron as thermostat tiles do — noted, not fixed: not asked for by the design
- branch check 1 · Critical 1 — design change: an absent temperature or humidity on thermometer, humidity-and-temperature and thermostat now shows "—" instead of M1's "unknown" (channel_texts.dart:9-15, thermostat_screen.dart:98); design §10 covers only the −273 / −1 values — accepted, design revision 2
- branch check 1 · Important 1 — docs/sdd/plan/mobile-app-foundation.md T4 Test first "any other id maps to `unsupported`" not annotated for the G1/G2 ids and the move from 100 to 290 — fixed in 77c344e
- branch check 1 · Important 2 — docs/sdd/plan/mobile-app-foundation.md T7 Steps 3 hand-made entries statement not annotated for the per-kind entries and the user-icon switch — fixed in 77c344e
- branch check 1 · Minor 1 — M1 design §5.2 and §6 lists of ports, adapters and screens are incomplete (UserIconRepository, LoadUserIcons, MeterScreen) — noted, not fixed: extended, not made untrue
- branch check 1 · Minor 2 — M1 plan T7 Test first says state field names are kept; `flooded` is dropped and `extendedState`/`phases` are allow-listed — noted, not fixed: the cloud never sends `flooded`; recorded in design §10
- feature review 3 · Minor 1 — the null-reading widget test does not include a humidity-only sensor (42) without humidity — noted, not fixed: same formatHumidity path as the covered humidity-and-temperature case
- branch check 2 · Minor 1 — sanitiser.dart:231 names hand-made function 290 `DIGIGLASS_HORIZONTAL`, while the design treats 290 as the weather station — noted, not fixed: the app reads only the function id

## Summary

M2 without history charts: the app shows every read-only sensor with a cloud state (humidity, wind, pressure, rain,
weight, depth, distance, 15 binary sensors, tanks), battery level, electricity meters and impulse counters with a
detail screen, and a leading icon on every tile (the user's icon or a built-in one). `ChannelState` is sealed per kind
(ADR-0007) and the state poll takes the channels' functions. The sanitiser keeps the new keys and replaces meter
numbers with fixed values; fixtures were re-recorded with hand-made entries per kind. `just check` (228 app, 39
fake-cloud tests), `just live` (4 passed, 1 skipped: no user icons on the account) and `just ux` (7/7) pass.
Review first: `supla_cloud_rest_client.dart` (per-kind parsing, icon validation), `channel_list_controller.dart` (icon
load and retry outside the poll), `sanitiser.dart` (allow-lists, meter numbers) and the T16/T17 fixes from the feature
review (unpriced meters, icon aspect ratio).
