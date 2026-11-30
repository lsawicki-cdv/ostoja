# Findings summary — control-breadth

Merged by the orchestrator from eight findings files (2026-11-30). Evidence only; no design decisions.

| File | Category | Kind | Research questions | Confidence |
| --- | --- | --- | --- | --- |
| [ostoja-app.md](ostoja-app.md) | app domain, adapter, UI, tests, fake cloud | local | RQ3 | High (code read at line level); Medium for test-file completeness |
| [ostoja-fixtures-live.md](ostoja-fixtures-live.md) | fixtures and live counts per function | local + one live GET | RQ2 | High |
| [safety-and-split.md](safety-and-split.md) | live-test rules, risk classes, split precedent, ADRs | local | RQ4, RQ5 | High (text), Medium (risk reasoning) |
| [supla-api-spec.md](supla-api-spec.md) | v3 OpenAPI spec, wiki, scopes | web | RQ1 | High for the spec; Medium where filled from source digests |
| [supla-source-control.md](supla-source-control.md) | supla-cloud and supla-android, non-HVAC controls | web (WebFetch digests) | RQ1 | Medium |
| [supla-source-hvac-rename.md](supla-source-hvac-rename.md) | supla-cloud HVAC, rename, scopes | web (WebFetch digests) | RQ1 | Medium |
| [gaps-core-android.md](gaps-core-android.md) | supla-core proto.h, supla-android entry points, cloud executors | web (raw files, pinned SHAs) | RQ1, RQ4 | High for what was read |
| [gaps-hvac-rename.md](gaps-hvac-rename.md) | schedule, modes, rename body, token UI | web (raw files, pinned SHAs) | RQ1 | High for what was read |

Pinned upstream revisions read on 2026-11-30: supla-cloud `4e2bfb5b503078f32d36f062f49fec9c7019c7d5`, supla-core
`18abf34ca321b3bdad247dc5a92500791fc07ef5`, supla-android `a206dd38a50d4772a1b45bae2a3793ef90b4695e`. The v3 spec is
`https://cloud.supla.org/api-docs/supla-api-docs-v3.yaml` (`info.version` 26.11.01).

## By research question

**RQ1 — API per function.** All M3 controls go through `PATCH /channels/{id}` with `{"action": ..., <params>}`
(scope `channels_ea`, 202). Lights (180 dimmer, 185 dimmer CCT, 190 RGB, 200 dimmer+RGB, 205 dimmer CCT+RGB) offer
`SET_RGBW_PARAMETERS`, `TURN_ON`, `TURN_OFF`, `TOGGLE`; params `brightness` 0-100, `white_temperature` 0-100 (0 warm,
100 cold, not kelvin), one colour form per request (`color`, `hue`, `hsv`, `rgb`). Gate 20 and garage door 30 offer
`OPEN`, `CLOSE`, `OPEN_CLOSE`; locks 10 and 90 `OPEN` only; their state is the paired sensor's `hi` (and `partial_hi`
for gates), empty without a sensor. Covers (110, 115, 900-950) offer `REVEAL`, `SHUT`, `REVEAL_PARTIALLY`,
`SHUT_PARTIALLY`, `STOP`; `percentage` is percent shut (0 open, 100 shut, proto.h), `tilt` 0-100 only for 900 and 940.
Staircase 300: `TURN_ON`, `TURN_OFF`, `TOGGLE`, state `on`, no remaining-time key. Valve 500: `OPEN`, `CLOSE`, state
`closed`, `manuallyClosed`, `flooding`, `motorProblem`; the cloud refuses `OPEN` on a flooded or manually closed valve.
Valve 510 has no actions (read-only). HVAC 420: `TURN_ON`, `TURN_OFF`, `SWITCH_TO_PROGRAM_MODE`,
`SWITCH_TO_MANUAL_MODE`, `HVAC_SET_TEMPERATURE`; 422 has `HVAC_SET_TEMPERATURES` (`temperatureHeat`/`temperatureCool`,
gap `autoOffsetMin`); state `mode` (`OFF`, `HEAT`, `COOL`, `HEAT_COOL`, ...), `manual`, `heating`, `cooling`, flags.
The weekly schedule is `config.weeklySchedule` (672 quarters, 0 off, 1-4 program keys of `programSettings`), written
by `PUT /channels/{id}` with a partial `config` and optional `configBefore` (409 on conflict). Rename is
`PUT /channels/{id}` with only `caption` (string, at most 100), 200. Both PUTs need `channels_rw`; personal token
scopes cannot be edited, so a new token is needed. Invalid action params give 400 (Assert), some guards 409.

**RQ2 — existing data.** Fixtures: 64 channels, 28 functions; no M3 function except 420 (20 recorded) and 500 (1
recorded). Live: 43 channels in 8 functions; M3-relevant only 420 (20) and 500 (1). Every other M3 function needs a
hand-made fixture. Live 420 carries `weeklySchedule`, `weeklyScheduleTemporalOverride`, `countdownTimer` and about 40
config keys that the fixtures lack. `possibleActions` agree between fixtures and live for 110, 420, 500, 960, 970.

**RQ3 — the app.** Function id → `ChannelFunction` → `kind` (exhaustive) → adapter `_state` → sealed `ChannelState`.
Controls are hard-coded in `isControllable` and `offers`; the app never reads `possibleActions`. `ChannelAction` has
six subtypes; `execute` and `PendingTracker._confirms` are exhaustive over it. Cards pick layout by offered action
(`offers(Stop)` = shutter layout). Thermostat state holds only measured and one target. Valve 500 maps to
`unsupported` today. The fake cloud enforces `possibleActions` (400) and mutates state only for on/off, reveal/shut
and set temperature; it has no config or caption write and no timers. ostoja-app §13 lists every file a new kind
touches.

**RQ4 — live-test safety.** The live suite sends only `STOP` to the safe roller shutter, after checking its function;
no rule covers other functions. Risk classes: high (gate, garage door, locks: motion and security), medium-high
(valve: water), medium (covers, thermostat modes and setpoints), low (lights, staircase, rename). The official Android
app asks no confirmation before opening gates or locks in the list, widgets, Android Auto, NFC or the gate screen
(lock screen/PIN unread). The PSP lists "safety-relevant" under L3; whether gate and lock control is that is open.

**RQ5 — split evidence.** M2 was split because history was as much work as the rest and needed its own library
decision; M2c deferred thermostat modes and on/off to M3. M3 functions cluster by shared state shape and actions:
covers (shutter shape plus partial and tilt), lights (new brightness/colour shape, staircase as on/off), open-close
(gates, locks, valve 500: sensor-derived or valve state, high risk), thermostat modes (current token), and writes that
need `channels_rw` (rename, schedule edit).

## Gaps and uncertainties

- Whether `TURN_OFF` clears the weekly-schedule flag; the exact device reaction to `OPEN_CLOSE` (char value 1).
- Android lock screen / PIN gating of actions (unread).
- Server behaviour of a schedule write on a thermostat with a master thermostat.
- Which actions are offered for 423/424 (map and executors disagree); none are on the account.
- The cloud's `white_temperature` handling in `SetRgbwParametersActionExecutor` (protocol scale read only).
- No live action was sent; all upstream behaviour is from static reads.
