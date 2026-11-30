# Research plan: control-breadth

Status: draft. Research type: **mixed** (internal: Ostoja app, fake cloud, fixtures, prior SDD artifacts; external:
Supla Cloud REST API v3 spec and docs, public supla-cloud / supla-core / supla-android repositories, Supla forum).
Tier L1 (`docs/sdd/psp.md`). Branch `control-breadth` (from `main` at 118c9ef). Roadmap milestone M3
(`docs/roadmap.md:15`).

## Research overview

Gather the evidence needed to design M3 "Control breadth": dimmers, RGB/RGBW, CCT; gates, garage doors, locks;
valves; other window types (roof window, facade blinds, awnings, curtains); staircase timer; thermostat modes,
heat/cool, weekly schedule; rename channels. And recommend how M3 splits into separately designed features (as M2
was split into sensors-meters-icons and sensor-history). The five research questions (RQ1-RQ5) are in
`research-brief.md`:

- RQ1 Supla Cloud REST API v3 per M3 function: ids, `possibleActions`, action names and payloads, state keys,
  config fields, version notes, read-only cases; HVAC modes and weekly schedule; rename verb and scope.
- RQ2 existing data: M3 functions in the fake-cloud fixtures and hand-made entries; live account counts per function.
- RQ3 the current app: extension points and affected tests/fake-cloud parts; how shutter and thermostat support is
  built (the pattern to follow).
- RQ4 safety for live tests: risk per function, STOP-only rule, what the fake cloud must cover.
- RQ5 recommended split with dependencies and evidence.

Findings are evidence only. No design decision is taken here.

## Scope

### In Scope
- `apps/mobile`, `packages/supla_fake_cloud`, `docs/` (roadmap, ADRs 0005/0007/0003/0006/0011, designs and reviews
  of mobile-app-foundation, sensors-meters-icons, sensor-history, ux-refresh; prior research).
- Supla Cloud OpenAPI spec and docs; public supla-cloud, supla-core, supla-android repositories on GitHub (read for
  behaviour); Supla forum posts and help pages where official sources are silent.
- The live account: read-only `GET` requests, results reduced to counts per function id.

### Out of Scope
- Design decisions, code, any commit.
- Any live request other than `GET`; no action of any kind is sent in this research (not even STOP).
- Copying or quoting GPL-2.0 Supla code (behaviour is described in own words; short identifiers such as function or
  action names are fine).
- M4 scenes/groups/schedules, M5 SRPC, other milestones (note only where M3 depends on them).

### Source Restrictions
- Every finding cites a URL with access date (2026-11-30 or later) or `file:line`. Memory is not a finding.
- Official order: OpenAPI spec / docs first, then source code (supla-cloud, supla-core, supla-android), then forum
  (lower confidence). Mark each finding with confidence (high: spec + source or fixture agree; medium: one
  authoritative source; low: forum/inference). List contradictions.
- Never print or write the token, cloud host, channel captions or ids. Live results: counts per function id only.
  Fixture facts only from the sanitised fixtures.
- Skip `build/`, `.dart_tool/`, `vendor/`, generated `patrol_test/test_bundle.dart`.

## Success Criteria

### Concrete Deliverables
- [ ] RQ1: per M3 function (dimmer, dimmer+RGB, RGB, CCT, and the other function ids; gate, gateway/garage door,
      door lock, gate-opener variants; valve; roof window, facade blind, terrace awning, curtain, projector screen,
      vertical blind if any; staircase timer; thermostat/HVAC functions; rename): function id and name,
      `possibleActions`, action names with payload fields and ranges, state keys, `config` fields needed,
      read-only cases, API version notes; each with source and confidence; contradictions list.
- [ ] RQ1 thermostat: modes and their actions (`HVAC_SWITCH_TO_PROGRAM_MODE`, `HVAC_SWITCH_TO_MANUAL_MODE`,
      `HVAC_SET_PARAMETERS`, heat/cool/auto), state keys for mode/setpoints, weekly schedule read and write
      (endpoint, payload shape).
- [ ] RQ1 rename: verb (`PUT` or `PATCH`), field (`caption`), required scope (compared with the held
      `channels_r`, `channels_ea`, `locations_r`), whether a scope change forces new tokens.
- [ ] RQ2: table function id -> present in fixtures (`channels.json`, `states.json`) / hand-made entry / absent;
      table function id -> count in live account (no ids/captions/host).
- [ ] RQ3: list of app files, tests and fake-cloud parts a change would touch, with `file:line`; description of
      how shutter and thermostat are built end to end (domain, adapter mapping, card, screen, pending, texts,
      tests).
- [ ] RQ4: table function -> physical risk, whether the live suite can cover it, fake-cloud coverage needed; what
      the STOP-only rule and the live safe channel imply.
- [ ] RQ5: recommended grouping of M3 into features, dependencies, and evidence for each group (shared state shape,
      shared screen, shared risk, shared scope), with M2 split precedent.
- [ ] Contradictions between sources and open questions for the design.

### Information Quality Requirements
- API claims: spec or docs plus source (two sources) else marked single-source.
- Code claims confirmed at `file:line`; GitHub claims with the file URL and branch/commit.
- Gaps stated as "no evidence found" with the queries tried.

## Actors

No actors identified: research is actor-agnostic. (Household users controlling lights, gates, shutters and heating
exist, but no per-actor output is requested.)

## Information Layers

### Big Picture
- Which M3 functions exist in Supla and which are control vs read-only; which need a scope change (rename); how M3
  could split into features; live-test risk classes.

### Modeling
- State and action shapes per function family (on/off, brightness, colour, white temperature, percentage, tilt,
  open/close, timer, HVAC mode/setpoints/schedule); how they map onto the sealed `ChannelState` / `ChannelAction`
  (ADR-0007); shared shapes between functions.

### Implementation
- Concrete endpoints, payload fields, config fields, API versions; app files, widgets, tests, fake-cloud routes and
  fixtures to touch; live contract test limits.

## Methodology

Primary: parallel evidence gathering, three local gatherers (app, fixtures plus live counts, safety and split
evidence) and three web gatherers (API spec/docs, Supla source for control functions, Supla source for HVAC and
rename). Fallback: if the OpenAPI spec is not retrievable, read the supla-cloud controllers and the docs on GitHub;
if GitHub raw pages fail, use `gh api` for read-only fetches; forum posts as last resort with low confidence.
Analysis: per-function table (id, actions, payload, state, config, confidence), then app-extension map, then risk
table, then split recommendation.

## Gathering Strategy

### Instances: 6

| # | Category ID | Local/Web | Focus Area | Layers | Output (under `analysis/findings/`) |
| --- | --- | --- | --- | --- | --- |
| 1 | ostoja-app | local | Domain, adapter, UI, tests, fake-cloud routes: extension points (RQ3) | Modeling, Implementation | `ostoja-app.md` |
| 2 | ostoja-fixtures-live | local | Fixture/hand-made functions; read-only live counts per function (RQ2) | Implementation | `ostoja-fixtures-live.md` |
| 3 | supla-api-spec | web | OpenAPI spec and docs: actions, payloads, states, config, rename scope (RQ1) | Implementation | `supla-api-spec.md` |
| 4 | supla-source-control | web | supla-cloud/core/android behaviour for dimmer/RGB/CCT, gates, locks, valves, blinds, staircase (RQ1) | Modeling, Implementation | `supla-source-control.md` |
| 5 | supla-source-hvac-rename | web | supla-cloud/core/android behaviour for HVAC modes, weekly schedule, rename, scopes (RQ1) | Modeling, Implementation | `supla-source-hvac-rename.md` |
| 6 | safety-and-split | local | Live-test risk per function; grouping evidence from prior designs/reviews/ADRs (RQ4, RQ5) | Big Picture, Modeling | `safety-and-split.md` |

### Per-gatherer scope

1. **ostoja-app (local)**. Sources: `apps/mobile/lib/domain/**` (`channel_function.dart`, `channel_state.dart`,
   `channel_action.dart`, `state_kind.dart`, `channel.dart`), `lib/entry/adapters/supla_cloud_rest_client.dart`,
   `lib/entry/flutter/**` (`channels/`, `thermostat/`, `ui/` incl. `ChannelCard`, `TemperatureDial`, `icons/`,
   `channel_texts.dart`, `pending_tracker.dart`, `poll_controller.dart`), `lib/entry/config/app.dart`,
   `lib/use_cases/**`, tests (`test/unit`, `test/widget`, `test/integration`, `test/goldens`, `test/live`,
   `patrol_test/app_test.dart`), `packages/supla_fake_cloud/lib/src/**` and its tests. Questions: how a function id
   maps to a `ChannelState` kind and to actions (cite each switch/map); how shutter and thermostat are built end to
   end; where `possibleActions` and `PATCH {"action":...}` are built and which payload fields exist; how
   `PendingTracker` matches requested to observed state; which texts (`channel_texts`) and icons are per kind; which
   tests enumerate kinds or function ids (exhaustive switches, goldens); which fake-cloud routes handle actions and
   whether they mutate state; list of files an added kind would touch, and the architecture-test constraints.
2. **ostoja-fixtures-live (local, live reads)**. Sources: `packages/supla_fake_cloud/fixtures/*.json`, hand-made
   entries (`"_handmade": true`), `~/.config/ostoja.env` (read the env, never print it). Questions: for each M3
   function id, is there a recorded or hand-made channel, with which `possibleActions`, state keys and config keys
   (key names only, no values that identify the account); live: `GET /channels` (and `GET /channels/states` if
   needed) only, reduced to a count per function id, using a throwaway script in the scratchpad that prints
   function ids and counts only; no action, no write, no caption/id/host in output or files; also record which M3
   functions the live account lacks (so fixtures must be hand-made).
3. **supla-api-spec (web)**. Sources: Supla Cloud OpenAPI spec (`https://cloud.supla.org/api-docs/`, the
   `supla-cloud` repo's OpenAPI source under `src/` / `web-frontend` / `docs`, `https://svr.supla.org` docs),
   `https://github.com/SUPLA/supla-cloud`, Supla developer docs (`https://www.supla.org/arduino/`,
   `https://github.com/SUPLA/supla-core`, `https://github.com/SUPLA/supla-cloud/wiki`), API changelog/version notes.
   Questions: RQ1 per function: function ids and names, `possibleActions` list, action names and payload fields
   (brightness, color, color_brightness, hue, white temperature, percentage, tilt, open, open-close, toggle,
   `HVAC_*`), state keys of `GET /channels/states` and `?include=state`, `config` fields, rename endpoint, verb,
   fields and scope table (`channels_rw` vs `channels_ea`), minimum API version per item; read-only cases.
4. **supla-source-control (web)**. Sources: `supla-cloud` (function enums, `ChannelFunction`, `ChannelFunctionAction`,
   action executors/validators, state transformers), `supla-core` (action parameter handling, function ids, value
   layout for dimmer/RGB/CCT/gate/lock/valve/staircase), `supla-android` (UI behaviour: how the official app
   controls these functions, tilt, percent semantics, confirmation for gates/locks). Questions: per function the
   behaviour of each action and payload ranges (0-100, hue 0-359, white temperature range), state key names, config
   (opening time, tilt, sensor pairing, valve flood sensor, staircase time), differences between function ids that
   look alike (garage door vs gate vs gateway, roof window vs facade blind vs awning vs curtain vs vertical blind),
   which states are optimistic vs confirmed. Describe, do not copy.
5. **supla-source-hvac-rename (web)**. Sources: same repos plus Supla forum and help pages. Questions: HVAC function
   ids (thermostat, heat/cool, auto, domestic hot water, differential), modes (off, heat, cool, auto, program, manual,
   fan only, dry), actions and payloads (`HVAC_SWITCH_TO_PROGRAM_MODE`, `HVAC_SWITCH_TO_MANUAL_MODE`,
   `HVAC_SET_PARAMETERS`, `HVAC_SET_TEMPERATURE`, `HVAC_SET_TEMPERATURES`), state keys (mode, setpoints,
   `flags`), weekly schedule representation in `config` and the write path (`PUT/PATCH /channels/{id}` with
   `config`), validation and constraints (`temperatureConstraints`, schedule quanta, programs 1-4); rename: verb,
   `caption` field, scope check in supla-cloud, whether `channels_ea` suffices, how scope changes affect existing
   tokens (cite the token-creation UI/docs).
6. **safety-and-split (local)**. Sources: `docs/sdd/design/*`, `docs/sdd/review/*`, `docs/adr/*`,
   `docs/sdd/research/2026-11-17-sensors-and-history/research.md`, `docs/sdd/research/2026-11-11-mobile-app-foundation/
   research.md`, `docs/sdd/psp.md`, `apps/mobile/test/live/supla_cloud_live_test.dart`, `justfile`, CLAUDE.md "Safety
   rules". Questions: what the live suite does and may do (STOP-only, safe channel), how M1/M2 designs handled
   risk and what reviews flagged; how M2 was split and on what grounds (shared state shape, shared screen, size,
   risk) as precedent; ADR constraints on adding state kinds; PSP tier/security context relevant to actions on
   gates and locks (confirmation, scope); open notes carried over. Output a candidate table function -> physical
   risk (gate/door/lock/valve/heating), fake-cloud-only coverage needs, and the grouping evidence. Do not recommend
   the final split (analysis phase does); list the evidence.

### Rationale
Two source families need separate effort: internal (app, data, process) and external (API, source). The three web
gatherers are split by topic (spec/docs, control-function source, HVAC/rename source) to keep each within a
manageable read of large repositories without overlap. The suggested five categories were kept; the Supla source
category was split in two because HVAC schedules and rename scope are the most uncertain parts. Web gatherers are
read-only (`gh api`, WebFetch, WebSearch); only gatherer 2 touches the live account, with `GET` and counts only.

## Expected Outputs
- `analysis/findings/<category>.md` x 6, each finding with source, access date and confidence.
- Analysis phase: per-function API table, app-extension map, risk table, recommended split, contradictions and open
  questions, consolidated into `research.md`.
