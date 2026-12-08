# Review — cloud-schedules

Status: open
Reads: docs/sdd/plan/cloud-schedules.md

## Departures

- T1
  - Planned: Files: new `apps/mobile/lib/domain/entities/cloud_schedule.dart`,
    `apps/mobile/lib/domain/repositories/cloud_schedule_repository.dart`; tests: new
    `apps/mobile/test/unit/domain/cloud_schedule_test.dart`.
  - Done: the same three files, as planned; plan-sync did not match them to the task's wrapped Files line and asked
    for a log entry.
  - Why: plan-sync denied the commit.
  - Files: `apps/mobile/lib/domain/entities/cloud_schedule.dart`, `apps/mobile/lib/domain/repositories/cloud_schedule_repository.dart`, `apps/mobile/test/unit/domain/cloud_schedule_test.dart`
- T2
  - Planned: Files: new `apps/mobile/lib/use_cases/list_cloud_schedules.dart`, `enable_cloud_schedule.dart`,
    `disable_cloud_schedule.dart`; tests: new `apps/mobile/test/unit/use_cases/fake_cloud_schedule_repository.dart`
    and one test file per use case.
  - Done: the same seven files, as planned; plan-sync did not match them to the task's wrapped Files line and asked
    for a log entry.
  - Why: plan-sync denied the commit.
  - Files: `apps/mobile/lib/use_cases/list_cloud_schedules.dart`, `apps/mobile/lib/use_cases/enable_cloud_schedule.dart`, `apps/mobile/lib/use_cases/disable_cloud_schedule.dart`, `apps/mobile/test/unit/use_cases/fake_cloud_schedule_repository.dart`, `apps/mobile/test/unit/use_cases/list_cloud_schedules_test.dart`, `apps/mobile/test/unit/use_cases/enable_cloud_schedule_test.dart`, `apps/mobile/test/unit/use_cases/disable_cloud_schedule_test.dart`

## Findings

- T1 code review 1 · Minor 1 — `ScheduleTargetKind` has no doc comment, cloud_schedule.dart:4 — noted, not fixed:
  harmless, style only
- T2 code review 1 · Minor 1 — the `schedule({required enabled})` helper is duplicated in the enable and disable tests,
  enable_cloud_schedule_test.dart:68 and disable_cloud_schedule_test.dart:9 — noted, not fixed: test-only, tolerable
- T2 code review 1 · Minor 2 — the read-back error test builds a `_FailingRead` subclass instead of a scriptable fake
  error, and does not assert `calls`, enable_cloud_schedule_test.dart:68 — noted, not fixed: small, test-only

## Summary

—
