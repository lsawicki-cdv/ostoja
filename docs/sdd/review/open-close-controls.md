# Review — open-close-controls

Status: done
Reads: docs/sdd/plan/open-close-controls.md

## Departures

- T1 (hook)
  - Planned: the T1 `Files:` line, wrapped over several lines, lists these files
  - Done: all of them are changed as planned; none is outside the plan
  - Why: the plan-sync hook reads only the first path of a wrapped `Files:` line
  - Files: `apps/mobile/lib/domain/entities/channel_action.dart`, `apps/mobile/lib/entry/adapters/supla_cloud_rest_client.dart`, `apps/mobile/lib/entry/flutter/pending_tracker.dart`, `apps/mobile/test/unit/domain/channel_action_test.dart`, `apps/mobile/test/unit/entry/pending_tracker_test.dart`, `apps/mobile/test/integration/supla_cloud_rest_client_test.dart`
- T2 (hook)
  - Planned: the T2 `Files:` line, wrapped over several lines, lists these files
  - Done: all of them are changed as planned; none is outside the plan
  - Why: the plan-sync hook reads only the first path of a wrapped `Files:` line
  - Files: `apps/mobile/lib/domain/entities/channel_state.dart`, `apps/mobile/lib/domain/entities/state_kind.dart`, `apps/mobile/lib/entry/flutter/channel_texts.dart`, `apps/mobile/lib/entry/flutter/icons/channel_icon.dart`, `apps/mobile/lib/entry/flutter/ui/channel_card.dart`, `apps/mobile/test/live/supla_cloud_live_test.dart`, `apps/mobile/test/unit/domain/channel_function_test.dart`, `apps/mobile/test/unit/domain/channel_state_test.dart`, `apps/mobile/test/unit/entry/channel_icon_test.dart`, `apps/mobile/test/unit/entry/channel_texts_test.dart`, `apps/mobile/test/widget/channel_card_test.dart`
- T3 (hook)
  - Planned: the T3 `Files:` line, wrapped over several lines, lists these files
  - Done: all of them are changed as planned; none is outside the plan
  - Why: the plan-sync hook reads only the first path of a wrapped `Files:` line
  - Files: `apps/mobile/lib/entry/flutter/channels/channel_list_screen.dart`, `apps/mobile/lib/entry/flutter/covers/cover_screen.dart`, `apps/mobile/lib/entry/flutter/lights/light_screen.dart`, `apps/mobile/lib/entry/flutter/thermostat/thermostat_screen.dart`, `apps/mobile/test/widget/channel_list_screen_test.dart`, `apps/mobile/test/widget/confirm_action_test.dart`, `apps/mobile/test/widget/cover_screen_test.dart`
- T3 fix (hook)
  - Planned: the T3 `Files:` line, wrapped over several lines, lists these files
  - Done: all of them are changed as planned; none is outside the plan
  - Why: the plan-sync hook reads only the first path of a wrapped `Files:` line
  - Files: `apps/mobile/test/widget/light_screen_test.dart`, `apps/mobile/test/widget/thermostat_screen_test.dart`
- T5 (hook)
  - Planned: the T5 `Files:` line, wrapped over several lines, lists these files
  - Done: all of them are changed as planned; none is outside the plan
  - Why: the plan-sync hook reads only the first path of a wrapped `Files:` line
  - Files: `packages/supla_fake_cloud/fixtures/channels.json`, `packages/supla_fake_cloud/fixtures/states.json`, `packages/supla_fake_cloud/test/sanitiser_test.dart`, `packages/supla_fake_cloud/test/server_test.dart`

- T6 (hook)
  - Planned: the T6 `Files:` line, wrapped over several lines, lists these files
  - Done: all of them are changed as planned; none is outside the plan
  - Why: the plan-sync hook reads only the first path of a wrapped `Files:` line
  - Files: `CLAUDE.md`, `apps/mobile/patrol_test/app_test.dart`
- T6 (dialog golden)
  - Planned: the confirmation dialog over the list is an alchemist golden
  - Done: `confirm_dialog.png` comes from a plain `testWidgets` with `matchesGoldenFile`; the list goldens stay alchemist
  - Why: alchemist's wrapper navigator has no Material localizations, so `showDialog` fails under it
- T7
  - Planned: "`OPEN`, `CLOSE` and `OPEN_CLOSE` on a lock (10 or 90) whose state is given `hi` true answer 202 and leave
    `hi` true"
  - Done: the test calls `CloudState.apply` directly with the lock's `possibleActions` widened to the three actions
    and checks that each call succeeds and `hi` stays true; no HTTP 202 is asserted
  - Why: the fixture locks list only `OPEN`, so `CLOSE` and `OPEN_CLOSE` would answer 400 over HTTP before the code
    under test runs

## Findings

- T1 code review 1 · Minor 1 — the implementer did not observe the tests fail before the code; the new kinds and
  classes would not compile without the change, so red is implied — noted, not fixed: no effect on the result
- T1 code review 1 · Minor 2 — `pending_tracker_test.dart` puts the `BinaryState` on a `powerSwitch` channel, as the
  task says; the valve rule is tested in T2 — noted, not fixed: matches the task text
- T2 code review 1 · Minor 1 — `channel_texts.dart` valve `cardSecondary` uses a nested ternary chain that would read
  more simply as an if-chain; it is correct — noted, not fixed: style only
- T3 code review 1 · Important 1 — the light and thermostat screen tests did not assert that no dialog appears, as
  the task's Test first asks — fixed in T3
- T3 code review 1 · Minor 1 — the confirm-then-act body is repeated in the list, cover, light and thermostat screens;
  a shared helper would be simpler if more screens come — noted, not fixed: the design names each call site
- T3 code review 1 · Minor 2 — `actionLabel` also labels kinds that are never confirmed ("Turn on", "Set light"),
  needed for an exhaustive switch — noted, not fixed: required by the exhaustive switch
- T3 code review 1 · Minor 3 — the repeat guard is a top-level set that persists across widget tests; a test leaving
  a dialog open could leak into the next — noted, not fixed: the guard is cleared in `finally` and tests close dialogs
- T3 code review 2 · Minor 1 — the no-dialog assertion does not prove the light and thermostat sends go through
  `confirmAction`; a direct `list.act` would also pass — noted, not fixed: within the plan's wording, the grep check
  shows all four call sites behind `confirmAction`
- T4 code review 1 · Important 1 — a "T4 (hook)" departure bullet recorded a hook refusal that did not happen and no
  real departure — fixed in T4
- T4 code review 1 · Minor 1 — `channel_card.dart` shows "Open it at the valve" for a blocked valve even if it does
  not offer `open`; design §5.4 ties the text to a disabled Open button — noted, not fixed: every valve 500 the
  cloud lists offers `OPEN`
- T4 code review 1 · Minor 2 — no test that a valve's buttons are disabled offline; the offline test covers a gate on
  the same code path — noted, not fixed: shared code path, covered by the gate test
- T5 code review 1 · Minor 1 — the sanitiser tests find hand-made entries by `made.length - N` offsets, which each
  later hand-made addition shifts again — noted, not fixed: test style, earlier features use the same pattern
- T6 code review 1 · Minor 1 — `confirm_dialog.png` is a plain `matchesGoldenFile` with real glyphs, which ADR-0011
  calls platform-fragile, yet it sits in `goldens/ci/`; the reviewer confirmed alchemist fails with no
  MaterialLocalizations — fixed in T8
- T6 code review 1 · Minor 2 — the dialog golden shows the gate in light and the lock in dark because of the
  per-channel guard; the comment explains it — noted, not fixed: documented in the test
- T6 code review 1 · Minor 3 — the "T6 (hook)" bullet lists only the two paths the hook named — noted, not fixed:
  matches what the hook refused
- feature review 1 · Important 1 — `state.dart` `_openClose` returns on a null state before the valve guard, so
  `OPEN` on a valve with no state entry answers 202 instead of 409 (design §5.7: missing counts as set) — added as T7
- feature review 1 · Minor 1 — `state.dart` changes `hi` for any non-valve channel that has it, locks included;
  design §5.7 says locks change nothing — added as T7
- feature review 1 · Minor 2 — the confirm-dialog golden leaves both dialogs open, so ids stay in the top-level
  guard set for the rest of that test isolate — fixed in T8
- feature review 1 · Minor 3 — `supla_cloud_rest_client_test.dart` runs Close/Open on the recorded valve with no
  assertion — noted, not fixed: `server_test.dart` asserts that sequence
- feature review 1 · Minor 4 — the "OPEN on a valve with a missing flag is 409" server test asserts only
  `isA<Rejected>()` — added as T7
- feature review 1 · Minor 5 — `Icons.plumbing` is set both per function and in the valve kind fallback — noted, not
  fixed: harmless duplication, follows design §5.4 per-function icons
- feature review 1 · Minor 6 — the `CoverScreen` class doc still says "Reveal, Shut, Stop and Set", not true for 950
  — noted, not fixed: a doc comment, labels come from `actionLabel`
- feature review 1 · Minor 7 — commit subjects of T3–T6 are noun phrases rather than imperatives — noted, not fixed:
  pushed commits are not rewritten
- T7 code review 1 · Minor 1 — `state.dart` rewritten comment has an 87-character line and a clause-chained
  sentence — noted, not fixed: wording only
- feature review 2 · Minor 1 — `state.dart:239` comment line is 88 characters, the only one over 80 — noted, not
  fixed: same as T7 Minor 1
- feature review 2 · Minor 2 — confirm-dialog golden leaves its dialogs open — fixed in T8
- feature review 2 · Minor 3 — unasserted Close/Open on the recorded valve in the rest-client test — noted, not
  fixed: as feature review 1 Minor 3
- feature review 2 · Minor 4 — the valve icon is set twice — noted, not fixed: as feature review 1 Minor 5
- feature review 2 · Minor 5 — `CoverScreen` class doc says "Reveal, Shut, Stop" — noted, not fixed: as feature
  review 1 Minor 6
- feature review 2 · Minor 6 — T3–T6 commit subjects are not imperative — noted, not fixed: as feature review 1
  Minor 7
- branch check 1 · Important 1 — the confirm-dialog golden is a plain `matchesGoldenFile` in `goldens/ci/`, which
  ADR-0011's decision (alchemist CI goldens, text as blocks) no longer covers — added as T8
- branch check 1 · Important 2 — ux-refresh threats U1 relies on alchemist drawing text as blocks, which the
  confirm-dialog golden does not — added as T8
- branch check 1 · Important 3 — ADR-0010 Decision's list of `ui/` files lacks `confirm_action.dart` — added as T9,
  not annotated: ADR
- T8 code review 1 · Minor 1 — `confirm_dialog.png` has a dark scenario-name band at the top of each cell — noted,
  not fixed: the same alchemist wrapper style as the other goldens
- feature review 3 · Minor 1 — `state.dart:239` comment line over 80 characters — noted, not fixed: as T7 Minor 1
- feature review 3 · Minor 2 — unasserted Close/Open on the recorded valve — noted, not fixed: as feature review 1
  Minor 3
- feature review 3 · Minor 3 — the valve icon is set twice — noted, not fixed: as feature review 1 Minor 5
- feature review 3 · Minor 4 — `CoverScreen` class doc says "Reveal, Shut, Stop" — noted, not fixed: as feature
  review 1 Minor 6
- feature review 3 · Minor 5 — T3–T6 commit subjects are not imperative — noted, not fixed: as feature review 1
  Minor 7

## Summary

Open-close controls for gateway lock 10, gate 20, garage door 30, door lock 90 (binary kind, `OPEN`/`CLOSE`/
`OPEN_CLOSE`), valve 500 (new `ValveState`, Open enabled only when both flags report false) and roller garage door
950 (cover, labelled Open/Close/Stop). Every action on these six except `STOP` goes through `confirmAction`
(ADR-0013), which every sending screen now calls; a per-channel guard keeps one confirmed tap to one action. Fake
cloud, fixtures, goldens, Patrol and a read-only live valve check cover it; `just check`, `just ux` 20/20 and
`just live` pass. A pull request reviewer should look first at `ui/confirm_action.dart` (order of checks, repeat
guard), the four call sites of `list.act`, `ValveState.canOpen` and the card's valve row, and the fake's valve guard
in `packages/supla_fake_cloud/lib/src/state.dart`.
