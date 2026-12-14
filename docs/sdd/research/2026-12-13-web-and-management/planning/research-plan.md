# Research plan: web and management (M7b, issue #27)

Date: 2026-12-13 · Tier: L1 · Type: mixed (technical + literature) · Brief: `planning/research-brief.md`

## Research overview

What the Supla Cloud web UI lets a user do, through which REST v3 calls and scopes; what the official Android app
lacks; whether the cloud sends CORS headers; whether Ostoja's code and dependencies can run as a Flutter web build; and
how token scopes could be organised (input to an ADR superseding ADR-0018). Output is evidence, not decisions.

## Scope

### In Scope
- Web UI feature groups: devices, channels, locations, access IDs, client apps, schedules, scenes, channel groups,
  reactions, notifications, direct links, icons, history export, account, integrations (OAuth apps, MQTT, webhooks,
  Alexa, Google Home).
- Per feature: endpoint and method, scopes, request and response shape (as far as a design needs), destructive effects,
  PAT-capable or webapp-only.
- Mobile gap versus `supla-android` (and `supla-ios` as a cross-check), with effort and risk evidence.
- CORS for `/api/3/*` and `POST /api/webapp-auth`: code, config, read-only probe, options if missing.
- Flutter web readiness: each dependency, every `dart:io`/`File`/`Socket`/`SecureSocket` use in `lib/`, web
  replacements, browser token storage.
- Token scopes: one broad PAT vs several PATs vs re-authentication; the cloud's scope list, PAT creation, `webapp-auth`
  scopes and lifetime.
- A proposed order of management features (effort, risk, value) and open design questions.

### Out of Scope
- Design decisions: which features to build, UI and architecture.
- M8 and M9 beyond what the CORS options need.
- iOS build details.
- Any live write (POST, PUT, PATCH, DELETE) and any call to `POST /api/webapp-auth`.

### Source Restrictions
- Local checkouts under `/home/lsawicki/Projects/CDV/supla/` are read-only; cite file and line; copy no GPL code.
- Live probes: GET and OPTIONS only, token from `~/.config/ostoja.env`, one category only (`cors-live`).
- Never record the token, host, captions, ids, e-mail, password, GUIDs, IPs, MACs. Say "the account's cloud".
- Web: official Supla docs, Swagger, forum, Flutter docs, pub.dev. Mark forum posts as lower evidence.

## Success Criteria

### Concrete Deliverables
- [ ] Inventory table: feature group, endpoints, scopes, PAT or webapp-only, destructive effects, source per row.
- [ ] CORS answer with code evidence and a read-only probe result, plus options if missing (proxy and what it sees,
      self-hosted cloud, other).
- [ ] Per-dependency web-support list and the list of `dart:io` places in `lib/` with web replacements.
- [ ] Token-scope comparison (broad PAT, several PATs, re-auth) as ADR input.
- [ ] Mobile-gap table: feature, present in supla-android?, effort, risk.
- [ ] Proposed feature order with reasons, and open design questions.

### Information Quality Requirements
- Each inventory row backed by a code path (controller or route annotation, frontend API call) with file and line.
- Claims about live cloud behaviour come from the probe, not inference; mark unverified items.
- Web-support claims cite the pub.dev page or package source.

## Actors

No actors identified: research is actor-agnostic. The reader is the Ostoja designer (ADR and design authors).

## Information Layers

### Big Picture
- What management features exist in the web UI and which the Android app lacks; which are worth adding.
- Is a web build feasible at all (CORS, SRPC, storage)?
### Modeling
- Feature-to-scope map; which features are webapp-only; destructive operations and their guards.
- Token strategy options and what the cloud permits.
### Implementation
- Controllers/routes, request shapes, CORS config, `dart:io` sites, dependency web support, browser storage.

## Methodology

Primary: codebase and config analysis of supla-cloud (backend routes, security config, frontend API modules that show
what the web UI actually calls), cross-checked with supla-android/supla-ios and Ostoja's `lib/`. Secondary: public
docs and pub.dev. Verification: one read-only live probe set for CORS and scope behaviour. Fallback: if probes fail
(network, token), rely on `nelmio_cors.yaml` and security config and flag the gap.
Analysis: inventory by feature group; evidence table per claim; options comparison for CORS and scopes.

## Gathering Strategy

### Instances: 8

| # | Category ID | Findings file | Mode | Focus and sub-questions |
| --- | --- | --- | --- | --- |
| 1 | inv-devices-channels | `analysis/findings/inv-devices-channels.md` | local | Devices, subdevices, channels (config, actions, delete, reset counters), measurement logs and history export/deletion. Sources: `IODeviceController`, `ChannelController`, `ChannelMeasurementLogsController`, `frontend/src/devices`, `channels`, `api/devices-api.js`, `channels-api.js`, `subdevices-api.js`. Q: endpoints, methods, scopes, shapes, destructive effects, PAT-capable? |
| 2 | inv-automation | `analysis/findings/inv-automation.md` | local | Schedules, scenes, channel groups, reactions. Sources: `ScheduleController`, `ScenesController`, `ChannelGroupController`, `ReactionController`, frontend `schedules`, `scenes`, `channel-groups` and matching api modules; supla-core scheduler only where cloud relays. Q: as above, plus create/edit/delete shapes, state-condition fields. |
| 3 | inv-organisation | `analysis/findings/inv-organisation.md` | local | Locations, access IDs, client apps, direct links, icons, notifications. Sources: `LocationController`, `AccessIDController`, `ClientAppController`, `DirectLinkController`, `ExecuteDirectLinkController`, `UserIconController`, `NotificationController`, matching frontend dirs and api modules. Q: as above. |
| 4 | inv-account-integrations | `analysis/findings/inv-account-integrations.md` | local | Account (`UserController`), integrations (`IntegrationsController`, `OAuthController`, `MqttSettingsController`, `StateWebhookController`), server info/enums (`ServerController`, `EnumController`), Alexa/Google Home, frontend `account`, `home`. Q: as above; account deletion, password change, webapp-only items. |
| 5 | auth-scopes | `analysis/findings/auth-scopes.md` | local | Full scope list and meaning, which scope each route needs (cross-check with categories 1-4 outputs only by route name), PAT creation (`TokenController`, oauth-personal-tokens), `webapp-auth` scopes and lifetime, OAuth server config, `security.yaml`, token expiry/refresh. Compare one broad PAT, several PATs, re-authentication; relate to ADR-0015/0016/0018. |
| 6 | cors-live | `analysis/findings/cors-live.md` | local + LIVE read-only (only category allowed) | `config/packages/nelmio_cors.yaml`, security/firewall config for `/api/3/*` and `/api/webapp-auth`, web server config in Docker/release files; then GET and OPTIONS preflight (Origin, Access-Control-Request-Method/Headers) against the account's cloud `/api/3/*` and `/api/webapp-auth` (OPTIONS only) and a `svr*` host if documented; GET `token-info` and read-only listings to confirm scope behaviour. Options if CORS is missing: proxy (what it would see), self-hosted cloud, other. Never print token, host, ids; never POST. |
| 7 | flutter-web | `analysis/findings/flutter-web.md` | local + web | `apps/mobile/pubspec.yaml` dependencies (fl_chart, flutter_secure_storage, http, path_provider, dev ones noted), pub.dev platform support; every `dart:io`, `File`, `Socket`, `SecureSocket` use in `lib/` (known: `http_errors.dart`, `file_history_store.dart`, `srpc/supla_srpc_client.dart`; also check `main.dart` and `Platform`); web replacements (IndexedDB/localStorage, package:http browser client); SRPC has no raw TLS on web; browser token storage and risks; ADR-0009, 0020, 0021. |
| 8 | mobile-gap-and-docs | `analysis/findings/mobile-gap-and-docs.md` | local + web | supla-android `app/src/main/java/org/supla/android/features/*` (and supla-ios) mapped to the web feature list: which features exist, which use REST vs SRPC, effort and risk for Ostoja; public Supla API docs/Swagger (`config/supla-api-docs.yaml` as local cross-check), forum, release notes for known web-only features and CORS statements. |

### Rationale
The supla-cloud inventory is split by feature group (1-4) so each agent reads about four controllers plus their
frontend modules. Scopes and PAT mechanics are cross-cutting and have their own agent (5). CORS is separated and is
the only live category, which keeps the probe constraint auditable (6). Flutter web is separate, mostly Ostoja-side
(7). Category 8 covers the mobile gap and public documentation. Categories 1-4 write inventory rows in the common
format: `feature | method path | scope | PAT/webapp-only | destructive | source file:line`.

## Expected Outputs
- `research.md` (synthesis): inventory table, CORS answer, web-readiness list, scope comparison, mobile-gap table,
  proposed feature order, open design questions.
- Findings under `analysis/findings/` (names above).
- No per-actor sections; no recommendations beyond a proposed order.
