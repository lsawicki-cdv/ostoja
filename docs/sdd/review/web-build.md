# Review — web-build

Status: open
Reads: docs/sdd/plan/web-build.md

## Departures

- T1: `MemoryHistoryStore` and `NoLiveIdentityStore`
  - Planned: none
  - Done: the four files in the task, as written; the plan's wrapped `Files:` line made the hook miss three of them.
  - Why: the hook reads a wrapped `Files:` line as listing only some of the files; nothing differs from the task.
  - Files: apps/mobile/lib/entry/adapters/web/no_live_identity_store.dart, apps/mobile/test/unit/entry/memory_history_store_test.dart, apps/mobile/test/unit/entry/no_live_identity_store_test.dart

## Findings

- T1 code review 1 · Minor 1 — `MemoryHistoryStore.read` returns the stored list itself, so a caller could mutate the store (`FileHistoryStore` returns a fresh list), apps/mobile/lib/entry/adapters/web/memory_history_store.dart:17 — noted, not fixed: no caller mutates the list

## Summary

—
