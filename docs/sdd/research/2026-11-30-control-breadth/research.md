# Research — control-breadth

Status: draft
Feature: control-breadth (roadmap M3) · Tier: L1 (`docs/sdd/psp.md`) · Type: mixed · Date: 2026-11-30
Reads: `planning/research-brief.md`, `planning/research-plan.md`, `planning/sources.md`, `analysis/findings/*`

## Question

For each M3 function (dimmers, RGB/RGBW, CCT; gates, garage doors, locks; valves; roof window, facade blinds, awnings,
curtains and other covers; staircase timer; thermostat modes, heat/cool, weekly schedule; channel rename): what does
Supla Cloud REST API v3 expect and return, what do the fixtures and the live account already contain, how does the
current app extend, what limits apply to live tests, and how should M3 split into separately designed features?

## Scope

- In: the Ostoja repository (`apps/mobile`, `packages/supla_fake_cloud`, `docs/`); the v3 OpenAPI spec and the
  supla-cloud wiki; the public supla-cloud, supla-core and supla-android repositories at pinned commits
  (`4e2bfb5`, `18abf34`, `a206dd3`); one Supla forum search; accessed 2026-11-30.
- Out: design decisions, code, any live request other than one `GET /channels?include=state` reduced to counts and
  key names per function, copying GPL-2.0 code.
- No token, host, caption or id recorded.

## Sources consulted

8 categories, 8 findings files (`analysis/findings/00-summary.md`): 3 local (app, fixtures and live counts, safety
and split) and 5 web (spec and wiki, two source reads through WebFetch digests, two gap-filling reads of raw files
through the GitHub tools, added at the engineer's request). Cross-checks in `99-verification.md` (four checks against
local code, 12 agreements, 9 contradictions resolved or open); excluded material in `98-rejected.md`.

## Key findings

| # | Finding | Evidence | Confidence |
| --- | --- | --- | --- |
| K1 | Every M3 control is `PATCH /channels/{id}` with `action` plus params at the top level, scope `channels_ea` (held), answer 202; invalid params or an action outside `possibleActions` give 400, some guards 409. The existing request path and `ActionRejected` mapping cover it. | supla-api-spec §2, §5; gaps-core-android §3.3; ostoja-app §2 | High |
| K2 | Lights: 180 `DIMMER`, 185 `DIMMER_CCT`, 190 `RGBLIGHTING`, 200 `DIMMERANDRGBLIGHTING`, 205 `DIMMER_CCT_AND_RGB` offer `SET_RGBW_PARAMETERS`, `TURN_ON`, `TURN_OFF`, `TOGGLE`. Params: `brightness` 0-100, `white_temperature` 0-100 (0 warm, 100 cold), one colour form (`color` int or `0x`/`#` hex, `hue` 0-359, `hsv`, `rgb`); `color_brightness` deprecated. State: `on`, `brightness`, `white_temperature`, `color`, `color_brightness`, `hue`. | supla-api-spec §3; supla-source-control §4; gaps-core-android §1.3 | High (ids, actions), Medium (state of 185/205) |
| K3 | Gate 20 and garage door 30 offer `OPEN`, `CLOSE`, `OPEN_CLOSE`; gateway lock 10 and door lock 90 offer `OPEN` only. They have no state of their own: the cloud returns the paired opening sensor's `hi` (and `partial_hi` for a gate's second sensor), or nothing without a sensor. `OPEN_CLOSE` sends one fixed impulse; the device decides what it does. | supla-api-spec §3; supla-source-control §5; gaps-core-android §3.2 | High (actions), Medium (state, OPEN_CLOSE effect) |
| K4 | Covers: roller shutter 110, roof window 115, facade blind 900, terrace awning 910, projector screen 920, curtain 930, vertical blind 940, roller garage door 950 share `REVEAL`, `SHUT`, `REVEAL_PARTIALLY`, `SHUT_PARTIALLY`, `STOP` and the state key `shut` (percent shut: 0 open, 100 shut) plus calibration and motor flags. Only 900 and 940 take `tilt` 0-100 and return `tiltPercent`/`tiltAngle`. The official app sends `SHUT_PARTIALLY` on slider release. | supla-api-spec §3; supla-source-control §6; gaps-core-android §1.2, §2.1, §3.1 | High |
| K5 | Staircase timer 300 acts like a switch (`TURN_ON`, `TURN_OFF`, `TOGGLE`; state `on`, `currentOverload`); there is no remaining-time key, only `config.relayTimeS`. | supla-api-spec §3; supla-source-control §8 | Medium-High |
| K6 | Valve 500 offers `OPEN`, `CLOSE`; state `closed`, `manuallyClosed`, `flooding`, `motorProblem`. The cloud refuses `OPEN` through the API while the valve is flooded or manually closed. Valve 510 has no actions and stays read-only. Valve 500 shows as unsupported in the app today. | supla-api-spec §3; supla-source-control §7; 99-verification V3 | High (actions), Medium (guard status) |
| K7 | Thermostat 420 offers `TURN_ON`, `TURN_OFF`, `SWITCH_TO_PROGRAM_MODE`, `SWITCH_TO_MANUAL_MODE`, `HVAC_SET_TEMPERATURE` (recorded and live). State `mode` is `OFF`, `HEAT`, `COOL`, `HEAT_COOL` or `NOT_SET`; `manual` false means the weekly schedule runs; `weeklyScheduleTemporalOverride` marks a temporary change. `SWITCH_TO_MANUAL_MODE` restores the last manual setpoints; `TURN_ON` restores the mode before off. Heat/cool 422 uses `HVAC_SET_TEMPERATURES` with `temperatureHeat`/`temperatureCool`, heat at most cool minus `autoOffsetMin`. None of this needs a new scope. | supla-api-spec §3; supla-source-hvac-rename §1-4; gaps-hvac-rename §2; ostoja-fixtures-live A3 | High (actions, mode values), Medium (device semantics) |
| K8 | The weekly schedule is `config.weeklySchedule` (and `altWeeklySchedule` for cooling): `quarters`, 672 values from Monday 00:00 in 15-minute steps, 0 off, 1-4 a key of `programSettings` (`mode`, `setpointTemperatureHeat`, `setpointTemperatureCool`). Reading needs only `channels_r`. Writing is `PUT /channels/{id}` with a partial `config`; with `configBefore` the server answers 409 if that key changed meanwhile. | supla-api-spec §3; gaps-hvac-rename §1 | High |
| K9 | Rename is `PUT /channels/{id}` with only `caption` (string, at most 100), answer 200 with the channel; it also renames the device's action-trigger channels. | supla-api-spec §4; gaps-hvac-rename §3 | High |
| K10 | Rename and schedule writes need `channels_rw`, which the app does not require today. The app accepts a broader token already (it checks only missing scopes). Personal-token scopes cannot be edited: a user must generate a new token in the Supla web app and revoke the old one. `channels_rw` does not imply `channels_ea`. | supla-api-spec §5; supla-source-hvac-rename §6-8; gaps-hvac-rename §4; 99-verification V1 | High |
| K11 | The app hard-codes controls (`isControllable`, `offers`) and never reads `possibleActions`; `ChannelAction` has six subtypes and `execute` and `PendingTracker._confirms` are exhaustive over it; cards choose their layout by offered action; `ThermostatState` holds one target and no mode. Each new state shape is a sealed subtype (ADR-0007), each new endpoint needs a fixture and a contract test (ADR-0005), and new controls extend `ChannelCard` (ADR-0010). | ostoja-app §1-8, §12-13; safety-and-split §3.2-3.8 | High |
| K12 | Fixtures and the live account have no M3 function except 420 (20) and 500 (1). Every other M3 function needs a hand-made fake-cloud entry, whose `possibleActions` cannot be checked against a real channel. The fake has no config or caption write and no timers. | ostoja-fixtures-live A2, B3; ostoja-app §10; safety-and-split §5, §7.5 | High |
| K13 | The live suite sends only `STOP` to the safe roller shutter; no rule covers other functions. The live account has no gate, lock, light or cover besides the shutters; its 20 thermostats and one valve control real heating and water. | safety-and-split §1; ostoja-fixtures-live B1 | High |
| K14 | Risk classes: high for gates, garage doors and locks (motion, security), medium-high for the valve (water), medium for covers and thermostat modes or setpoints, low for lights, staircase timer and rename. The official Android app sends gate and lock actions without confirmation (list, widgets, Android Auto, NFC, gate screen) and confirms valve actions only after a pre-check error. | safety-and-split §2, §3.6; supla-source-control §5, §7; gaps-core-android §2.3 | High (classes), Medium (Android, PIN unread) |
| K15 | The PSP lists "safety-relevant" products under L3 (`psp.md:36`) and its escalation trigger is a placeholder (`psp.md:52`). Gate and lock control would be the first such control in Ostoja; whether it changes the tier is not stated anywhere. | safety-and-split §3.8, §7.7 | High (text) |
| K16 | Precedent: M2 was split when one part was as much work as the rest and needed its own decision; M2c deferred thermostat modes and on/off to M3. Earlier features were 17-29 plan tasks each. | safety-and-split §3.1 | High |

## Recommended split (evidence for the design; the engineer decides)

The functions group by shared state shape, shared actions, risk class and token scope (K2-K16):

| # | Candidate feature | Content | Why together | New scope | Risk | Depends on |
| --- | --- | --- | --- | --- | --- | --- |
| 1 | `cover-controls` | Roof window, facade blind (tilt), awning, projector screen, curtain, vertical blind, roller garage door; partial position for the existing shutter | One state shape (`ShutterState` plus tilt) and the actions the shutter already uses; smallest step | no | medium | — |
| 2 | `lighting-controls` | Dimmer, CCT, RGB, dimmer+RGB, dimmer CCT+RGB; staircase timer as on/off | One new state shape and one action (`SET_RGBW_PARAMETERS`); new brightness/colour screen | no | low | — |
| 3 | `thermostat-modes` | On/off, program and manual mode, mode and schedule-running state, heat/cool setpoints (422), read-only schedule view | Deferred from M2c; same thermostat screen and dial; works with the current token | no | medium | — |
| 4 | `open-close-controls` | Gate, garage door, gateway lock, door lock, valve 500 | Open/close actions, state from paired sensors or valve flags; the high-risk class needs its own threat focus (confirmation, pending without own state, PSP tier question K15) | no | high | — |
| 5 | `channel-writes` | Rename and weekly schedule editing | Both are `PUT /channels/{id}` with `channels_rw`: a scope change, a new token flow, a new endpoint in the adapter and the fake, 409 conflict handling | `channels_rw` | low to medium | 3 (schedule view) |

Candidates 1-4 each add actions to the sealed `ChannelAction`, so whichever comes first decides how controls are
offered (keep `offers` hard-coded or read `possibleActions`); that choice may deserve an ADR. Valve 510 and functions
400, 423, 424 stay out (no actions, legacy or not on the account).

## Contradictions

- Action names: `SWITCH_TO_PROGRAM_MODE`/`SWITCH_TO_MANUAL_MODE`, not the `HVAC_`-prefixed aliases (99-verification C1).
- `percentage` and `tilt`: the spec says 0-100, the code also accepts negative and signed values as deltas (C3).
- State annotations in the spec name keys the code does not return (`connected`, `calibrationFailed`) (C4).
- `CLAUDE.md` lists the shutter actions the app uses, not all the cloud offers (C7).
- The M1 review note that `isControllable` is unused is stale (C9).

## Open questions for the design

1. Which candidate comes first, and is the split above accepted, merged or reordered?
2. Does the app keep hard-coded `offers` or start reading `possibleActions` (and, if so, an ADR)?
3. Do gate, garage door and lock actions ask for confirmation before sending, unlike the official app?
4. Does gate and lock control make Ostoja "safety-relevant" in the PSP's sense (K15)? This is for the engineer and the
   Security Lead, not for the design to assume.
5. How does "pending" confirm an action on a channel whose state comes from a sensor, or has none (gate without
   sensor, lock)?
6. Is any live action beyond `STOP` on the safe shutter ever allowed for M3 functions, and on which channel?
7. For `channel-writes`: require `channels_rw` for everyone, or only enable rename and schedule editing when the token
   has it; how the sign-in screen explains a new token.
8. Unknowns that may need a spike or a live read: whether `TURN_OFF` keeps the schedule flag; the device effect of
   `OPEN_CLOSE`; the valve guard's status code.
