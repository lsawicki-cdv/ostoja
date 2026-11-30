# Research brief — control-breadth

Status: draft
Feature: control-breadth (roadmap M3) · Tier: L1 (docs/sdd/psp.md) · Branch: `control-breadth` (from `main` at
118c9ef)
Research type: **mixed** (internal: the Ostoja app, fake cloud, fixtures, prior SDD artifacts; external: Supla Cloud
REST API v3 and the open-source Supla code and docs)

Classification self-check: the question asks how an external product (Supla Cloud) exposes functions, actions and
state for channel kinds the app does not support yet. That needs current public sources (the Supla Cloud OpenAPI
spec, supla-cloud and supla-core source, Supla docs) → type set to mixed.

## Goal

Gather the evidence needed to design roadmap M3 "Control breadth": dimmers, RGB/RGBW, CCT; gates, garage doors,
locks; valves; other window types (roof window, facade blinds, awnings, curtains); staircase timer; thermostat
modes, heat/cool, weekly schedule; rename channels. And recommend how M3 splits into separately designed features,
as M2 was split into sensors-meters-icons and sensor-history.

## Research questions

1. **Supla Cloud REST API v3, per M3 function**: function ids and names, `possibleActions`, action names and payload
   fields (e.g. brightness, colour, hue, colour brightness, white temperature, percentage, tilt, open/close,
   open-close, toggle, HVAC mode and setpoints), state keys returned by `GET /channels/states` and
   `?include=state`, the `config` fields needed (e.g. tilt, opening/closing time, temperature constraints,
   sub-channels, sensor pairing), API version notes, and which cases are read-only. Thermostat: modes
   (`HVAC_SWITCH_TO_PROGRAM_MODE`, `HVAC_SWITCH_TO_MANUAL_MODE`, `HVAC_SET_PARAMETERS`, heat/cool/auto), weekly
   schedule read and write. Rename: `PUT`/`PATCH /channels/{id}` with `caption`, and the scope it needs (the app
   currently holds exactly `channels_r`, `channels_ea`, `locations_r`).
2. **Existing data**: which of these functions appear in the fake-cloud fixtures
   (`packages/supla_fake_cloud/fixtures/`) and its hand-made entries, and what the live account has (counted by
   function only — no ids, captions or host).
3. **The current app**: how `ChannelState` (sealed, per kind, ADR-0007), `ChannelAction`, the adapter's function
   mapping, `ChannelCard`, the thermostat screen and dial, `PendingTracker` and `channel_texts` would extend; which
   tests (unit, widget, golden, integration, Patrol, live contract) and fake-cloud routes are affected; how the
   current shutter and thermostat support is built, as the pattern to follow.
4. **Safety for live tests**: which M3 actions are physically risky (gates, garage doors, locks, valves, heating
   modes) and what the existing STOP-only rule and live suite imply; what the fake cloud must cover instead.
5. **Split**: a recommended grouping of M3 into features, with dependencies and the evidence behind each group
   (shared state shape, shared screen, shared risk).

## Scope

- In: the Ostoja repository (`apps/mobile`, `packages/supla_fake_cloud`, `docs/`), the Supla Cloud OpenAPI
  spec and docs, the public supla-cloud, supla-core and supla-android repositories on GitHub (read for behaviour,
  not copied), Supla forum posts where official sources are silent.
- Out: design decisions, code, calling the live cloud with any action other than reads, copying GPL-2.0 Supla code
  into the repository.

## Constraints

- Every finding cites a URL (with access date) or `file:line`.
- No token, cloud host, channel captions or ids in any file; live-account findings are counts per function.
- No live action is sent; reads only.

## Success criteria

- Each M3 function has its id, actions with payloads, state keys and config needs, each with a source and a
  confidence level; contradictions listed.
- A list of app files, tests and fake-cloud parts a change would touch.
- A recommended split of M3 with reasons.
