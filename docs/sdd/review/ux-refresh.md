# Review — ux-refresh

Status: open
Reads: docs/sdd/plan/ux-refresh.md

## Departures

- T1
  - Planned: the `Files:` line, which wraps over several lines and lists the golden tests, the guard test and the
    justfile
  - Done: nothing departs; the files are the ones the task lists, on wrapped lines
  - Why: the plan-sync hook reads only the first path of a wrapped `Files:` line
  - Files: `apps/mobile/test/goldens/error_banner_golden_test.dart`, `apps/mobile/test/goldens/history_chart_golden_test.dart`, `apps/mobile/test/unit/golden_fixture_guard_test.dart`, `justfile`

## Findings

none

## Summary

—
