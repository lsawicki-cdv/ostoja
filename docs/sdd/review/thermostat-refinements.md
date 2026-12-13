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

## Findings

- T1 code review 1 · Minor 1 — review.md T1 Departures bullet followed the template loosely ("Planned: none", a
  Files line naming planned files) — fixed in T1: rewritten in template form

## Summary

—
