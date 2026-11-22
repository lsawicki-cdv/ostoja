# Research — sensors-and-history

Status: draft
Feature: sensors-and-history (M2, GitHub #2, research #3) · Tier: L1 (`docs/sdd/psp.md`) · Type: mixed · Date: 2026-11-17
Reads: `planning/research-brief.md`, `planning/research-plan.md`, `planning/sources.md`, `analysis/findings/*`

## Question

M2 of `docs/roadmap.md` adds the remaining read-only sensors, meters, history charts from `measurement-logs` and
user icons to the M1 app (REST API v3, personal access token with `channels_r`, `channels_ea`, `locations_r`,
polling, fake cloud with sanitised fixtures). What are the cloud contracts and the official apps' behaviour for
these, which of them do the recorded fixtures cover, and which Flutter charting options exist?

## Scope

- In: supla-cloud `099f50f` (2026-10-20), supla-android `a206dd38` (2026-11-02), supla-ios, supla-core
  `8cd3bbff3` (2026-06-20), all local and GPL-2.0 (behaviour described, no code copied); Ostoja `apps/mobile`,
  `packages/supla_fake_cloud`; prior research `docs/sdd/research/2026-11-11-mobile-app-foundation/`; pub.dev and
  library repositories (accessed 2026-11-17).
- Out: design decisions (functions, library, chart UX), SRPC (M5), control (M3), scenes and groups (M4).
- No live cloud requests. Account facts come only from the sanitised fixtures.

## Sources consulted

7 categories, 12 findings files (`analysis/findings/00-summary.md`). Cross-checks in `99-verification.md`;
excluded material in `98-rejected.md`.

## Key findings

| # | Finding | Confidence | Evidence |
| --- | --- | --- | --- |
| K1 | **Function ids.** Humidity 42; opening sensors gateway 50, gate 60, garage door 70, door 100, roller shutter 120, roof window 125, window 230; no-liquid 80; hotel card 235; alarm armament 236; mail 240; wind 250; pressure 260; rain 270; weight 280; weather station 290; container 980, septic tank 981, water tank 982; container level 990; flood 1000; motion 1010; binary 1020. Meters: electricity 310; IC electricity 315, gas 320, water 330, heat 340. | High | `cloudstate-functions-and-states.md` §2; `core-values.md` §1 |
| K2 | **No smoke, CO or gas function** in the cloud or core checkouts; the Android app's enum has SMOKE 1030 and CO 1040, so newer clouds may have them. | Medium | `99-verification.md` X5 |
| K3 | **REST state keys.** `temperature`, `humidity` (raw floats; "no reading" passes through as −273 / −1); `value` for wind, pressure, weight (−1 → null) and rain (×1000, unit unresolved); `distance`/`depth`; `hi` (boolean) for every binary and opening sensor, flood included (unknown raw value reads as `false`); tanks `fillLevel` (0-100 or null) plus `warningLevel`, `alarmLevel`, `invalidSensorState`, `soundAlarmOn`; `connected` and `connectedCode` always; weather station has no state keys. | High (keys), Medium (sentinel pass-through) | `cloudstate-functions-and-states.md` §3; `core-values.md` §2-3 |
| K4 | **Battery** is not a state key: it appears only in `extendedState` when the channel flag `0x10000` is set (cloud names `batteryLevel`, `batteryPowered`, `batteryHealth` from mocks and fixtures). The official apps read battery over SRPC. | Medium | `cloudstate-functions-and-states.md` §3; `cloudstate-meters-and-config.md` §3.5; `android-app.md` AND-04 |
| K5 | **Electricity meter state**: `support` bitmask, `totalCost` (×0.01), `pricePerUnit` (×0.0001), `currency` (`''` when unset), and always three `phases[]` with frequency, voltage, current, active/reactive/apparent power, power factor, phase angle and four energy counters present only when their support bit is set. Disabled phases are not removed from state. Unit names are not in the cloud; core gives kWh for energy. | High (shape), Medium (units) | `cloudstate-meters-and-config.md` §1; `core-values.md` §2 |
| K6 | **Impulse counter state**: `counter`, `calculatedValue` (×0.001), `impulsesPerUnit`, `pricePerUnit`, `totalCost`, `currency` (null when unset), `unit` (null when unset; defaults kWh, m³, GJ by function). | High | `cloudstate-meters-and-config.md` §2; `core-values.md` §2 |
| K7 | **Display config** (API ≥ 2.4 `config`): binary sensors `invertedLogic`, `filteringTimeMs`, `timeoutS`, `sensitivity`; tanks warning/alarm thresholds and level sensors; EM `pricePerUnit`, `currency`, `disabledPhases`, logger toggles; IC `pricePerUnit`, `impulsesPerUnit`, `currency`, `unit`, `initialValue`; temperature/humidity adjustments (applied server-side). Whether the server applies `invertedLogic` before the cloud reads `hi` is not visible. | High (fields), Low (`invertedLogic` application) | `cloudstate-meters-and-config.md` §1.3, §2.2, §3 |
| K8 | **`measurement-logs` contract.** `GET /api/3/channels/{id}/measurement-logs` with `afterTimestamp`, `beforeTimestamp` (Unix seconds, both exclusive), `order` (`ASC`, default DESC), `limit` (default and max 10000; the docs' 5000 is stale), `offset`, `logsType` (EM only: `voltageHistory`, `currentHistory`, `powerActiveHistory`, `voltageAberrations`). Headers `X-Total-Count`, `X-Count`, `X-Min-Timestamp`, `X-Max-Timestamp`. | High (code) | `cloudhist-measurement-logs.md` F1-F5 |
| K9 | **Loggable functions** (others → 400): thermometer, humidity, humidity-and-temperature, electricity meter, IC meters, thermostats, general-purpose measurement and meter. Wind, pressure, rain, binary sensors, tanks and battery have **no history** anywhere (no server logger). | High | `cloudhist-measurement-logs.md` F6; `core-values.md` §5 |
| K10 | **Row shapes**: thermometer `date_timestamp`, `temperature`; humidity `humidity`; temp+humidity both; EM 12 `phaseN_{fae,rae,fre,rre}` + `fae_balanced`, `rae_balanced` as nullable integers in kWh × 100000 (cumulative counters); per-phase EM history `phaseNo`, `avg`, `min`, `max`; IC `counter`, `calculated_value` (already in units, cumulative). Logging cadence 10 min (EM voltage/current/power 3 min). | High | `cloudhist-measurement-logs.md` F6; `android-app.md` §4a; `ios-history.md` §3; `core-values.md` §5 |
| K11 | **Retention**: no cloud-side age deletion for temperature, humidity, EM totals and IC logs; EM voltage/current/power history 90 days, aberrations 180 days. | High (code) | `cloudhist-scope-retention-openapi.md` F2 |
| K12 | **Scope**: `channels_r` is enough for channel state, `measurement-logs`, the `-csv` export and all user-icon routes (role hierarchy `ROLE_CHANNELS_R → ROLE_CHANNELS_FILES`). No new token scope is needed. | High (code), Medium (not executed) | `cloudhist-scope-retention-openapi.md` F1; `cloudstate-functions-and-states.md` §5 |
| K13 | **How the official apps download history**: probe `order=ASC&limit=2&offset=0` for `X-Total-Count` and the oldest rows; wipe local data if the oldest local row is not within 30 min of the oldest remote rows; then page with `order=ASC&limit=5000&afterTimestamp=<newest local>`. EM and IC also fetch the row before the cursor and store per-interval differences, fill gaps with synthetic 10-minute rows and detect counter resets. Aggregation is on the device (minutes/hours/days/months/years by range). | High | `android-app.md` §4-6; `ios-history.md` §2-5 |
| K14 | **When the apps download**: on opening a history or meter screen; in the background only for meters, while the channel list is visible (Android 30 s loop, iOS 15 s), when the newest row is older than 10 min. | High | `android-app.md` §4d; `ios-history.md` §7 |
| K15 | **Icons, channel side**: `userIconId` (int or null, always present) and `altIcon` (int; 0 when a user icon is set; max index per function in the cloud enum). Built-in icon art is client-side. | High | `cloudhist-user-icons.md` F1 |
| K16 | **Icons, endpoints**: `GET /user-icons?ids=…&include=images` returns base64 PNG arrays `images` and `imagesDark` (count = function's visual states, 1-4; normalised 210×156); `GET /user-icons/{id}/{index}[?dark=1]` returns `image/png` with `Cache-Control: max-age=86400`. Apps choose the image index from function and state (on/closed → second image) and fall back from dark to light. | High | `cloudhist-user-icons.md` F2-F3; `android-app.md` §7; `ios-icons.md` §3-5 |
| K17 | **Icon caching in the apps**: download only ids with no local copy, never refreshed when the cloud image changes (both apps); Android keeps all decoded bitmaps in an unbounded memory cache. | High | `android-app.md` §7; `ios-icons.md` §7-8 |
| K18 | **Ostoja fixtures**: 45 channels (43 recorded, 2 hand-made) over 10 functions; M2 functions present: electricity meter (4) and flood sensor (3), both without value keys. The sanitiser's allow-lists drop every meter key, every config field except thermostat constraints, all icon fields, and the binary `hi` key (it expects `flooded`, which the cloud never emits). | High | `ostoja-fixtures.md` §1-3; `99-verification.md` X3 |
| K19 | **Ostoja code today**: no domain fields for binary, tank, meter or icon data; no history or icon port; unknown functions render as "unsupported in this version"; `_send` can fetch bytes, `_read` is JSON-only; recorder fetches three endpoints only; fake cloud serves no history or icons. | High | `ostoja-fixtures.md` §4-5 |
| K20 | **Chart libraries**: fl_chart (MIT, 1.3.1 of 2026-11-09, 7209 likes, zoom/pan since 0.70.0, numeric x axis only); graphic (MIT, 2.7.0 of 2026-02-25, time scale and pan not confirmed); syncfusion_flutter_charts (commercial or community licence, which requires < USD 1M revenue, ≤ 5 developers and registration for open source; has `DateTimeAxis`); community_charts_flutter (Apache-2.0, last release 2024-05-15, upstream google/charts archived 2025-11-26). No performance benchmarks or test guidance found. | High (metadata), Medium-Low (features) | `charts-libraries.md` §1-4 |

## Contradictions

- **Page limit** (`99-verification.md` X1): docs say 5000, code allows and defaults to 10000. Behaviour follows the
  code; both apps send 5000.
- **Loggable functions** (X2): the static API docs list only thermometer and humidity-and-temperature; the code allows
  twelve. The static yaml is stale; the cloud's generated v3 spec follows the code.
- **Flood key** (X3): the M1 sanitiser expects `flooded`; the cloud emits `hi`.
- **Rain scale** (X4): REST `value` is the server double × 1000; Android shows the SRPC double / 1000 as mm. The REST
  unit is unresolved.
- **Smoke/CO/gas** (X5): present in the Android enum, absent from the cloud and core checkouts.
- **Temperature/humidity sentinels** (X7): wind/pressure map −1 to null in REST; temperature and humidity do not.
- **Pagination edge** (X9): `afterTimestamp` is exclusive and both apps continue from the newest timestamp, so rows
  sharing that second beyond a page boundary (per-phase history) can be skipped.

## Open questions for the design

1. Which M2 functions does the engineer's account actually have, and what do their state, config and icon fields
   look like? Needs a read-only recording with an extended sanitiser (meter keys, `hi`, tank keys, `userIconId`,
   `altIcon`, display config), and a decision on what to hand-make for the rest.
2. Rain unit in REST (K3, X4), and whether the cloud serves smoke/CO/gas (K2).
3. Is battery state (K4) part of M2, given it lives only in `extendedState`?
4. History scope: which loggable functions (K9) get charts in M2 (electricity per-phase history, thermostats and GP
   are loggable but not in the roadmap's M2 list)?
5. History strategy: fetch per view (time range + `limit`) or keep a local store with incremental download like the
   official apps (K13); how to handle cumulative EM/IC counters (differences, resets, gaps).
6. Icon strategy: list call with `include=images` vs per-image route with HTTP caching (K16); how to refresh changed
   icons (K17).
7. Chart library: licence fit (Syncfusion's terms vs Apache-2.0), time axis and zoom needs, large data (K20). A spike
   may be needed for performance and widget-test behaviour.
8. Units and display: electricity unit names (K5), sentinel handling for temperature/humidity (K3), `invertedLogic`
   (K7).
