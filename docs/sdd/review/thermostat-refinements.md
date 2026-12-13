# Review — thermostat-refinements

Status: done
Reads: docs/sdd/plan/thermostat-refinements.md

## Departures

- T1
  - Planned: "Files: `apps/mobile/lib/domain/entities/channel_state.dart`;
    `apps/mobile/test/unit/domain/channel_state_test.dart`." (no departure in substance: the plan-sync hook did not
    match the wrapped Files line and denied the commit, so the entry is logged as it asks)
  - Done: the same two files, as T1 lists.
  - Why: logged for the plan-sync hook only.
- T2
  - Planned: "Files: `apps/mobile/lib/entry/adapters/supla_cloud_rest_client.dart` (`_thermostat`);
    `apps/mobile/test/integration/supla_cloud_rest_client_test.dart`." (no departure in substance: the wrapped Files
    line was not matched by the plan-sync hook)
  - Done: the same two files, as T2 lists.
  - Why: logged for the plan-sync hook only.
  - Files: apps/mobile/lib/entry/adapters/supla_cloud_rest_client.dart, apps/mobile/test/integration/supla_cloud_rest_client_test.dart
- T3
  - Planned: "Files: `packages/supla_fake_cloud/lib/src/sanitiser.dart` (`_thermostats()` state);
    `packages/supla_fake_cloud/fixtures/channels.json` and `.../states.json`; `test/server_test.dart`,
    `test/sanitiser_test.dart`." (no departure in substance: the wrapped Files line was not matched by the plan-sync
    hook)
  - Done: the same five files, as T3 lists.
  - Why: logged for the plan-sync hook only.
  - Files: packages/supla_fake_cloud/lib/src/sanitiser.dart, packages/supla_fake_cloud/fixtures/channels.json, packages/supla_fake_cloud/fixtures/states.json, packages/supla_fake_cloud/test/server_test.dart, packages/supla_fake_cloud/test/sanitiser_test.dart
- T4
  - Planned: "Files: `apps/mobile/lib/entry/flutter/ui/temperature_dial.dart`;
    `apps/mobile/test/unit/entry/temperature_dial_test.dart`." (no departure in substance: the wrapped Files line was
    not matched by the plan-sync hook)
  - Done: the same two files, as T4 lists.
  - Why: logged for the plan-sync hook only.
  - Files: apps/mobile/lib/entry/flutter/ui/temperature_dial.dart, apps/mobile/test/unit/entry/temperature_dial_test.dart
- T5
  - Planned: "Files: `apps/mobile/lib/entry/flutter/ui/temperature_dial.dart`;
    `.../thermostat/thermostat_screen.dart`; `.../thermostat/schedule_screen.dart`; widget, unit and Patrol tests."
    (no departure in substance: the wrapped Files line was not matched by the plan-sync hook)
  - Done: the same files, as T5 lists. Also dropped the redundant `.toDouble()` in `stepTemperature`, T4's Minor
    finding, in the same file.
  - Why: logged for the plan-sync hook only.
  - Files: apps/mobile/lib/entry/flutter/ui/temperature_dial.dart, apps/mobile/lib/entry/flutter/thermostat/thermostat_screen.dart, apps/mobile/lib/entry/flutter/thermostat/schedule_screen.dart, apps/mobile/test/widget/thermostat_screen_test.dart, apps/mobile/test/widget/schedule_screen_test.dart, apps/mobile/test/widget/temperature_dial_test.dart, apps/mobile/test/unit/entry/temperature_dial_test.dart, apps/mobile/patrol_test/app_test.dart
- T6
  - Planned: "Files: `apps/mobile/lib/entry/flutter/channel_texts.dart` (`thermostatStateLine`);
    `.../thermostat/thermostat_screen.dart` (online only); the unit and widget tests." (no departure in substance: the
    wrapped Files line was not matched by the plan-sync hook)
  - Done: the same four files, as T6 lists.
  - Why: logged for the plan-sync hook only.
  - Files: apps/mobile/lib/entry/flutter/channel_texts.dart, apps/mobile/lib/entry/flutter/thermostat/thermostat_screen.dart, apps/mobile/test/unit/entry/channel_texts_test.dart, apps/mobile/test/widget/thermostat_screen_test.dart
- T7
  - Planned: "Files: `apps/mobile/lib/entry/flutter/ui/temperature_tint.dart` (`heatingAccent`, `coolingAccent`);
    `apps/mobile/lib/entry/flutter/ui/channel_card.dart`; the card and tint tests; `screens_golden_test.dart` and its
    images." (no departure in substance: the wrapped Files line was not matched by the plan-sync hook)
  - Done: the same files, as T7 lists, with the new images `thermostat_card.png` and the changed `thermostat.png`.
  - Why: logged for the plan-sync hook only.
  - Files: apps/mobile/lib/entry/flutter/ui/temperature_tint.dart, apps/mobile/lib/entry/flutter/ui/channel_card.dart, apps/mobile/test/widget/channel_card_test.dart, apps/mobile/test/unit/entry/temperature_tint_test.dart, apps/mobile/test/goldens/screens_golden_test.dart, apps/mobile/test/goldens/goldens/ci/thermostat.png, apps/mobile/test/goldens/goldens/ci/thermostat_card.png
- T8
  - Planned: "Done when: `just ux` passes and `just live` passes (the thermostat test is not skipped on the account)."
  - Done: `just ux` 27/27. `just live` 13 passed, 1 skipped (user icons, none on the account), 1 failed. The thermostat test ran, was not skipped, passed, and printed only the count of thermostats reporting heating. The one failure is "SRPC values of covered channels agree with REST", which also fails at base 487ce03. It is outside this feature.
  - Why: a pre-existing failure in the live-updates SRPC check, raised to the engineer as a separate defect.
  - Files: apps/mobile/patrol_test/app_test.dart, apps/mobile/test/live/supla_cloud_live_test.dart
- T9
  - Planned: "Files: `CLAUDE.md`, `docs/roadmap.md`." (no departure in substance: the plan-sync hook did not match the Files line)
  - Done: the same two files, as T9 lists, steps 1-3 by the implementer; steps 4-5 by the engineer and the coordinator.
    Device check, by Łukasz Sawicki on 2026-12-13 (app debug build on the emulator, real cloud): a +0.1 °C target
    step was reported back with pending cleared within 30 s, and with the boiler heating the tile showed the flame
    and the thermostat screen "· heating". R1 and R2 did not occur.
  - Why: logged for the plan-sync hook only.
  - Files: CLAUDE.md, docs/roadmap.md

## Findings

- T1 code review 1 · Minor 1 — review.md T1 Departures bullet followed the template loosely ("Planned: none", a
  Files line naming planned files) — fixed in T1: rewritten in template form
- T4 code review 1 · Minor 1 — temperature_dial.dart `stepTemperature`: redundant trailing `.toDouble()` — noted, not
  fixed: harmless; can go with T5's edits to the same file
- T4 code review 1 · Minor 2 — temperature_dial_test.dart: no case for a negative value or range — noted, not fixed:
  the rounding is correct for negatives; thermostat ranges here are positive
- T4 code review 1 · Minor 3 — temperature_dial.dart: no blank line between `dialSnapStep` and `_start` — noted, not
  fixed: cosmetic
- T5 code review 1 · Minor 1 — no new test for "dial drag still lands on a 0.5 multiple"; the existing guard in
  test/widget/temperature_dial_test.dart:52-69 covers it — noted, not fixed: the existing test is that guard
- T5 code review 1 · Minor 2 — the reviewer reran only the four touched suites, not `just check` or `just ux` —
  noted, not fixed: the implementer reported `just check` green and `just ux` 26/26
- T6 code review 1 · Minor 1 — the plan's 422 example "Manual, heat and cool · heating" is tested as "Manual, heat ·
  heating" (channel_texts_test.dart) — noted, not fixed: the same append logic serves both mode texts
- T7 code review 1 · Minor 1 — channel_card_test.dart "thermostat without activity": `shape is!
  RoundedRectangleBorder || side == none` would also pass with a null shape — noted, not fixed: it still catches a
  border on an inactive card
- T7 code review 1 · Minor 2 — `heatingAccent`/`coolingAccent` alias the scale's `_red`/`_blue`; the reviewer could not
  see `_blue`'s value in the diff — noted, not fixed: checked, `_blue` is 0xFF1E88E5 and `_red` 0xFFE53935, as §5.3
- T8 code review 1 · Minor 1 — patrol_test/app_test.dart:526: the comment "First thermostat test of the run" is wrong;
  the per-test `/_control/reset` in `patrolSetUp` is what keeps it safe — noted, not fixed: misleading only, left for
  the feature review
- T8 code review 1 · Minor 2 — patrol_test/app_test.dart:534-549: the `cooling` finder and its final expect add
  nothing after the icon check — noted, not fixed: harmless redundancy
- T8 code review 1 · Minor 3 — supla_cloud_live_test.dart:190-193: `withHeating > 0` fails when no thermostat reports
  `heating` — noted, not fixed: intended, the plan records it as going past design §5.7
- T9 code review 1 · Minor 1 — CLAUDE.md UI kit bullet: the first added line is 163 characters, past the file's
  ~120 — noted, not fixed: cosmetic
- T9 code review 1 · Minor 2 — CLAUDE.md does not say the card's icon and border show only while the thermostat is on
  — noted, not fixed: `activity` and design §10 carry the rule
- feature review 1 · Important 1 — patrol_test/app_test.dart:526: the comment "First thermostat test of the run" is
  false; the per-test `/_control/reset` in `patrolSetUp` is the real reason — added as T10
- feature review 1 · Minor 1 — channel_card.dart:213: the label word comes from `activity.name`, unlike the explicit
  strings in `thermostatStateLine` — added as T10
- feature review 1 · Minor 2 — channel_card_test.dart:167: the no-activity cases do not assert the label lacks the
  word — added as T10
- feature review 1 · Minor 3 — patrol_test/app_test.dart:534-549: redundant `cooling` finder and expect — added as T10
- feature review 1 · Minor 4 — temperature_dial.dart:7: the `temperatureStep` comment no longer covers drag — added as
  T10
- feature review 1 · Minor 5 — review.md T9 entry said the device check was left to the engineer and then recorded it —
  fixed in the feature review record: reworded
- feature review 1 · Minor 6 — CLAUDE.md:98 line length, and the 422 "heat and cool" state-line example tested only as
  "heat" (T9 Minor 1, T6 Minor 1) — noted, not fixed: cosmetic
- feature review 2 · Minor 1 — channel_texts.dart:286: the `thermostatActivityWord` doc says "spoken", though the
  state line shows it too — noted, not fixed: wording only
- feature review 2 · Minor 2 — CLAUDE.md:98 line length (carried over) — noted, not fixed: cosmetic
- branch check 1 · Minor 1 — CLAUDE.md:98-99: the card icon and border text leaves out "only while online" (as T9
  Minor 2) — noted, not fixed: wording only; design §5.3 and the code carry the rule
- branch check 1 · Minor 2 — thermostat-modes design §5.7 lists the hand-made 422 state without the new flags — noted,
  not fixed: an extension recorded in this design's §10, no statement is contradicted

## Summary

Issues #25 and #26 for Supla thermostats (420, 422):

- **Heating and cooling (#25).** The app reads the cloud's `heating` and `cooling` state flags strictly; a wrong type
  gives `ServerError`. `ThermostatState.activity` says the thermostat is heating or cooling only while it is on
  (heating wins when both flags are set). While it is online, the card shows a flame or snowflake after the value, a
  2 dp red or blue border and a spoken ", heating" / ", cooling", and the thermostat screen's state line ends in
  " · heating" / " · cooling". The temperature tint is unchanged.
- **0.1 °C steps (#26).** The − and + buttons, the dial's screen-reader actions and the schedule program steppers
  step 0.1 °C through `stepTemperature` (round to tenths, then clamp); dragging the dial still snaps to 0.5 °C
  (`dialSnapStep`). A reported target is now shown to 0.1 °C.

Checks: `just check` green, `just ux` 27/27, the engineer's device check passed on the real thermostat, and the live
thermostat test passed read-only (19 thermostats report `heating`). The one `just live` failure, the SRPC "agree
with REST" thermometer check, also fails at the branch base 487ce03 and is a separate live-updates defect (T8
departure).

A pull request reviewer should look first at `channel_card.dart` (icon, border, label), `stepTemperature` and
`snapTemperature` in `temperature_dial.dart`, and the reported-target change in `thermostat_screen.dart`. The branch
is built on `live-updates`, which is not merged yet.
