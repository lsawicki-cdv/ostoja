# Design — sensor-history

Status: draft
Reads: docs/sdd/psp.md, docs/sdd/research/2026-11-17-sensors-and-history/research.md,
docs/sdd/design/mobile-app-foundation.md, docs/sdd/design/sensors-meters-icons.md,
docs/sdd/threats/mobile-app-foundation.md, docs/sdd/threats/sensors-meters-icons.md,
docs/sdd/evidence/sensors-meters-icons/live-state-check.md, docs/adr/0003-test-strategy-fake-cloud-live-suite-patrol.md,
docs/adr/0005-flutter-app-structure-and-rest-client.md, docs/adr/0007-channel-state-sealed-per-kind.md

## 1. Problem

The app shows only the current value of a thermometer, humidity sensor or meter. Supla Cloud keeps a 10-minute log of
these channels, but the app cannot show how a temperature changed over the day or how much energy was used per hour
or day. Milestone M2b of `docs/roadmap.md` (GitHub #9), split from M2 on 2026-11-17, adds history charts from
`measurement-logs`.

## 2. Goals and non-goals

Goals:

- G1 A history screen for thermometers (40), humidity sensors (42), humidity-and-temperature sensors (45), electricity
  meters (310) and impulse counters (315, 320, 330, 340), with the ranges 24 h, 7 d and 30 d.
- G2 Temperature and humidity as a line chart; meters as consumption bars (per hour for 24 h, per day for 7 d and
  30 d) computed from the cumulative counters.
- G3 History is kept on the phone for the last 30 days per channel and downloaded incrementally, so a second visit
  fetches only new rows and stored history shows when the cloud cannot be reached.
- G4 Fake cloud, live suite and Patrol cover the history endpoint and screen.

Non-goals:

- Ranges beyond 30 days, stepping back through older periods, zoom and pan.
- History of HVAC thermostats (420): the cloud does not log that function (research
  `cloudhist-measurement-logs.md` F6). Their measured temperature is usually a thermometer channel of its own, whose
  history this feature shows.
- Electricity meter per-phase voltage, current and power history (`logsType`), reverse and reactive energy, and
  general-purpose measurement and meter channels.
- Download in the background (the official apps sync meters while the list is shown, research K14), and refresh while
  the history screen stays open.
- Detecting history deleted in the cloud (the official apps' wipe rule, research K13): stored rows age out after
  30 days.
- Encryption of the stored history beyond Android's app sandbox and file-based encryption (§4).
- CSV export (`measurement-logs-csv`).

## 3. Constraints

- Supla Cloud REST API v3 only (ADR-0002). No new token scope: `channels_r` covers `measurement-logs` (research K12).
- `GET /channels/{id}/measurement-logs` takes `afterTimestamp` and `beforeTimestamp` (Unix seconds, both exclusive),
  `order=ASC`, `limit` (at most 10000) and `offset`; the cloud logs every 10 minutes, so 30 days are about 4320 rows,
  one request (research K8, K10).
- Rate limit about 2000 requests per window (M1 design §3); polling uses 360 an hour.
- Clean Architecture approach B as in ADR-0005: domain and use cases import no Flutter, HTTP or `dart:io`; the REST
  client is hand-written and parses only the fields the app uses.
- No recorded history is committed: the account's history is personal data, and the sanitiser cannot make it
  anonymous without replacing every value. The fake cloud serves synthetic rows.
- Supla code is GPL-2.0; this feature copies none of it, only the endpoint's behaviour.
- Tier L1.

## 4. Options considered

**Drawing and loading.**

| Option | For | Against |
| --- | --- | --- |
| A. fl_chart, one request per view, nothing stored | Simplest; no history on disk | Every visit downloads up to 30 days again; nothing to show without the cloud |
| B. Hand-written `CustomPainter`, one request per view | No chart dependency | Axes, labels, gaps, bars and touch readout written and tested by hand |
| **C. fl_chart and an on-device store with incremental download (chosen by the engineer)** | A second visit fetches only rows since the last one; stored history shows offline | History of the home on disk; sync and pruning rules to get right |

Option A is the simplest that meets G1 and G2. The engineer chose C, close to the official apps (research K13), for
fewer repeated downloads and offline viewing (G3).

**Chart library.** fl_chart (MIT, very active, numeric x axis, chosen); syncfusion_flutter_charts (time axis, but a
commercial or registered community licence for an Apache-2.0 repository); graphic (MIT, time scale not confirmed);
community_charts_flutter (upstream archived) (research K20). Recorded in ADR-0008.

**Store.** One file per channel in app-private storage (chosen: no new dependency, a few thousand rows per channel);
sqflite (indexed range queries, a native plugin, host tests need an FFI variant); drift (typed, code generation and
migrations). Recorded in ADR-0009.

**Retention.** A rolling 30 days (chosen: the largest range; the store stays bounded); everything downloaded since the
first visit (unbounded, no use for it); the full cloud history (years of rows, paged downloads).

**Protection at rest.** Plain files in app-private storage, deleted on sign-out (chosen); the same files encrypted
with a key in secure storage (a crypto dependency and key lifecycle, little gain on a phone with file-based
encryption and no backup); kept across sign-out (leaves the home's history after the account is gone).

**When to download.** On opening the history screen (chosen); also every 10 minutes while it is open; also in the
background for meters.

## 5. Chosen design

Diagrams in [docs/sdd/diagrams/sensor-history/][diagrams] (`.puml` source beside each SVG):

- Components: ![components][d-components] ([source][s-components])
- Open history and sync: ![sync][d-sync] ([source][s-sync])

ADRs:

- [ADR-0008][adr8] fl_chart as the app's chart library. Later milestones (M3 dimmers, M7 widgets) would chart too.
- [ADR-0009][adr9] On-device history store as one file per channel. The first data the app keeps on disk besides the
  token; M7 (several accounts) builds on it.

### 5.1 Domain

- `HistorySample { at (Unix seconds), temperature?, humidity?, total? }`: one log row. `total` is the cumulative
  counter of a meter: kWh for an electricity meter, the counter's unit for an impulse counter.
- `ChannelFunction.historyKind`: `temperature` (40), `humidity` (42), `climate` (45), `energy` (310), `counter` (315,
  320, 330, 340), or null for every other function. A null kind means "no history" everywhere in the app.
- `HistoryRange`: `day` (24 h), `week` (7 d), `month` (30 d).
- `HistoryChart`, sealed: `HistoryLine { points: List<(at, value?)>, min?, max?, latest? }` and
  `HistoryBars { bars: List<(start, value)>, total }`.
- Ports:
  - `MeasurementLogRepository.measurementLogs(channelId, function, {afterTimestamp}) -> List<HistorySample>`, in
    ascending time order.
  - `HistoryStore`: `read(channelId, function) -> List<HistorySample>?`, `write(channelId, function, samples)`,
    `retain(Set<channelId>)`, `clear()`.

### 5.2 Sync (`SyncChannelHistory`)

`SyncChannelHistory(channel)` returns the channel's samples after a sync, given a clock:

1. `stored = store.read(id, function)`, or empty when there is none.
2. If the newest stored sample is less than 10 minutes old, return `stored` without a request (the cloud logs every
   10 minutes, research K10).
3. `cutoff = now − 30 days`; `after = max(newest stored, cutoff)`; fetch `measurementLogs(id, function,
   afterTimestamp: after)`.
4. Merge: drop samples older than `cutoff`, keep one sample per timestamp (the fetched one wins), sort by time; write
   to the store; return the merged list.

Errors: a failed fetch propagates its domain error, and the screen still shows `stored` (§5.4). A failed store read
counts as no stored history; a failed write is not shown, and the next visit downloads those rows again.

### 5.3 REST adapter and store adapter

**`SuplaCloudRestClient`** implements `MeasurementLogRepository` with
`GET /api/3/channels/{id}/measurement-logs?afterTimestamp=<after>&order=ASC&limit=10000`:

- A page of exactly 10000 rows is followed by another request with `afterTimestamp` = the page's last timestamp; at
  most 3 pages per sync. Rows that share the last timestamp across a page boundary can be missed (research X9); at a
  10-minute cadence there is one row per timestamp.
- The body must be a list of objects with an integer `date_timestamp`; otherwise the reply is a `ServerError`, as for
  any 2xx body the app cannot parse (M1 design §5.3 Errors). A value key present with the wrong type is a
  `ServerError` too.
- Values per function (research K10): `temperature` (40, 45), `humidity` (42, 45); electricity meter `total` = the sum
  of the non-null `phase1_fae`, `phase2_fae`, `phase3_fae` ÷ 100000 (kWh), null when all three are null; impulse
  counter `total` = `calculated_value` (already in units). A temperature ≤ −273 or a humidity < 0 is the devices'
  "no reading" value and becomes null, as for the current state (sensors-meters-icons design §5.1). A row whose
  values are all null is dropped.
- Errors map as for every other read (M1 design §5.3 Errors): 401/403 `Unauthorized`, network or timeout
  `NotReachable`, other failures `ServerError`.

**`FileHistoryStore`** (`dart:io`) keeps `<app support directory>/history/<channelId>.json`:
`{"v": 1, "function": <id>, "samples": [[at, temperature, humidity, total], ...]}`. `write` writes a temporary file
and renames it over the old one. `read` returns null when the file is missing, cannot be parsed, has another `v`, or
was written for another function. `retain(ids)` deletes the files of other channels; `clear()` deletes the directory.
`main.dart` resolves the directory with `path_provider`'s `getApplicationSupportDirectory()` (Android `files/`, which
`backup_rules.xml` and `data_extraction_rules.xml` already exclude).

**When the store is cleared or pruned.** `SignOut` clears the history store as well as the token. The app already
runs it on sign-out and when a call answers `Unauthorized` (`OstojaApp._leave`), so both delete the history. After the
first successful channel load of a session, `PruneHistory(channels)` keeps only the files of loaded channels with a
history kind, so a later account never reads history of channels it does not have.

### 5.4 Display

- **Entry points.** Tapping a tile whose channel has a history kind and a `ClimateState` (40, 42, 45) opens
  `HistoryScreen` (an `onOpenHistory` callback beside `onOpenThermostat` and `onOpenMeter`). `MeterScreen` gains a
  "History" button that opens `HistoryScreen` for its meter. Offline channels open it too: stored history still
  applies.
- **`HistoryScreen`** (title: the channel's caption) has range chips "24 h", "7 d", "30 d" (24 h first) and, for a
  humidity-and-temperature sensor, a "Temperature" / "Humidity" toggle. A `HistoryController` (ChangeNotifier) runs
  `SyncChannelHistory` once when the screen opens; it shows stored samples at once if there are any, a spinner
  otherwise, and redraws when the sync returns. Changing the range or the toggle rebuilds the chart from the samples
  in memory, without a request.
- **Chart building** (`BuildHistoryChart(samples, kind, range, series, now)`, pure, local time):
  - Line (temperature °C, humidity %): 24 h uses every sample; 7 d and 30 d use the average per local hour. A gap of
    more than 30 minutes between points breaks the line. Below the chart: "Min x · Max y · Latest z" with M2's
    precision (temperature 1 decimal, humidity 0).
  - Bars (meters): for each pair of consecutive samples the difference of `total` is added to the bucket of the later
    sample (local hour for 24 h, local day for 7 d and 30 d); a negative difference (a counter reset or replaced meter)
    counts as 0. The first stored sample has no predecessor, so its interval is not counted. Below the chart:
    "Total x kWh" (2 decimals), or the counter's unit from its current state (3 decimals, no unit when null).
  - No samples in the range: "No history for this period".
- fl_chart draws the line or bars, x as Unix seconds with local-time labels; touching a point or bar shows its time
  and value.
- **Errors and polling.** A sync error shows the shared `ErrorBanner` over the stored chart (`NotReachable`,
  `ServerError`, with M1's texts); `Unauthorized` goes back to sign-in as for every other call. Otherwise the banner
  shows the list controller's banner, as `MeterScreen` does. `HistoryScreen` counts as a channel screen for
  `PollController`, like `MeterScreen`, so polling, its backoff and its sign-in rule keep running.

### 5.5 Fake cloud and live checks

- **Fake cloud** serves `GET /api/3/channels/{id}/measurement-logs` with synthetic rows, generated when asked, for
  every fixture channel of a loggable function: one row every 600 s for the last 31 days before the server's clock, a
  temperature wave around 21 °C, humidity around 50 %, an electricity meter whose `phase1_fae` rises steadily (others
  null) and an impulse counter whose `calculated_value` rises steadily. It honours `afterTimestamp`,
  `beforeTimestamp`, `order`, `limit` (400 above 10000) and `offset`, sets `X-Total-Count` and `X-Count`, and answers
  400 for a non-loggable function. M1's `/_control/fail` applies to it.
- **No recorded history.** `just record-fixtures` does not fetch `measurement-logs`.
- **Live check (plan task 1, read-only).** One `GET measurement-logs?order=DESC&limit=2` for one thermometer and one
  electricity meter of the account, written up as evidence: the keys and types per row, whether the meter's
  `phaseN_fae` are integers and which are null, and the age of the newest row. No values, ids or captions. It
  confirms or corrects A1–A3 before the parser is written.

## 6. Architecture

Approach B (Clean Architecture), as in M1 and ADR-0005. New or changed elements:

| Layer | Directory | Elements |
| --- | --- | --- |
| Domain / Entities | `lib/domain/entities/` | new `HistorySample`, `HistoryKind`, `HistoryRange`, sealed `HistoryChart` (`HistoryLine`, `HistoryBars`); `ChannelFunction.historyKind` |
| Domain / Repositories (ports) | `lib/domain/repositories/` | new `MeasurementLogRepository`, `HistoryStore` |
| UseCases | `lib/use_cases/` | new `SyncChannelHistory`, `BuildHistoryChart`, `PruneHistory`; `SignOut` also clears the `HistoryStore` |
| Entry / Adapters | `lib/entry/adapters/` | `SuplaCloudRestClient` implements `MeasurementLogRepository`; new `FileHistoryStore` |
| Entry / Framework | `lib/entry/flutter/` | new `history/history_screen.dart`, `history/history_controller.dart`, `history/history_chart.dart` (fl_chart); `channels/channel_tile.dart` and `channels/channel_list_screen.dart` `onOpenHistory`; `meters/meter_screen.dart` "History" button; `channels/channel_list_controller.dart` runs `PruneHistory` after the first load |
| Entry / Config | `lib/entry/config/app.dart`, `lib/main.dart` | per-account client also provides `MeasurementLogRepository`; one `HistoryStore`, passed to `SignOut`; `HistoryScreen` route; `main.dart` resolves the store directory |
| Test support | `packages/supla_fake_cloud/` | synthetic `measurement-logs` route |

New dependencies: `fl_chart` (MIT) and `path_provider` (BSD-3, flutter.dev; already in `pubspec.lock` through
another package). `test/unit/architecture_test.dart` keeps enforcing the import rules.

## 7. Security-relevant surface

- **Inputs:** `measurement-logs` replies: at most 3 pages of 10000 rows per sync, parsed defensively (§5.3); the
  stored files, which the app wrote itself, read tolerantly (any problem counts as no history).
- **Trust boundaries:** unchanged from M1 (phone ↔ Supla Cloud over HTTPS; emulator ↔ fake cloud on `10.0.2.2`, debug
  only). New: data at rest in the app's private storage.
- **Secrets and scopes:** unchanged; no new scope (research K12). The store holds no token or host.
- **Network exposure:** one more GET endpoint called by the app, at most 3 requests per history visit and none when
  the stored history is under 10 minutes old; the fake cloud gains one route on `127.0.0.1`.
- **PSP §3 data:** the home's temperature and humidity and its energy and gas/water/heat use per 10 minutes over 30
  days (personal data, confidential) are now stored on the phone: app-private files, excluded from Android backup and
  device transfer, deleted on sign-out and on `Unauthorized`, pruned to 30 days and to loaded
  channels, not encrypted by the app. Nothing of it is committed: the fake cloud's rows are synthetic. PSP §2 context
  unchanged.
- **Supply chain:** two new pub packages (§6), covered by `pubspec.lock` and Trivy as in M1.

## 8. Testing approach

| Level | What | Where |
| --- | --- | --- |
| Unit | `historyKind` for every id in G1 and an id without history; `SyncChannelHistory`: first sync fetches after the 30-day cutoff, later syncs after the newest stored sample, no request when that sample is under 10 minutes old, merge keeps one sample per timestamp and drops samples older than the cutoff, a failed fetch propagates and keeps the store, a failed write still returns the merged samples; `BuildHistoryChart`: raw points for 24 h, hourly averages for 7 d/30 d, gaps over 30 min break the line, min/max/latest, bars per local hour and day, a negative difference counts as 0, the first sample is not counted, total, empty range; `SignOut` clears token and history, and still clears the token when the store fails; `PruneHistory`; `PollController` keeps polling while `HistoryScreen` is on top | `test/unit/` |
| Widget | Tapping a 40/42/45 tile opens `HistoryScreen`, other tiles do not; `MeterScreen` "History" button; range chips and the temperature/humidity toggle change the chart without a request; summary texts; spinner, then chart; stored chart shown with the banner on a sync error; empty text; sign-out and `Unauthorized` clear the store (in-memory fakes) | `test/widget/` |
| Integration | Adapter against the fake cloud: each loggable function's rows parsed; with `MockClient`: query parameters, a 10000-row page followed by a second request, at most 3 pages, body not a list or a row without an integer `date_timestamp` → `ServerError`, a wrongly typed value → `ServerError`, electricity sum and ÷ 100000, all-null phases → row dropped, −273 / −1 → null, 401 → `Unauthorized`; `FileHistoryStore` in a temporary directory: round trip, corrupt file / other `v` / other function → null, `retain`, `clear` | `test/integration/` |
| Live | Read-only: `measurement-logs` for one thermometer and one electricity meter of the account parse with no `ServerError` (`limit=2`); GET only, the safe-channel `STOP` test is unchanged | `test/live/` |
| UX | Patrol: tapping a thermometer opens its history with a chart summary; meter → History shows a total; switching to 7 d | `patrol_test/` |
| Fake cloud | `measurement-logs` honours the query parameters, headers, `limit` above 10000 → 400, non-loggable function → 400 | `packages/supla_fake_cloud/test/` |

`FileHistoryStore` tests open real files, so they use `test()`, not `testWidgets()` (CLAUDE.md test conventions).

## 9. Open questions

None beyond the assumptions in §12, which plan task 1 checks.

## 10. Behaviour changes and consequences

- **Climate tiles open a screen.** Tapping a thermometer, humidity or humidity-and-temperature tile did nothing; it
  now opens `HistoryScreen`, and polling keeps running while it is on top. Relied on by `PollController`'s rule "a
  channel screen is the top route" (M1 design §5.3 Poll); consequence: `HistoryScreen` registers as one, like
  `MeterScreen`.
- **Meter screen gains a History button.** `MeterScreen` showed values only; it now has a "History" button. Relied on
  by the meter screen's widget tests, which find values by text (unaffected).
- **The app keeps data on disk.** Besides the token in secure storage, the app stored nothing; it now stores up to 30
  days of history per opened channel in app-private files. Relied on by M1's threat discussion, which names the stored
  token as the only data at rest (T1); consequence: the threat model of this feature covers the stored history.
- **Sign-out and losing access delete history.** `SignOut`, which the app runs on sign-out and on `Unauthorized`,
  cleared the token only; it now also deletes the history files. Relied on by `sign_out_test.dart` and `app_test.dart`;
  consequence: `SignOut` takes the store, and the tests also check that the store is cleared.
- **First load prunes history.** The list's first successful load now also deletes stored history of channels that
  are gone or have no history kind. Relied on by no spec or test.
- **Fake cloud serves history.** The fake cloud now serves `measurement-logs` from synthetic rows. Relied on by every
  fake-cloud test; consequence: none, the existing routes are unchanged.
- **New dependencies.** The app adds `fl_chart` and a direct dependency on `path_provider`. Relied on by CI's Trivy
  scan and `pubspec.lock`; consequence: the lock file changes once.

## 11. Effect on existing specs

| Artifact | Section | Statement | Kind | What holds now |
| --- | --- | --- | --- | --- |
| docs/sdd/design/mobile-app-foundation.md | 5.4 Fake Supla Cloud | "It serves `/token-info`, `/channels`, `/channels/states` and `PATCH /channels/{id}` from JSON fixtures" | stale | It also serves `GET /channels/{id}/measurement-logs` from synthetic rows, never recorded (sensor-history design §5.5) |
| docs/sdd/design/mobile-app-foundation.md | 5.3 Flows, Sign in | "On success the account is saved; `SignOut` clears it." | stale | `SignOut` also deletes the stored history; the app runs it on sign-out and on `Unauthorized` (sensor-history design §5.3) |

## 12. Assumptions

- A1: On the engineer's cloud, `measurement-logs` rows for a thermometer carry `date_timestamp` (integer) and
  `temperature` (number), and for an electricity meter integer or null `phase1_fae` … `phase3_fae` in kWh × 100000, as
  in the cloud's code (research K10, `cloudhist-measurement-logs.md` F6). Checked by plan task 1.
- A2: The cloud logs these channels every 10 minutes (research K10), so 30 days fit one request and the 10-minute
  freshness rule (§5.2) skips no row. Checked by plan task 1 from the age of the newest rows.
- A3: Summing the phases' forward active energy gives the meter's total, as the tile does with the current state
  (sensors-meters-icons design §5.1), rather than `fae_balanced`. Checked by plan task 1 against which keys are
  non-null.
- A4: The humidity sensor (42) and impulse counter rows match the cloud's code (research K10); the account has none
  of these channels (live-state-check.md), so only the fake cloud exercises them.

[diagrams]: ../diagrams/sensor-history/
[d-components]: ../diagrams/sensor-history/components.svg
[d-sync]: ../diagrams/sensor-history/open-history-sync.svg
[s-components]: ../diagrams/sensor-history/components.puml
[s-sync]: ../diagrams/sensor-history/open-history-sync.puml
[adr8]: ../../adr/0008-fl-chart-as-chart-library.md
[adr9]: ../../adr/0009-on-device-history-store-file-per-channel.md
