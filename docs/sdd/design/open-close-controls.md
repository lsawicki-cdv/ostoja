# Design — open-close-controls

Status: draft
Reads: docs/sdd/psp.md, docs/m3-next-features.md, docs/sdd/research/2026-11-30-control-breadth/research.md,
docs/sdd/design/mobile-app-foundation.md, docs/sdd/design/sensors-meters-icons.md, docs/sdd/design/ux-refresh.md,
docs/sdd/design/cover-controls.md, docs/adr/0003-test-strategy-fake-cloud-live-suite-patrol.md,
docs/adr/0005-flutter-app-structure-and-rest-client.md, docs/adr/0007-channel-state-sealed-per-kind.md,
docs/adr/0010-ostoja-ui-kit-and-theme.md, docs/adr/0011-golden-tests-with-alchemist.md,
docs/adr/0012-controls-offered-from-possible-actions.md

## 1. Problem

The app cannot open or close anything that is not a switch, light, cover or thermostat. Gateway locks (10), gates
(20), garage doors (30), door locks (90) and roller garage doors (950) are "unsupported in this version"; the one
valve on the account (500) shows the same label although the cloud lets it be opened and closed. These are the
highest-risk controls in M3 (research K14: motion, security, water), and the official app sends them on one tap
without any confirmation. This is feature 4 of the M3 split (`docs/m3-next-features.md`).

## 2. Goals and non-goals

Goals:

- G1 Control gateway lock 10 and door lock 90 (`OPEN`), gate 20 and garage door 30 (`OPEN`, `CLOSE`, `OPEN_CLOSE`)
  and valve 500 (`OPEN`, `CLOSE`) from their cards, each action only when the channel's `possibleActions` lists it
  (ADR-0012).
- G2 Control roller garage door 950 as a cover (`REVEAL`, `SHUT`, `STOP`, `SHUT_PARTIALLY`): cover card and cover
  screen, labelled Open/Close.
- G3 Every action on these six functions asks for confirmation before anything is sent, except `STOP`, which sends at
  once (engineer, 2026-12-03).
- G4 Show what is known and nothing more: a gate, garage door or lock shows its paired sensor's state ("Closed",
  "Open") or "—" when it has no sensor; never "Closed" without a sensor. A valve shows open/closed and its alarm
  flags.
- G5 The app does not offer to open a valve that is flooded or closed by hand.
- G6 Fake cloud, fixtures, goldens, Patrol and a read-only live check cover the new functions.

Non-goals:

- Valve 510 (percentage valve): it has no actions and stays "unsupported in this version".
- The gate's secondary sensor (`partial_hi`): ignored; a gate stopped part way shows "Open" (§4).
- A separate gate, lock or valve screen; widgets, shortcuts or any other entry point outside the app's cards.
- A PIN or biometric check before actions; a lock-screen or app-lock feature.
- A specific message for the cloud's valve guard (409): it stays the generic action error (§5.6).
- Device configuration (relay times, sensor pairing, flood-sensor lists, closing rules).
- `STEP_BY_STEP`, `UP_OR_STOP`, `DOWN_OR_STOP`, `REVEAL_PARTIALLY`, `COPY`.
- Any live action. The live suite stays `STOP` on the safe shutter only.

## 3. Constraints

- Supla Cloud REST API v3 only (ADR-0002). Every action is `PATCH /channels/{id}` with `{"action": ...}`, scope
  `channels_ea`, answer 202; an action outside `possibleActions` or with bad parameters gives 400, the valve guard a
  conflict (research K1, K6). Token scopes stay `channels_r`, `channels_ea`, `locations_r`.
- Gates, garage doors and locks have no state of their own: the cloud returns the paired opening sensor's `hi` (true
  is closed, as the app's opening sensors already read it), `partial_hi` for a gate's second sensor, or nothing when
  no sensor is paired (research K3). `OPEN_CLOSE` is one impulse whose effect the device decides.
- Valve 500 state: `closed`, `manuallyClosed`, `flooding`, `motorProblem`, each a bool, all optional (research K6).
  The cloud refuses `OPEN` through the API while the valve is flooded or manually closed.
- Clean Architecture approach B (ADR-0005); sealed state per kind (ADR-0007); controls extend `ChannelCard`
  (ADR-0010); goldens from in-memory fakes only (ADR-0011); the fake rejects what the cloud would reject (ADR-0003);
  controls from `possibleActions` (ADR-0012).
- The account has one valve 500 (a real valve on real water) and no gate, garage door, lock or roller garage door
  (research K12): those are covered by hand-made fake-cloud entries only.
- Live tests send only `STOP` to the safe roller shutter (CLAUDE.md "Safety rules"); the valve receives no action,
  ever.
- Tier stays L1 for gates, locks and the valve (engineer, 2026-11-30, research open question 4); §7 records it.
- Supla code is GPL-2.0; nothing is copied.

## 4. Options considered

**Confirmation (engineer, 2026-12-03).** (a) Confirm gates, garage doors and locks only; (b) confirm only actions
that open; (c) confirm every action on all six functions, valve included (chosen); (d) none, as the official app.
Then `STOP` on 950 was taken out of (c): a dialog in front of `STOP` would delay halting a moving door, the opposite
of what the confirmation is for.

**Pending (engineer, 2026-12-03).** (a) As cover buttons: gate, garage door, lock and `OPEN_CLOSE` clear on the
first refresh after the 202; the valve waits for `closed` to match (chosen); (b) wait for the paired sensor with a
longer timeout; (c) no tracking, a transient "Sent". (b) would show "Not confirmed by the device" for every gate that
travels longer than the timeout and still guess for `OPEN_CLOSE`; (a) leaves the sensor's own value on the card to
tell the user what happened.

**`OPEN_CLOSE` (engineer, 2026-12-03).** (a) Show Open, Close and Open/close for whichever the cloud lists (chosen);
(b) as the official app, Open/Close with a sensor and only Open/close without; (c) never offer `OPEN_CLOSE`. (a) needs
no sensor-dependent logic and keeps the one action that works on gates without a sensor; the confirmation covers
its unpredictable effect.

**Valve guard (engineer, 2026-12-03).** (a) Disable Open while the state says flooding or manually closed, with the
reason on the card (chosen); (b) keep Open and map the conflict to a specific text; (c) both. (a) keeps the user from
asking for something the cloud refuses, and needs no new error mapping.

**State model (engineer, 2026-12-03).**

| Option | For | Against |
| --- | --- | --- |
| **A. Gates, garage doors and locks use `BinaryState`; new `ValveState`; 950 uses `ShutterState` (chosen)** | Gate state is the paired sensor's `hi`, exactly what `BinaryState` holds and how it is labelled; no new subtype for it | `partial_hi` is dropped: a gate stopped part way reads "Open" |
| B. New `GateState` (`hi`, `partialHi`) | "Partly open" and an explicit "No sensor" | One more subtype, parser branch, fake shape and golden for one extra word |
| C. A gate/valve screen holding the buttons | Room for more detail | One more tap before every action, which the dialog already adds; most UI work |

ADR-0007 stands with option A: a gate's state has exactly the binary sensor's shape (the cloud hands back the
sensor's own key), so it is the same kind; the valve's shape is new, so it gets a new subtype (§11).

## 5. Chosen design

![Open a gate or valve after confirmation](../diagrams/open-close-controls/confirmed-open.svg)

Diagram source: [confirmed-open.puml](../diagrams/open-close-controls/confirmed-open.puml).
ADRs: none.

### 5.1 Domain

```text
ActionKind      + open | close | openClose
ChannelAction   + Open | Close | OpenClose          // no parameters; kind = open | close | openClose
ChannelFunction + gatewayLock(10), gate(20), garageDoor(30), doorLock(90), valve(500), rollerGarageDoor(950)
                  kind: 10, 20, 30, 90 -> binary; 500 -> valve; 950 -> shutter
                + needsConfirmation(ActionKind)     // true for every kind on the six functions except stop
StateKind       + valve
ValveState      closed: bool?, manuallyClosed: bool?, flooding: bool?, motorProblem: bool?, batteryLevel: int?
                + canOpen = manuallyClosed != true && flooding != true
```

- `supports`: 10 and 90 `open`; 20 and 30 `open`, `close`, `openClose`; 500 `open`, `close`; 950 `reveal`, `shut`,
  `stop`, `shutPartially` (as the other covers). `hasTilt` stays false for 950.
- `needsConfirmation` is a pure domain rule so it is unit-tested once and asked by every place that sends an action.
  It is false for every other function, so switches, lights, other covers and thermostats behave as today.

### 5.2 Adapter

- `possibleActions` names `OPEN`, `CLOSE`, `OPEN_CLOSE` map to the new kinds; `execute` sends them as
  `{"action": "OPEN" | "CLOSE" | "OPEN_CLOSE"}` with no other key.
- 10, 20, 30 and 90 parse through the binary branch: `hi` as today, a missing `hi` gives null; `partial_hi` is not
  read. 950 parses through the shutter branch with no tilt.
- `_state` for the valve kind reads `closed`, `manuallyClosed`, `flooding` and `motorProblem` under the existing
  rules: a missing key gives null, a key of the wrong type makes the reply a `ServerError`.
- Failures map as today: any 4xx on an action, the valve guard's included, is `ActionRejected`.

### 5.3 Confirmation

- `confirmAction(BuildContext, Channel, ChannelAction) -> Future<bool>` in `entry/flutter/ui/confirm_action.dart`
  returns true at once when `!channel.function.needsConfirmation(action.kind)`; otherwise it shows an `AlertDialog`
  titled "`<Verb>` `<caption>`?" with "Cancel" and "`<Verb>`" buttons, where the verb is Open, Close, Open/close, or
  for 950 Open (`Reveal`), Close (`Shut`) and Set position (`ShutPartially`). Cancel, back and a tap outside return
  false; nothing is sent.
- `ChannelListScreen`'s `onAction` and `CoverScreen`'s `send` await it before calling `list.act`, so every card and
  the cover screen go through one helper. The dialog is opened once per tap; a second tap while it is open has no
  effect (the dialog covers the card).
- After confirming, the action is sent with the channel as it is then; an offline or flooded state that arrived while
  the dialog was open is left to the cloud (it answers 4xx), as for every action today.

### 5.4 Card

- The button row (the card spans the row) is shown when the channel offers any of `reveal`, `shut`, `stop`, `open`,
  `close`, `openClose`; `isShutter` keeps meaning "offers `stop`".
- Gate 20, garage door 30: TextButtons "Open", "Close", "Open/close" for the kinds offered. Locks 10, 90: "Open".
  Value line: `formatBinary` as for opening sensors ("Closed" / "Open"; "—" with no sensor). Built-in icons: a gate,
  garage, lock icon per function from Material Icons.
- Valve 500: value line "Closed" / "Open" ("—" when `closed` is null); a second line, in this order of precedence,
  "Flood alarm", "Closed by hand", "Motor problem" for the flag that is true. The card uses the alarm style when
  `flooding` is true. Buttons "Open" and "Close"; Open is disabled while `!canOpen`, and the card then says "Open it at
  the valve". A user icon picks image 1 when `closed` is true.
- Roller garage door 950: the cover card with the buttons labelled "Open", "Close", "Stop"; the value line and the
  tap to the cover screen as for other covers.
- All buttons are disabled while offline, as today.

### 5.5 Pending

`PendingTracker._confirms` gains `Open`, `Close` and `OpenClose`: on a `ValveState`, `Open` is confirmed when `closed`
is false and `Close` when it is true; on any other state they, and `OpenClose`, are confirmed by the first refresh
after the action, as `Reveal`, `Shut` and `Stop` are. The 30 s timeout is unchanged. 950 uses the cover rules.

### 5.6 Errors

No new error type. A 400 (action not offered by the device) or the valve guard's conflict shows as the generic
action error on the card, as today. The disabled Open button (§5.4) keeps the guard's case rare.

### 5.7 Fake cloud and fixtures

- `addHandmade` adds, after the existing entries: gateway lock 10 and door lock 90 (`OPEN`, state with no `hi`);
  gate 20 with `hi` true and gate 20 without a sensor (`OPEN`, `CLOSE`, `OPEN_CLOSE`); garage door 30 with `hi` false
  (same actions); valve 500 with `closed` true and `flooding` true (`OPEN`, `CLOSE`); roller garage door 950 (`REVEAL`,
  `SHUT`, `REVEAL_PARTIALLY`, `SHUT_PARTIALLY`, `STOP`, `COPY`, `shut` 100). The committed `channels.json` and
  `states.json` get the same entries by hand, marked `"_handmade": true`, and the existing sanitiser test keeps them
  equal to `addHandmade`. The recorded valve stays as recorded.
- The sanitiser keeps the state keys `manuallyClosed`, `flooding` and `motorProblem`.
- `CloudState.apply`: `OPEN`, `CLOSE`, `OPEN_CLOSE` take no other key (400 otherwise). On a gate or garage door with
  `hi`, `OPEN` sets `hi` false, `CLOSE` true, `OPEN_CLOSE` flips it; without `hi`, and on locks, nothing changes. On
  the valve, `OPEN` answers 409 when `flooding` or `manuallyClosed` is true or missing (the cloud fails closed), else
  sets `closed` false; `CLOSE` sets `closed` true.

### 5.8 Docs

CLAUDE.md "Supla Cloud facts" gains the gate, lock and valve actions, state keys and the valve guard.

## 6. Architecture

Approach B (Clean Architecture), as in ADR-0005:

| Layer | Directory | Elements |
| --- | --- | --- |
| Domain | `lib/domain/entities/` | `action_kind.dart`, `channel_action.dart` (`Open`, `Close`, `OpenClose`), `channel_function.dart` (six functions, `kind`, `supports`, `needsConfirmation`), `state_kind.dart` (`valve`), `channel_state.dart` (`ValveState`) |
| Use cases | `lib/use_cases/` | none changed: `ExecuteChannelAction` sends the new actions as it sends the others |
| Entry / Adapter | `lib/entry/adapters/supla_cloud_rest_client.dart` | action names and bodies, valve state |
| Entry / Framework | `lib/entry/flutter/` | `ui/confirm_action.dart` (new), `ui/channel_card.dart`, `channels/channel_list_screen.dart`, `covers/cover_screen.dart`, `pending_tracker.dart`, `channel_texts.dart`, `icons/channel_icon.dart` |
| Fake cloud | `packages/supla_fake_cloud/` | `lib/src/sanitiser.dart`, `lib/src/state.dart`, `fixtures/channels.json`, `fixtures/states.json` |
| Docs | `CLAUDE.md` | Supla Cloud facts |

`architecture_test.dart` still applies; `needsConfirmation` is a plain domain function with no Flutter import.

## 7. Security-relevant surface

- Physical effect: the app can now open gates, garage doors, door and gateway locks and a water valve (research K14:
  high risk for gates, doors and locks, medium-high for the valve). Safeguards in the app: a confirmation dialog per
  action (except `STOP`), the channel's caption in the dialog to catch a wrong channel, controls only for actions the
  cloud lists, buttons disabled while offline, Open disabled on a flooded or hand-closed valve; and in the cloud its
  own valve guard. One confirmed tap sends one action.
- Displayed state: "Closed" is shown only from a paired sensor's report; without one the card shows "—".
- Inputs: the new `possibleActions` names and state keys, parsed under the existing rules (unknown names ignored,
  wrong types fail the reply).
- Tier: stays L1 for gates, locks and the valve (engineer, 2026-11-30, answer to research open question 4); the PSP
  is not changed by this feature.
- No new endpoint, scope, secret, storage or network exposure. PSP §3 data and the §2 security context are unchanged.

## 8. Testing approach

| Level | What | Where |
| --- | --- | --- |
| Unit | `fromId` and `kind` for the six functions; `supports`; `needsConfirmation` true for every kind on the six and false for `stop` and for other functions; `ValveState.canOpen`; `PendingTracker`: valve Open/Close match `closed`, gate actions and `OpenClose` clear on the next refresh | `test/unit/` |
| Integration | Adapter against the fake cloud: the six functions map to their kinds and actions, gate with and without `hi`, valve flags; `OPEN`/`CLOSE`/`OPEN_CLOSE` bodies; the fake answers 409 to `OPEN` on the flooded valve and 202 to `CLOSE`. `MockClient`: a non-bool `closed` or `flooding` gives `ServerError` | `test/integration/` |
| Widget | `confirmAction`: Cancel, back and outside tap send nothing, confirm sends once, no dialog for `STOP` or for a switch; card buttons per function and offered actions; "—" for a gate without sensor; valve lines, alarm style, Open disabled with its text; 950 labels; cover screen Set on 950 asks first | `test/widget/` |
| Golden | List with gate, lock, valve (normal and flooded) and 950 cards, light and dark; the confirm dialog | `test/goldens/` |
| Fake cloud | `apply` for the three actions on gate, garage door, lock and valve (guard, missing flags fail closed); hand-made entries match the fixture files | `packages/supla_fake_cloud/test/` |
| Live | Read-only: the account's valve 500 parses to `ValveState` and its `possibleActions` to `open`, `close`; no action is sent to it. No other live change | `test/live/` |
| UX | Patrol: open a gate (cancel once, then confirm, see the action at the fake), close a valve, see Open disabled on the flooded valve | `patrol_test/` |

## 9. Open questions

None.

## 10. Behaviour changes and consequences

- Functions 10, 20, 30, 90, 500, 950: were "unsupported in this version"; now cards with controls. No test relies on
  them being unsupported (the unsupported-label tests use function 290); consequence: the fake-cloud list shows eight
  more cards, and the recorded valve's card has Open and Close.
- Confirmation: no action in the app asked for confirmation; now every action on the six functions except `STOP`
  does. Relied on by no existing control (all other functions keep one-tap actions); consequence: Patrol and widget
  tests for the new functions confirm the dialog.
- Button row: shown when the channel offered `reveal`, `shut` or `stop`; now also `open`, `close` or `openClose`.
  Relied on by the shutter card layout and goldens; consequence: gate, lock and valve cards span the row, covers are
  unchanged.
- Replies that fail: the valve's keys were never checked; now a wrongly typed `closed`, `manuallyClosed`,
  `flooding` or `motorProblem` on a 500 makes the reply a `ServerError`, as for any key of a channel's own kind.
  Relied on by the first load and the poll backoff; consequence: such a reply shows the banner instead of a wrong
  valve state. The same holds for `hi` on 10, 20, 30, 90.
- Card alarm style: was used for alarm sensors and tanks; now also for a flooded valve. Relied on by goldens;
  consequence: one more golden case.
- CLAUDE.md "Supla Cloud facts": gains the open-close actions and valve facts (not an approved artifact).

## 11. Effect on existing specs

| Artifact | Section | Statement | Kind | What holds now |
| --- | --- | --- | --- | --- |
| docs/sdd/design/mobile-app-foundation.md | §5.3 Flows, Supported functions | "Controllable: `POWERSWITCH` (130), `LIGHTSWITCH` (140), `CONTROLLINGTHEROLLERSHUTTER` (110), `HVAC_THERMOSTAT` (420)" | stale | Also controllable are 10, 20, 30, 90, 500 and 950 (open-close-controls design §5.1) |
| docs/sdd/design/mobile-app-foundation.md | §5.3 Flows, Act | "`ExecuteChannelAction` sends `PATCH /api/3/channels/{id}` with `{"action": A}`, where A is `TURN_ON` / `TURN_OFF` for switches and `REVEAL` / `SHUT` / `STOP` for roller shutters" | stale | A is also `OPEN`, `CLOSE` or `OPEN_CLOSE` for gates, garage doors, locks and the valve, and the cover actions for 950, each sent only after confirmation except `STOP` (open-close-controls design §5.2, §5.3) |
| docs/sdd/design/mobile-app-foundation.md | §5.3 Flows, Pending | "for shutters it clears at the first refresh after the action, as the position keeps changing" | stale | Also gate, garage door and lock actions and `OPEN_CLOSE` clear at the first refresh after the action; a valve's Open/Close clears when `closed` matches (open-close-controls design §5.5) |
| docs/sdd/design/sensors-meters-icons.md | §5.1 State kinds | "`BinaryState` \| the 15 binary sensors in G1 \| `hi` (`hi`)" | stale | `BinaryState` also serves 10, 20, 30, 90 with the paired sensor's `hi`; a new `ValveState` serves 500; `ShutterState` also serves 950 (open-close-controls design §5.1) |
| docs/sdd/design/cover-controls.md | §2 Non-goals | "Roller garage door (950): it moves to the open-close feature with gates, garage doors and locks (engineer, 2026-11-30); it stays "unsupported in this version"." | stale | 950 is a cover in open-close-controls: cover card and screen, labelled Open/Close, every action but `STOP` confirmed (open-close-controls design §5.4) |
| docs/sdd/design/ux-refresh.md | §5.3 Home screen, Controls | "for roller shutters the card spans the full row and shows the "Reveal", "Shut", "Stop" buttons as today" | stale | A card also spans the row when it offers `open`, `close` or `openClose`, with Open, Close and Open/close buttons (open-close-controls design §5.4) |
| docs/adr/0007-channel-state-sealed-per-kind.md | Decision | "A new state shape is a new subtype; code that handles states uses exhaustive `switch` over the sealed type." | assumption | Still holds: gates, garage doors and locks report the binary sensor's own shape, so they use `BinaryState`; the valve's new shape is the new `ValveState` (open-close-controls design §4) (ADR, not annotated) |

## 12. Assumptions

- The hand-made `possibleActions` for 10, 20, 30, 90 and 950 match the real cloud's (research K3, K4 from
  `ChannelFunction.php`; no such channel on the account to check).
- The valve guard answers 409 (research K6: "conflict", status not observed). The design does not depend on the code:
  any 4xx is the generic action error.
- The cloud's guard treats a missing `flooding` or `manuallyClosed` as true (research supla-source-control §7). The
  recorded valve reports only `closed`; if this holds, `OPEN` on it is refused by the cloud although the app enables
  the button (the app disables Open only on a flag that is true). The live suite sends it nothing, so this is not
  checked.
- An opening sensor's `hi` true means closed for the controlling channel as for the sensor itself (research K3; the
  server applies `invertedLogic` before the cloud, sensors-meters-icons design §5.1).
