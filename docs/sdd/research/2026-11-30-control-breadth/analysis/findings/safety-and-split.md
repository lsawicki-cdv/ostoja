# Findings: safety-and-split (local)

Gatherer 6 of research `control-breadth` (roadmap M3). Scope: research-plan.md "Per-gatherer scope" item 6.
Evidence only. The final split is for the analysis phase; this file does not recommend one.
No live request was sent, no network service was called, and no ids, captions, hosts or tokens are written here.
Fixture facts are counts by function name from the sanitised `channels.json` (64 entries, 45 recorded in fixtures plus hand-made entries).

## 1. Live suite: what it does and may do

| Question | Answer | Evidence | Confidence |
| --- | --- | --- | --- |
| Which live tests exist | Six. Five are read-only (token-info scopes, list and states, every state parses into its function's kind, user icons, measurement logs). One sends an action: `STOP` to the safe channel. | `apps/mobile/test/live/supla_cloud_live_test.dart:34-112` (read-only), `:114-129` (STOP) | High |
| The only action sent | `client.execute(safeId, const Stop())` on the safe channel. | `supla_cloud_live_test.dart:128` | High |
| Guard before the action | Fetches the channel list, requires the safe id to be present, and requires `ChannelFunction.rollerShutter`; otherwise fails with "nothing was sent". | `supla_cloud_live_test.dart:119-126` | High |
| Skip behaviour | Missing safe id skips silently (`markTestSkipped`), so an unset env var does not fail the action test. | `supla_cloud_live_test.dart:115-118` | High |
| Run command | `just live` runs `flutter test test/live --run-skipped`; requires `OSTOJA_LIVE_TOKEN`. | `justfile:20-24` | High |
| Rule text | "live tests send only `STOP` to it, never `SHUT` or `REVEAL`" (safe channel is a real roller shutter). | `CLAUDE.md:123` (Safety rules, `CLAUDE.md:121-125`) | High |
| Setup rule for the engineer | "The live suite sends only `STOP` to it, so a roller shutter is fine; never pick heating." | `docs/development-setup.md:153-154` | High |
| Origin of the rule | Engineer's decision in M1 design revision 2: the account has no controllable switch; STOP-only so the shutter never moves. The first draft ("toggled and restored") was replaced. | `docs/sdd/design/mobile-app-foundation.md:308-313`; `docs/sdd/review/mobile-app-foundation.md:114-119` | High |
| Consequence noted in M1 | The live suite proves the action path, not a state change; a STOP while the shutter moves leaves it where it stopped. | `docs/sdd/design/mobile-app-foundation.md:312-313` | High |
| Carried into M2 and M2b | New live tests are read-only GETs; "the safe-channel STOP test is unchanged". | `docs/sdd/design/sensors-meters-icons.md:275`; `docs/sdd/design/sensor-history.md:259`; `docs/sdd/threats/sensor-history.md:60-61` (H8) | High |
| Who may change the rule | CLAUDE.md says approved artifacts and accepted ADRs are not rewritten; changes go through a new design revision, superseded notes or a new ADR. | `CLAUDE.md` "Process and commits" section | High |
| Does the rule cover non-shutter actions | The text is channel-bound: the safe channel is a roller shutter. Whether `STOP` is safe on a gate, valve or lock is not stated anywhere in the repo. | `CLAUDE.md:123`; `supla_cloud_live_test.dart:122-126` | Medium (reading of the wording; no source says either way) |

Implication to carry forward (not a recommendation): with the rule as written, M3 can add read-only parse tests for new kinds (same pattern as `supla_cloud_live_test.dart:48-67`, which checks kind by `ChannelFunction.kind`). Any live action for a new function needs a rule change in a new design revision or ADR, and a new safe-channel guard like lines 119-126.

## 2. Candidate risk table (function family to physical risk)

Function ids marked "not in repo" are not in `apps/mobile` or the fake cloud. They are to be confirmed by gatherers 3 and 4.

| Function family (M3 item) | Id in repo | Physical risk (class) | Live suite may send? | Fake-cloud coverage needed | Confidence |
| --- | --- | --- | --- | --- | --- |
| Dimmer, dimmer+RGB, RGB/RGBW, CCT | not in repo | Low: light output, colour and temperature. No motion, no heat hazard of note. | No (STOP-only rule). Read-only parse only. | Hand-made entry per function with `possibleActions` (fake rejects others with 400, `packages/supla_fake_cloud/lib/src/state.dart:91-92`); state transitions for level, colour and white temperature (state.dart:94-107 handles only TURN_ON/OFF, REVEAL, SHUT, HVAC_SET_TEMPERATURE); range checks like the HVAC temperature limit (state.dart:101-107); sanitiser allow-list for new state keys. | High (risk), Medium (coverage) |
| Staircase timer | not in repo | Low to medium: lights switch off during use. No motion. | No | A timer state with remaining time. The fake has no time-based transitions (state.dart:94-110 has none), so a clock or fixed values must be added. | Medium |
| Gate (motorised barrier) | not in repo (M2 reads the gate sensor 60 as binary, `channel_function.dart:71-85`) | High: crushing or entrapment while moving; an open gate exposes the property. | No | Open, close, stop per gate; state after each; offline; `_control/fail` for 4xx/5xx and timeouts (`server.dart:114`, control routes); observation of sent actions through `_control/actions` (added in M1 after a review finding, `docs/sdd/review/mobile-app-foundation.md:141-143` and `:252`). | High |
| Garage door | not in repo (M2 reads sensor 70 as binary, `channel_function.dart:71-85`) | High: crushing; open door leaves the house open. | No | As for gate. Shares the binary state family with sensor 70 today. | High |
| Door lock / gateway lock | not in repo | High: security. An unlock exposes the home; a wrong "unlocked" reading misleads. An unknown state could read as safe (M2 accepted risk S5, `docs/sdd/threats/sensors-meters-icons.md:21-29`, for binary sensors). | No | Locked, unlocked and unknown states; confirmation step before send (see section 4); fail and offline routes; an unknown-state fixture case. | High |
| Valve (open/close, percentage) | 500 recorded in fixtures (VALVEOPENCLOSE), 510 in research | Medium to high: water flow. Opening on a leak floods; closing stops supply. Flood sensor 1000 is read-only today (`channel_function.dart:71-85`). | No | Hand-made or recorded `possibleActions` OPEN/CLOSE (fixture has one, recorded, `closed` bool). Percentage needs a new action or state (none in `channel_action.dart:5-29`). A flood-sensor interplay case would be a UX test, not a fake rule. | High (fixture fact), Medium (risk class) |
| Roof window (control), facade blind, awning, curtain, vertical blind, projector screen | roof window sensor 125 read-only; control ids not in repo | Medium: heavy moving parts; crush on close; awnings and roof windows can fall or be damaged by wind or rain. | No | Shutter-like state (shut percent, possibly tilt); REVEAL/SHUT/STOP and any partial or tilt actions; `_control/actions` to assert payloads. Fixture shutters offer REVEAL_PARTIALLY, SHUT_PARTIALLY and COPY as well (see section 6). | Medium |
| Roller shutter (existing, M1) | 110 | Medium: crush on close. Existing precedent. | STOP only on the safe channel | Already covered: fixtures (4 recorded), hand-made stop tests in Patrol. | High |
| Thermostat: modes (manual/program), on/off, heat/cool mode | 420 (HVAC_THERMOSTAT) | Medium: switching off heating can leave the home unheated, risk of frost damage (inference, no source in repo). Mode switches change heating without a visible prompt. | No (never pick heating for the safe channel, `docs/development-setup.md:154`) | Recorded possibleActions already include SWITCH_TO_MANUAL_MODE, SWITCH_TO_PROGRAM_MODE, TURN_ON, TURN_OFF on all 20 HVAC channels (fixture count, section 6). The fake needs `mode`, `manual`, heating and cooling state keys and their transitions; `flags` is not parsed. | High (fixture), Medium (risk reasoning) |
| Thermostat weekly schedule (write) | 420 config | Medium-low: changes temperatures over days; reversible. | No | The fake's `apply` handles only `action` bodies (state.dart:87-110); a config write path (`PATCH` with `config`) does not exist in the fake. ADR-0005 requires a fixture and a contract test for each new endpoint. | High (gap), Medium (risk) |
| Heat/cool setpoints (`HVAC_SET_TEMPERATURES`) | 420 | Medium: extreme setpoints if constraints are wrong. | No | Range validation like state.dart:101-107 for each setpoint; constraints from `config.temperatureConstraints` (fixture key present on 20 of 20). | High |
| Pump and heat-or-cold source switches (960, 970) | in repo, read-only | Medium to high if ever controlled: pump and boiler run. Not in the M3 list. | No | None needed for M3: the cloud sends no actions for them (fixture: empty possibleActions; `docs/sdd/design/mobile-app-foundation.md:77-79`). | High |
| Rename (caption) | not a function | None physical. Risk: changes user data on the account; a live rename would change a real caption. | No. CLAUDE.md forbids printing or committing captions (`CLAUDE.md:124-125`). | A caption write path in the fake (none today; state.dart handles only `action`). Scope check: see section 5. | High |

Power and light switches (130, 140) already have on/off control in M1 with no live action (`docs/sdd/design/mobile-app-foundation.md:160-161`, `channel_function.dart:114-116`). That is the nearest precedent for a low-risk on/off family.

## 3. Grouping evidence (shared state shapes, screens, risks, process)

### 3.1 How M2 was split and why (precedent)

- M2 was defined as all read-only sensors, meters, battery and icons, plus history. The roadmap lists it at `docs/roadmap.md:12-13`.
- Split decision (2026-11-17, engineer's choice). Options were (a) all of M2 in one design, (b) history split into `sensor-history` (chosen), (c) sensors and meters only with icons later. `docs/sdd/design/sensors-meters-icons.md:65-68`.
- Stated reason: history "needs a new port, a chart library choice and handling of cumulative meter counters, which is as much work as the rest together; splitting lets this part ship and keeps the library decision in its own design." (`sensors-meters-icons.md:65-68`)
- Non-goals in M2 name the split-off part explicitly (`sensors-meters-icons.md:36-38`). M2b's design repeats the split (`docs/sdd/design/sensor-history.md:15-17`).
- The M2c split came from a similar option set: visual only (chosen), visual plus reading thermostat state, or visual plus mode and on/off actions. The chosen option deferred the last two to M3, with the note that "the extra state fits M3, where it is also controlled" (`docs/sdd/design/ux-refresh.md:58-63`; also non-goal at `ux-refresh.md:39-40`).
- Size evidence (line counts only): M1 design 397 lines, plan 468 lines, 29 task ids; M2 design 353, plan 306, 17 ids; M2b design 322, plan 322, 17 ids; M2c design 320, plan 347, 20 ids. Counted with `wc -l` and a distinct-id grep over `docs/sdd/plan/*.md`. Confidence High for counts; the link from size to split is an inference (Medium).
- Confidence on the precedent itself: High (explicit text in the design).

### 3.2 Shared state shapes (ADR-0007 sealed kinds)

Current kinds (`apps/mobile/lib/domain/entities/channel_state.dart`, sealed class at line 3): SwitchState (30), ShutterState (39), ThermostatState (49), ClimateState (63), ScalarState (73), BinaryState (82), TankState (91), ElectricityMeterState (149), ImpulseCounterState (186), UnsupportedState (217).

| Shape | Current functions (`channel_function.dart`) | M3 relevance | Evidence |
| --- | --- | --- | --- |
| Switch (`on`) | power 130, light 140, pump 960, heat-or-cold 970 (lines 58-61) | Dimmers and CCT need more fields than `on`; a new subtype per ADR-0007. | `channel_state.dart:30-36`; ADR-0007 `docs/adr/0007-channel-state-sealed-per-kind.md:18-24` |
| Shutter (`shut` percent) | roller shutter 110 only (line 62) | Window types may share this shape; the state key for each is not in repo (gatherers 3-4). | `channel_state.dart:39-47`; fixture: 4 recorded 110 channels |
| Binary (`hi`/state flag) | 15 read-only functions: opening sensor gateway 50, gate sensor 60, garage door sensor 70, door 100, roller shutter sensor 120, roof window sensor 125, window 230, no-liquid 80, hotel card 235, alarm armament 236, mail 240, container level 990, flood 1000, motion 1010, binary 1020 (lines 71-85) | Gate, garage and lock control would sit next to a binary family that is read-only today. | `channel_function.dart:71-85`; M2 G1 list `sensors-meters-icons.md:24-29` |
| Thermostat (one target) | HVAC 420 (line 63) | Modes, heat/cool and the schedule need new fields. The dial models one target. | `channel_state.dart:49-56`; `docs/sdd/design/mobile-app-foundation.md:122-124` |
| Tank, meter, counter, scalar, climate | read-only | Not a control family in M3. Dimmers do not reuse them. | `channel_function.dart:64-70`, `:87-91` |

ADR-0007 consequences: each new state shape is a new subtype, adapters choose the subtype from the function (not from reply keys), and exhaustive switches show every missing case (`ADR-0007:18-33`). This makes a new kind a compile-time checked change.

### 3.3 Actions

- `ChannelAction` is a sealed class with six subtypes: TurnOn, TurnOff, Reveal, Shut, Stop, SetTemperature (`apps/mobile/lib/domain/entities/channel_action.dart:1-29`). There is no percentage, open, close, toggle, colour, brightness, mode, or schedule action.
- `ChannelFunction.offers` maps each function to the actions it accepts (`channel_function.dart:114-119`). Its default is `_ => false` (line 118). `ChannelFunction.kind` (line 57) has no wildcard, so a new enum value without a kind fails to compile. Evidence type: code. Confidence High.
- UI classifies cards by offered action, not by function: `isShutter` is `offers(const Stop())` (`apps/mobile/lib/entry/flutter/ui/channel_card.dart:14`); a thermostat test is `offers(const SetTemperature(0))` (`channel_card.dart:47`); a power control test is `isControllable && offers(const TurnOn())` (`channel_card.dart:197`). Implication: any function that offers STOP would be drawn with the shutter card layout. Confidence High.
- `isControllable` is listed at `channel_function.dart:108-111`. An M1 review note said it was unused (`docs/sdd/review/mobile-app-foundation.md:286`); the current code uses it at `channel_card.dart:197` and tests it at `apps/mobile/test/unit/domain/channel_function_test.dart:85-89`. The M1 note is stale. Confidence High.

### 3.4 Pending and confirmation (shared across families)

- `PendingTracker._confirms` is an exhaustive switch over `ChannelAction` (`apps/mobile/lib/entry/flutter/pending_tracker.dart:59-68`): TurnOn and TurnOff compare `on` (lines 60-61, 70-72), SetTemperature compares the target within a tolerance (lines 62-66), and Reveal, Shut and Stop always confirm (line 67). So a shutter clears "pending" on the next refresh, and a gate, valve or lock action would have no state rule until one is written. A new action subtype breaks the build until a rule is added. Confidence High.
- A poll race was found in M1 review: a poll started before a PATCH cleared a shutter's pending on pre-action state, fixed in `b4c338f` (`docs/sdd/review/mobile-app-foundation.md:227`). Any new action family inherits this race. Confidence High.
- Thermostat confirmation: the dial sends nothing before Confirm (`docs/sdd/design/ux-refresh.md:172-173`; threat U2 `docs/sdd/threats/ux-refresh.md:98-101`). Other controls send at once after a tap (`docs/sdd/design/mobile-app-foundation.md:171-173`). No control in the repo asks for a second confirmation before a physical action. Confidence High.

### 3.5 Shared screens and cards

- `ChannelCard` is the card for every kind (ADR-0010 `docs/adr/0010-ostoja-ui-kit-and-theme.md:17-18`); "new card kinds and controls in M3 extend `ChannelCard`" (line 30).
- The shutter card spans the row (`docs/sdd/design/ux-refresh.md:256`).
- `TemperatureDial` is a single-target dial with its own semantics and tests (ADR-0010 lines 19-20, 25-26). A heat/cool pair needs a dial change or a second control.
- `ChannelScreenState` mixin and `PollController` serve every channel screen (`ux-refresh.md` section 5; M2 review `sensors-meters-icons` notes).
- ADR-0011: goldens cover "each main screen in light and dark" from in-memory fakes (`docs/adr/0011-golden-tests-with-alchemist.md:16-19`). New control screens would need goldens.
- ADR-0006: Patrol runs only locally (`just ux`), not in CI (`docs/adr/0006-github-actions-ci-emulator-suite-local.md:54-56`). Risky control UI has no automatic UX gate.

### 3.6 Shared risk classes (for grouping)

Physical classes from section 2 cluster into:
- motion with crush or entrapment (gate, garage door, roof window, blinds, awnings, curtains, shutters);
- security (locks, gates and garage doors open or unlock);
- water (valves);
- heating (thermostat modes, on/off, schedule, heat/cool setpoints; pumps and heat-or-cold sources if ever controlled);
- low hazard (dimmers, RGB, CCT, staircase timer, rename, sensors).

Each class has a different live-test answer (all currently read-only) and a different fake need (section 2). Confidence High for the classes (inference from the table); Medium for the grouping conclusion (left to analysis).

### 3.7 Scope and tokens

- Required token scopes are exactly `channels_r`, `channels_ea`, `locations_r` (`CLAUDE.md:111`; `docs/sdd/design/mobile-app-foundation.md:43-44`).
- Least privilege: the app checks and requests only those three; a broader token works (`mobile-app-foundation.md:265-266`).
- M2 added no scope (`sensors-meters-icons.md:52-53`, `:262`).
- Rename scope is for gatherer 5; from this scope only: a scope change would be the first in M1-M2 history, and the design requires the least-privilege stance to be restated.
- Confidence High (text); scope change impact is open.

### 3.8 ADR and process constraints

| Source | Constraint relevant to M3 | Confidence |
| --- | --- | --- |
| ADR-0007 (`docs/adr/0007-channel-state-sealed-per-kind.md:18-33`) | New state shape = new subtype; exhaustive switches; adapter picks by function. | High |
| ADR-0005 (`docs/adr/0005-flutter-app-structure-and-rest-client.md:117-119`) | Each new endpoint gets a fake fixture and a contract test. Rename and schedule writes are new endpoints or new body shapes. | High |
| ADR-0003 (`docs/adr/0003-test-strategy-fake-cloud-live-suite-patrol.md:82-86`) | Fake cloud rejects actions the real cloud would reject; live tests are the drift guard. | High |
| ADR-0010 (`docs/adr/0010-ostoja-ui-kit-and-theme.md:17-30`) | Controls extend `ChannelCard`; dial is own code with its own tests. | High |
| ADR-0011 (`docs/adr/0011-golden-tests-with-alchemist.md:16-19`) | Goldens for main screens, in-memory fakes only. | High |
| ADR-0006 (`docs/adr/0006-github-actions-ci-emulator-suite-local.md:54-56`) | No automatic Patrol gate on pull requests. | High |
| ADR-0008 (`docs/adr/0008-fl-chart-as-chart-library.md:10`) | Dimmer levels might be charted later; out of M3 scope unless history is added. | Medium (mention only) |
| ADR-0009 (`docs/adr/0009-on-device-history-store-file-per-channel.md`) | History file carries a channel function and a version; a new kind changes what a file means. Not an M3 requirement. | Medium |
| CLAUDE.md "Process and commits" | Approved artifacts and accepted ADRs are not rewritten; changes need a new design revision, superseded note or new ADR. | High |
| PSP `docs/sdd/psp.md:36` | L3 is for "safety-relevant" products; M3 controls for gates and locks would be the first safety-relevant control. The escalation-trigger field is left as a placeholder (`psp.md:52`), and the security context in §2 is unfilled. | High (text), Medium (whether it applies is for analysis) |
| Threat model pattern (`docs/sdd/threats/*.md`) | Each feature has a threat document with named threats, accepted risks (`Accepted:` lines) and a "risk-accepted-by" line. Earlier threat models stay in the repo with superseded notes. | High |

## 4. Safety-related notes carried over from earlier designs and reviews

- M1 threat T5: live suite limited to one safe channel, never run in CI; superseded to STOP-only (`docs/sdd/threats/mobile-app-foundation.md:13-16`, `:25-26`).
- M1 threat T2 (host confirmation before first request) is a confirmation precedent for sign-in only (`mobile-app-foundation.md:149`).
- M2 threat S5: an unknown binary value reads "OK" (`docs/sdd/threats/sensors-meters-icons.md:21-29`); accepted. Relevant to a lock or gate whose state is "unknown".
- M2 threat S6: live suite read-only plus STOP (`sensors-meters-icons.md`, threats file line 21).
- M2b threat H8: live suite read-only for history; safe-shutter STOP unchanged (`docs/sdd/threats/sensor-history.md:60-61`).
- M2c threat U2: accidental thermostat target change; mitigated by no send before Confirm (`docs/sdd/threats/ux-refresh.md:98-101`).
- M2c threat U3: the temperature tint can be mistaken for heating; "the app does not read [heating state] until M3" (`docs/sdd/threats/ux-refresh.md:40-41`). Reading the heating state is tied to M3 by the threat model.
- M1 review T17 and M1 review feature finding: "stop a shutter" could not fail because STOP was not observable; fixed by `_control/actions` (`docs/sdd/review/mobile-app-foundation.md:252`, `:141-143`).
- M2 review feature finding Critical 1: unpriced meter showed "Price per unit 0.0000" (`docs/sdd/review/sensors-meters-icons.md:142`). Shows that a cloud default can be shown as a real value; relevant to lock or gate states with default values.
- M2 design section 7: fixtures carry personal data; sanitiser keeps keys and structure and replaces values (`docs/sdd/design/sensors-meters-icons.md:233-236`, threat S3). New control fixtures would follow the same rule.
- Open questions carried over: M2 has two (rain unit, smoke/CO/gas functions, `sensors-meters-icons.md:279-284`), both settled or not relevant to M3. M2b: none (`sensor-history.md:265-268`). M2c: seed colour only (`ux-refresh.md:261-263`). No open question names a physical risk.

## 5. Fake-cloud coverage: what exists today

| Capability | Where | Effect on M3 | Confidence |
| --- | --- | --- | --- |
| Rejects actions not in the recorded `possibleActions` with 400 | `packages/supla_fake_cloud/lib/src/state.dart:90-92` | Each new function needs a correct `possibleActions`; hand-made entries are written by hand (`sensors-meters-icons.md:233`). | High |
| Applies only TURN_ON/OFF, REVEAL, SHUT, HVAC_SET_TEMPERATURE to state | `state.dart:94-107` | Other accepted actions (STOP, OPEN, CLOSE, HVAC_*) change nothing; a state check for a gate or valve would pass or fail wrongly without new transitions. | High |
| Accepted actions logged | `state.dart:110`; `_control/actions` at `server.dart:114` | Lets Patrol and integration tests assert payloads. | High |
| Failure injection: `fail` (status or delay) and `devices/<id>/offline` | `docs/sdd/design/mobile-app-foundation.md:207-208`; control routes in `CLAUDE.md` | Needed for "not confirmed" and offline flows for gates and locks. | High |
| Body validation only for HVAC_SET_TEMPERATURE (length 2, number, constraints) | `state.dart:101-107` | Precedent for range checks of brightness, colour, percentage. | High |
| No config write path; `PATCH` handles only `action` | `state.dart:87-110` | Schedule and rename need new routes and fixture shape. | High |
| No time-based transitions | `state.dart:94-110` | Staircase timer needs a clock or fixed timer values. | High |
| Sanitiser allow-lists keys and replaces values | `docs/sdd/design/sensors-meters-icons.md:226-236` | New state keys for each family must be allowed or they are dropped. | High |
| Recorded vs hand-made | `channels.json` `_handmade` field | Section 6. | High |

## 6. Fixture facts relevant to risk (counts by function name only)

Source: `packages/supla_fake_cloud/fixtures/channels.json`, read with a throwaway Python script that printed names and action names only. Counts are fixture counts, not live counts. Live counts are gatherer 2's job and were not run here.

| Function name (as in fixtures) | Count | Recorded or hand-made | possibleActions (names) |
| --- | --- | --- | --- |
| CONTROLLINGTHEROLLERSHUTTER | 4 | recorded | COPY, REVEAL, REVEAL_PARTIALLY, SHUT, SHUT_PARTIALLY, STOP |
| HVAC_THERMOSTAT | 20 | recorded | HVAC_SET_TEMPERATURE, SWITCH_TO_MANUAL_MODE, SWITCH_TO_PROGRAM_MODE, TURN_OFF, TURN_ON |
| VALVEOPENCLOSE | 1 | recorded | CLOSE, OPEN |
| POWERSWITCH | 2 | hand-made | TURN_OFF, TURN_ON |
| LIGHTSWITCH | 1 | hand-made | TURN_OFF, TURN_ON |
| PUMPSWITCH | 2 | recorded | none |
| HEATORCOLDSOURCESWITCH | 3 | recorded | none |
| Others (thermometer, meters, flood, binary sensors) | rest | mixed | none |

- No gate, garage door, lock, dimmer, RGB, CCT, staircase timer, or window-type control function appears in the fixtures (by name). Confidence High for the fixture facts.
- The recorded valve (one) and the recorded thermostats (20) mean that a live account had them when the fixtures were recorded. Whether they exist now is for gatherer 2. Confidence High for fixtures, Low for the present live state (not checked).
- Fixture cross-check: `docs/sdd/research/2026-11-17-sensors-and-history/analysis/findings/ostoja-fixtures.md:20-30` has the same valve and HVAC action facts (`VALVEOPENCLOSE`, `OPEN, CLOSE`). Consistent.
- Heating state: `heating` is false on 18 of 18 recorded samples; no fixture has a true value (`docs/sdd/research/2026-11-22-ux-refresh/analysis/findings/feature-fit.md:127`). So a heating-on path is untested by fixtures. Confidence High.
- Shutter action set: CLAUDE.md says "REVEAL/SHUT/STOP" (`CLAUDE.md:112`), but recorded fixtures also offer REVEAL_PARTIALLY, SHUT_PARTIALLY and COPY; the app offers three (`channel_action.dart`). See section 7.

## 7. Contradictions, stale notes and gaps

1. Safety wording vs code scope. `CLAUDE.md:123` and `development-setup.md:154` speak of "live tests" and "the safe channel" without naming functions other than roller shutter. The guard in `supla_cloud_live_test.dart:122-126` checks the function. Whether STOP is allowed on other functions is not stated anywhere. Open for design.
2. Shutter actions. `CLAUDE.md:112` lists REVEAL/SHUT/STOP; fixtures list REVEAL_PARTIALLY, SHUT_PARTIALLY, COPY on 110 (section 6). The app's `ChannelAction` (`channel_action.dart:5-29`) has no partial action. Documentation and recorded data disagree on the action set; not a contradiction of behaviour, since the app uses only three.
3. Thermostat on/off and modes. The fixtures show TURN_ON, TURN_OFF and SWITCH_TO_* on all 20 HVAC channels, but `ChannelFunction.offers` gives a thermostat only SetTemperature (`channel_function.dart:117`). Intentional under M1; M3 scope.
4. Stale M1 review note on `isControllable` (section 3.3). Current code uses it.
5. Fake fidelity depends on hand-made data. ADR-0003 says the fake rejects actions the real cloud would reject (`ADR-0003:84-85`); for hand-made entries the allow-list is written by hand (`sensors-meters-icons.md:233`). Gap: no check that hand-made `possibleActions` match the real cloud for M3 functions.
6. Superseded threat text. M1 threat T5 ("toggled and restored") is superseded (`threats/mobile-app-foundation.md:25-26`); the live test follows the new text. No contradiction now, but the pattern of superseded notes is in use and must be followed for M3.
7. PSP. L3 triggers include "safety-relevant" (`psp.md:36`); no document says whether M3 gate, garage or lock controls are "safety-relevant" in this sense. Open for analysis and the engineer.
8. No evidence found for: a confirmation before physical actions in any existing feature beyond the thermostat dial (section 3.4); a time-based fake transition (section 5); a config write path in the fake (section 5). Queries: grep for `confirm`, `Timer`, `PATCH` with `config` across `apps/mobile/lib` and `packages/supla_fake_cloud/lib`.

## 8. Open questions for the design (evidence-based, not answered here)

- Whether a non-shutter live action is ever allowed, and under which ADR or design revision (`CLAUDE.md:123`).
- Whether gate, garage and lock actions need a confirmation step before send, as the thermostat dial has (section 3.4).
- Whether the M2 binary family (sensors 50, 60, 70, 100, 125, 230) stays read-only if the matching control functions are added in M3 (section 3.2).
- Whether the fake needs time-based transitions for the staircase timer (section 5).
- Whether the PSP tier needs review for "safety-relevant" controls (section 7, item 7).

## Confidence summary

- Live-suite facts (section 1): High.
- Risk classes (section 2): High for the classes; Medium for coverage needs, since function ids and state keys for most M3 families are not in the repo and depend on gatherers 3 and 4.
- Split precedent (section 3.1): High.
- Shared state, action, pending and screen facts (sections 3.2-3.5): High (code and ADRs read at line level).
- Fixture facts (section 6): High (fixture file only; live state not checked).

## Rejected Information

| # | Information | Source | Rejection Reason | Re-include If |
| --- | --- | --- | --- | --- |
| 1 | Live account counts per function | Not run (gatherer 2 owns the live GET) | Out of this gatherer's scope; no live request sent | Analysis needs live presence of a risky function |
| 2 | M2 icon-only split option (c) detail | `sensors-meters-icons.md:65-68` | Icons stayed in M2; the option is noted in section 3.1 only | A later split of icons is considered |
| 3 | Auraton gateway and device catalogue | `docs/sdd/research/2026-11-11-mobile-app-foundation/analysis/findings/auraton-supla.md` | Device vendor scope, M8/M10 | M8 or M10 scope is pulled into M3 |
| 4 | ADR-0009 storage format detail | `docs/adr/0009-on-device-history-store-file-per-channel.md` | History is not in M3 | History for new M3 kinds is requested |
| 5 | Scenes, groups, schedules list | roadmap M4 | Out of M3 (M4 scope) | M4 is pulled into M3 |
