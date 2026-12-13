# Review — thermostat-refinements

Status: open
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

## Summary

—
