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

- T1 code review 1 · Minor 1 — golden_fixture_guard_test.dart:10: matches any quoted text containing "fixtures" (could flag a made-up caption) and misses a path built by concatenation — noted, not fixed: acceptable for U1 as the task states it
- T1 code review 1 · Minor 2 — goldens-check.md: the CI half of A1 was open at review time — fixed in T1

## Summary

—
