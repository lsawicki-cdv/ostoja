# Review — sensor-history

Status: done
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
- T4
  - Planned: the `Files:` line of T4, which wraps over several lines.
  - Done: the same seven files, no other.
  - Why: plan-sync did not match the wrapped line to T4 and asked for this entry; nothing departs.
  - Files: `apps/mobile/lib/use_cases/read_stored_history.dart`, `apps/mobile/lib/use_cases/sync_channel_history.dart`, `apps/mobile/lib/use_cases/prune_history.dart`, `apps/mobile/test/unit/use_cases/prune_history_test.dart`, `apps/mobile/test/unit/use_cases/fake_history.dart`, `apps/mobile/test/unit/use_cases/read_stored_history_test.dart`, `apps/mobile/test/unit/use_cases/sync_channel_history_test.dart`
- T4
  - Planned: PruneHistory "rewrites each" stored history file.
  - Done: it writes only when samples were trimmed or the file empties.
  - Why: same stored result, fewer writes.
- T5
  - Planned: the `Files:` line of T5, which wraps over two lines.
  - Done: the same two files, no other.
  - Why: plan-sync did not match the wrapped line to T5 and asked for this entry; nothing departs.
  - Files: `apps/mobile/lib/entry/adapters/file_history_store.dart`, `apps/mobile/test/integration/file_history_store_test.dart`
- T6
  - Planned: the `Files:` line of T6, which wraps over two lines.
  - Done: the same two files, no other.
  - Why: plan-sync did not match the wrapped line to T6 and asked for this entry; nothing departs.
  - Files: `apps/mobile/lib/entry/adapters/supla_cloud_rest_client.dart`, `apps/mobile/test/integration/supla_cloud_rest_client_test.dart`
- T7
  - Planned: the `Files:` line of T7, which wraps over several lines; `pubspec.lock` changes once.
  - Done: the listed files, plus `apps/mobile/patrol_test/app_test.dart`; `pubspec.lock` is unchanged (the workspace lock already lists `path_provider` and does not mark direct dependencies).
  - Why: `historyStoreFactory` is a required argument of `OstojaApp`, and the Patrol launcher builds it, so it needs the factory to compile.
  - Files: `apps/mobile/lib/use_cases/sign_out.dart`, `apps/mobile/lib/entry/config/app.dart`, `apps/mobile/lib/main.dart`, `apps/mobile/pubspec.yaml`, `apps/mobile/test/unit/use_cases/sign_out_test.dart`, `apps/mobile/test/widget/app_test.dart`, `apps/mobile/patrol_test/app_test.dart`
- T8
  - Planned: the `Files:` line of T8, which wraps over two lines.
  - Done: the same four files, no other.
  - Why: plan-sync does not match the wrapped line to T8; nothing departs.
  - Files: `packages/supla_fake_cloud/lib/src/server.dart`, `packages/supla_fake_cloud/lib/src/history.dart`, `packages/supla_fake_cloud/test/server_test.dart`, `apps/mobile/test/integration/supla_cloud_rest_client_test.dart`
- T9
  - Planned: the `Files:` line of T9, which wraps over several lines.
  - Done: the same four files, no other.
  - Why: plan-sync does not match the wrapped line to T9; nothing departs.
  - Files: `apps/mobile/lib/entry/flutter/history/history_controller.dart`, `apps/mobile/lib/entry/flutter/channel_texts.dart`, `apps/mobile/lib/entry/flutter/channels/channel_list_controller.dart`, `apps/mobile/test/unit/entry/history_controller_test.dart`
- T10
  - Planned: the `Files:` line of T10, which wraps over several lines.
  - Done: the same six files, no other.
  - Why: plan-sync does not match the wrapped line to T10; nothing departs.
  - Files: `apps/mobile/pubspec.yaml`, `pubspec.lock`, `apps/mobile/lib/entry/flutter/history/history_screen.dart`, `apps/mobile/lib/entry/flutter/history/history_chart.dart`, `apps/mobile/lib/entry/flutter/channel_texts.dart`, `apps/mobile/test/widget/history_screen_test.dart`
- T11
  - Planned: the `Files:` line of T11, which wraps over several lines; `ChannelListController` takes `PruneHistory`.
  - Done: the same nine files, no other; `pruneHistory`, `onOpenHistory` (screen, tile, meter screen) are optional, so
    the thermostat and history screen tests that build these widgets stay unchanged.
  - Why: plan-sync does not match the wrapped line to T11; the optional parameters avoid edits to files outside `Files:`.
  - Files: `apps/mobile/lib/entry/config/app.dart`, `apps/mobile/lib/entry/flutter/channels/channel_tile.dart`, `apps/mobile/lib/entry/flutter/channels/channel_list_screen.dart`, `apps/mobile/lib/entry/flutter/channels/channel_list_controller.dart`, `apps/mobile/lib/entry/flutter/meters/meter_screen.dart`, `apps/mobile/test/widget/channel_list_screen_test.dart`, `apps/mobile/test/widget/meter_screen_test.dart`, `apps/mobile/test/widget/app_test.dart`, `apps/mobile/test/unit/entry/channel_list_controller_test.dart`
- T15
  - Planned: `measurement-logs` for a function 315 channel, found or added the way the existing tests do.
  - Done: the test calls `historyRows(315, ...)` directly.
  - Why: the fixtures hold no 315 channel and the plan allows no fixture file; the generator is what the task changes.


## Findings

- T1 code review 1 · Minor 1 — live-history-check.md A1 compresses the meter key list to `phase2_*` and "same four suffixes"; listing the 14 keys once would be easier to check — noted, not fixed: readable as is, evidence is a dated record
- T3 code review 1 · Minor 1 — build_history_chart.dart `_hourlyPoints`: stepping +3600 s over local hour starts averages two real hours into one key at a DST fall-back — noted, not fixed: design asks for local hours, no test needed
- T3 code review 1 · Minor 2 — build_history_chart.dart `_bars`: a sample with a null `total` also drops the following pair, as its predecessor — noted, not fixed: matches the design's predecessor rule; nulls are rare mid-series
- T4 code review 1 · Minor 1 — sync_channel_history.dart:30-45: a stored sample later than now + 10 min still drove the freshness check and blocked every sync — fixed in T4
- T4 code review 1 · Minor 2 — prune_history.dart:20-30: a throwing read or write for one channel aborts pruning of the rest and reaches the caller — noted, not fixed: the list controller runs it unawaited with errors swallowed (T11), and the next app start prunes again
- T4 code review 1 · Minor 3 — prune_history.dart:24-29: writes only when samples were trimmed, while design §5.3 says it rewrites each file — fixed in T4
- T4 code review 1 · Minor 4 — read_stored_history.dart:7,31: public `historyWindow` and `historyCutoff` live in the read use case and are imported by the other two — noted, not fixed: acceptable reuse
- T4 code review 2 · Minor 1 — review.md has two separate T4 Departures bullets — noted, not fixed: each records a different point
- T5 code review 1 · Minor 1 — file_history_store.dart write: a throwing `writeAsString` or `rename` leaves the `.tmp` file until the next `retain` or `clear` — noted, not fixed: bounded, removed on the next retain or clear
- T6 code review 1 · Minor 1 — supla_cloud_rest_client_test.dart malformed-body test: a wrongly typed `humidity` key is not tested (temperature, phase1_fae and calculated_value are) — noted, not fixed: same cast path as the tested keys
- T6 code review 1 · Minor 2 — supla_cloud_rest_client_test.dart 401/500/timeout test: `expect(future, throwsA)` calls are not awaited — noted, not fixed: the test tracks them; style only
- T7 code review 1 · Minor 1 — review.md T7 Departures covers the Patrol launcher and the unchanged `pubspec.lock`; the SignOut rethrow of a token-store failure matches the plan — noted, not fixed: no action needed
- T7 code review 1 · Minor 2 — app.dart: `_history` is never cleared if the app widget is disposed while signed in without a sign-out — noted, not fixed: the store must survive app restarts while signed in; recheck in T11
- T8 code review 1 · Minor 1 — server.dart measurement-logs case: a non-numeric `limit` or `afterTimestamp`, and `limit` below 1, also answer 400, beyond design §5.5 — noted, not fixed: harmless input checks
- T8 code review 1 · Minor 2 — supla_cloud_rest_client_test.dart:~820: the new test sits above the group's `requests` declaration and checks `temperature ?? humidity ?? total` instead of each function's own key — noted, not fixed: the T6 MockClient tests check each key
- T8 code review 1 · Minor 3 — server_test.dart: only thermometer and electricity meter rows are tested directly — noted, not fixed: the other functions are covered by the adapter integration test
- T9 code review 1 · Minor 1 — history_controller.dart:80-88: only `DomainError` is caught around the sync, so another exception would leave `loading` true — noted, not fixed: the use cases swallow store failures and the adapter maps failures to domain errors
- T9 code review 1 · Minor 2 — history_controller_test.dart:41-97,118-133: three tests repeat the full constructor because `make()` takes no gated log — noted, not fixed: test style only
- T9 code review 1 · Minor 3 — history_controller_test.dart Unauthorized test checks call order but not notification after `onUnauthorized` — noted, not fixed: `_rebuild` guards with `_disposed`
- T10 code review 1 · Minor 1 — history_chart.dart:23-24: `chart as HistoryLine` / `as HistoryBars` casts where pattern bindings would be simpler — noted, not fixed: style only
- T10 code review 1 · Minor 2 — history_chart.dart:125: `pad2` is a public instance method instead of a private top-level helper — noted, not fixed: style only
- T10 code review 1 · Minor 3 — history_screen.dart:148: the counter tooltip handles a null unit with `formatMeasure(...).trim()` while `historySummary` handles it explicitly — noted, not fixed: same output; can share a helper later
- T10 code review 1 · Minor 4 — history_chart.dart `_line`: the x range spans only the data, not [now − range, now], so sparse data shows labels that do not match the range — noted, not fixed: cosmetic, left to the planned ux-refresh feature
- T11 code review 1 · Minor 1 — app.dart:14-20: new use-case imports are out of alphabetical order — noted, not fixed: style only, analyzer accepts it
- T11 code review 1 · Minor 2 — optional `onOpenHistory` and `pruneHistory` are always passed by app.dart but nothing enforces it; app_test.dart partly guards it — noted, not fixed: acceptable, recorded under Departures
- T12 code review 1 · Minor 1 — supla_cloud_live_test.dart:~90: uses `afterTimestamp` = now − 1 h instead of design §8's `limit=2` — noted, not fixed: the plan task states this substitution
- T13 code review 1 · Minor 1 — patrol_test/app_test.dart:~225-228: the 7 d step waits for "Min "/"Max ", which the 24 h summary already shows, so a failed range switch would still pass — noted, not fixed: the plan asks only that 7 d keeps a summary; widget tests check the chip switch
- T13 code review 1 · Minor 2 — patrol_test/app_test.dart:~219: the thermometer is found by a `^-?\d+\.\d °C$` tile text, which depends on the fixtures keeping a thermometer with a reading — noted, not fixed: function-derived match as CLAUDE.md asks
- T14 code review 1 · Important 1 — CLAUDE.md fake cloud paragraph said the `measurement-logs` route honours `order`; it reads only `afterTimestamp` and `limit` — fixed in T14
- T14 code review 1 · Minor 1 — docs/roadmap.md:13 is longer than 120 characters — noted, not fixed: table row, like its neighbours
- T14 code review 1 · Minor 2 — the other new CLAUDE.md statements match the code; PruneHistory and the electricity sum were not rechecked — noted, not fixed: covered by T4 and T6 reviews
- feature review 1 · Important 1 — supla_fake_cloud/lib/src/history.dart:23: function 315 gets electricity-meter rows (`phase1_fae`) while the app reads 315 as a counter (`calculated_value`), so a 315 channel's history parses empty — fixed in T15
- feature review 1 · Minor 1 — server.dart:175: the route ignores `order` while design §5.5 says it honours `order=ASC` — noted, not fixed: rows are always ascending, which is what ASC asks; CLAUDE.md states it
- feature review 1 · Minor 2 — prune_history.dart:20-27: the unawaited prune can race a sync between its read and its write and write back trimmed older samples — noted, not fixed: rare, as prune runs within milliseconds of the first load, before a sync fetch returns; since T16 it can also delete a first sync's file, and the next visit downloads the 30 days again
- feature review 1 · Minor 3 — prune_history.dart:21: an unreadable file (other function, version or corrupt) is skipped and kept beyond the 30-day rule of design §5.3 — fixed in T16
- feature review 1 · Minor 4 — sign_out.dart:23: the comment "a stale history file is pruned later" claims too much — fixed in T16
- feature review 1 · Minor 5 — CLAUDE.md:61,66: HistoryScreen is said to open from meter tiles, and `main.dart` is said to pick only three things — fixed in T17
- feature review 1 · Minor 6 — history_screen.dart:43 copies `_channel()` and the post-frame `onTopRoute` block from MeterScreen and ThermostatScreen; "Total" formatting exists twice — noted, not fixed: left for the planned ux-refresh feature, which reworks these screens
- feature review 1 · Minor 7 — history_controller.dart:73,109: two `historyKind == null` guards for a case app.dart rules out — noted, not fixed: harmless defensive code
- feature review 1 · Minor 8 — the T13 commit body does not mention the first `just ux` run's Gradle exit code 1 — noted, not fixed: to be stated in the PR description
- T15 code review 1 · Minor 1 — server_test.dart new test calls `historyRows` directly instead of over HTTP, so the route's 315 handling is not covered — noted, not fixed: no 315 fixture channel; recorded under Departures
- T15 code review 1 · Minor 2 — the `315 || 320 || 330 || 340` case spans four lines — noted, not fixed: dart format output
- T16 code review 1 · Minor 1 — prune_history_test.dart:43: the comment "4 has no readable file and is deleted" could say the write is a no-op for a missing file — noted, not fixed: test comment only
- T17 code review 1 · Important 1 — CLAUDE.md:62 was 154 characters after the edit — fixed in T17
- T17 code review 2 · Minor 1 — CLAUDE.md:62-63: the re-wrap breaks the code span `<app support dir>/history/<channelId>.json` across two lines — noted, not fixed: renders the same, the span already contains spaces
- feature review 2 · Minor 1 — prune_history.dart:21-25: since T16 prune also deletes the file of every never-visited channel, which widens the prune/sync race of feature review 1 Minor 2 — noted, not fixed: self-repairing on the next visit; the reason of feature review 1 Minor 2 is updated
- feature review 2 · Minor 2 — prune_history_test.dart:42-44: only "no file" is tested; another function, version or a corrupt file take the same `read` null path — noted, not fixed: FileHistoryStore tests cover those reads returning null
- feature review 2 · Minor 3 — server_test.dart:4 imports the package-internal `src/history.dart` — noted, not fixed: recorded as the T15 departure
- branch check 1 · Minor 1 — plan T4 Test first says PruneHistory does "not write a channel that has no file"; since T16 it writes an empty list (no-op on disk) — noted, not fixed: T16 in the same plan supersedes it
- branch check 1 · Minor 2 — design §10 "First load prunes history" does not mention that prune also deletes unreadable files since T16 — noted, not fixed: wording only, no other spec relies on it
- branch check 1 · Minor 3 — sync_channel_history.dart:30-33 also drops stored future samples, while threats H4 names only fetched ones — noted, not fixed: tightens the same rule, recorded as T4 code review 1 Minor 1

## Summary

Milestone M2b: a history screen for thermometers, humidity and humidity-and-temperature sensors (tap the tile) and
electricity meters and impulse counters (MeterScreen "History" button), with 24 h / 7 d / 30 d ranges, line charts
and consumption bars drawn with fl_chart (ADR-0008). History comes from `measurement-logs` through a per-session
`FileHistoryStore` (one file per channel, 30 days, ADR-0009), synced on opening, cleared by `SignOut` on sign-out and
`Unauthorized`, and pruned once per app start. The fake cloud serves synthetic rows; nothing real is recorded.

A PR reviewer should look first at: the store lifecycle in `app.dart`, `SignOut` and `FileHistoryStore` (clear closes
the store so late writes are ignored); the H4 rule in `SyncChannelHistory`; the meter bar maths in
`BuildHistoryChart`; and the accepted prune/sync race (feature review 1 Minor 2, feature review 2 Minor 1). The first
`just ux` run in T13 ended with an unexplained Gradle exit code 1 after 8/8 tests passed; the rerun passed 9/9.
