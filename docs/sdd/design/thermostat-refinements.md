# Design — thermostat-refinements

Status: draft
Reads: docs/sdd/psp.md, docs/sdd/research/2026-12-13-thermostat-refinements/research.md, docs/roadmap.md,
docs/sdd/design/mobile-app-foundation.md, docs/sdd/design/ux-refresh.md, docs/sdd/design/thermostat-modes.md,
docs/sdd/design/channel-writes.md, docs/sdd/threats/ux-refresh.md, docs/adr/0005-flutter-app-structure-and-rest-client.md,
docs/adr/0007-channel-state-sealed-per-kind.md, docs/adr/0010-ostoja-ui-kit-and-theme.md,
docs/adr/0011-golden-tests-with-alchemist.md

## 1. Problem

Two backlog issues, both about thermostats:

- **#25.** A thermostat's tile should show when the device is heating now, "not only the temperature tint". Today
  the card is coloured by the measured temperature alone (ux-refresh G3), and nothing in the domain says whether the
  output is on.
- **#26.** "The thermostat target changes in steps of 0.5 °C; make it 0.1 °C." Supla's own apps and its web UI step by
  0.1 °C (research K7).

## 2. Goals and non-goals

Goals:

- **G1: show heating now.** A thermostat card (420, 422) shows when the device is heating now and when it is cooling
  now, with an icon and a coloured accent. The temperature tint stays.
- **G2: the thermostat screen.** It shows the same state as a word on its state line.
- **G3: the rule.** The state shows only when the cloud's flag is true and the thermostat is on, meaning its mode is
  not OFF or NOT_SET. Heating wins when both flags are set. A missing key means unknown and shows nothing.
- **G4: finer buttons.** The − and + buttons step every target by 0.1 °C: the 420 stepper, the 422 Heat and Cool
  rows, and the schedule's program setpoint steppers. So do the dial's screen-reader increase and decrease actions.
- **G5: coarser drag.** Dragging or tapping the dial still snaps to 0.5 °C, and the buttons fine-tune afterwards.
- **G6: tests.** Fixtures, the fake cloud, unit, widget and golden tests, Patrol and a read-only live check cover the
  above.

Non-goals:

- A heating summary on the Groups tab.
- The heating percentage (`partially`).
- Error, fan or anti-freeze flags.
- Thermostats in live updates (SRPC). They keep polling every 10 s, so the icon follows within one poll.
- Any new action, or a change to what is sent beyond the finer values.
- A per-channel step from the config, which has none (research K6).

## 3. Constraints

- **Cloud state** (research K1, K2). `GET /channels/states` and `include=state` return `heating` and `cooling` as
  booleans for 420 and 422. They are the HVAC value flags HEATING (bit 2) and COOLING (bit 3), which mean "the output
  is on now". An offline channel's state is `{connected: false}` with neither key.
- **The flag alone is not enough** (research K3, C1). The cloud passes the flag through unchanged, and its own test
  data has `heating: true` with mode OFF. supla-server's `is_heating()` also needs the thermostat to be on.
- **Setpoint step** (research K6). The cloud checks only the range (and, for 422, the heat-cool offset), then rounds
  to 0.01 °C. Values reach the device as integer hundredths, so 0.1 °C is accepted.
- **Device rounding** (research gaps). Whether a device rounds a 0.1 °C setpoint is unknown. "Pending" clears within
  0.05 °C (mobile-app-foundation §5.3), so a device that rounds to 0.5 °C would leave "Not confirmed by the device"
  showing. See §12.
- **Colours.** They stay in `entry/flutter/ui/` (ADR-0010). Text keeps 4.5:1 contrast over every tint stop
  (ux-refresh §5.2).
- **Test data.** The account's thermostats heat a real home, so live checks only read (thermostat-modes K13). The
  recorded fixtures have `heating` and `cooling` only as `false`, and the hand-made 422 has neither (research K5).

## 4. Options considered

- **A. Raw flags in the state, one rule in the domain (chosen).**
  - `ThermostatState` gets nullable `heating` and `cooling`, parsed tolerantly. A domain getter `activity` applies
    G3.
  - The card and the screen read the getter, and the rule is unit-tested in one place.
  - This is the simplest option, and the state stays a plain copy of what the cloud said.
- **B. The adapter computes the activity.**
  - The REST adapter turns the flags and the mode into one enum value stored in the state.
  - The state is smaller, but the rule sits in the adapter. A later SRPC coverage of thermostats, or a group
    summary, would repeat it.
- **C. Infer the activity from temperatures.**
  - No new field: "heating" whenever the target is above the measured temperature.
  - Rejected, because it is wrong with hysteresis, PID control and schedules, and the cloud already gives the real
    flag.

For the step, the options were 0.1 °C everywhere, or 0.1 °C for the buttons with a 0.5 °C drag. The engineer chose
the second, because 250 snap points on a 270° arc are hard to hit with a finger.

## 5. Chosen design

ADRs: none. ADR-0010's decision holds: the new colours live in `ui/`. ADR-0007's sealed `ThermostatState` gains
fields but keeps its shape.

No diagrams: no new component or data flow. One more pair of keys is read in the existing poll path.

### 5.1 Domain (`domain/entities/channel_state.dart`)

- `ThermostatState` gets `final bool? heating` and `final bool? cooling`, both defaulting to null. They are added to
  `_fields`, so a refresh that changes them notifies.
- A new `enum ThermostatActivity { heating, cooling }`.
- A getter `ThermostatActivity? get activity`:
  - `heating` when `heating == true` and `isOn == true`;
  - otherwise `cooling` when `cooling == true` and `isOn == true`;
  - otherwise null.

  `isOn` is already null for an unknown mode and false for OFF and NOT_SET, so an unknown mode gives null.

### 5.2 Adapter (`entry/adapters/supla_cloud_rest_client.dart`)

- `_thermostat` reads `state['heating']` and `state['cooling']` as bools: `true` and `false` are kept, and any other
  value or a missing key gives null. It is never an error, as with the other optional thermostat keys.
- No request changes. The values sent by `SetThermostatTemperature`, `SetThermostatTemperatures` and the schedule
  `PUT` are unchanged in form. They are now multiples of 0.1 instead of 0.5.

### 5.3 Card (`ui/channel_card.dart`)

- **When the card shows it.** When a thermostat card is online and `activity` is not null:
  - The value row shows an icon after the primary value: `Icons.local_fire_department` for heating,
    `Icons.ac_unit` for cooling. Both are in the card's `onSurface` colour, so their contrast is that of the text.
  - The card gets a 2 dp border in the heating colour (the tint scale's red, `0xFFE53935`) or the cooling colour (the
    scale's blue, `0xFF1E88E5`). The two colours come from new `ui/temperature_tint.dart` constants,
    `heatingAccent` and `coolingAccent`.
  - The card's semantics label gets ", heating" or ", cooling".
- The temperature tint of the surface is unchanged.
- **When it does not.** Offline cards keep today's offline style with no icon or border. So does an attention state,
  which takes precedence as today.

### 5.4 Thermostat screen (`thermostat/thermostat_screen.dart`)

- The state line under the title ("Off", "Schedule", "Schedule, temporary change", "Manual", then the 422's mode, as
  in thermostat-modes §5.4) gets " · heating" or " · cooling" when `activity` is not null and the channel is online.
- Nothing else on the screen changes for G2.

### 5.5 Step (`ui/temperature_dial.dart` and its users)

- **Constants.** `temperatureStep` becomes 0.1, used by the buttons, and a new `dialSnapStep = 0.5` is used by drag
  and tap.
- **Snapping.** `snapTemperature(celsius, range, {double step = temperatureStep})` rounds to the nearest multiple of
  `step`, then to one decimal (`(x * 10).round() / 10`) so binary noise never shows or gets sent. It is then clamped
  to the range. `dialTemperature` calls it with `dialSnapStep`.
- **Buttons.** A − or + press moves the value by `temperatureStep` and snaps it with the default step. This covers
  the 420 stepper (`target-down`, `target-up`), the 422 rows (`heat-*`, `cool-*`) and the schedule's program
  setpoint steppers (`schedule_screen.dart`).
- **Screen reader.** The dial's semantics increase and decrease by `temperatureStep`, and its increased and decreased
  values show 0.1 °C apart.
- **Unchanged.** `formatTemperature` already shows one decimal. "Pending" keeps its 0.05 °C tolerance, which is half
  a step.

### 5.6 Fake cloud and fixtures (`packages/supla_fake_cloud`)

- The sanitiser already keeps `heating` and `cooling` (`sanitiser.dart:17-18`), so the recorded 420s keep the
  recorded booleans.
- The hand-made 422 gets `heating: false, cooling: true`, in `addHandmade` and in the committed fixture files by
  hand, as before. That gives the fake and Patrol one active thermostat.
- `CloudState.apply` does not change the flags; a real device sets them. So `TURN_OFF` on the 422 leaves
  `cooling: true`, and the app must hide it through the rule (G3). A fake-cloud test pins this case.
- No new control route.

### 5.7 Live check (`test/live/supla_cloud_live_test.dart`)

The existing read-only thermostat test, "thermostats parse with a mode and a schedule; no action sent", also checks
that each thermostat's `heating` and `cooling` parse as a bool or null. It never fails on the value itself, because
the house may or may not be heating. It sends nothing, as today.

## 6. Architecture

Approach B, Clean Architecture (ADR-0005), with the layers as today:

| Element | Layer | Directory |
| --- | --- | --- |
| `ThermostatState.heating`, `.cooling`, `.activity`; `ThermostatActivity` | Domain | `lib/domain/entities/channel_state.dart` |
| Parsing `heating` and `cooling` | Adapter | `lib/entry/adapters/supla_cloud_rest_client.dart` |
| `heatingAccent`, `coolingAccent`, card icon and border | Framework (UI kit) | `lib/entry/flutter/ui/temperature_tint.dart`, `ui/channel_card.dart` |
| State line word | Framework | `lib/entry/flutter/thermostat/thermostat_screen.dart` |
| `temperatureStep`, `dialSnapStep`, `snapTemperature(step:)` | Framework (UI kit) | `lib/entry/flutter/ui/temperature_dial.dart` |
| Schedule program steppers | Framework | `lib/entry/flutter/thermostat/schedule_screen.dart` |
| Hand-made 422 flags | Test support | `packages/supla_fake_cloud` |

No new use case and no new port. `SetThermostatTemperature` and `SetThermostatTemperatures` are unchanged.

## 7. Security-relevant surface

- **Inputs.** Two more keys of the cloud's JSON state, read over the existing HTTPS link from the same account. They
  are parsed tolerantly: anything but a bool is null. They only choose an icon and a border, never an action.
- **Outputs.** Target values are still checked against the range before they are sent, and only their precision
  changes.
- **Unchanged.** No new trust boundary, secret, network exposure or permission.
- **PSP §3 data.** Whether a home is being heated now is a little more household data on the phone's screen. It is
  not stored: the history store keeps only temperatures. The PSP §2 security context is unchanged.

## 8. Testing approach

| Level | What | Where | Run by |
| --- | --- | --- | --- |
| Unit | `activity`: heating, cooling, both (heating wins), flag with OFF, NOT_SET or unknown mode (null), missing keys (null); `_fields` change notifies | `test/unit/domain/` | `just check` |
| Unit | Adapter: `heating`/`cooling` true, false, missing, a string or number (null), offline state | `test/unit/adapters/` (MockClient) | `just check` |
| Unit | `snapTemperature` with 0.1 and 0.5; no binary noise over a sweep (every result equals its one-decimal string); clamp; `dialTemperature` snaps to 0.5 | `test/unit/entry/temperature_dial_test.dart` | `just check` |
| Widget | Card icon, border and semantics for heating and cooling; none when offline, when off with the flag set, or with an unknown mode; tint unchanged | `test/widget/` | `just check` |
| Widget | Screen state line with " · heating"; 420 −/+ by 0.1; 422 rows by 0.1; dial drag still 0.5; dial semantics by 0.1; schedule program stepper by 0.1 | `test/widget/thermostat_screen_test.dart`, `schedule_screen_test.dart`, `temperature_dial_test.dart` | `just check` |
| Golden | Thermostat card heating and cooling (light and dark); thermostat screen with a heating state line | `test/goldens/` | `just check`, `just goldens` |
| Fake cloud | The hand-made 422 serves `cooling: true`; `TURN_OFF` leaves it set | `packages/supla_fake_cloud/test/` | `just check` |
| Patrol | The 422 card shows the cooling icon; a + press on a 420 changes the target by 0.1 °C before Confirm | `patrol_test/` | `just ux` |
| Live | `heating` and `cooling` parse as bool or null on the account's thermostats; read-only | `test/live/` | `just live` |
| Device | The engineer sets a target to x.1 °C on the real thermostat. It is reported back (pending clears), and the tile shows the flame while the boiler heats | manual | engineer |

## 9. Open questions

None blocking. The device check in §8 answers the assumption in §12.

## 10. Behaviour changes and consequences

- **Thermostat card colour.**
  - Before: coloured by the measured temperature only.
  - Now: the same tint, plus an icon and a red or blue border while the thermostat is on and heating or cooling.
  - Relied on by: users, and the thermostat card goldens.
  - Consequence: the goldens are regenerated, and the card's semantics label gets a word.
- **Thermostat screen state line.**
  - Before: mode and schedule state only.
  - Now: " · heating" or " · cooling" is appended.
  - Relied on by: users, widget tests and goldens.
  - Consequence: tests are updated.
- **Target buttons (420 stepper, 422 rows, schedule program steppers).**
  - Before: 0.5 °C steps.
  - Now: 0.1 °C steps, with values rounded to one decimal.
  - Relied on by: users; the unit, widget and Patrol tests that press −/+ and expect 0.5; the cloud and the device,
    which receive finer setpoints.
  - Consequence: tests are updated. A device that rounds a setpoint would leave "Not confirmed by the device" (§12).
- **Dial screen-reader actions.**
  - Before: 0.5 °C.
  - Now: 0.1 °C.
  - Relied on by: TalkBack users and the dial semantics tests.
  - Consequence: ten presses per degree instead of two.
- **Dial drag and tap.**
  - Unchanged: they still snap to 0.5 °C.
  - Consequence: a value set with the buttons, such as 21.3, jumps to 21.5 or 21.0 on the next drag.
- **`ThermostatState` equality.**
  - Before: ignored `heating` and `cooling`.
  - Now: includes them.
  - Relied on by: `ChannelListController` (notify on change) and `PendingTracker`.
  - Consequence: a flag change alone now rebuilds the list. Pending matching still looks only at the targets and the
    mode.
- **Hand-made 422 fixture.**
  - Before: no flags.
  - Now: `heating: false, cooling: true`.
  - Relied on by: fake-cloud tests and Patrol.
  - Consequence: Patrol sees a cooling icon on that card.

## 11. Effect on existing specs

| Artifact | Section | Statement | Kind | What holds now |
| --- | --- | --- | --- | --- |
| docs/sdd/design/mobile-app-foundation.md | §5.3 Act | "the UI offers 0.5 °C steps within `temperatureRange`" | stale | The −/+ buttons step 0.1 °C and the dial drag snaps to 0.5 °C, within the same range (thermostat-refinements §5.5) |
| docs/sdd/design/ux-refresh.md | §2 Non-goals | "thermostat heating state … stay out (M3)" | stale | Heating and cooling now are shown on the thermostat card and screen (thermostat-refinements G1, G2) |
| docs/sdd/design/ux-refresh.md | §4 Card colour | "Tint by measured temperature …; colour only for attention states …; no state colour." | stale | The tint stays, and an active thermostat also gets a red (heating) or blue (cooling) border and icon (thermostat-refinements §5.3) |
| docs/sdd/design/ux-refresh.md | §5.4 | "Semantics: … increase/decrease actions of 0.5 °C" | stale | The dial's semantics actions step 0.1 °C; drag and tap still snap to 0.5 °C (thermostat-refinements §5.5) |
| docs/sdd/design/thermostat-modes.md | §5.4 | "Each row steps 0.5 °C within `temperatureRange`" | stale | Each 422 row steps 0.1 °C (thermostat-refinements §5.5) |
| docs/sdd/design/channel-writes.md | §5.6 Program list | "in `temperatureStep` (0.5 °C) inside the range" | stale | `temperatureStep` is 0.1 °C (thermostat-refinements §5.5) |

ux-refresh §5.2 ("from the measured temperature. The target plays no part") and §5.4 drag snapping to 0.5 °C still
hold. So do ux-refresh threats' 0.5 °C snapping tests, for the drag.

## 12. Assumptions

- Real devices accept a setpoint in 0.1 °C steps and report it back unchanged. Supla's apps send tenths (research
  K7), but device firmware was not read. The device check in §8 confirms it on the account's thermostat.
- The account's thermostat sets the HEATING flag while its output is on. The fixtures hold only `false`, and the
  device check in §8 confirms it.
