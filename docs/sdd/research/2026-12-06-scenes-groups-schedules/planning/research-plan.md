# Research plan: scenes-groups-schedules

Status: draft. Research type: **mixed** (internal: Ostoja REST client, polling, pending tracker, channel list, fake
cloud, live suite, ADR-0012/0013/0014/0015, M1 and control-breadth research; external: supla-cloud REST API v3,
supla-android and supla-ios source, Supla docs and forum). Tier L1 (`docs/sdd/psp.md`). Branch
`scenes-groups-schedules` (from `email-sign-in` at 304853a). Roadmap milestone M4 (`docs/roadmap.md:20`).

## Research overview

Gather the evidence to design scenes, channel groups and schedules in the Ostoja app. The eight research questions
(RQ1-RQ8) are in `research-brief.md`:

- RQ1 scenes. RQ2 channel groups. RQ3 schedules. RQ4 scopes and tokens. RQ5 API versions.
- RQ6 official apps. RQ7 current app reuse. RQ8 testing and safety.

Findings are evidence only. No design decision is taken here. Prior evidence is the start point, not the answer:
M1 research K3 (REST surface, scenes API >= 2.4) and K7 (official apps' features) in
`docs/sdd/research/2026-11-11-mobile-app-foundation/research.md` with `cloudrest-api-surface.md`,
`android-findings.md`, `ios-feature-inventory.md`; control-breadth research
`docs/sdd/research/2026-11-30-control-breadth/research.md` (actions, `possibleActions`, PATCH 202, fake cloud).
Each reused fact is re-verified at a commit SHA or marked "carried over, not re-verified".

## Scope

### In Scope
- `apps/mobile`, `packages/supla_fake_cloud`, `docs/` (ADR-0002, 0005, 0007, 0012-0015, roadmap, PSP, designs and
  threats that touch actions, polling, sign-in scopes; M1 and control-breadth research and findings files).
- Public SUPLA/supla-cloud (REST v3 controllers, entities, scopes, API docs), SUPLA/supla-android, SUPLA/supla-ios
  (read for behaviour), Supla docs and forum.
- Scenes (list, execute, interrupt, running state, errors, icons), channel groups (list, function, members, state,
  actions, response to a group action), schedules (list, fields, enable/disable, errors, subjects), OAuth scopes
  and PAT support, version gates, effect on the four-scope PAT.

### Out of Scope
- Design decisions, code, commits.
- Any live request that executes a scene, acts on a group, or creates/changes/enables/disables a schedule. Live
  reads only (list endpoints, `token-info`) and only if a gatherer needs them and the lead agrees.
- Copying or quoting GPL-2.0 Supla code: describe behaviour in own words; short identifiers (endpoint paths, field
  and action names, constants) are fine.
- Editing schedules or scenes in the app (creating, changing time rules) unless the cloud evidence shows it is the
  only way to enable/disable; M5-M9 topics.

### Source Restrictions
- Every finding cites `file:line`, or a URL with access date (2026-12-06 or later) and, for source code, a commit
  SHA. Memory is not a finding.
- Order: official OpenAPI/docs, then source code, then forum (low confidence).
- GitHub source is read as raw files through `mcp__github__get_file_contents` and `mcp__github__search_code`, pinned
  to the default-branch HEAD SHA recorded at the start of each findings file. WebFetch digests of GitHub pages are
  not evidence for source code; fallback only for docs and forum, marked "digest".
- No token, password, e-mail, cloud host, captions or ids in any file. Use placeholders (`<cloud-host>`, `<id>`).
- Local reads skip `build/`, `.dart_tool/`, `vendor/`, `patrol_test/test_bundle.dart`; never open or print
  `~/.config/ostoja.env`. Fixture files are read for shape only: do not copy captions, ids or hosts from them.

## Success Criteria

### Concrete Deliverables
- [ ] RQ1: scene endpoint table (list with `include`, execute, interrupt, any bulk state call): method, path, body,
      response code, fields (caption, location, icon, operations, state, remaining time, initiator); errors (disabled,
      already running, offline device); icon fields.
- [ ] RQ2: group endpoint table; group function and members; state shape (aggregated or per member); allowed actions
      per function vs a channel's `possibleActions`; response to a group action (code, partial failure shape); location
      and hidden flags.
- [ ] RQ3: schedule endpoint table; the fields a schedule shows (subject, action, mode, next run times, enabled,
      caption); enable/disable call and body; error cases (subject gone, invalid); which subject types exist
      (channel, group, scene).
- [ ] RQ4: scope table: each endpoint to the scope it needs; whether a PAT can carry each scope (and where that is
      defined); consequences for ADR-0014/0015: start check, saved tokens, e-mail sign-in PAT creation, fake-cloud
      scope list. Listed as facts, no recommendation.
- [ ] RQ5: version table: endpoint or field to minimum API version; differences from older versions; how the cloud
      exposes its version (`/server-info`, headers) and what the app could check.
- [ ] RQ6: per official app (android, ios): where scenes, groups and schedules appear, read-only vs editable,
      running-scene and group-state presentation, confirmation or error behaviour, with file references at a SHA.
- [ ] RQ7: reuse map with `file:line`: what in client, ports, polling, pending tracker, list sections and
      `ChannelState` serves each subject unchanged, with small change, or needs new code.
- [ ] RQ8: fake-cloud needs per subject (fixtures via sanitiser vs hand-made, `/_control/` additions, scope list);
      what a live test could cover read-only; list of calls that must never be made live; side-effect risks.
- [ ] Contradictions list (M1/control-breadth claims vs current source) and open questions for the design.

### Information Quality Requirements
- API claims: two sources (OpenAPI/docs plus source, or two source files) else marked single-source.
- Confidence: high (two agreeing sources at a SHA), medium (one authoritative source), low (forum, inference).
- Gaps are stated as "no evidence found" with the queries tried.
- No recorded fixture value (caption, id, host) is copied into findings.

## Actors

No actors identified: research is actor-agnostic. (One role, the household user, who runs scenes, switches groups and
toggles schedules. Per-actor output is not needed.)

## Information Layers

### Big Picture
- What each subject is for and how the official apps place it (own tabs or mixed with channels); read-only vs
  editable; what M4 can offer with REST only; version and scope constraints on who can use it (RQ4, RQ5, RQ6).

### Modeling
- Entities and relations: scene (operations on channels, groups, other scenes, schedules), group (function, members),
  schedule (subject, action, mode, state); running-state model of a scene; what a group's state means; how scopes
  map to subjects; where these fit `ChannelState` / `ChannelAction` / ports (RQ1-RQ3, RQ7).

### Implementation
- Endpoints, query `include` values, request and response shapes, status codes, errors, scope names, version gates;
  app files and tests touched; fake-cloud routes and fixtures; live-suite cases (RQ1-RQ5, RQ7, RQ8).

## Methodology

Primary: parallel evidence gathering with two local gatherers (app reuse; test/safety) and five web gatherers, one
per cloud subject plus scopes/versions and official apps. Cloud findings come from supla-cloud source (controllers,
entities, security annotations) cross-checked with the OpenAPI/API docs; official-app findings from supla-android
and supla-ios source. Fallback: if `get_file_contents` cannot reach a path, use `search_code` to locate it, then
`gh api` read-only; docs via WebFetch (marked digest); forum only for gaps, low confidence. The analysis phase
builds per-subject endpoint tables, a scope/version matrix, a reuse and change map, a contradictions list and open
design questions, consolidated into `research.md`. Analysis framework: technical (component identification, flow
analysis, integration mapping) plus requirements-style gap identification.

## Gathering Strategy

### Instances: 7

| # | Category ID | Local/Web | Focus Area | Brief questions | Output (under `analysis/findings/`) |
| --- | --- | --- | --- | --- | --- |
| 1 | ostoja-reuse | local | Client, ports, polling, pending tracker, list, states | RQ7 | `ostoja-reuse.md` |
| 2 | ostoja-test-safety | local | Fake cloud, sanitiser, live suite, recorder, safety rules | RQ8 | `ostoja-test-safety.md` |
| 3 | cloud-scenes | web | supla-cloud scenes API at pinned SHA | RQ1 | `cloud-scenes.md` |
| 4 | cloud-channel-groups | web | supla-cloud channel-group API | RQ2 | `cloud-channel-groups.md` |
| 5 | cloud-schedules | web | supla-cloud schedules API | RQ3 | `cloud-schedules.md` |
| 6 | cloud-scopes-versions | web | OAuth scopes, PAT support, API version gates | RQ4, RQ5 | `cloud-scopes-versions.md` |
| 7 | official-apps | web | supla-android and supla-ios presentation | RQ6 | `official-apps.md` |

### Per-gatherer scope

1. **ostoja-reuse (local).** Layers: Modeling, Implementation. Sources: `apps/mobile/lib/domain/**`
   (`ChannelRepository`, `ChannelAction`, `ChannelState`, errors), `lib/entry/adapters/supla_cloud_rest_client.dart`
   and `http_errors.dart`, `lib/entry/flutter/{poll_controller,pending_tracker}.dart`, `channels/`, `ui/`
   (`ChannelCard`), `icons/`, `lib/use_cases/{list_channels,refresh_channel_states,execute_channel_action,
   load_user_icons}.dart`, `lib/entry/config/app.dart`, ADR-0005/0007/0012/0013. Questions: for scenes, groups and
   schedules, which pieces are reusable as is, with small change, or new (client methods, domain types, polling of
   a second collection, pending tracking for a scene or group action, list sections, user icons, confirm gate);
   response-code handling (202) and error mapping; `file:line` for each.
2. **ostoja-test-safety (local).** Layers: Implementation, Big Picture. Sources: `packages/supla_fake_cloud/{lib/src/
   server.dart,state.dart,sanitiser.dart,history.dart},bin/{serve,record}.dart`, `fixtures/`, its tests,
   `apps/mobile/test/{unit,widget,integration,live,support}`, `patrol_test/`, `dart_test.yaml`, `justfile`,
   `docs/adr/{0003,0014,0015}`, `docs/sdd/{psp.md,threats/*.md}`, control-breadth `ostoja-fixtures-live.md` and
   `safety-and-split.md`. Questions: how routes, scope validation (`token-info` scopes) and `/_control/` work today;
   what each subject needs (fixtures vs hand-made, recorder changes, sanitiser rules for new ids/captions);
   what a live test may do read-only; which calls are forbidden (execute scene, group action, schedule change);
   how the live safe-channel rule extends to groups and scenes. No external access; no live requests.
3. **cloud-scenes (web).** Layers: Big Picture, Modeling, Implementation. Sources: SUPLA/supla-cloud controllers and
   entities for scenes (`SceneController` or equivalent), scene state and execution (`executing`, remaining time,
   initiator), operation entity, serialization groups, API docs, `docs/sdd/research/2026-11-11-mobile-app-foundation/
   analysis/findings/cloudrest-api-surface.md` (K3 claims to re-verify). Questions: RQ1 in full.
4. **cloud-channel-groups (web).** Layers: Modeling, Implementation. Sources: supla-cloud channel-group controller,
   entity, state endpoint, action handling (`PATCH /channel-groups/{id}`), allowed actions per function, error
   mapping, API docs. Questions: RQ2 in full; compare with channel action path (PATCH 202).
5. **cloud-schedules (web).** Layers: Modeling, Implementation. Sources: supla-cloud schedule controller, entity,
   modes, next-run computation, enable/disable and validation, subject types, API docs. Questions: RQ3 in full;
   note whether next run times are server-computed fields.
6. **cloud-scopes-versions (web).** Layers: Big Picture, Modeling. Sources: supla-cloud OAuth scope definitions and
   security annotations per endpoint, PAT creation UI/API (which scopes a PAT may carry), server-info/version
   exposure, API changelog, Supla docs; Ostoja ADR-0002/0014/0015 and `cloudrest-auth.md` for the current scope
   list. Questions: RQ4 and RQ5 in full; scope names as found, not as assumed in the brief.
7. **official-apps (web).** Layers: Big Picture, Implementation. Sources: SUPLA/supla-android and SUPLA/supla-ios
   (UI for scenes, groups and schedules; use of REST vs SRPC for them; running-scene display; group state display;
   confirm dialogs), Supla docs/user guides, M1 K7 and `android-findings.md`, `ios-feature-inventory.md`.
   Questions: RQ6 in full; note which data the apps get over SRPC only (not available to REST clients). Describe
   behaviour only (GPL-2.0).

### Rationale
Two source families (internal, external). Local work splits by concern: what to reuse in the app, and how to test
safely. Web work follows the three subjects (each with its own controller, entity and error cases), plus one
cross-cutting gatherer for scopes and versions (RQ4, RQ5, feeds ADR-0014/0015 impact) and one for the official
apps (a different repo family). Seven of eight; none overlaps by source or question. Web gatherers use raw GitHub
reads pinned to one SHA per repo, recorded in each findings file header.

## Expected Outputs
- `analysis/findings/<category>.md` x 7, each finding with source, access date, SHA and confidence.
- Analysis phase: per-subject endpoint tables, scope/version matrix, reuse and change map, test/safety plan facts,
  contradictions, open design questions, consolidated into `research.md`.
