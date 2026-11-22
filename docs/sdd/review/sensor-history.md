# Review — sensor-history

Status: open
Reads: docs/sdd/plan/sensor-history.md

## Departures

- T2
  - Planned: the `Files:` line of T2, which wraps over several lines.
  - Done: the same five files, no other.
  - Why: plan-sync did not match the wrapped line to T2 and asked for this entry; nothing departs.
  - Files: `apps/mobile/lib/domain/entities/history.dart`, `apps/mobile/lib/domain/entities/channel_function.dart`, `apps/mobile/lib/domain/repositories/measurement_log_repository.dart`, `apps/mobile/lib/domain/repositories/history_store.dart`, `apps/mobile/test/unit/domain/channel_function_test.dart`
- T3
  - Planned: the `Files:` line of T3, which wraps over two lines.
  - Done: the same two files, no other.
  - Why: plan-sync did not match the wrapped line to T3 and asked for this entry; nothing departs.
  - Files: `apps/mobile/lib/use_cases/build_history_chart.dart`, `apps/mobile/test/unit/use_cases/build_history_chart_test.dart`

## Findings

- T1 code review 1 · Minor 1 — live-history-check.md A1 compresses the meter key list to `phase2_*` and "same four suffixes"; listing the 14 keys once would be easier to check — noted, not fixed: readable as is, evidence is a dated record
- T3 code review 1 · Minor 1 — build_history_chart.dart `_hourlyPoints`: stepping +3600 s over local hour starts averages two real hours into one key at a DST fall-back — noted, not fixed: design asks for local hours, no test needed
- T3 code review 1 · Minor 2 — build_history_chart.dart `_bars`: a sample with a null `total` also drops the following pair, as its predecessor — noted, not fixed: matches the design's predecessor rule; nulls are rare mid-series

## Summary

—
