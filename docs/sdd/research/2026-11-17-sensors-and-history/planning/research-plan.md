# Research plan: sensors-and-history (M2)

Status: draft. Research type: **mixed** (internal repositories and fixtures + web). Tier L1 (`docs/sdd/psp.md`).

## Research overview

Gather evidence to design M2 of `docs/roadmap.md`: the remaining read-only sensors, meters, history charts from
`measurement-logs` and user icons, on top of M1 (REST API v3, personal access token with scopes `channels_r`,
`channels_ea`, `locations_r`). Five research questions (RQ1-RQ5) are defined in `research-brief.md`:

- RQ1 read-only sensor functions (ids, state fields, config, official rendering, fixture coverage)
- RQ2 meters (`ELECTRICITYMETER`, `IC_*`)
- RQ3 `measurement-logs` contract, retention, scope, how the apps fetch and cache history
- RQ4 user icons (`userIconId`, `altIcon`, endpoints, format, scope, caching)
- RQ5 Flutter charting libraries (licence, maintenance, features)

Findings are evidence only. No function list, library or chart UX is chosen here (design phase).

## Scope

### In Scope
- `supla-cloud` (REST controllers, serialisation, scopes, measurement-log entities/repositories, user icons, channel
  state getters, `ChannelFunction` enum, `config/supla-api-docs.yaml`).
- `supla-android` and `supla-ios`: rendering of sensors and meters, history download/storage/charts, icon download and
  cache.
- `supla-core`: only the meaning of channel value fields and function constants.
- Ostoja: `apps/mobile` (domain entities, REST client), `packages/supla_fake_cloud` and its sanitised fixtures
  (coverage of M2 functions), ADRs 0002/0003/0005.
- Prior research `docs/sdd/research/2026-11-11-mobile-app-foundation/` (reuse; do not re-gather).
- Public Supla API docs; pub.dev pages and repositories of charting libraries.

### Out of Scope
- Design decisions (which functions, which library, chart UX).
- SRPC live updates (M5), control functions (M3), scenes/groups (M4).
- Live requests to any Supla cloud.

### Source Restrictions
- Every finding cites file:line or URL. Memory/training data is not a finding.
- Account facts come only from the sanitised fixtures in the repo. Never write the token, cloud host, channel
  captions or channel/device ids (use function ids and fixture array positions or "fixture entry with function X").
- Supla repos are GPL-2.0: describe behaviour and data shapes; do not copy code.
- Skip `vendor/`, `node_modules/`, `var/`, build outputs, `*.xcframework` binaries, `Pods/`.
- Official docs and repositories preferred for libraries (pub.dev, GitHub); blogs/forums labelled lower confidence.

## Success Criteria

### Concrete Deliverables
- [ ] Table: for every M2 function, id, name, state fields with type/unit/nullability, relevant `config` fields,
      and whether fixtures contain it (hand-made entry needed or not).
- [ ] Meter state shapes (electricity meter, impulse counters) with `config` effects and app rendering.
- [ ] `measurement-logs` contract per logged function: endpoint(s), query params, response shape, page size
      limit, headers, retention/frequency, required scope (is `channels_r` enough?), app fetch/cache approach.
- [ ] User icon contract: reference fields, endpoints, image format/size/count, scope, app caching,
      built-in icon and `altIcon` selection.
- [ ] Comparison table of at least three charting options: licence (vs Apache-2.0 project), last release,
      pub points/popularity, time axis, zoom/pan, large-data handling, widget-test friendliness.
- [ ] List of open questions for the design.

### Information Quality Requirements
- Code-level claims confirmed in code (path:line); cloud claims cross-checked between controller/serializer and
  `supla-api-docs.yaml`; library claims from pub.dev plus the repository (two sources).
- Gaps stated as "no evidence found" with the queries tried; contradictions between sources noted.

## Actors

No per-actor presentation. Relevant roles: single engineer (author/user), mobile client, Supla Cloud. Actor-agnostic.

## Information Layers

### Big Picture
- RQ1-RQ4: which M2 capabilities the official apps offer and how they group; logging retention and frequency;
  RQ5: ecosystem state and licence constraints for charting.

### Modeling
- RQ1/RQ2: function ids and names, state field shapes, config fields, nullability, `connected`; RQ3: per-function log
  entry shapes; RQ4: icon-to-channel relation (`userIconId`, `altIcon`, states/images).

### Implementation
- RQ3: endpoint paths, query params, paging, headers, scope; RQ4: image endpoints, format, caching;
  RQ5: library APIs and test support; fixture structure and fake-cloud serving paths.

## Methodology

Primary: targeted codebase analysis (Glob/Grep then bounded Read) of the three Supla repos, anchored on the cloud as
the contract source and the apps as the rendering/caching reference; fixture inspection with `jq`-style counting of
functions (output only function ids and field names, no captions or ids); web review of pub.dev and library repos.
Fallback: where docs lack a topic, derive from code and mark confidence "code-derived".

Analysis framework: function x state-field matrix with fixture coverage column; endpoint contract table
(params, response, scope); app behaviour comparison Android vs iOS; library comparison matrix.

Phases:
1. Broad discovery: list the directories and enums named in `sources.md`, record function counts.
2. Targeted reading: bounded reads of controllers, serializers, state getters, entities, app use cases.
3. Deep dive: measurement-log paging/retention, icon pipeline, per-function app rendering.
4. Verification: cross-check cloud vs OpenAPI vs apps; fixtures vs function list; note contradictions.

## Gathering Strategy

### Instances: 7

| # | Category ID | File prefix | Local/Web | Answers | Focus |
| --- | --- | --- | --- | --- | --- |
| 1 | cloud-state | `cloudstate-` | local | RQ1, RQ2 | Function ids/names, state getters, serialisation, config, scopes for channel state |
| 2 | cloud-history-icons | `cloudhist-` | local | RQ3, RQ4 | measurement-logs and user-icons controllers, entities, retention, scopes, OpenAPI |
| 3 | android-app | `android-` | local | RQ1-RQ4 | Android rendering of sensors/meters, history download/DB/charts, icon cache |
| 4 | ios-app | `ios-` | local | RQ1-RQ4 | iOS equivalents; differences vs Android |
| 5 | core-values | `core-` | local | RQ1, RQ2 | Channel value structs and function constants (meaning only) |
| 6 | ostoja-fixtures | `ostoja-` | local | RQ1, RQ2, RQ4 | Fixture function coverage, current domain model/REST client, fake cloud, prior research reuse |
| 7 | flutter-charts | `charts-` | web | RQ5 | Charting libraries: licence, maintenance, features, tests; public Supla API docs for RQ3/RQ4 cross-check |

Rationale: split by repository so gatherers do not overlap; the cloud is split into state (RQ1/2) and history/icons
(RQ3/4) because both are large. Categories 3-4 own app behaviour only; contract facts belong to 1-2. Category 7 also
fetches public Supla API docs, used only to confirm categories 1-2.

### Category briefs
1. cloud-state: list `ChannelFunction` ids/names; for each M2 function find the state getter and `state` keys, the
   `config` serialisation (`IODeviceChannelSerializer`), `connected` handling, `/channels/states` vs `include=state`,
   scopes in `OAuthScope`. Layers: Modeling, Implementation.
2. cloud-history-icons: `ChannelMeasurementLogsController` (routes, params, limits, headers, scope), entity classes per
   function, retention/move commands, `UserIconController`, serializer, repository, `altIcon` filler, OpenAPI paths
   (`measurement-logs`, `measurement-logs-csv`, `user-icons`).
3. android-app: sensor/meter detail features, `measurementsdownload` use cases, `data/source/remote/rest` channel
   measurement models, local DB entities, chart views, `features/icons` workers and cache, `SuplaCloudService`.
4. ios-app: `SUPLA/Features/Details/*` (History, Humidity, ElectricityMeter, ImpulseCounter, Gpm, Container, Valve,
   Window), icon loading and cache, charts patch.
5. core-values: `proto.h` function constants and value structs (e.g. temperature/humidity/electricity meter/impulse
   counter extended values); units and scaling meaning.
6. ostoja-fixtures: count channels per function id in `channels.json` and `states.json` (ids only, no captions or
   ids), state/config keys present, `_handmade` entries, domain classes and REST client mapping, fake cloud routes;
   re-read prior findings for reuse.
7. flutter-charts: pub.dev + GitHub for `fl_chart`, `syncfusion_flutter_charts`, `graphic`,
   `community_charts_flutter`, `d_chart`/other, plus custom `CustomPainter`; licence texts, last release, pub points,
   likes, open issues, time axis/zoom/large data; testing approach (golden/semantics).

## Expected Outputs
- `research.md` consolidating findings (function table, endpoint contracts, icon contract, library comparison,
  open questions) and `analysis/findings/<prefix>-*.md` per category.
