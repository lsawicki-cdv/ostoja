# Review — scenes-groups-schedules

Status: open
Reads: docs/sdd/plan/scenes-groups-schedules.md

## Departures

- T1
  - Planned: "`GroupSummary`, computed from the members (`summary` getter), with four fields" (design §5.1, traced by
    T1)
  - Done: `GroupSummary` also carries `word` ("on", "closed", or null for kinds with no value), which
    `groupSummaryText(GroupSummary)` reads; `word` is non-null whenever `known` > 0.
  - Why: the word depends on the state kind, which the summary already decides; no behaviour changes. The plan-sync
    hook also did not read T1's multi-line `Files:` list, so the files are listed here.
  - Files: `apps/mobile/lib/domain/entities/scene.dart`, `apps/mobile/lib/domain/entities/channel_group.dart`,
    `apps/mobile/lib/domain/repositories/scene_repository.dart`,
    `apps/mobile/lib/domain/repositories/channel_group_repository.dart`, `apps/mobile/lib/entry/flutter/channel_texts.dart`,
    `apps/mobile/test/unit/domain/scene_test.dart`, `apps/mobile/test/unit/domain/channel_group_test.dart`,
    `apps/mobile/test/unit/entry/channel_texts_test.dart`

## Findings

- T1 code review 1 · Minor 1 — `GroupSummary` has a fifth field `word` not in design §5.1; nullable, safe only because `known` > 0 implies non-null (channel_group.dart:20-33) — noted, not fixed: recorded as a T1 departure
- T1 code review 1 · Minor 2 — the T1 departure recorded a plan-sync denial, not the `word` field — fixed in T1
- T1 code review 1 · Minor 3 — no test for a shutter with null `shutPercent` or a valve with null `closed` left out of `known` (channel_group_test.dart) — noted, not fixed: the rule is shared and covered by the switch case

## Summary

—
