# Review — ux-refresh

Status: done
Reads: docs/sdd/plan/ux-refresh.md

## Departures

- T1
  - Planned: the `Files:` line, which wraps over several lines and lists the golden tests, the guard test and the
    justfile
  - Done: nothing departs; the files are the ones the task lists, on wrapped lines
  - Why: the plan-sync hook reads only the first path of a wrapped `Files:` line
  - Files: `apps/mobile/test/goldens/error_banner_golden_test.dart`, `apps/mobile/test/goldens/history_chart_golden_test.dart`, `apps/mobile/test/unit/golden_fixture_guard_test.dart`, `justfile`
- T2
  - Planned: the `Files:` line, which wraps over several lines, with the goldens as the directory `test/goldens/`
  - Done: nothing departs from the task; one shared helper `themed.dart` was added inside `test/goldens/` to wrap the
    golden scenarios in the light and dark theme
  - Why: the plan-sync hook reads only the first path of a wrapped `Files:` line; the helper avoids repeating the
    theme wrapper in each golden test
  - Files: `apps/mobile/lib/entry/flutter/ui/theme.dart`, `apps/mobile/lib/entry/config/app.dart`, `apps/mobile/lib/entry/flutter/meters/meter_screen.dart`, `apps/mobile/lib/entry/flutter/history/history_chart.dart`, `apps/mobile/test/unit/entry/theme_test.dart`, `apps/mobile/test/widget/app_test.dart`, `apps/mobile/test/goldens/themed.dart`
- T3
  - Planned: `temperatureTint(double? celsius, ColorScheme)` (design §5.2)
  - Done: `temperatureTint(double? celsius)` without the `ColorScheme` parameter (the plan's signature)
  - Why: the stops are fixed constants, so the scheme is not needed
  - Files: `apps/mobile/lib/entry/flutter/ui/temperature_tint.dart`, `apps/mobile/test/unit/entry/temperature_tint_test.dart`, `docs/sdd/evidence/ux-refresh/goldens-check.md`
- T4
  - Planned: the `Files:` line, which wraps over several lines, with `channel_texts.dart`, `history_screen.dart` and
    `channel_texts_test.dart`
  - Done: nothing departs from the task; `channel_tile.dart` calls `tileValueText` in place of its removed `_value()`,
    because step 1 moves that logic and the tile must keep working until T8
  - Why: the plan-sync hook reads only the first path of a wrapped `Files:` line; the tile edit follows from step 1
  - Files: `apps/mobile/lib/entry/flutter/channel_texts.dart`, `apps/mobile/lib/entry/flutter/history/history_screen.dart`, `apps/mobile/lib/entry/flutter/channels/channel_tile.dart`, `apps/mobile/test/unit/entry/channel_texts_test.dart`
- T5
  - Planned: the `Files:` line, which wraps over several lines
  - Done: nothing departs from the task; the files are the ones the task lists, on wrapped lines
  - Why: the plan-sync hook reads only the first path of a wrapped `Files:` line
  - Files: `apps/mobile/lib/entry/flutter/ui/channel_screen.dart`, `apps/mobile/lib/entry/flutter/thermostat/thermostat_screen.dart`, `apps/mobile/lib/entry/flutter/meters/meter_screen.dart`, `apps/mobile/lib/entry/flutter/history/history_screen.dart`, `apps/mobile/test/widget/channel_screen_test.dart`
- T8
  - Planned: the Patrol steps of the task, with finder moves only
  - Done: the offline-switch Patrol test walks the list and counts disabled switches, enabled switches and "offline"
    texts; a `_toTop` helper before `scrollTo` in the sensors-and-meter test and the meter-history test
  - Why: the lazy card grid builds fewer cards at a time, so the old "two visible switches" wait and `scrollTo` from a
    scrolled position no longer work
  - Files: `apps/mobile/patrol_test/app_test.dart`
- T8 (wrapped `Files:`)
  - Planned: the `Files:` line, which wraps over several lines
  - Done: the files are the ones the task lists, on wrapped lines
  - Why: the plan-sync hook reads only the first path of a wrapped `Files:` line
  - Files: `apps/mobile/lib/entry/flutter/channels/channel_list_screen.dart`, `apps/mobile/lib/entry/flutter/channels/channel_tile.dart`, `apps/mobile/test/widget/channel_list_screen_test.dart`, `apps/mobile/patrol_test/app_test.dart`
- T9 (wrapped `Files:`)
  - Planned: the `Files:` line, which wraps over several lines
  - Done: the files are the ones the task lists, on wrapped lines
  - Why: the plan-sync hook reads only the first path of a wrapped `Files:` line
  - Files: `apps/mobile/lib/entry/flutter/ui/temperature_dial.dart`, `apps/mobile/test/unit/entry/temperature_dial_test.dart`, `apps/mobile/test/widget/temperature_dial_test.dart`
- T10 (wrapped `Files:`)
  - Planned: the `Files:` line, which wraps over several lines
  - Done: the files are the ones the task lists, on wrapped lines
  - Why: the plan-sync hook reads only the first path of a wrapped `Files:` line
  - Files: `apps/mobile/lib/entry/flutter/thermostat/thermostat_screen.dart`, `apps/mobile/test/widget/thermostat_screen_test.dart`

- T11 (wrapped `Files:`)
  - Planned: the `Files:` line, which wraps over several lines
  - Done: the files are the ones the task lists, on wrapped lines
  - Why: the plan-sync hook reads only the first path of a wrapped `Files:` line
  - Files: `apps/mobile/lib/entry/flutter/meters/meter_screen.dart`, `apps/mobile/test/widget/meter_screen_test.dart`

- T12 (wrapped `Files:`)
  - Planned: the `Files:` line, which wraps over several lines
  - Done: the files are the ones the task lists, on wrapped lines; `history_controller.dart` gained a public `now`
    getter holding the time of its last chart build, and `test/goldens/history_chart_golden_test.dart` passes a fixed `now`
  - Why: the plan-sync hook reads only the first path of a wrapped `Files:` line; `HistoryScreen` needs the clock
    to pass `now` to the chart
  - Files: `apps/mobile/lib/entry/flutter/history/history_chart.dart`, `apps/mobile/lib/entry/flutter/history/history_screen.dart`, `apps/mobile/lib/entry/flutter/history/history_controller.dart`, `apps/mobile/test/widget/history_screen_test.dart`, `apps/mobile/test/unit/entry/history_chart_test.dart`, `apps/mobile/test/goldens/history_chart_golden_test.dart`, `apps/mobile/test/goldens/goldens/ci/history_chart.png`, `apps/mobile/test/unit/entry/history_controller_test.dart`
- T13 (wrapped `Files:`)
  - Planned: the `Files:` line, which wraps over several lines
  - Done: the files are the ones the task lists, on wrapped lines; the golden image is `test/goldens/goldens/ci/error_banner.png`
  - Why: the plan-sync hook reads only the first path of a wrapped `Files:` line
  - Files: `apps/mobile/lib/entry/flutter/sign_in/sign_in_screen.dart`, `apps/mobile/lib/entry/flutter/error_banner.dart`, `apps/mobile/test/widget/sign_in_screen_test.dart`, `apps/mobile/test/goldens/goldens/ci/error_banner.png`
- T14 (wrapped `Files:`)
  - Planned: the `Files:` line, which wraps over several lines; a fix goes in the widget concerned
  - Done: the new test file, plus two widget fixes the guidelines forced: the card's caption node now carries the tap
    action and a button flag (the `InkWell` is excluded from semantics) so the tappable card has a label, and the
    thermostat stepper buttons got tooltips ("Lower target", "Raise target") as their labels
  - Why: the plan-sync hook reads only the first path of a wrapped `Files:` line; `labeledTapTargetGuideline` failed
    on the cards and the stepper. The offline alarm and tank-warning cards pass `textContrastGuideline`, so no colour
    fix was needed
  - Files: `apps/mobile/test/widget/accessibility_test.dart`, `apps/mobile/lib/entry/flutter/ui/channel_card.dart`, `apps/mobile/lib/entry/flutter/thermostat/thermostat_screen.dart`
- T15 (wrapped `Files:`)
  - Planned: the `Files:` line, which wraps over several lines
  - Done: the files are the ones the task lists, on wrapped lines
  - Why: the plan-sync hook reads only the first path of a wrapped `Files:` line
  - Files: `apps/mobile/test/goldens/screens_golden_test.dart`, `apps/mobile/test/goldens/goldens/ci/list.png`, `apps/mobile/test/goldens/goldens/ci/thermostat.png`, `apps/mobile/test/goldens/goldens/ci/meter.png`, `apps/mobile/test/goldens/goldens/ci/history.png`, `apps/mobile/test/goldens/goldens/ci/sign_in.png`, `docs/sdd/evidence/ux-refresh/goldens-check.md`

- T18
  - Planned: the `Files:` line, which wraps over several lines
  - Done: nothing departs from the task; the files are the ones the task lists, on wrapped lines
  - Why: the plan-sync hook reads only the first path of a wrapped `Files:` line
  - Files: `apps/mobile/lib/entry/flutter/channel_texts.dart`, `apps/mobile/lib/entry/flutter/channels/channel_list_controller.dart`, `CLAUDE.md`

## Findings

- T1 code review 1 · Minor 1 — golden_fixture_guard_test.dart:10: matches any quoted text containing "fixtures" (could flag a made-up caption) and misses a path built by concatenation — noted, not fixed: acceptable for U1 as the task states it
- T1 code review 1 · Minor 2 — goldens-check.md: the CI half of A1 was open at review time — fixed in T1
- T2 code review 1 · Minor 1 — theme_test.dart:30-33: the segmented-button and chip test only checks `isNotNull` — noted, not fixed: the goldens show the themed controls
- T2 code review 1 · Minor 2 — theme.dart:21: the chip shape's 8 dp corners are not in design §5.1 — noted, not fixed: a styling detail within "ChipThemeData"
- T3 code review 1 · Minor 1 — temperature_tint_test.dart:41-56: each ramp is tested at one point and the edges at 20.9 and 21.1 °C are not pinned — noted, not fixed: the reviewer traced the branch edges and they are correct
- T5 code review 1 · Minor 1 — thermostat_screen.dart: no blank line after the `channelId` getter, and the `ui/channel_screen.dart` import sits before `channel_texts.dart` — noted, not fixed: style only, format and analyze pass
- T5 code review 1 · Minor 2 — channel_screen_test.dart: `FakeRepo` likely copies fakes from other widget tests — noted, not fixed: widget tests keep their own small fakes today
- T5 code review 1 · Minor 3 — channel_screen_test.dart: the refresh count proves the call after the first frame but not that it happens exactly once — noted, not fixed: acceptable, as the reviewer judged
- T6 code review 1 · Minor 1 — channel_icon_test.dart: the decode-error fallback is tested only in light mode — noted, not fixed: the task asks only that the fallback stay unchanged
- T6 code review 1 · Minor 2 — channel_icon.dart: the backdrop `DecoratedBox` has no padding — noted, not fixed: checked visually in the T15 goldens
- T7 code review 1 · Important 1 — design change: channel_card.dart:79-81 gives an offline channel in alarm (flood, no-liquid, container level, tank) the muted offline style instead of `errorContainer`; design §5.3 does not settle offline versus alarm, and threat U3 asks that alarm states stay visible — accepted, design revision 2
- T7 code review 1 · Minor 1 — channel_card_test.dart: "one card per kind in light and dark" is only partly covered (icon, battery and text styles asserted for the thermostat; meters and humidity-and-temperature in light only) — noted, not fixed: the T15 goldens cover every kind in both themes
- T7 code review 1 · Minor 2 — channel_card_test.dart: the "attention wins over tint" half tested a case that cannot occur — fixed in T7
- T7 code review 1 · Minor 3 — channel_card.dart:105-117: the top row could overflow in a 160 dp card — fixed in T7
- T7 code review 1 · Minor 4 — channel_card.dart:143-144: the action error used `scheme.error` on tinted and container backgrounds — fixed in T7
- T7 code review 1 · Minor 5 — the tests were not run red first — noted, not fixed: the new file's assertions fail without `ChannelCard`
- T7 code review 2 · Minor 1 — channel_card.dart:96: an offline alarm or warning card draws its value in `onSurfaceVariant` on `errorContainer` / `tertiaryContainer` — noted, not fixed: the T14 text-contrast guideline covers an offline alarm card and fixes it there if it fails
- T8 code review 1 · Important 1 — review.md T8 Departures bullet said nothing departs while listing two Patrol test changes — fixed in T8
- T8 code review 1 · Minor 1 — patrol_test/app_test.dart:~170-188: the offline-switch test used a fixed 12 s pump and 60 unconditional drags — fixed in T8
- T8 code review 1 · Minor 2 — channel_list_screen.dart: cards inside rebuilt rows are keyed on the card, not on the `Expanded`, so a moved channel remounts — noted, not fixed: cards are stateless
- T8 code review 1 · Minor 3 — channel_list_screen.dart: the trailing `Spacer` padding adds a branch — noted, not fixed: commented and correct
- T8 code review 1 · Minor 4 — channel_list_screen_test.dart:~413: the card id is recomputed with `indexOf` in each iteration — noted, not fixed: test clarity only
- T9 code review 1 · Minor 1 — temperature_dial.dart:57-60: a tap or drag anywhere in the square except the central 20 % counts, not only on the arc — noted, not fixed: nothing is sent before Confirm (U2), so a wider hit area is harmless
- T9 code review 1 · Minor 2 — temperature_dial.dart:22,26: a range with min == max gave NaN angles — fixed in T9
- T9 code review 1 · Minor 3 — temperature_dial.dart:75-84: an inactive dial still announced an adjustable slider — fixed in T9
- T9 code review 1 · Minor 4 — dial tests miss a 10.5–24 range, no-target semantics and a widget test of the bottom gap — noted, not fixed: the range and no-target cases were added in T9's fix; the gap is covered by the unit test
- T9 code review 2 · Minor 1 — temperature_dial_test.dart: `isEnabled.name == 'isFalse'` is fragile against Flutter API changes — noted, not fixed: workaround for a type only reachable through a `src` import
- T10 code review 1 · Minor 1 — thermostat_screen_test.dart: no test that a dial tap followed by − / + steps from the dial's value — noted, not fixed: both paths write and read the same `_chosen` target
- T10 code review 1 · Minor 2 — thermostat_screen_test.dart: the offline test checks only the dial's `enabled` flag, and the no-target dial is not tested at screen level — noted, not fixed: T9's dial tests cover the inactive dial
- T10 code review 1 · Minor 3 — thermostat_screen.dart:~87: the tint-or-offline card colour logic duplicates `channel_card.dart:92` — noted, not fixed: small; left for the feature review to judge
- T11 code review 1 · Minor 1 — meter_screen_test.dart: nothing asserts the card around the impulse counter's Value and Counter lines — noted, not fixed: the T15 meter golden shows it
- T11 code review 1 · Minor 2 — review.md: the T11 Departures bullet was appended after the Summary — fixed in T11
- T12 code review 1 · Important 1 — history_chart_golden_test.dart:10,40: the regenerated bar golden showed no bars, as its data was not on local slot starts — fixed in T12
- T12 code review 1 · Important 2 — no widget test that the bar tooltip shows `formatHistoryAmount` without "Total" — fixed in T12
- T12 code review 1 · Minor 1 — history_chart.dart: the `HistoryChartView` doc comment exceeded 80 columns and the `now` field comment repeated it — fixed in T12
- T12 code review 1 · Minor 2 — history_chart_test.dart: tests named "equal the bucket starts" checked only containment — fixed in T12
- T12 code review 1 · Minor 3 — history_chart.dart `_bars`: `slots.contains` and `indexOf` are O(n²) over at most 31 slots — noted, not fixed: harmless at this size
- T12 code review 1 · Minor 4 — `HistoryController.now` re-read the clock, so the axis could end after the data — fixed in T12
- T13 code review 1 · Minor 1 — sign_in_screen_test.dart: the card test does not check centring, so `Center` and `maxWidth: 480` could go unnoticed — noted, not fixed: the T15 sign-in golden shows the layout
- T13 code review 1 · Minor 2 — sign_in_screen.dart: the card content nests about ten levels deep — noted, not fixed: split into a helper at the next sign-in change
- T13 code review 1 · Minor 3 — sign_in_screen.dart: the inline error text uses `colorScheme.error` — noted, not fixed: it sits on the card surface, where `error` is the right role; T14 checks its contrast
- T14 code review 1 · Important 1 — channel_card.dart:107-139: the card tap moved to the caption semantics node with no test, so dropping `onTap` would pass the tap-target guideline vacuously — fixed in T14
- T14 code review 1 · Minor 1 — accessibility_test.dart: `_channels8` was oddly named and declared after `main` — fixed in T14
- T14 code review 1 · Minor 2 — thermostat_screen.dart: the new tooltips "Lower target" / "Raise target" are untested — noted, not fixed: no finder collides and the guideline test covers the stepper
- T14 code review 1 · Minor 3 — the guideline checks run for every screen in light and dark at 360 dp, as A3 and §5.7 ask — noted, not fixed: confirmation, no action
- T15 code review 1 · Minor 1 — history.png: the 24 h bar golden cannot confirm 25 slots by eye (the 12:00 slot is empty) — noted, not fixed: history_chart_test.dart asserts 25 slots for 24 h
- T15 code review 1 · Minor 2 — the implementer's report called the offline flood and tank cards "muted"; the golden shows them in their attention colours as revision 2 says — noted, not fixed: report wording only, not in any committed text
- T15 code review 1 · Minor 3 — screens_golden_test.dart:1-3: imports out of order — noted, not fixed: style only, format passes
- T15 code review 1 · Minor 4 — screens_golden_test.dart:~345-346: two `late HistoryController` fields could be locals — noted, not fixed: test style only
- T15 code review 1 · Minor 5 — CI goldens draw text as blocks, so wording is not checked by eye — noted, not fixed: by design (ADR-0011); widget tests check texts
- T16 code review 1 · Minor 1 — patrol_test/app_test.dart:~196-201: the second `/_control/fail` delay is armed after a real 300 ms wait, a race with a wide margin; the sturdy fix is a method filter on `/_control/fail` — noted, not fixed: passed in both runs; a fake-cloud filter is outside this feature
- T16 code review 1 · Minor 2 — the dial Patrol test does not assert the temperature sent on Confirm — noted, not fixed: thermostat_screen_test.dart asserts exactly one `SetTemperature` with the dial's value
- T16 code review 1 · Minor 3 — the final `find.text(newTarget)` also matches the dial's chosen target before Confirm; "pending" clearing is what proves the refresh matched — noted, not fixed: the pending check covers it
- T16 code review 1 · Minor 4 — the arc tap radius (`shortestSide / 2 - 14`) and `split(' ')[1]` parsing are brittle — noted, not fixed: same style as the other Patrol tests
- T17 code review 1 · Minor 1 — CLAUDE.md:69: the history screen still "opens from climate tiles" — noted, not fixed: left for the feature review, which checks CLAUDE.md as a whole
- feature review 1 · Important 1 — channel_texts.dart:18 and channel_list_controller.dart:108: comments still name the removed channel tile — fixed in T18
- feature review 1 · Important 2 — channel_texts.dart:156: a new comment says "as before", a history reference — fixed in T18
- feature review 1 · Minor 1 — thermostat_screen.dart:31,166-167: `_step` / `_snap` and the range record type repeat the dial's — fixed in T19
- feature review 1 · Minor 2 — thermostat_screen.dart:90-96 and channel_card.dart:86-93: the tint-or-offline card colour is written twice — fixed in T19
- feature review 1 · Minor 3 — channel_list_screen.dart:139 and channel_card.dart:175: the shutter test is written twice — fixed in T19
- feature review 1 · Minor 4 — channel_texts.dart:73-78: the electricity meter value line and the card texts use separate code paths — fixed in T19
- feature review 1 · Minor 5 — CLAUDE.md:15,66,69: "climate tiles", "climate and thermostat cards" and a `just check` bullet without goldens — fixed in T18
- feature review 1 · Minor 6 — design §11 row and the sensors-meters-icons.md:174-175 note say offline cards are muted; since revision 2 offline alarm and warning cards keep their colours — noted, not fixed: approved texts are not rewritten; the branch check judges the note
- feature review 1 · Minor 7 — channel_icon.dart:61: `iconBackdrop()` builds a light `ThemeData` on every dark user-icon build — fixed in T19
- feature review 1 · Minor 8 — history_screen.dart:151: `kind!` after a pattern that could bind the value — noted, not fixed: style only
- feature review 1 · Minor 9 — commit subjects in the range are noun phrases rather than imperative — noted, not fixed: history is not rewritten
- T18 code review 1 · Minor 1 — review.md: the T18 departure's `Files:` line is over 120 characters — noted, not fixed: the plan-sync hook needs the files on one line
- T18 code review 1 · Minor 2 — CLAUDE.md UI kit bullet: a short line after the rewrap — noted, not fixed: cosmetic
- feature review 2 · Minor 1 — channel_texts.dart:149: "primary and secondary text joined by a comma" holds only for kinds with a secondary line — noted, not fixed: the code is clear and the comment covers the joined case
- feature review 2 · Minor 2 — T19's wrapped `Files:` line has no plan-sync departure bullet — noted, not fixed: the hook accepted the T19 commit, so none was needed
- feature review 2 · Minor 3 — round-1 Minors 6, 8 and 9 carried over — noted, not fixed: as logged in round 1
- branch check 1 · Important 1 — missed annotation: docs/sdd/design/sensors-meters-icons.md §5.2 note says offline cards use a muted style; since revision 2 offline alarm and warning cards keep their attention colours — fixed in T20
- branch check 1 · Minor 1 — justfile:5,10 run app tests with `TZ=Europe/Warsaw`, not recorded in design §10 or §6 — fixed in T20
- branch check 1 · Minor 2 — thermostat_screen.dart:~243-255: the − / + tooltips add a long-press tooltip; design §5.4 says the buttons are unchanged in behaviour — noted, not fixed: taps are unchanged; logged as a T14 departure
- branch check 1 · Minor 3 — design §10 has no revision-2 entry for the offline-alarm change — noted, not fixed: §10 "Card colours" covers the behaviour against pre-feature code
- branch check 2 · Minor 1 — the thermostat tooltips and the missing revision-2 §10 entry still stand as logged in round 1 — noted, not fixed: neither makes an approved statement untrue

## Summary

UX refresh of the Ostoja app, inspired by tado's patterns without copying them. It adds an Ostoja UI kit in
`lib/entry/flutter/ui/` (ADR-0010):
- a teal theme in light and dark that follows the system;
- room sections with a two- or three-column card grid (`ChannelCard`);
- a cool-to-warm tint by measured temperature;
- alarm and warning card colours that win over offline (design revision 2);
- a hand-drawn thermostat dial with TalkBack actions, with − / + and Confirm kept;
- restyled meter, history and sign-in screens;
- a history axis over the chosen range, with fixed bar slots;
- a shared `ChannelScreenState`.

Tests:
- keys and semantics replace widget-type finders;
- accessibility guideline tests run on five screens in both themes;
- `alchemist` goldens cover five screens in both themes (ADR-0011) and run in `just check` (about 15 s);
- `just ux` passed 10/10 in light and dark.

A PR reviewer should look first at:
- the card's attention and offline colour rules (`ui/channel_card.dart`, `ui/temperature_tint.dart`);
- the dial's gestures and semantics, and that only Confirm sends (`ui/temperature_dial.dart`, threat U2);
- the golden images under `apps/mobile/test/goldens/goldens/ci/`;
- the Patrol dial test's 300 ms timing (T16 Minor 1).
