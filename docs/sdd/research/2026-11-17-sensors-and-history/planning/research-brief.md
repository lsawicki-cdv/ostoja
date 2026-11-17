# Research brief — sensors-and-history (M2)

Status: draft
Feature: sensors-and-history · Tier: L1 (docs/sdd/psp.md) · GitHub: #2 (research: #3)
Research type: **mixed** (internal: the Supla repositories in `/home/lsawicki/Projects/CDV/supla`, the Ostoja
codebase and its recorded fixtures; external: Flutter charting libraries, public Supla API documentation)

Classification self-check: question 5 asks for current third-party Flutter libraries (licence, maintenance), which
needs the web → type set to mixed.

## Goal

Gather the evidence needed to design M2 of `docs/roadmap.md`: the remaining read-only sensors, meters, history
charts from `measurement-logs` and user icons, on top of M1 (`mobile-app-foundation`: REST API v3, personal access
token with scopes `channels_r`, `channels_ea`, `locations_r`, polling, fake cloud with sanitised fixtures).

## Research questions

1. **Read-only sensor functions**: for humidity-only, pressure, wind, rain, flood, motion, open/close sensors
   (door, gate, garage door, gateway, roller shutter, window, roof window, hotel card, valve), smoke/CO/gas
   (alarm sensors), containers (container, septic tank, water tank, container level sensor) and battery state:
   the function ids and names in API v3, the `state` fields each returns from `/channels?include=state` and
   `/channels/states` (types, units, nullability, `connected`), any `config` fields the display needs (units,
   precision, thresholds, inverted logic) and how the official apps render them. Which of these functions the
   recorded fixtures (`packages/supla_fake_cloud/fixtures/`) already contain; which would need hand-made entries.
2. **Meters**: electricity meter (`ELECTRICITYMETER`) and impulse counters (`IC_*`): state shape (totals,
   per-phase values, units, currency/price per unit, `calculatedValue`), how `config` affects it, how the apps
   show it.
3. **`measurement-logs`**: endpoint(s) in API v3 (`/channels/{id}/measurement-logs`, `-csv`, count/headers),
   query parameters (time range, `limit`, `offset`, `order`, aggregation if any), response shape per function
   (thermometer, humidity-and-temperature, humidity, pressure, wind, rain, electricity meter, impulse counter,
   other logged functions such as thermostat history), maximum page size, response headers (e.g. totals), how
   logging frequency and retention work in the cloud, and which OAuth scope the endpoint requires (is `channels_r`
   enough?). How the official apps fetch and cache history (incremental download, local DB, aggregation).
4. **User icons**: how a channel's user icon is referenced (`userIconId`, `altIcon`), the endpoint that returns
   images (`/user-icons`, `/user-icons/{id}/{index}`), image format and size, number of images per icon (states),
   required scope, and how the apps download and cache them. Also how built-in icons per function and `altIcon`
   are chosen.
5. **Flutter charting libraries**: candidates for time-series line/bar charts on Android (e.g. `fl_chart`,
   `syncfusion_flutter_charts`, `graphic`, `community_charts_flutter`, custom painting): licence (Ostoja is
   Apache-2.0; Syncfusion's community licence terms), maintenance (last release, pub points, popularity), support
   for time axes, zoom/pan, large data sets, and widget-test friendliness.

## Scope

- Included: `supla-cloud` (REST controllers, serialisation, scopes, measurement-log entities and repositories,
  user icons), `supla-android` and `supla-ios` (rendering of sensors/meters, history download and charts, icons),
  `supla-core` only for the meaning of channel value fields; the Ostoja code under `apps/mobile` and
  `packages/supla_fake_cloud`; prior research `docs/sdd/research/2026-11-11-mobile-app-foundation/`; public Supla
  API docs; pub.dev and the libraries' repositories.
- Excluded: design decisions (which functions, which library, the chart UX), SRPC live updates (M5), control
  functions (M3), scenes/groups (M4).

## Constraints

- Every finding cites a file:line or URL.
- Never record the access token, the cloud host, channel captions or channel/device ids. Account facts come only
  from the sanitised fixtures already in the repo; no live requests in this phase.
- The repositories are GPL-2.0: findings describe behaviour and data shapes, they do not copy code.

## Success criteria

- For every M2 function: id, name, state fields with types, and whether the fixtures have it.
- `measurement-logs` request and response contract per logged function, with the required scope stated.
- User icon contract and scope.
- A comparison table of at least three charting options with licence and maintenance data.
- Open questions for the design listed.
