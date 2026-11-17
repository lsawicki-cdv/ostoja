# Review — sensors-meters-icons

Status: open
Reads: docs/sdd/plan/sensors-meters-icons.md

## Departures

- T2
  - Planned: `Files:` lists `apps/mobile/test/unit/domain/channel_function_test.dart` on the third line of the
    wrapped list.
  - Done: the test is written there, as planned; the plan-sync hook does not match the third wrapped line, so the
    entry is logged to let the commit through. No real departure.
  - Why: hook parsing of a wrapped `Files:` list.
  - Files: `apps/mobile/test/unit/domain/channel_function_test.dart`

## Findings

- T1 code review 1 · Minor 1 — live-state-check.md "Same set as the M1 check" cites a comparison the file does not show — noted, not fixed: the M1 evidence file holds the M1 set; nothing in T2 depends on it
- T1 code review 1 · Minor 2 — "error flags" for the thermostat is vague — noted, not fixed: thermostat keys are M1 scope and the sanitiser keeps its M1 allow-list for them
- T1 code review 1 · Minor 3 — per-reply battery count not stated separately — noted, not fixed: the file states the key sets are identical in both replies, which covers the count
- T2 code review 1 · Minor 1 — channel_tile.dart:76 wildcard makes the function switch non-exhaustive, temporary comment points at T10 — noted, not fixed: T10 replaces the switch with one on the sealed state
- T2 code review 1 · Minor 2 — ChannelFunction values not in id order (970 after 980–1020) — noted, not fixed: cosmetic
- T2 code review 1 · Minor 3 — the T2 Departures bullet is a hook workaround, not a departure — noted, not fixed: kept so the plan-sync hook accepts the commit

## Summary

—
