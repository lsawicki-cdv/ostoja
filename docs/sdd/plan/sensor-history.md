# Plan — sensor-history

Status: approved
Approved-by: Łukasz Sawicki · 2026-11-22
Reads: docs/sdd/design/sensor-history.md, docs/sdd/threats/sensor-history.md,
docs/adr/0008-fl-chart-as-chart-library.md, docs/adr/0009-on-device-history-store-file-per-channel.md,
docs/sdd/pipeline-review.md

Build milestone M2b as the approved design says: a history screen for thermometers, humidity sensors, humidity-and-
temperature sensors, electricity meters and impulse counters, with 24 h / 7 d / 30 d ranges, line charts and
consumption bars drawn with fl_chart (ADR-0008), fed from `measurement-logs` through an on-device store of one file per
channel, kept for 30 days and cleared on sign-out (ADR-0009). The threat notes add two changes: samples timestamped
more than 10 minutes after the phone's clock are dropped (threats H4), and no sample value reaches logs or error and
banner texts (threats H10). Local checks come from `docs/sdd/pipeline-review.md` §2: every task runs `just check`
(format, `flutter analyze`, `just lint-ci`, unit, widget, integration and fake-cloud package tests, including
`architecture_test.dart`) before its commit; T12 also runs `just live` and T13 runs `just ux`; gitleaks runs on every
commit. Order: confirm the live facts, domain types and ports, the pure chart builder, the read, sync and prune use
cases, the file store, the REST adapter, per-session sign-out, the fake cloud, the controller and screen, the wiring,
then the live and UX suites and the docs.

Conventions for every task: tests that open real sockets or real files use `test()`, never `testWidgets()`; widget
tests use in-memory fakes, not HTTP or files; tests find channels by function, never by recorded id; never print or
commit the token, the cloud host, captions, ids or any history value; live tests send only `STOP` to the safe roller
shutter and only GETs otherwise; time-dependent code takes a clock (`DateTime Function() now`) so tests fix the time.
Commits follow CLAUDE.md (subject starts with `NO_TICKET`, at most 72 characters, `git commit` in its own shell call).

- [x] **T1: Check the live `measurement-logs` facts behind A1–A3**
  - Traces: design §5.5 Fake cloud and live checks (live check); §12 Assumptions (A1, A2, A3)
  - Files: `docs/sdd/evidence/sensor-history/live-history-check.md`
  - Test first: none (no code); the check is the evidence file answering A1, A2 and A3.
  - Steps:
    1. Source `~/.config/ostoja.env` and `curl` `GET /api/3/channels` into the scratchpad (never into the repo), with
       the `Authorization` header read from a mode-600 header file in the scratchpad built from `$OSTOJA_LIVE_TOKEN`
       (`-H @<file>`), so the token is never on a command line or echoed; delete the file afterwards. Pick, by function,
       one `THERMOMETER` (40) and one `ELECTRICITYMETER` (310) channel.
    2. For each, `GET /api/3/channels/{id}/measurement-logs?order=DESC&limit=2` into the scratchpad; only GETs.
    3. Record, without values, captions, ids, host or token: the keys of each row and their JSON types (A1); for the
       meter, which of `phase1_fae` … `phase3_fae` and `fae_balanced` are integers and which are null in both rows
       (A3); the age of the newest row in minutes and the gap between the two rows in minutes (A2).
    4. If A1 fails, A2's gap is not about 10 minutes, or the meter's non-null phases differ between the two rows,
       stop and tell the engineer before T2 (a design change may be needed).
  - Done when: the evidence file answers A1–A3 and holds no token, host, caption, id or history value.

- [x] **T2: History domain types, `historyKind` and the two ports**
  - Traces: design §5.1 Domain; §2 G1; §6 Architecture
  - Files: `apps/mobile/lib/domain/entities/history.dart` (`HistorySample`, `HistoryKind`, `HistoryRange`,
    `HistorySeries`, sealed `HistoryChart` with `HistoryLine` and `HistoryBars`),
    `apps/mobile/lib/domain/entities/channel_function.dart`,
    `apps/mobile/lib/domain/repositories/measurement_log_repository.dart`,
    `apps/mobile/lib/domain/repositories/history_store.dart`, `apps/mobile/test/unit/domain/channel_function_test.dart`
  - Test first: `channel_function_test.dart`: `historyKind` is `temperature` for 40, `humidity` for 42, `climate` for
    45, `energy` for 310, `counter` for 315, 320, 330 and 340, and null for every other value of `ChannelFunction`
    (420 and `unsupported` named explicitly).
  - Steps:
    1. Add the entities of design §5.1 as immutable classes with `==`/`hashCode` (`HistorySample.at` in Unix seconds;
       `HistoryLine.points` as `(int at, double? value)` records, `min`, `max`, `latest`; `HistoryBars.bars` as
       `(int start, double value)` records, `total`). `HistoryRange` carries its length (`day` 24 h, `week` 7 d,
       `month` 30 d). `HistorySeries` (`temperature`, `humidity`) picks the line of a `climate` channel.
    2. Add `ChannelFunction.historyKind` per design §5.1.
    3. Add `MeasurementLogRepository.measurementLogs(int channelId, ChannelFunction function, {required int
       afterTimestamp})` and `HistoryStore` (`read`, `write` where an empty list deletes, `retain`, `clear`) as
       abstract interfaces with doc comments taken from design §5.1 and §5.3.
  - Done when: `just check` passes (the architecture test confirms no Flutter, HTTP or `dart:io` import).

- [x] **T3: `BuildHistoryChart`**
  - Traces: design §5.4 Display (Chart building); §2 G2; §12 A3; threats H11
  - Files: `apps/mobile/lib/use_cases/build_history_chart.dart`,
    `apps/mobile/test/unit/use_cases/build_history_chart_test.dart`
  - Test first: `build_history_chart_test.dart`, with a fixed `now`; expected buckets are built with local
    `DateTime` the same way as the code, so the test holds in any time zone: line 24 h uses every sample in the range
    and a gap of more than 30 min yields a null point between the two segments; line 7 d / 30 d averages per local
    hour and an hour with no sample yields a null point; `min`, `max`, `latest` over the range and null when empty;
    `climate` kind picks temperature or humidity by `series`, while `temperature` and `humidity` kinds ignore it (a
    humidity sensor with `series: temperature` still draws humidity);
    bars 24 h per local hour and 7 d / 30 d per local day; the first interval of a range uses the sample just before
    the range; a negative difference counts as 0; the oldest sample adds nothing; `total` is the sum of the bars;
    no samples in the range gives a line with no points or bars with no bars and total 0.
  - Steps:
    1. Implement `BuildHistoryChart.call(samples, kind, range, {HistorySeries series, required now})` as a pure function
       over the sorted samples per design §5.4.
    2. Return `HistoryLine` for `temperature`, `humidity`, `climate` and `HistoryBars` for `energy`, `counter`.
  - Done when: `just check` passes.

- [x] **T4: `ReadStoredHistory`, `SyncChannelHistory` (future-timestamp rule) and `PruneHistory`**
  - Traces: design §5.2 Read and sync; §5.3 When the store is cleared or pruned (`PruneHistory`); §2 G3; threats H4,
    H2
  - Files: `apps/mobile/lib/use_cases/read_stored_history.dart`, `apps/mobile/lib/use_cases/sync_channel_history.dart`,
    `apps/mobile/lib/use_cases/prune_history.dart`, `apps/mobile/test/unit/use_cases/prune_history_test.dart`,
    `apps/mobile/test/unit/use_cases/fake_history.dart` (in-memory `HistoryStore` and `MeasurementLogRepository`
    fakes that record calls and can be told to throw),
    `apps/mobile/test/unit/use_cases/read_stored_history_test.dart`,
    `apps/mobile/test/unit/use_cases/sync_channel_history_test.dart`
  - Test first: `ReadStoredHistory` drops samples older than 30 days, returns an empty list for no file and for a
    throwing read, and makes no repository call. `SyncChannelHistory`: with nothing stored it fetches with
    `afterTimestamp` = now − 30 d; with stored samples, after the newest; no fetch when the newest is under 10 min old;
    appends, drops samples older than the cutoff and writes the result; fetched samples later than now + 10 min are
    dropped before merging and storing (H4); a failed fetch rethrows the same domain error and writes nothing; a
    throwing write still returns the merged samples. `PruneHistory(channels, now)` calls `retain` with the ids of
    channels that have a history kind only, then rewrites each of those channels' stored samples without those older
    than 30 days, writing an empty list (delete) when none is left and not writing a channel that has no file.
  - Steps:
    1. Implement the three use cases over the ports with an injected clock, as design §5.2 and §5.3 say.
    2. Apply the H4 rule to the fetched samples in `SyncChannelHistory` before step 3 of design §5.2.
  - Done when: `just check` passes.

- [x] **T5: `FileHistoryStore`**
  - Traces: design §5.3 `FileHistoryStore`, When the store is cleared or pruned; ADR-0009; threats H2, H5
  - Files: `apps/mobile/lib/entry/adapters/file_history_store.dart`,
    `apps/mobile/test/integration/file_history_store_test.dart`
  - Test first (`test()`, a `Directory.systemTemp.createTemp` directory): write then read round-trips samples; the file
    is `history/<channelId>.json` in the given directory with `"v": 1` and the function id; an empty write deletes the
    file; a corrupt file, another `v` or another function reads as null; `retain` deletes other channels' files; `clear`
    deletes `<base>/history` and nothing else in `<base>`; a write started together with `clear` (both issued before
    awaiting) and a write after `clear` leave no file; writes leave no temporary file behind.
  - Steps:
    1. Implement `FileHistoryStore(Directory base)` (files under `<base>/history/`) with a serial operation queue (each
       operation awaits the previous one), temp-file-and-rename writes, tolerant reads and a `closed` flag set by
       `clear()` after which writes and `retain` do nothing.
    2. Build file names from the integer channel id only.
  - Done when: `just check` passes.

- [x] **T6: REST adapter `measurementLogs`**
  - Traces: design §5.3 REST adapter; §3 Constraints; §7 Inputs; threats H3, H10
  - Files: `apps/mobile/lib/entry/adapters/supla_cloud_rest_client.dart`,
    `apps/mobile/test/integration/supla_cloud_rest_client_test.dart`
  - Test first (with `MockClient`): the request is `GET /api/3/channels/{id}/measurement-logs?afterTimestamp=<after>&
    order=ASC&limit=10000` with the bearer token, one request per call; thermometer rows give `temperature`,
    humidity rows `humidity`, humidity-and-temperature both; electricity rows give `total` = sum of non-null
    `phase1_fae`…`phase3_fae` ÷ 100000 and a row with all three null is dropped; impulse rows give `total` =
    `calculated_value`; −273 temperature and −1 humidity become null and a row left with no value is dropped; body
    not a list, a row not an object, `date_timestamp` missing or not an integer, or a value key of the wrong type →
    `ServerError` whose message contains no value from the body (H10); 401 → `Unauthorized`; 500 → `ServerError`;
    timeout → `NotReachable`.
  - Steps:
    1. Implement `MeasurementLogRepository` on `SuplaCloudRestClient` with the existing `_read`.
    2. Parse per `function.historyKind` as design §5.3 says; a function with no history kind is a programming error
       (`ArgumentError`), never sent.
  - Done when: `just check` passes.

- [x] **T7: `SignOut` clears the per-session history store**
  - Traces: design §5.3 (When the store is cleared or pruned); §10 Sign-out and losing access delete history;
    threats H2
  - Files: `apps/mobile/lib/use_cases/sign_out.dart`,
    `apps/mobile/lib/entry/config/app.dart`, `apps/mobile/lib/main.dart`, `apps/mobile/pubspec.yaml`, `pubspec.lock`,
    `apps/mobile/test/unit/use_cases/sign_out_test.dart`, `apps/mobile/test/widget/app_test.dart`
  - Test first: `SignOut` clears the token and the history
    store; when the history store throws, the token is still cleared and the call completes; when the token store
    throws, the history is still cleared. `app_test.dart`: sign-out and an `Unauthorized` poll clear the session's
    store, and a new sign-in gets a new instance.
  - Steps:
    1. Give `SignOut` a second constructor argument, the `HistoryStore`, and clear both, each failure caught
       separately; update `sign_out_test.dart`.
    2. `OstojaApp` gains `historyStoreFactory: HistoryStore Function()`; `_showList` creates one store per signed-in
       session and keeps it beside the session; `_leave` passes it to `SignOut` and drops it; `app_test.dart` passes an
       in-memory factory.
    3. Add `path_provider` as a direct dependency of `apps/mobile` (`flutter pub get` at the root updates the root
       `pubspec.lock`); `main.dart` calls `WidgetsFlutterBinding.ensureInitialized()`, then resolves
       `getApplicationSupportDirectory()` before `runApp`, and passes
       `() => FileHistoryStore(<support directory>)`.
  - Done when: `just check` passes.

- [x] **T8: Fake cloud `measurement-logs` route**
  - Traces: design §5.5 Fake cloud; §8 Fake cloud, Integration (adapter against the fake cloud); threats H7
  - Files: `packages/supla_fake_cloud/lib/src/server.dart`, `packages/supla_fake_cloud/lib/src/history.dart`,
    `packages/supla_fake_cloud/test/server_test.dart`, `apps/mobile/test/integration/supla_cloud_rest_client_test.dart`
  - Test first: `server_test.dart`: `GET /api/3/channels/{id}/measurement-logs` for a fixture thermometer returns
    ascending rows every 600 s within the last 31 days of the server's clock, all later than `afterTimestamp`, at most
    `limit`; `limit` above 10000 → 400; a non-loggable function → 400; an unknown channel → 404; a missing or wrong
    token → 401; `/_control/fail` applies. Adapter integration test: for each loggable function present in the
    fixtures (found by function), `measurementLogs` parses the fake cloud's rows with no `ServerError` and non-null
    values.
  - Steps:
    1. Generate rows deterministically from the channel's function and the request time: temperature wave around
       21 °C, humidity around 50 %, electricity `phase1_fae` rising (other phases null), impulse `calculated_value`
       rising, as design §5.5 says. Rows are computed per request, never stored or recorded.
    2. Honour only `afterTimestamp`, `order=ASC` and `limit`.
    3. Confirm `bin/record.dart` does not fetch `measurement-logs` (no change expected).
  - Done when: `just check` passes.

- [x] **T9: `HistoryController`**
  - Traces: design §5.4 Display (HistoryScreen, Errors and polling); §5.2; threats H10
  - Files: `apps/mobile/lib/entry/flutter/history/history_controller.dart`,
    `apps/mobile/lib/entry/flutter/channel_texts.dart`,
    `apps/mobile/lib/entry/flutter/channels/channel_list_controller.dart`,
    `apps/mobile/test/unit/entry/history_controller_test.dart`
  - Test first: on `start()` it reads stored samples and exposes them before the sync completes (`loading` true only
    while there are none and the sync runs); after the sync it exposes the synced samples; on `NotReachable` or
    `ServerError` it keeps the stored samples and sets `banner` to M1's texts, exactly "Cannot reach the Supla Cloud.
    Showing the last known state." and "The Supla Cloud had a server error. Will retry." (as
    `ChannelListController._handle` sets them); on `Unauthorized` it calls `onCovered` and then `onUnauthorized` with
    the error's message, as `_handle` does; the series defaults to temperature and only matters for a `climate`
    channel; changing `range` or `series` rebuilds `chart` with no further repository call;
    after `dispose` a late sync result is ignored.
  - Steps:
    1. Implement a `ChangeNotifier` over `ReadStoredHistory`, `SyncChannelHistory` and `BuildHistoryChart` with an
       injected clock; `range` defaults to `day`, `series` to temperature.
    2. Banner texts are M1's two texts above, shared with `ChannelListController` through one definition (move them to
       `channel_texts.dart`); no sample value is logged or put in a message (H10).
  - Done when: `just check` passes.

- [x] **T10: `HistoryScreen` and the fl_chart widget**
  - Traces: design §5.4 Display; §2 G1, G2; §10 Climate tiles open a screen; ADR-0008
  - Files: `apps/mobile/pubspec.yaml`, `pubspec.lock`, `apps/mobile/lib/entry/flutter/history/history_screen.dart`,
    `apps/mobile/lib/entry/flutter/history/history_chart.dart`, `apps/mobile/lib/entry/flutter/channel_texts.dart`,
    `apps/mobile/test/widget/history_screen_test.dart`
  - Test first (`history_screen_test.dart`, in-memory fakes): title is the caption; chips "24 h", "7 d", "30 d" with
    "24 h" selected; the "Temperature" / "Humidity" toggle only for a humidity-and-temperature sensor; summary
    "Min x · Max y · Latest z" with 1 decimal for temperature and 0 for humidity; meter summary "Total x kWh" with 2
    decimals, an impulse counter's unit from its state with 3 decimals and no unit when null; a spinner while nothing
    is stored and the sync runs; stored samples shown before the sync returns; the banner with M1's text over the
    stored chart on a sync error; the list controller's banner when there is no sync error; nothing stored and a
    failed sync → the banner over "No history for this period"; tapping a chip or the toggle changes the summary with no repository call; the
    screen calls `poll.onTopRoute()` after its first frame, so the list keeps polling.
  - Steps:
    1. Add `fl_chart` (latest 1.x) to `apps/mobile/pubspec.yaml`; run `flutter pub get` at the root so the root
       `pubspec.lock` updates.
    2. `history_chart.dart` draws `HistoryLine` with `LineChart` (null points as gaps) and `HistoryBars` with
       `BarChart`, x in Unix seconds with local-time labels and a touch tooltip showing time and value.
    3. `history_screen.dart` takes the `HistoryController` and the list's `ChannelListController` (for the caption,
       the impulse counter's unit, `poll.onTopRoute()` and the list banner when there is no sync error), like
       `MeterScreen`.
    4. Texts and units in `channel_texts.dart`, reusing `formatMeasure`.
  - Done when: `just check` passes.

- [x] **T11: Wire history into the app**
  - Traces: design §5.3 (When the store is cleared or pruned), §5.4 Entry points, §6 Architecture (Entry / Config);
    §10 Climate tiles open a screen, Meter screen gains a History button, Sign-out and losing access delete history,
    First load prunes history
  - Files: `apps/mobile/lib/entry/config/app.dart`, `apps/mobile/lib/entry/flutter/channels/channel_tile.dart`,
    `apps/mobile/lib/entry/flutter/channels/channel_list_screen.dart`,
    `apps/mobile/lib/entry/flutter/channels/channel_list_controller.dart`,
    `apps/mobile/lib/entry/flutter/meters/meter_screen.dart`, `apps/mobile/test/widget/channel_list_screen_test.dart`,
    `apps/mobile/test/widget/meter_screen_test.dart`, `apps/mobile/test/widget/app_test.dart`,
    `apps/mobile/test/unit/entry/channel_list_controller_test.dart`
  - Test first: tapping a 40, 42 or 45 tile calls `onOpenHistory`, also when the channel is offline, and other
    read-only tiles do not; `MeterScreen` has a
    "History" button that calls its callback; the list controller runs `PruneHistory` once after the first successful
    load and never again in the session, and its failure is not shown; `app_test.dart`: tapping a thermometer tile
    pushes `HistoryScreen` with the channel's caption as its title.
  - Steps:
    1. `CloudClient` gains `logs: MeasurementLogRepository`; `restClientFactory` passes the client.
    2. `_SignedIn` gets the session's history store (T7) and builds `ReadStoredHistory`, `SyncChannelHistory` and
       `PruneHistory` over it.
    3. `ChannelTile` gets `onOpenHistory` for `ClimateState`, online or not; `ChannelListScreen` and `_SignedIn` push
       `HistoryScreen` with a new `HistoryController` per visit, wrapped in app.dart's `_Owner` so the controller is
       disposed when the route pops; its `onCovered` is the list controller's `poll.onCovered` and its
       `onUnauthorized` is `_SignedIn.onUnauthorized`; `MeterScreen` gets an `onOpenHistory` callback and the
       "History" button.
    4. `ChannelListController` takes `PruneHistory` and runs it unawaited after the first successful load, errors
       swallowed, like `_loadIconsOnce`.
  - Done when: `just check` passes.

- [x] **T12: Live check of `measurement-logs`**
  - Traces: design §8 Live; §5.5 Fake cloud and live checks; threats H8, H10
  - Files: `apps/mobile/test/live/supla_cloud_live_test.dart`
  - Test first: a `live`-tagged `test()` that finds one thermometer and one electricity meter by function from
    `listChannels()` and calls `measurementLogs` with `afterTimestamp` = now − 1 h (in place of design §8's `limit=2`:
    the adapter always sends `limit=10000`, and one hour is a few rows), expecting no `ServerError`; it prints no value,
    id or caption and skips a function the account lacks.
  - Steps:
    1. Add the test; GET only.
    2. Run `just live` and record the result in the commit message.
  - Done when: `just check` passes and `just live` passes.

- [x] **T13: Patrol history flows**
  - Traces: design §8 UX; §2 G4
  - Files: `apps/mobile/patrol_test/app_test.dart`
  - Test first: Patrol tests: tapping a thermometer opens its history and shows a "Min … · Max … · Latest …" summary;
    switching to "7 d" keeps a summary; opening a meter and tapping "History" shows a "Total … kWh" summary.
  - Steps:
    1. Add the tests, finding channels by function through the fake cloud's fixtures as the existing tests do.
    2. Run `just ux` on the emulator and record the result for the PR.
  - Done when: `just check` passes and `just ux` passes.

- [x] **T14: Document history in CLAUDE.md and the roadmap**
  - Traces: design §5.3, §5.5; §10 The app keeps data on disk, Fake cloud serves history
  - Files: `CLAUDE.md`, `docs/roadmap.md`
  - Test first: none (documentation).
  - Steps:
    1. CLAUDE.md: add `GET /channels/{id}/measurement-logs` to the endpoints used and its row shapes (kWh × 100000
       for electricity) to Supla Cloud facts; the `measurement-logs` route to the fake cloud description; the history
       store (`FileHistoryStore`, one file per channel, 30 days, cleared by `SignOut`) and `HistoryScreen` to the
       architecture section.
    2. `docs/roadmap.md` (draft): in the M2b row's Content cell, append "(design `docs/sdd/design/sensor-history.md`)",
       as the M2 row names its design.
  - Done when: `just check` passes.

- [x] **T15: Fake cloud serves counter rows for function 315**
  - Traces: feature review; design §5.5 Fake cloud
  - Files: `packages/supla_fake_cloud/lib/src/history.dart`, `packages/supla_fake_cloud/test/server_test.dart`
  - Test first: `server_test.dart`: `measurement-logs` for a `IC_ELECTRICITYMETER` (315) channel returns rows with a
    rising `calculated_value` and no `phaseN_fae` keys (the test adds or finds such a channel the way the existing
    tests do; it fails today, as 315 is generated like 310).
  - Steps:
    1. Move 315 from the electricity meter case to the impulse counter case (`320 || 330 || 340`) in `history.dart`.
  - Done when: `just check` passes.

- [x] **T16: `PruneHistory` deletes unreadable files; `SignOut` comment**
  - Traces: feature review; design §5.3 When the store is cleared or pruned
  - Files: `apps/mobile/lib/use_cases/prune_history.dart`, `apps/mobile/lib/use_cases/sign_out.dart`,
    `apps/mobile/test/unit/use_cases/prune_history_test.dart`
  - Test first: `prune_history_test.dart`: for a loaded channel with a history kind whose `read` returns null (no file,
    a file of another function or version, a corrupt file), `PruneHistory` writes an empty list, so no unreadable file
    outlives the 30-day rule of design §5.3.
  - Steps:
    1. In `PruneHistory`, write an empty list (delete) when `read` returns null.
    2. Reword the comment at `sign_out.dart:23` so it no longer claims a stale file is always pruned later (for
       example "history is best effort; the token must still be cleared").
  - Done when: `just check` passes.

- [x] **T17: Correct two CLAUDE.md statements**
  - Traces: feature review; design §5.4 Entry points
  - Files: `CLAUDE.md`
  - Test first: none (documentation).
  - Steps:
    1. The History bullet: `HistoryScreen` opens from climate tiles and from the meter screen's "History" button, not
       from meter tiles.
    2. The `main.dart` sentence: it also resolves the app support directory and passes `historyStoreFactory`.
  - Done when: `just check` passes.

Feature review: PASS — fbd2968
Consistency review: PASS — c73c344
