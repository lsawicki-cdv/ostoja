# Summary — sensors-and-history research

Research question (from `planning/research-brief.md`): what are the API v3 contracts and the official apps'
behaviour for the remaining read-only sensors, meters, `measurement-logs` history and user icons; which of them the
recorded fixtures cover; and which Flutter charting library options exist?

Repositories read (local, GPL-2.0, behaviour only): supla-cloud `099f50f` (2026-10-20), supla-android `a206dd38`
(2026-11-02), supla-ios (checkout of the same period), supla-core `8cd3bbff3` (2026-06-20). Web sources accessed
2026-11-17. No live cloud requests.

## Sources per category

| Category | Type | Findings files |
| --- | --- | --- |
| cloud-state | local | `cloudstate-functions-and-states.md`, `cloudstate-meters-and-config.md` |
| cloud-history-icons | local | `cloudhist-measurement-logs.md`, `cloudhist-user-icons.md`, `cloudhist-scope-retention-openapi.md` |
| android-app | local | `android-app.md` (saved by the orchestrator from the agent's text report) |
| ios-app | local | `ios-sensors-meters.md`, `ios-history.md`, `ios-icons.md` |
| core-values | local | `core-values.md` (saved by the orchestrator from the agent's text report) |
| ostoja-fixtures | local | `ostoja-fixtures.md` (saved by the orchestrator from the agent's text report) |
| flutter-charts | web | `charts-libraries.md` |

## Key findings per category

**cloud-state.** 75 function constants; M2 sensor ids confirmed (humidity 42, opening sensors 50/60/70/100/120/125/230,
no-liquid 80, hotel card 235, alarm armament 236, mail 240, wind 250, pressure 260, rain 270, weight 280, weather
station 290, containers 980/981/982, container level 990, flood 1000, motion 1010, binary 1020; meters 310, 315,
320, 330, 340). State keys per function: `temperature`, `humidity` (raw, no sentinel mapping); `value` for wind,
pressure, weight (−1 → null) and rain (×1000); `hi` (boolean) for every binary/opening sensor; `fillLevel` and
alarm flags for tanks; meters as described below; `connected`, `connectedCode` everywhere; battery only inside
`extendedState` when the channel flag `0x10000` is set. Electricity meter state: `support`, `totalCost`,
`pricePerUnit`, `currency`, and always 3 `phases[]` with measures present per support bit. Impulse counter state:
`counter`, `calculatedValue`, `impulsesPerUnit`, `pricePerUnit`, `totalCost`, `currency`, `unit`. All state reads
need only `channels_r`.

**cloud-history-icons.** `GET /channels/{id}/measurement-logs` accepts `afterTimestamp`/`beforeTimestamp`
(exclusive), `order` (ASC or default DESC), `limit` (default and max 10000), `offset`, `logsType`; headers
`X-Total-Count`, `X-Count`, `X-Min-Timestamp`, `X-Max-Timestamp`. Loggable functions only: thermometer, humidity,
humidity-and-temperature, electricity meter (plus voltage/current/power-active/aberration histories), IC meters,
thermostats, general-purpose measurement and meter; others give 400. Electricity values are integer kWh × 100000;
IC `calculated_value` is already divided by 1000. No cloud-side age deletion for temperature, humidity, EM default,
IC logs; EM voltage/current/power 90 days, aberrations 180 days. Icons: channel `userIconId` and `altIcon`;
`GET /user-icons?ids=…&include=images` returns base64 PNGs (light and dark, count = function's visual states,
normalised 210×156); `GET /user-icons/{id}/{index}` returns `image/png` with `max-age=86400`. `channels_r` covers
all four history and icon routes through the role hierarchy.

**android-app / ios-app.** Both apps render sensors and meters from SRPC values, not REST state, and use REST only
for history and icons. History download: probe (`order=ASC&limit=2`, total from `X-Total-Count`), then pages of
5000 with `afterTimestamp` watermark; EM and IC also probe the predecessor row and store per-interval differences,
filling gaps with synthetic 10-minute rows and detecting counter resets. Local DB, aggregation on device
(minutes/hours/days/months/years by range), charts with MPAndroidChart (Android) and DGCharts (iOS). Background
refresh only for meters, from the channel list (Android every 30 s, iOS every 15 s; refresh when the newest row is
older than 10 min). Icons: download only ids without a local copy (never refreshed), Android batches of 4 and iOS of
10 ids; slot choice by function and state; dark falls back to light.

**core-values.** Meaning of values: temperature sentinel −273, humidity −1, container level 0 = unknown; EM extended
energy ×0.00001 kWh; IC `calculated_value` ×0.001 units, default units kWh, m³, GJ; logger intervals 600 s for
temperature, IC and EM totals, 180 s for voltage/current/power; no logging for wind, pressure, rain, binary,
containers or battery. No smoke, CO or gas constants in this core version.

**ostoja-fixtures.** 45 channels (43 recorded, 2 hand-made) over 10 functions; of M2's functions only electricity
meter (4) and flood sensor (3) are present, both with no value keys because the sanitiser's allow-lists drop them
(and the flood allow-list expects `flooded`, while the cloud emits `hi`). No icon fields survive sanitising. The
domain has no meter, binary, tank or icon fields; unknown functions already render as "unsupported in this version".
Recorder, sanitiser and fake cloud need extending for every M2 slice.

**flutter-charts.** fl_chart (MIT, 1.3.1, 2026-11-09, zoom/pan since 0.70.0, numeric x axis only), graphic (MIT,
2.7.0, 2026-02-25), syncfusion_flutter_charts (commercial / community licence with revenue and team-size limits,
`DateTimeAxis`), community_charts_flutter (Apache-2.0, last release 2024-05-15, upstream archived 2025-11-26). No
benchmarks or library-specific test guidance found.

## Gaps and uncertainties

- Rain value scale in REST (cloud multiplies by 1000; app divides SRPC raw by 1000 for mm) — unresolved.
- Whether the engineer's cloud has smoke/CO/gas functions (Android enum has 1030/1040; cloud and core checkouts do
  not).
- Exact REST battery keys (only mock and fixture evidence in the cloud).
- Real meter, binary-sensor and icon payloads from the engineer's account: not captured (sanitiser drops them; no
  live requests in this phase).
- Units for electricity power/energy in REST state: divisors only, no unit names in the cloud.
- Library performance with thousands of points, and Syncfusion licence text: not read.
