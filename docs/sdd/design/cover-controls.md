# Design — cover-controls

Status: approved
Approved-by: Łukasz Sawicki · 2026-11-30
Reads: docs/sdd/psp.md, docs/sdd/research/2026-11-30-control-breadth/research.md, docs/roadmap.md,
docs/sdd/design/mobile-app-foundation.md, docs/sdd/design/sensors-meters-icons.md, docs/sdd/design/ux-refresh.md,
docs/adr/0003-test-strategy-fake-cloud-live-suite-patrol.md, docs/adr/0005-flutter-app-structure-and-rest-client.md,
docs/adr/0007-channel-state-sealed-per-kind.md, docs/adr/0010-ostoja-ui-kit-and-theme.md,
docs/adr/0011-golden-tests-with-alchemist.md

## 1. Problem

The app controls one kind of cover: the roller shutter (110), with Reveal, Shut and Stop only. Roof windows, facade
blinds, awnings, projector screens, curtains and vertical blinds are listed as "unsupported in this version", no cover
can be moved to a position, and slats cannot be tilted. Roadmap M3 ("Control breadth") closes these gaps; the
engineer split M3 into five features (research "Recommended split", 2026-11-30) and chose this one first.

## 2. Goals and non-goals

Goals:

- G1 Support the covers the cloud treats like a roller shutter (research K4): roof window (115), facade blind (900),
  terrace awning (910), projector screen (920), curtain (930) and vertical blind (940), with the same card and
  Reveal/Shut/Stop controls as the roller shutter (110).
- G2 Move any of these covers, and the roller shutter, to a chosen position on a cover screen, and set the slat tilt
  of facade and vertical blinds (900, 940).
- G3 Offer a control only when the cloud lists the action in the channel's `possibleActions` and the app supports it
  for the function (ADR-0012).
- G4 "Pending" after a position change clears only when the cover reports the requested position.
- G5 Show a cover that is not calibrated as such instead of a position.
- G6 Fake cloud, fixtures, Patrol and goldens cover the new covers, the cover screen and partial moves.

Non-goals:

- Roller garage door (950): it moves to the open-close feature with gates, garage doors and locks (engineer,
  2026-11-30); it stays "unsupported in this version".
- Relative moves (deltas), `REVEAL_PARTIALLY` as a separate control, `UP_OR_STOP`/`DOWN_OR_STOP`/`STEP_BY_STEP`,
  `COPY`, hold-to-move and recalibration.
- Cover configuration (opening and closing times, tilt angles, `tiltControlType`) and showing `tiltAngle`.
- Calibration, motor and lost-calibration flags beyond "not calibrated".
- Per-function built-in icons; every cover keeps the shutter icon.
- Any live action other than today's `STOP` on the safe shutter.

> Superseded by open-close-controls design §11 · 2026-12-03: 950 is a cover in open-close-controls: cover card and
> screen labelled Open, Close, Stop, every action but `STOP` confirmed (open-close-controls design §5.4).
>
> Superseded by open-close-controls design §11 · 2026-12-03: the roller garage door 950, a cover, uses the `garage`
> icon, chosen per function (open-close-controls design §5.4).

## 3. Constraints

- Supla Cloud REST API v3 only (ADR-0002). Moves are `PATCH /channels/{id}` with `SHUT_PARTIALLY` and `percentage`
  and/or `tilt`, scope `channels_ea` (research K1, K4). Absolute values are 0–100 (0 open, 100 shut); the cloud also
  takes negative or signed values as relative moves (research C3), which the app never sends. The cloud uses `tilt`
  only for 900 and 940: elsewhere it drops it, and answers 400 when `tilt` was the only parameter (research
  gaps-core-android §3.3). Token scopes stay `channels_r`, `channels_ea`, `locations_r`.
- `possibleActions` comes with `GET /channels`; `GET /channels/states` does not carry it (supla-api-spec §2). The app
  loads the channel list once per session (sign-in or app start), so it reads `possibleActions` then.
- Clean Architecture approach B (ADR-0005); sealed state per kind (ADR-0007); controls extend `ChannelCard`
  (ADR-0010); goldens from in-memory fakes only (ADR-0011); the fake rejects what the cloud would reject (ADR-0003).
- The account has 4 roller shutters and none of the new covers (research K12, K13): the new functions are covered by
  hand-made fake-cloud entries only.
- Live tests send only `STOP` to the safe roller shutter (CLAUDE.md "Safety rules").
- Supla code is GPL-2.0; nothing is copied. Tier L1.

> Superseded by channel-writes design §11 · 2026-12-03: the token also needs `channels_rw` since channel-writes
> (ADR-0014).
>
> Superseded by channel-writes design §11 · 2026-12-03: the channel list, `possibleActions` included, also reloads
> after each rename, schedule save and schedule conflict (channel-writes design §5.4).
>
> Superseded by scenes-groups-schedules plan T18 · 2026-12-08: the token needs the eight scopes of ADR-0016:
> `channels_r`, `channels_rw`, `channels_ea`, `locations_r`, `scenes_r`, `scenes_ea`, `channelgroups_r`,
> `channelgroups_ea`.
>
> Superseded by cloud-schedules design §11 · 2026-12-08: the token needs the ten scopes of ADR-0018.
>
> Superseded by management-token design §11 · 2026-12-23: the token needs the fourteen scopes of ADR-0024.

## 4. Options considered

**Partial control (engineer, 2026-11-30).** (a) A cover screen opened from the card, with sliders and a Set button
(chosen); (b) sliders on the card, sending on release as the official app does; (c) no partial control. (a) keeps
the card small, sends one action per decision, as the thermostat's Confirm does, and leaves room for tilt.

**Which controls to offer (engineer, 2026-11-30).** (a) Keep `ChannelFunction.offers` hard-coded; (b) read the
cloud's `possibleActions` and offer an action only when both the app and the cloud support it (chosen, ADR-0012).
(a) is simpler; (b) avoids buttons the device cannot perform (the cloud would answer 400) and is decided once for all
M3 features.

**State model (engineer, 2026-11-30).**

| Option | For | Against |
| --- | --- | --- |
| **A. Extend `ShutterState` with `tiltPercent` and `notCalibrated`; all covers use the shutter kind (chosen)** | One adapter branch, one card layout, one screen | Tilt is null for covers without slats, so the field does not apply to five of seven functions |
| B. New `FacadeBlindState` kind for 900 and 940 | Strict one shape per kind | Every exhaustive switch gains a case; card and screen code duplicated or shared through a helper |

ADR-0007 stands with option A: all seven functions report the same cover shape (`shut` plus flags), tilt is an
optional part of it the cloud adds for two of them, and a nullable field inside one kind is how the state already
treats a missing reading (`shutPercent` is nullable today). No new shape, so no new subtype (§11).

**Pending for a move (engineer, 2026-11-30).** (a) Clear when the reported values match the request (chosen); (b)
clear on the next refresh, as Reveal/Shut/Stop do. (b) would say nothing about whether the cover moved. Review found
that tilt cannot be matched reliably: a blind whose `tiltControlType` is `TILTS_ONLY_WHEN_FULLY_CLOSED` reports tilt 0
unless it is fully shut, and one with `CHANGES_POSITION_WHILE_TILTING` moves while tilting (research gaps-core-android
§1.2). So (a) applies to the position; a tilt is not matched (§5.5).

## 5. Chosen design

![Set a cover's position](../diagrams/cover-controls/set-cover-position.svg)

Diagram source: [set-cover-position.puml](../diagrams/cover-controls/set-cover-position.puml).
ADRs:
[0012. Controls offered from the cloud's possibleActions](../../adr/0012-controls-offered-from-possible-actions.md)
(accepted).

### 5.1 Domain

```text
ActionKind      turnOn | turnOff | reveal | shut | stop | shutPartially | setTemperature
ChannelAction   TurnOn | TurnOff | Reveal | Shut | Stop | SetTemperature(celsius)
                | ShutPartially(percent: int?, tilt: int?)   // at least one; each 0–100
                every action has `kind`
Channel         + actions: Set<ActionKind>    // required, from possibleActions
                + offers(ActionKind) = function.supports(kind) && actions.contains(kind)
ChannelFunction + roofWindow(115), facadeBlind(900), terraceAwning(910), projectorScreen(920),
                  curtain(930), verticalBlind(940); kind = shutter for these and 110
                + supports(ActionKind)  // replaces offers(ChannelAction) and isControllable
                + hasTilt               // facadeBlind, verticalBlind
ShutterState    shutPercent: int?, batteryLevel: int? (as today) + tiltPercent: int?, notCalibrated: bool
```

- `ChannelFunction.supports` lists what the app can draw per function: switches 130 and 140 `turnOn`/`turnOff`; the
  seven covers `reveal`, `shut`, `stop`, `shutPartially`; thermostat 420 `setTemperature`; nothing for every other
  function. `isControllable` is removed: a channel is controllable when it offers any action.
- `Channel.actions` is a required constructor parameter, so every place that builds a channel (adapter, use cases,
  in-memory fakes, goldens) has to state it.
- `ShutPartially` throws `ArgumentError` when both values are null or one is outside 0–100; this, not the cloud, keeps
  the app from sending relative moves. `tilt` is set only when the function `hasTilt`.

> Superseded by lighting-controls design §11 · 2026-11-30: `ActionKind` also has `setLight` (lighting-controls design
> §5.1).
>
> Superseded by lighting-controls design §11 · 2026-11-30: `ChannelAction` also has `SetLight` (lighting-controls
> design §5.1).
>
> Superseded by lighting-controls design §11 · 2026-11-30: `supports` also lists the five lights `turnOn`, `turnOff`,
> `setLight`, and the staircase timer 300 `turnOn`, `turnOff` (lighting-controls design §5.1).
>
> Superseded by thermostat-modes design §11 · 2026-11-30: `ActionKind` also has `switchToProgram`, `switchToManual`
> and `setTemperatures` (thermostat-modes design §5.1).
>
> Superseded by thermostat-modes design §11 · 2026-11-30: `ChannelAction` also has `SwitchToProgram`,
> `SwitchToManual` and `SetTemperatures` (thermostat-modes design §5.1).
>
> Superseded by thermostat-modes design §11 · 2026-11-30: thermostat 420 also supports `turnOn`, `turnOff`,
> `switchToProgram`, `switchToManual`; 422 those four and `setTemperatures` (thermostat-modes design §5.1).
>
> Superseded by open-close-controls design §11 · 2026-12-03: `ActionKind` also has `open`, `close`, `openClose`
> (open-close-controls design §5.1).
>
> Superseded by open-close-controls design §11 · 2026-12-03: `ChannelAction` also has `Open`, `Close`, `OpenClose`
> (open-close-controls design §5.1).
>
> Superseded by open-close-controls design §11 · 2026-12-03: `supports` also lists 10 and 90 `open`; 20 and 30 `open`,
> `close`, `openClose`; 500 `open`, `close`; 950 the cover kinds (open-close-controls design §5.1).

### 5.2 Adapter and use cases

- `SuplaCloudRestClient._channel` maps `possibleActions[].name` to `ActionKind`: `TURN_ON`, `TURN_OFF`, `REVEAL`,
  `SHUT`, `STOP`, `SHUT_PARTIALLY`, `HVAC_SET_TEMPERATURE`; every other name is ignored. A missing list, or one of
  the wrong shape (not a list, or an item without a string `name`), gives an empty set. This is deliberately tolerant,
  as `batteryLevel` is: `possibleActions` is not a state key, it is on every channel, and the safe result of a bad
  list is a channel without controls, not a failed channel list. The wrong-type rules (mobile-app-foundation design
  §5.3 Errors, sensors-meters-icons design §5.1) cover the state keys the app parses; `possibleActions` was never one.
- `RefreshChannelStates` copies `actions` from the loaded channel when it builds a channel with the polled state, as it
  copies the other fields today.
- `_state` for the shutter kind reads `shut`, `tiltPercent` (only when the function `hasTilt`) and `notCalibrated`
  under the existing parsing rules: a missing key gives null (false for `notCalibrated`), a wrongly typed one makes
  the reply a `ServerError`. A number outside 0–100 becomes null (the cloud does not clamp the tilt). When
  `notCalibrated` is true, `shutPercent` is null: the cloud reports 0 for an uncalibrated cover (research
  supla-source-control §6).
- `execute` sends `ShutPartially` as `{"action": "SHUT_PARTIALLY", "percentage": p, "tilt": t}`, leaving out a null
  value. Failures map as today (400 and other 4xx to `ActionRejected`).

> Superseded by lighting-controls design §11 · 2026-11-30: `SET_RGBW_PARAMETERS` also maps, to `setLight`
> (lighting-controls design §5.2).
>
> Superseded by thermostat-modes design §11 · 2026-11-30: `SWITCH_TO_PROGRAM_MODE`, `SWITCH_TO_MANUAL_MODE` and
> `HVAC_SET_TEMPERATURES` also map (thermostat-modes design §5.2).
>
> Superseded by open-close-controls design §11 · 2026-12-03: `OPEN`, `CLOSE` and `OPEN_CLOSE` also map
> (open-close-controls design §5.2).

### 5.3 Card and list

- Every card asks `channel.offers(...)` instead of `channel.function.offers(...)`: the switch control, the row-wide
  layout (`isShutter`: the channel offers `stop`), and the thermostat tap.
- A cover card spans the row, as the shutter card does, and shows Reveal, Shut and Stop for the actions offered. Its
  value line is "Shut 40 %" ("unknown" without a position), plus ", tilt 20 %" when the state has a tilt, or "Not
  calibrated". A cover card that offers `shutPartially` opens the cover screen on tap and shows the chevron.
- `ChannelCard` and `ChannelListScreen` gain an `onOpenCover` callback next to `onOpenThermostat` and `onOpenMeter`;
  `app.dart` wires it to push `CoverScreen`.
- A channel whose cloud lists none of the supported actions shows its value with no controls.

> Superseded by open-close-controls design §11 · 2026-12-03: a card spans the row when it has a button row
> (`hasButtonRow`: it offers any of `reveal`, `shut`, `stop`, `open`, `close`, `openClose`); `isShutter` is removed
> (open-close-controls design §5.4).
>
> Superseded by open-close-controls design §11 · 2026-12-03: the 950 cover card shows Open, Close and Stop
> (`actionLabel`), and its actions but Stop ask for confirmation (open-close-controls design §5.3, §5.4).

### 5.4 Cover screen

`CoverScreen` (`entry/flutter/covers/cover_screen.dart`), with the `ChannelScreenState` mixin, shares the list's
controller as the thermostat screen does:

- A position slider, 0–100 % shut in steps of 1, labelled with the chosen value; a tilt slider 0–100 % when the
  function `hasTilt`. Each starts at the reported value. A slider whose reported value is null (no reading yet, no
  tilt reported, or not calibrated) is disabled and shows "unknown".
- Each slider drops the user's unsent choice when its own reported value changes, as the thermostat drops its chosen
  target on a new reported target: a cover that is moving (after Reveal or Shut, or from a wall switch) resets the
  position slider at each refresh; the tilt slider resets only when the tilt changes.
- Reveal, Shut, Stop as on the card, and a Set button that sends one `ShutPartially` with only the values the user
  changed. Set is disabled while offline, while nothing has changed, and when the cover is not calibrated (the screen
  says "Not calibrated").
- Pending, "Not confirmed by the device" and the action error show as on the card; `ErrorBanner` as on other screens.
- Both sliders have semantics labels ("Position", "Tilt") and value texts.

> Superseded by open-close-controls design §11 · 2026-12-03: on 950 the buttons read Open, Close, Stop, and every
> action but Stop, Set included, asks for confirmation first (open-close-controls design §5.3, §5.4).

### 5.5 Pending

`PendingTracker._confirms` gains `ShutPartially`: when `percent` is given, it is confirmed by a refresh whose
`shutPercent` is within 2 points of it; a tilt-only `ShutPartially` is confirmed by the next refresh, as Reveal, Shut
and Stop are, because the reported tilt does not reliably follow the request (§4). The 30 s timeout is unchanged:
after it the card shows "Not confirmed by the device", and a later matching refresh still clears it.

### 5.6 Fake cloud and fixtures

- `addHandmade` adds one channel each for 115, 900, 910, 920, 930 and 940 with `possibleActions` `REVEAL`, `SHUT`,
  `REVEAL_PARTIALLY`, `SHUT_PARTIALLY`, `STOP`, `COPY` (research K4), state `shut` 0 and, for 900 and 940,
  `tiltPercent` 0; and a second curtain (930) with `notCalibrated` true and `shut` 0. The sanitiser keeps the state
  keys `tiltPercent` and `notCalibrated`.
- The committed `fixtures/channels.json` and `fixtures/states.json` get the same entries, marked `"_handmade": true`,
  added by hand in this feature (recording needs the live token); a later `just record-fixtures` regenerates them
  through `addHandmade`. The new entries are appended after the existing hand-made ones, so the ids of those do not
  change. A sanitiser test runs `addHandmade` and checks that each hand-made function, its `possibleActions` and its
  state keys equal those in the fixture files, ignoring ids (tests find channels by function).
- `CloudState.apply` accepts `SHUT_PARTIALLY` with 1 or 2 keys from `percentage`, `tilt`, each an integer 0–100, as
  the cloud does for absolute values: `tilt` is dropped for functions other than 900 and 940, a body whose only key is
  a dropped `tilt` gets 400, and any other key gets 400. It sets `shut` and, for 900/940, `tiltPercent`. `SHUT` on
  900/940 also sets `tiltPercent` to 100, as the cloud's SHUT does (research supla-source-control §6). Other bodies
  stay as today.

### 5.7 Errors

No new error type. A 400 for an action the device does not perform, or for out-of-range values, shows as the action
error on the card and the screen, as today.

## 6. Architecture

Approach B (Clean Architecture), as in ADR-0005:

| Layer | Directory | Elements |
| --- | --- | --- |
| Domain | `lib/domain/entities/` | `action_kind.dart` (new), `channel_action.dart` (`ShutPartially`, `kind`), `channel.dart` (`actions`, `offers`), `channel_function.dart` (six functions, `supports`, `hasTilt`; `offers` and `isControllable` removed), `channel_state.dart` (`ShutterState` fields) |
| Use cases | `lib/use_cases/` | `refresh_channel_states.dart` (`RefreshChannelStates` keeps `actions`); `ExecuteChannelAction` sends `ShutPartially` unchanged |
| Entry / Adapter | `lib/entry/adapters/supla_cloud_rest_client.dart` | `possibleActions`, shutter state keys, `SHUT_PARTIALLY` body |
| Entry / Framework | `lib/entry/flutter/` | `covers/cover_screen.dart` (new), `ui/channel_card.dart` (`onOpenCover`), `channels/channel_list_screen.dart` (`onOpenCover`), `pending_tracker.dart`, `channel_texts.dart` |
| Entry / Config | `lib/entry/config/app.dart` | `onOpenCover` pushes `CoverScreen` |
| Fake cloud | `packages/supla_fake_cloud/` | `lib/src/sanitiser.dart`, `lib/src/state.dart`, `fixtures/channels.json`, `fixtures/states.json` |
| Docs | `CLAUDE.md` | shutter actions line |

`architecture_test.dart` still applies; `ActionKind` is a plain domain enum with no wire names.

## 7. Security-relevant surface

- Inputs: `possibleActions` names and the new state keys from the cloud, parsed by the existing adapter; unknown names
  are ignored, a malformed list gives no controls, out-of-range positions become null. Slider values are 0–100 by
  construction and `ShutPartially` refuses anything else, so the app never sends a relative move (the cloud would
  accept negative values as one).
- Physical effect: the app can now move six more kinds of cover to any position. Risk class medium (research K14:
  moving parts, crushing on close); covers receive no new safeguard beyond the cloud's checks, as the roller shutter
  today. One Set sends one action.
- No new endpoint, scope, secret, storage or network exposure. PSP §3 data and the §2 security context are unchanged.

> Superseded by open-close-controls design §11 · 2026-12-03: still for the covers of cover-controls; the roller garage
> door 950 asks for confirmation before every action but Stop (open-close-controls design §5.3, ADR-0013).

## 8. Testing approach

| Level | What | Where |
| --- | --- | --- |
| Unit | `ActionKind` mapping and `kind` of every action; `supports` per function; `Channel.offers`; `ShutPartially` refuses no values and values outside 0–100; `RefreshChannelStates` keeps `actions`; `PendingTracker` confirms a move within 2 points and not outside, and a tilt-only move on the next refresh | `test/unit/` |
| Integration | Adapter against the fake cloud: six new functions map to the shutter kind, `possibleActions` parsed, `tiltPercent` only for 900/940, the uncalibrated curtain has a null position, `SHUT_PARTIALLY` body; the fake answers 202 for `percentage` plus `tilt` on 115, 400 for `tilt` alone on 115, for `percentage: 101` and for an extra key in `SHUT_PARTIALLY`. `MockClient`: a missing or wrongly shaped `possibleActions` gives no controls; a string `shut` or `tiltPercent` and a non-bool `notCalibrated` give `ServerError`, `shut` 150 and `tiltPercent` −5 give null | `test/integration/` |
| Widget | Card: buttons only for offered actions, value line with tilt and "Not calibrated", chevron and tap for covers; cover screen: sliders, tilt only for 900/940, a null value disables its slider, Set disabled offline, unchanged and uncalibrated, Set sends one action with changed values only, a new reported value resets the slider; semantics labels | `test/widget/` |
| Golden | Cover screen with and without tilt, light and dark; list with a facade blind card | `test/goldens/` |
| Fake cloud | `apply` for `SHUT_PARTIALLY` and `SHUT` on 900; hand-made covers in `addHandmade` match the fixture files | `packages/supla_fake_cloud/test/` |
| Live | Unchanged: `STOP` on the safe shutter; plus a read-only check that the safe shutter's `possibleActions` parse to `reveal`, `shut`, `stop`, `shutPartially` | `test/live/` |
| UX | Patrol: open a facade blind, set position and tilt, see pending clear | `patrol_test/` |

## 9. Open questions

None.

## 10. Behaviour changes and consequences

- Controls offered: were hard-coded per function; now also need the action in the channel's `possibleActions`.
  Relied on by every card, the thermostat tap and tests that build channels in memory; consequence: in-memory fakes
  and goldens must give channels their actions (the parameter is required), and a channel whose cloud omits an
  action loses that control, including a roller shutter without `STOP`, which also loses the row-wide layout.
- `ChannelFunction.offers` and `isControllable`: removed, replaced by `ChannelFunction.supports` and
  `Channel.offers`. Relied on by `channel_card.dart`, `channel_list_screen.dart` and `channel_function_test.dart`;
  consequence: these change in this feature.
- Roof window, facade blind, terrace awning, projector screen, curtain, vertical blind: were "unsupported in this
  version"; now cover cards with controls. No test relies on these functions being unsupported (the unsupported-label
  tests use function 290); consequence: the list shows seven more row-wide cards with the fake cloud (the six
  functions and the uncalibrated curtain).
- Shutter card tap: did nothing; now opens the cover screen and shows a chevron. Relied on by Patrol "stop a shutter"
  (taps the button, not the card); consequence: none beyond the chevron in goldens.
- Shutter value line: "Shut N %", or "unknown" without a position; now also "Not calibrated" when the cloud says so,
  and ", tilt N %" for 900/940. Relied on by `channel_texts_test`; consequence: tests added, existing ones unchanged.
- Out-of-range position: a `shut` outside 0–100 was shown as reported; now it is null and shows "unknown". Relied on
  by no spec or test; consequence: the slider never gets a value it cannot show.
- Replies that fail: the six new functions were unsupported, so none of their keys was checked; now a wrongly typed
  `shut`, `notCalibrated` or (900/940) `tiltPercent` on one of them, or a wrongly typed `notCalibrated` on a roller
  shutter, makes the reply a `ServerError`, as for any key of a channel's own kind. Relied on by the first load and
  the poll backoff (mobile-app-foundation design §5.3 Errors, threats T8/T9); consequence: such a reply shows the
  banner and backs off instead of showing a wrong position. `possibleActions` never fails a reply (§5.2).
- Hand-made fixture entries: were written only by `just record-fixtures` through `addHandmade`; this feature adds the
  cover entries to the committed fixture files by hand, and the next recording regenerates them. Relied on by the
  fake-cloud tests, the integration tests and Patrol; consequence: the files and `addHandmade` could drift, which the
  sanitiser test catches.
- Leading icon of an uncalibrated cover: its position is null, so the icon index rule (sensors-meters-icons §5.3,
  index 1 only when fully shut) always picks the open image. Relied on by user icons with a shut variant;
  consequence: accepted, the value line says "Not calibrated".
- CLAUDE.md "Shutters use `REVEAL`/`SHUT`/`STOP`": now also `SHUT_PARTIALLY`; updated in this feature (not an
  approved artifact).

> Superseded by open-close-controls design §11 · 2026-12-03: a roller shutter without `STOP` keeps the row-wide layout
> when it offers `reveal` or `shut` (open-close-controls design §5.4).

## 11. Effect on existing specs

| Artifact | Section | Statement | Kind | What holds now |
| --- | --- | --- | --- | --- |
| docs/sdd/design/mobile-app-foundation.md | §5.2 Ports and domain types | "ChannelAction TurnOn \| TurnOff \| Reveal \| Shut \| Stop \| SetTemperature(celsius)" (code block, alignment spaces collapsed) | stale | `ChannelAction` also has `ShutPartially(percent, tilt)` (cover-controls design §5.1) |
| docs/sdd/design/mobile-app-foundation.md | §5.2 Ports and domain types | "Channel { id, caption, location: Location, function: ChannelFunction, state: ChannelState, online: bool, temperatureRange: (min, max)? }" (code block, line break and alignment spaces collapsed) | stale | `Channel` also carries `actions` from `possibleActions` (cover-controls design §5.1, ADR-0012) |
| docs/sdd/design/mobile-app-foundation.md | §5.3 Flows, Supported functions | "Controllable: `POWERSWITCH` (130), `LIGHTSWITCH` (140), `CONTROLLINGTHEROLLERSHUTTER` (110), `HVAC_THERMOSTAT` (420)" | stale | Also 115, 900, 910, 920, 930, 940; a control shows only when the channel's `possibleActions` lists it (cover-controls design §5.1, ADR-0012) |
| docs/sdd/design/mobile-app-foundation.md | §5.3 Flows, Act | "`REVEAL` / `SHUT` / `STOP` for roller shutters" | stale | Covers also take `SHUT_PARTIALLY` with `percentage` and, for 900/940, `tilt` (cover-controls design §5.2) |
| docs/sdd/design/mobile-app-foundation.md | §5.3 Flows, Pending | "for shutters it clears at the first refresh after the action" | stale | Still for Reveal/Shut/Stop and a tilt-only move; a `ShutPartially` with a position clears when the position is within 2 points (cover-controls design §5.5) |
| docs/sdd/design/sensors-meters-icons.md | §5.1 State kinds | "`ShutterState` \| 110 \| `shutPercent` (`shut`)" | stale | `ShutterState` serves 110, 115, 900, 910, 920, 930, 940 with `shutPercent`, `tiltPercent` (900/940) and `notCalibrated` (cover-controls design §5.1) |
| docs/sdd/design/sensors-meters-icons.md | §5.4 Pending, polling and actions | "`PendingTracker` matches on the state kind (`SwitchState.on`, `ThermostatState.targetTemperature`); its rules and timings are M1's." | stale | It also matches `ShutterState.shutPercent` within 2 points for a `ShutPartially` with a position; timings stay M1's (cover-controls design §5.5) |
| docs/sdd/design/ux-refresh.md | §5.3 Home screen, Controls | "for roller shutters the card spans the full row and shows the "Reveal", "Shut", "Stop" buttons as today" | stale | A card spans the row when the channel offers `stop`, which covers all seven cover functions, and shows Reveal, Shut and Stop for the actions offered (cover-controls design §5.3) |
| docs/sdd/design/ux-refresh.md | §5.3 Home screen, Controls | "every card that opens a screen on tap (thermostat, meter, and climate when `onOpenHistory` is set) shows a chevron" | stale | Cover cards that offer `shutPartially` also open a screen and show the chevron; a thermostat card does so only when it offers `setTemperature` (cover-controls design §5.3) |
| docs/sdd/design/sensors-meters-icons.md | §10 "No reading" temperatures and humidity | ""unknown" stays for a switch without `on` and a shutter without a position." | stale | Still for a shutter without a position, except a cover the cloud marks not calibrated, which shows "Not calibrated" (cover-controls design §5.3) |
| docs/sdd/design/mobile-app-foundation.md | §5.4 Fake Supla Cloud | "Fixtures are recorded from the engineer's account by `just record-fixtures` (reads `OSTOJA_LIVE_TOKEN`), which replaces captions, e-mails, GUIDs, auth keys and any token with placeholders; the engineer reviews the diff before committing." | stale | The cover-controls hand-made entries are added to the fixture files by hand, marked `"_handmade": true`, and regenerated by the next recording; a sanitiser test keeps them equal to `addHandmade` (cover-controls design §5.6) |
| docs/sdd/design/sensors-meters-icons.md | §5.5 Fixtures, fake cloud and live checks | "Fixtures are re-recorded with `just record-fixtures` and the diff reviewed before commit, as in M1." | stale | As the row above: the cover entries are added by hand in cover-controls, then regenerated by recording (cover-controls design §5.6) |
| docs/adr/0003-test-strategy-fake-cloud-live-suite-patrol.md | Decision | "Fixtures are refreshed by a recording command that strips identifiers and secrets; changes are reviewed before commit." | stale | Recording stays the way fixtures are refreshed; cover-controls adds its hand-made entries by hand once, and recording regenerates them (cover-controls design §5.6) (ADR, not annotated) |
| docs/sdd/design/ux-refresh.md | §5.3 Home screen, Controls | "Controls: a `Switch` at the card's top right for switches" | stale | A switch (130, 140) shows the `Switch` only when the channel offers `turnOn` and `turnOff` (cover-controls design §5.3, ADR-0012) |
| docs/adr/0007-channel-state-sealed-per-kind.md | Decision | "A new state shape is a new subtype; code that handles states uses exhaustive `switch` over the sealed type." | assumption | Still holds: the six new covers share the shutter shape, and the optional `tiltPercent` and `notCalibrated` are fields of that kind, as the nullable `shutPercent` already is (cover-controls design §4) (ADR, not annotated) |

## 12. Assumptions

- The hand-made `possibleActions` for 115 and 900–940 match the real cloud's (research K4 from `ChannelFunction.php`;
  no such channel on the account to check).
- A cover reports a position within 2 points of the requested one when it stops there (rounding in the device).
- Most partial moves finish within the 30 s pending timeout; a longer one shows "Not confirmed by the device" until a
  refresh matches, which then clears it.
- `REVEAL` on 900/940 leaves the fake's `tiltPercent` as it is; the research shows only that `SHUT` sets tilt 100.
