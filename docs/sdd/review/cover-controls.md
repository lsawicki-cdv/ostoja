# Review — cover-controls

Status: open
Reads: docs/sdd/plan/cover-controls.md

## Departures

- T1
  - Planned: Files: the seven files of T1, listed over several lines
  - Done: the same seven files, no others; logged only because plan-sync denied the commit for six of them
  - Why: the plan-sync hook seems to read only the first file of a wrapped `Files:` list
  - Files: `apps/mobile/lib/domain/entities/action_kind.dart`, `apps/mobile/lib/domain/entities/channel_action.dart`, `apps/mobile/lib/entry/adapters/supla_cloud_rest_client.dart`, `apps/mobile/lib/entry/flutter/pending_tracker.dart`, `apps/mobile/test/unit/domain/channel_action_test.dart`, `apps/mobile/test/unit/entry/pending_tracker_test.dart`, `apps/mobile/test/integration/supla_cloud_rest_client_test.dart`

## Findings

- T1 code review 1 · Minor 1 — the T1 departure's Files line left out `action_kind.dart` — fixed in T1
- T1 code review 1 · Minor 2 — the tilt-only pending test uses a roller shutter, which has no tilt — noted, not fixed: `_confirms` does not look at the function

## Summary

—
