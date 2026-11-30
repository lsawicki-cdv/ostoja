# Cross-verification — control-breadth

Checks made by the orchestrator on 2026-11-30 across findings files and against local sources.

## Verified by the orchestrator against local sources

- **V1 Scope check accepts broader tokens.** `apps/mobile/lib/use_cases/save_access_token.dart:5` defines
  `requiredScopes = {channels_r, channels_ea, locations_r}` and line 27 computes `requiredScopes.difference(granted)`:
  only missing scopes fail, so a token that also carries `channels_rw` is accepted today. Confidence High.
- **V2 Controls are hard-coded.** `apps/mobile/lib/domain/entities/channel_function.dart:108-119`: `isControllable`
  and `offers` list power and light switches, roller shutter and thermostat; `grep possibleActions apps/mobile/lib`
  returns nothing. Confidence High.
- **V3 Valve 500 is unsupported in the app.** `channel_function.dart` has no valve case; unknown ids become
  `unsupported` (lines 45, 51-54), so the recorded and live VALVEOPENCLOSE channel shows as unsupported. Confidence High.
- **V4 Fake cloud action handling.** `packages/supla_fake_cloud/lib/src/state.dart:87-111`: 404 for an unknown
  channel, 400 when `action` is not in `possibleActions`, state changes only for `TURN_ON`/`TURN_OFF`, `REVEAL`,
  `SHUT`, `HVAC_SET_TEMPERATURE` (exactly two body keys, `roomMin..roomMax`); every accepted action is recorded.
  Confidence High.

## Agreements across files

| # | Claim | Sources | Result |
| --- | --- | --- | --- |
| A1 | Function ids for all M3 functions | supla-source-control §1 (cloud enum); gaps-core-android §1.1 (proto.h); supla-api-spec §3 | Agree (three sources, two repos) |
| A2 | possibleActions per function | supla-api-spec §3; supla-source-control §3; ostoja-fixtures-live A3, B2 (110, 420, 500 recorded and live) | Agree |
| A3 | Rename and config writes need `channels_rw`; actions need `channels_ea` | supla-api-spec §4-5 (wiki + spec); supla-source-hvac-rename §6-7; gaps-hvac-rename §3 (controller annotation) | Agree |
| A4 | Personal token scopes cannot be edited | supla-source-hvac-rename §8 (API routes); gaps-hvac-rename §4 (web UI) | Agree; raised to High |
| A5 | Weekly schedule: 672 quarters, Monday first, 0 off | supla-api-spec §3 (spec); gaps-hvac-rename §1.1 (proto.h, translator, web UI, fixtures) | Agree |
| A6 | Shutter percentage means percent shut | supla-source-control §6 (inference from SHUT); gaps-core-android §1.2 (proto.h comment); ostoja-app §3 (app reads `shut`) | Agree; High |
| A7 | Tilt applies only to facade blind 900 and vertical blind 940 | supla-api-spec §3; supla-source-control §6; gaps-core-android §3.1, §3.3 | Agree |
| A8 | Gates and locks have no state of their own; they show the paired sensor | supla-api-spec §3 (wiki); supla-source-control §5 | Agree (Medium: digest + wiki) |
| A9 | Valve 510 is read-only in the Cloud API | supla-api-spec §3; supla-source-control §7 | Agree (Medium; executor exists but unused) |
| A10 | No confirmation before gate or lock actions in the official app | supla-source-control §5 (detail screen); gaps-core-android §2.3 (list, widgets, Android Auto, NFC) | Agree for what was read; Medium overall |
| A11 | Fixtures contain no M3 function except 420 and 500 | ostoja-fixtures-live A2; safety-and-split §6; ostoja-app §10 | Agree |
| A12 | `SWITCH_TO_*` action names have no `HVAC_` prefix | supla-api-spec §3; supla-source-hvac-rename §2; ostoja-fixtures-live A3 (recorded names) | Agree |

## Contradictions and how they resolve

| # | Contradiction | Sources | Resolution |
| --- | --- | --- | --- |
| C1 | Research plan names `HVAC_SWITCH_TO_PROGRAM_MODE` / `HVAC_SWITCH_TO_MANUAL_MODE` | plan; supla-source-hvac-rename §2 | Those are deprecated aliases; current and recorded names are `SWITCH_TO_PROGRAM_MODE` / `SWITCH_TO_MANUAL_MODE` |
| C2 | `configBefore` "required unless safe" | supla-source-hvac-rename §6; gaps-hvac-rename §1.3 | Raw controller: required only with `safe=true`, checked whenever supplied, 409 per top-level key on conflict |
| C3 | OpenAPI says `percentage`/`tilt` 0-100 | supla-api-spec §3; gaps-core-android §3.3 | Code accepts -100..100; a plain negative or a `+`/`-` string is a delta. Absolute 0-100 is the safe subset |
| C4 | OpenAPI state annotations: `connected`, `calibrationFailed` | supla-api-spec §3; supla-source-control §6, gaps-core-android §3.1 | Code returns `calibrationError` and no `connected` in these getters; trust code |
| C5 | Colour hex: spec `#RRGGBB`; wiki and code also `0x` | supla-api-spec §6 | Both accepted by code; spec narrower |
| C6 | HVAC_DRYER 423 / HVAC_FAN 424: actions map offers actions the executors do not support | supla-api-spec §3; gaps-hvac-rename §5 | Unresolved; neither function is on the account |
| C7 | `CLAUDE.md` lists shutter actions as REVEAL/SHUT/STOP; fixtures also show `REVEAL_PARTIALLY`, `SHUT_PARTIALLY`, `COPY` | safety-and-split §7.2; ostoja-fixtures-live A3 | Not a behaviour conflict: CLAUDE.md lists what the app uses |
| C8 | Validation failure status 400 or 422 | gaps-hvac-rename (gap); gaps-core-android §3.3 | Exception handler maps Assert failures to 400; `HttpException` subclasses keep their code (409 seen) |
| C9 | M1 review note says `isControllable` is unused | safety-and-split §3.3 | Stale: used at `channel_card.dart:197` |

## Missing information

- Device reaction to `OPEN_CLOSE` (char value 1) and whether it differs from `OPEN`/`CLOSE` per device.
- Whether `TURN_OFF` keeps the schedule flag (`manual: false` with `mode: OFF`).
- Exact HTTP status of the valve `OPEN` guard (an `HttpException`; 409 likely, not read).
- Android PIN / lock-screen gating of actions.
- Schedule write on a thermostat with `masterThermostatChannelId`.
- Live `mode` values and `temperatureConstraints` values (key names only were read).

## Declarative Conclusions

No participant statements (transcripts, interviews) were in scope; findings come from code, specs, fixtures and one
counted live read. Nothing to consolidate.
