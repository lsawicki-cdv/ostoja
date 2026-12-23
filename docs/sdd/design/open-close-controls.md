# Design — open-close-controls

Status: approved
Approved-by: Łukasz Sawicki · 2026-12-03
Revision: 2 (revision 1 approved by Łukasz Sawicki 2026-12-03; revision 2 routes the light and thermostat screens'
sends through `confirmAction` as ADR-0013 says, from the plan review)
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
  screen, with the buttons labelled Open, Close, Stop on both.
- G3 Every action on these six functions asks for confirmation before anything is sent, except `STOP`, which sends at
  once (engineer, 2026-12-03); one confirmed tap sends exactly one action.
- G4 Show what is known and nothing more: a gate, garage door or lock shows its paired sensor's state ("Closed",
  "Open") or "—" when it has no sensor; never "Closed" without a sensor. A valve shows open/closed and its alarm
  flags.
- G5 The app offers to open a valve only when its state says it is neither flooded nor closed by hand.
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
- Valve 500 state: `closed`, `manuallyClosed`, `flooding`, `motorProblem`, each a bool, all optional (research K6);
  the live valve reports all four (research `analysis/findings/ostoja-fixtures-live.md`). The cloud refuses `OPEN`
  through the API while the valve is flooded or manually closed, and treats a missing flag as set (fails closed).
- Clean Architecture approach B (ADR-0005); sealed state per kind (ADR-0007); controls extend `ChannelCard`
  (ADR-0010); goldens from in-memory fakes only (ADR-0011); the fake rejects what the cloud would reject (ADR-0003);
  controls from `possibleActions` (ADR-0012).
- The account has one valve 500 (a real valve on real water) and no gate, garage door, lock or roller garage door
  (research K12): those are covered by hand-made fake-cloud entries only.
- Live tests send only `STOP` to the safe roller shutter (CLAUDE.md "Safety rules"); the valve receives no action,
  ever.
- Tier stays L1 for gates, locks and the valve (engineer, 2026-11-30, research open question 4); §7 records it.
- Supla code is GPL-2.0; nothing is copied.

> Superseded by channel-writes design §11 · 2026-12-03: the token also needs `channels_rw` since channel-writes
> (ADR-0014).
>
> Superseded by scenes-groups-schedules plan T20 · 2026-12-08: the token needs the eight scopes of ADR-0016:
> `channels_r`, `channels_rw`, `channels_ea`, `locations_r`, `scenes_r`, `scenes_ea`, `channelgroups_r`,
> `channelgroups_ea`.
>
> Superseded by cloud-schedules design §11 · 2026-12-08: the token needs the ten scopes of ADR-0018.
>
> Superseded by management-token design §11 · 2026-12-23: the token needs the fourteen scopes of ADR-0024.

## 4. Options considered

**Confirmation (engineer, 2026-12-03).** (a) Confirm gates, garage doors and locks only; (b) confirm only actions
that open; (c) confirm every action on all six functions, valve included (chosen); (d) none, as the official app.
Then `STOP` on 950 was taken out of (c): a dialog in front of `STOP` would delay halting a moving door, the opposite
of what the confirmation is for. The rule binds every present and future place that sends an action, so it is
recorded as ADR-0013.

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
asking for something the cloud refuses, and needs no new error mapping. Review then aligned (a) with the cloud: a
flag the cloud did not report counts as set, so Open is enabled only when both flags are reported false.

**State model (engineer, 2026-12-03).**

| Option | For | Against |
| --- | --- | --- |
| **A. Gates, garage doors and locks use `BinaryState`; new `ValveState`; 950 uses `ShutterState` (chosen)** | Gate state is the paired sensor's `hi`, exactly what `BinaryState` holds and how it is labelled; no new subtype for it | `partial_hi` is dropped: a gate stopped part way reads "Open" |
| B. New `GateState` (`hi`, `partialHi`) | "Partly open" and an explicit "No sensor" | One more subtype, parser branch, fake shape and golden for one extra word |
| C. A gate/valve screen holding the buttons | Room for more detail | One more tap before every action, which the dialog already adds; most UI work |

ADR-0007 stands with option A: a gate's state has exactly the binary sensor's shape (the cloud hands back the
sensor's own key), so it is the same kind; the valve's shape is new, so it gets a new subtype (§11).

**Card width.** Cards with a button row span the full row, as shutters do; a half-width card cannot fit "Open",
"Close" and "Open/close" on one line. The rule moves from "offers `stop`" to "has a button row" (§5.4).

## 5. Chosen design

![Open a gate or valve after confirmation](../diagrams/open-close-controls/confirmed-open.svg)

Diagram source: [confirmed-open.puml](../diagrams/open-close-controls/confirmed-open.puml).
ADRs:
[0013. Confirm gate, door, lock and valve actions before sending](../../adr/0013-confirm-gate-lock-and-valve-actions.md)
(accepted).

### 5.1 Domain

```text
ActionKind      + open | close | openClose
ChannelAction   + Open | Close | OpenClose          // no parameters; kind = open | close | openClose
ChannelFunction + gatewayLock(10), gate(20), garageDoor(30), doorLock(90), valve(500), rollerGarageDoor(950)
                  kind: 10, 20, 30, 90 -> binary; 500 -> valve; 950 -> shutter
                + needsConfirmation(ActionKind)     // true for every kind on the six functions except stop
StateKind       + valve
ValveState      closed: bool?, manuallyClosed: bool?, flooding: bool?, motorProblem: bool?, batteryLevel: int?
                + canOpen = manuallyClosed == false && flooding == false
```

- `supports`: 10 and 90 `open`; 20 and 30 `open`, `close`, `openClose`; 500 `open`, `close`; 950 `reveal`, `shut`,
  `stop`, `shutPartially` (as the other covers). `hasTilt` stays false for 950.
- `needsConfirmation` is a pure domain rule (ADR-0013), unit-tested once and asked by every place that sends an
  action. It is false for every other function, so switches, lights, other covers and thermostats behave as today.
- `canOpen` fails closed, as the cloud's guard does: a flag the cloud did not report counts as set.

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
- Order: `needsConfirmation` is checked first, so `STOP` and every other unconfirmed action is never held back by
  the repeat guard below.
- Repeat guard: `confirmAction` keeps the ids of channels whose dialog is open; a call for such an id returns false
  at once without a second dialog, and the id is removed when the dialog closes. So two taps within one frame, before
  the dialog's barrier is up, still give one dialog and at most one action.
- The sending call sites await it before calling `list.act`: `ChannelListScreen`'s `onAction` (every card's buttons
  and switches), `CoverScreen`'s `send`, and every `list.act` call in `LightScreen` and `ThermostatScreen`, so every
  place that sends an action goes through it, as ADR-0013 says (revision 2). Each awaits it for every function; for
  functions without confirmation it completes at once, so behaviour is unchanged apart from one asynchronous step.
- After confirming, the action is sent with the channel as it is then; an offline or flooded state that arrived while
  the dialog was open is left to the cloud (it answers 4xx), as for every action today.

> Superseded by scenes-groups-schedules design §11 · 2026-12-06: `confirmAction` wraps `confirmSubject`, whose repeat
> guard keeps `(kind, id)` keys, so channels, groups and scenes are kept apart (scenes-groups-schedules design §5.6).
>
> Superseded by scenes-groups-schedules design §11 · 2026-12-06: channel actions go through `confirmAction`; group
> actions and scene runs go through `confirmSubject`, the same helper underneath (ADR-0017).

### 5.4 Card, list and cover screen

- Button row: `hasButtonRow(channel)` in `ui/channel_card.dart` is true when the channel offers any of `reveal`,
  `shut`, `stop`, `open`, `close`, `openClose`. It replaces `isShutter` in the card's button-row test and in
  `ChannelListScreen._rows` and its spacer check, so every card with a button row spans the full row. `isShutter` is
  removed.
- Labels: `actionLabel(ChannelFunction, ActionKind)` in `channel_texts.dart` gives "Reveal", "Shut", "Stop" for the
  covers, "Open", "Close", "Stop" for 950, "Open", "Close", "Open/close" for `open`, `close`, `openClose`, and "Set
  position" for `shutPartially`. The card and `CoverScreen` take the Reveal/Shut/Stop and Open/Close/Open/close
  button labels from it, and `confirmAction` its verb; "Set position" is only the dialog verb, and the cover screen's
  Set button keeps its label "Set" for every cover.
- Gate 20, garage door 30: buttons for the kinds offered; locks 10, 90: "Open". Value line: `formatBinary` as for
  opening sensors ("Closed" / "Open"; "—" with no sensor). No attention style.
- Valve 500: primary value "Closed" / "Open" ("—" when `closed` is null). Secondary line (`cardSecondary`, so also in
  the semantics label) is the first true flag of "Flood alarm", "Closed by hand", "Motor problem", or none. The card
  uses the alarm style (`errorContainer`) when `flooding` is true. Buttons "Open" and "Close"; while `!canOpen` Open
  is disabled and the button row ends with the text "Open it at the valve", which is part of the row, not of the
  value texts. A user icon picks image 1 when `closed` is true.
- Roller garage door 950: the cover card and cover screen with the 950 labels; the value line stays "Shut N %" as
  for every cover (intended: it reports the position, the buttons name the action), and the tap opens the cover
  screen as for other covers.
- Built-in icons (`builtInIcon` in `channel_texts.dart`, per function before the per-kind fallback): `lock` for 10
  and 90, `fence` for 20, `garage` for 30 and 950, `plumbing` for 500.
- All buttons are disabled while offline, as today.

### 5.5 Pending

`PendingTracker._confirms` gains `Open`, `Close` and `OpenClose`: on a `ValveState`, `Open` is confirmed when `closed`
is false and `Close` when it is true; on any other state they, and `OpenClose`, are confirmed by the first refresh
after the action, as `Reveal`, `Shut` and `Stop` are. The 30 s timeout is unchanged. 950 uses the cover rules.

### 5.6 Errors

No new error type. A 400 (action not offered by the device) or the valve guard's conflict shows as the generic
action error on the card, as today. The disabled Open button (§5.4) keeps the guard's case rare.

### 5.7 Fake cloud and fixtures

- `addHandmade` adds, after the existing entries, seven channels: gateway lock 10 and door lock 90 (`OPEN`, state
  with no `hi`); gate 20 with `hi` true and gate 20 without a sensor (`OPEN`, `CLOSE`, `OPEN_CLOSE`); garage door 30
  with `hi` false (same actions); valve 500 with `closed` true, `flooding` true, `manuallyClosed` false,
  `motorProblem` false (`OPEN`, `CLOSE`); roller garage door 950 (`REVEAL`, `SHUT`, `REVEAL_PARTIALLY`,
  `SHUT_PARTIALLY`, `STOP`, `COPY`, `shut` 100). The committed `channels.json` and `states.json` get the same entries
  by hand, marked `"_handmade": true`, and the existing sanitiser test keeps them equal to `addHandmade`.
- The sanitiser's state allow-list (`_stateKeys`) gains `manuallyClosed`, `flooding` and `motorProblem`, so the next
  recording keeps the live valve's flags. Until then the recorded valve's entry in `states.json` gets
  `manuallyClosed`, `flooding` and `motorProblem` false by hand (the values a valve in normal use reports); the next
  `just record-fixtures` replaces them with recorded values.
- `CloudState.apply`: `OPEN`, `CLOSE`, `OPEN_CLOSE` take no other key (400 otherwise). On a gate or garage door with
  `hi`, `OPEN` sets `hi` false, `CLOSE` true, `OPEN_CLOSE` flips it; without `hi`, and on locks, nothing changes. On
  a valve, `OPEN` answers 409 when `flooding` or `manuallyClosed` is true or missing (as the cloud), else sets
  `closed` false; `CLOSE` sets `closed` true.

### 5.8 Live check

Read-only: the account's valve 500, found by function, parses to a `ValveState` with all four keys present as bools,
and its `possibleActions` to `open`, `close`. Nothing is sent to it; no id or caption is printed.

### 5.9 Docs

CLAUDE.md "Supla Cloud facts" gains the gate, lock and valve actions, state keys and the valve guard.

## 6. Architecture

Approach B (Clean Architecture), as in ADR-0005:

| Layer | Directory | Elements |
| --- | --- | --- |
| Domain | `lib/domain/entities/` | `action_kind.dart`, `channel_action.dart` (`Open`, `Close`, `OpenClose`), `channel_function.dart` (six functions, `kind`, `supports`, `needsConfirmation`), `state_kind.dart` (`valve`), `channel_state.dart` (`ValveState`) |
| Use cases | `lib/use_cases/` | none changed: `ExecuteChannelAction` sends the new actions as it sends the others |
| Entry / Adapter | `lib/entry/adapters/supla_cloud_rest_client.dart` | action names and bodies, valve state |
| Entry / Framework | `lib/entry/flutter/` | `ui/confirm_action.dart` (new), `ui/channel_card.dart` (`hasButtonRow`, valve and gate rows), `channels/channel_list_screen.dart` (`onAction` awaits `confirmAction`; `_rows` uses `hasButtonRow`), `covers/cover_screen.dart` (labels, `send` awaits `confirmAction`), `lights/light_screen.dart` and `thermostat/thermostat_screen.dart` (each `list.act` awaits `confirmAction`), `pending_tracker.dart`, `channel_texts.dart` (`actionLabel`, valve texts, icons), `icons/channel_icon.dart` (valve image index) |
| Fake cloud | `packages/supla_fake_cloud/` | `lib/src/sanitiser.dart`, `lib/src/state.dart`, `fixtures/channels.json`, `fixtures/states.json` |
| Docs | `CLAUDE.md`, `docs/adr/0013-confirm-gate-lock-and-valve-actions.md` | Supla Cloud facts; confirmation rule |

`architecture_test.dart` still applies; `needsConfirmation` is a plain domain function with no Flutter import.

## 7. Security-relevant surface

- Physical effect: the app can now open gates, garage doors, door and gateway locks and a water valve (research K14:
  high risk for gates, doors and locks, medium-high for the valve). Safeguards in the app: a confirmation dialog per
  action (except `STOP`) with the channel's caption to catch a wrong channel, a repeat guard so one confirmed tap is
  one action, controls only for actions the cloud lists, buttons disabled while offline, Open on a valve enabled only
  when it reports neither flood nor hand closing; and in the cloud its own valve guard.
- Displayed state: "Closed" is shown only from a paired sensor's report; without one the card shows "—".
- Inputs: the new `possibleActions` names and state keys, parsed under the existing rules (unknown names ignored,
  wrong types fail the reply).
- Fixtures: three more state keys pass the sanitiser's allow-list; they are bools about the valve, no identifier.
- Tier: stays L1 for gates, locks and the valve (engineer, 2026-11-30, answer to research open question 4); the PSP
  is not changed by this feature.
- No new endpoint, scope, secret, storage or network exposure. PSP §3 data and the §2 security context are unchanged.

## 8. Testing approach

| Level | What | Where |
| --- | --- | --- |
| Unit | `fromId` and `kind` for the six functions; `supports`; `needsConfirmation` true for every kind on the six and false for `stop` and for other functions; `ValveState.canOpen` (false when a flag is true or null); `PendingTracker`: valve Open/Close match `closed`, gate actions and `OpenClose` clear on the next refresh; `actionLabel` | `test/unit/` |
| Integration | Adapter against the fake cloud: the six functions map to their kinds and actions, gate with and without `hi`, valve flags; `OPEN`/`CLOSE`/`OPEN_CLOSE` bodies; the fake answers 409 to `OPEN` on the flooded valve, 202 to `OPEN` on the recorded valve and to `CLOSE`. `MockClient`: a non-bool `closed` or `flooding` gives `ServerError` | `test/integration/` |
| Widget | `confirmAction`: Cancel, back and outside tap send nothing, confirm sends once, two taps in one frame give one dialog and one action, no dialog for `STOP` or for a switch; card buttons and labels per function and offered actions; gate, lock and valve cards span the row; "—" for a gate without sensor; valve lines, alarm style, Open disabled with its text when a flag is true or missing; cover screen on 950: Open/Close/Stop labels and Set asks first; light and thermostat screens still send with no dialog | `test/widget/` |
| Golden | List with gate, lock, valve (normal and flooded) and 950 cards, light and dark; the confirm dialog | `test/goldens/` |
| Fake cloud | `apply` for the three actions on gate, garage door, lock and valve (guard, missing flags fail closed, extra key 400); hand-made entries match the fixture files; the sanitiser keeps the three valve flags | `packages/supla_fake_cloud/test/` |
| Live | §5.8, read-only; no other live change | `test/live/` |
| UX | Patrol: open a gate (cancel once, then confirm, see one action at the fake), close a valve, see Open disabled on the flooded valve | `patrol_test/` |

## 9. Open questions

None.

## 10. Behaviour changes and consequences

- Functions 10, 20, 30, 90, 500, 950: were "unsupported in this version"; now cards with controls, their own leading
  icons instead of the unsupported one, and (500) a new `ValveState`. Relied on by: the unsupported-label tests (they
  use function 290, unaffected), the `ChannelFunction` id tests, and every exhaustive switch over `ChannelState`
  (adapter, card, texts, icon index, pending); consequence: those switches gain a valve case and the id tests gain
  six ids. The fake-cloud list shows seven more cards, and the recorded valve's card has Open and Close.
- Confirmation: no action in the app asked for confirmation; now every action on the six functions except `STOP`
  does (ADR-0013). Relied on by no existing control; consequence: Patrol and widget tests for the new functions
  confirm the dialog. `onAction`, the cover screen's send and the light and thermostat screens' sends become
  asynchronous for every function (revision 2 adds the last two); widget tests that expect the action right after a
  tap may need a `pump`.
- Full-row cards: a card spanned the row when its channel offered `stop` (`isShutter`); now when it offers any button
  action (`hasButtonRow`). Relied on by the list layout and goldens; consequence: gate, lock and valve cards span the
  row, and a cover that offers `reveal` or `shut` without `stop` now spans too (none on the account or in the fake).
- Cover button labels: always "Reveal", "Shut", "Stop"; now "Open", "Close", "Stop" on 950. Relied on by the cover
  widget tests and Patrol, which use other covers; consequence: none for them.
- Replies that fail: the valve's keys were never checked; now a wrongly typed `closed`, `manuallyClosed`,
  `flooding` or `motorProblem` on a 500 makes the reply a `ServerError`, as for any key of a channel's own kind. The
  same holds for `hi` on 10, 20, 30, 90. Relied on by the first load and the poll backoff; consequence: such a reply
  shows the banner instead of a wrong state.
- Alarm style: was used exactly for alarm sensors whose `hi` is true and tanks with an alarm or sensor error; now also
  for a flooded valve. Relied on by goldens and the ux-refresh attention rule (§11); consequence: one more golden
  case.
- Fake cloud actions: `OPEN` and `CLOSE` listed in a channel's `possibleActions` were accepted with any extra keys,
  answered 202 and changed nothing; now extra keys give 400, gates and garage doors with `hi` and valves change state,
  and `OPEN` on a valve gives 409 when a flag is true or missing. Relied on by fake-cloud and integration tests and
  Patrol; consequence: the recorded valve gets its flags by hand (§5.7) so `OPEN` on it still answers 202, and tests
  of the guard use the hand-made flooded valve.
- Sanitiser allow-list: gains `manuallyClosed`, `flooding` and `motorProblem`. Relied on by the fixtures, the
  sanitiser tests and the mobile-app-foundation safeguards that keep identifiers out of fixtures; consequence: the
  next recording commits the live valve's three flags, which are bools and carry no identifier.
- Hand-edited recorded entry: the recorded valve's state gets three keys by hand until the next recording. Relied on
  by the sanitiser test, which compares only hand-made entries; consequence: none, recording overwrites it.
- CLAUDE.md "Supla Cloud facts": gains the open-close actions and valve facts (not an approved artifact).

## 11. Effect on existing specs

| Artifact | Section | Statement | Kind | What holds now |
| --- | --- | --- | --- | --- |
| docs/sdd/design/mobile-app-foundation.md | §2 Goals and non-goals | "channel functions beyond those in G2 and G3 (other sensors, dimmers, gates, …)" (in the non-goals list) | stale | Gates, garage doors, locks, the open-close valve and the roller garage door are supported (open-close-controls design §2) |
| docs/sdd/design/mobile-app-foundation.md | §5.2 Ports and domain types | "ChannelAction TurnOn \| TurnOff \| Reveal \| Shut \| Stop \| SetTemperature(celsius)" (code block, alignment spaces collapsed) | stale | `ChannelAction` also has `Open`, `Close` and `OpenClose` (open-close-controls design §5.1) |
| docs/sdd/design/mobile-app-foundation.md | §5.3 Flows, Supported functions | "Controllable: `POWERSWITCH` (130), `LIGHTSWITCH` (140), `CONTROLLINGTHEROLLERSHUTTER` (110), `HVAC_THERMOSTAT` (420)" | stale | Also controllable are 10, 20, 30, 90, 500 and 950 (open-close-controls design §5.1) |
| docs/sdd/design/mobile-app-foundation.md | §5.3 Flows, Act | "where A is `TURN_ON` / `TURN_OFF` for switches and `REVEAL` / `SHUT` / `STOP` for roller shutters" | stale | A is also `OPEN`, `CLOSE` or `OPEN_CLOSE` for gates, garage doors, locks and the valve, and the cover actions for 950, each sent only after confirmation except `STOP` (open-close-controls design §5.2, §5.3, ADR-0013) |
| docs/sdd/design/mobile-app-foundation.md | §5.3 Flows, Pending | "for shutters it clears at the first refresh after the action, as the position keeps changing" | stale | Gate, garage door and lock actions and `OPEN_CLOSE` also clear at the first refresh after the action; a valve's Open/Close clears when `closed` matches (open-close-controls design §5.5) |
| docs/sdd/design/mobile-app-foundation.md | §5.4 Fake Supla Cloud | "Fixtures are recorded from the engineer's account by `just record-fixtures` (reads `OSTOJA_LIVE_TOKEN`), which replaces captions, e-mails, GUIDs, auth keys and any token with placeholders; the engineer reviews the diff before committing." | stale | The open-close-controls hand-made entries, and three valve flags on the recorded valve, are added to the fixture files by hand and regenerated by the next recording (open-close-controls design §5.7) |
| docs/sdd/design/sensors-meters-icons.md | §5.1 State kinds | "`BinaryState` \| the 15 binary sensors in G1 \| `hi` (`hi`)" | stale | `BinaryState` also serves 10, 20, 30, 90 with the paired sensor's `hi`; a new `ValveState` serves 500 (`closed`, `manuallyClosed`, `flooding`, `motorProblem`); `ShutterState` also serves 950 (open-close-controls design §5.1) |
| docs/sdd/design/sensors-meters-icons.md | §5.2 Display | "a built-in Material icon per kind, defined once in `channel_texts.dart`: … binary `sensors` …" | stale | 10 and 90 use `lock`, 20 `fence`, 30 and 950 `garage`, 500 `plumbing`, chosen per function before the per-kind icon (open-close-controls design §5.4) |
| docs/sdd/design/sensors-meters-icons.md | §5.3 User icons | "0 for every other kind, thermostats included" | stale | A `ValveState` also uses image 1 when `closed` is true (open-close-controls design §5.4) |
| docs/sdd/design/sensors-meters-icons.md | §5.4 Pending, polling and actions | "`PendingTracker` matches on the state kind (`SwitchState.on`, `ThermostatState.targetTemperature`); its rules and timings are M1's." | stale | It also matches `ValveState.closed` for a valve's Open/Close; timings stay M1's (open-close-controls design §5.5) |
| docs/sdd/design/sensors-meters-icons.md | §5.5 Fixtures, fake cloud and live checks | "Fixtures are re-recorded with `just record-fixtures` and the diff reviewed before commit, as in M1." | stale | As the mobile-app-foundation §5.4 row: the open-close-controls entries are added by hand, then regenerated by recording (open-close-controls design §5.7) |
| docs/sdd/design/cover-controls.md | §2 Non-goals | "Roller garage door (950): it moves to the open-close feature with gates, garage doors and locks (engineer, 2026-11-30); it stays "unsupported in this version"." | stale | 950 is a cover in open-close-controls: cover card and screen labelled Open, Close, Stop, every action but `STOP` confirmed (open-close-controls design §5.4) |
| docs/sdd/design/cover-controls.md | §5.1 Domain | "ActionKind turnOn \| turnOff \| reveal \| shut \| stop \| shutPartially \| setTemperature" (code block, alignment spaces collapsed) | stale | `ActionKind` also has `open`, `close`, `openClose` (open-close-controls design §5.1) |
| docs/sdd/design/cover-controls.md | §2 Non-goals | "Per-function built-in icons; every cover keeps the shutter icon." | stale | The roller garage door 950, a cover, uses the `garage` icon, chosen per function (open-close-controls design §5.4) |
| docs/sdd/design/cover-controls.md | §5.1 Domain | "ChannelAction TurnOn \| TurnOff \| Reveal \| Shut \| Stop \| SetTemperature(celsius) \| ShutPartially(percent: int?, tilt: int?) // at least one; each 0–100" (code block, line break, comment and alignment spaces collapsed) | stale | `ChannelAction` also has `Open`, `Close`, `OpenClose` (open-close-controls design §5.1) |
| docs/sdd/design/cover-controls.md | §5.1 Domain | "`ChannelFunction.supports` lists what the app can draw per function: switches 130 and 140 `turnOn`/`turnOff`; the seven covers `reveal`, `shut`, `stop`, `shutPartially`; thermostat 420 `setTemperature`; nothing for every other function." | stale | `supports` also lists 10 and 90 `open`; 20 and 30 `open`, `close`, `openClose`; 500 `open`, `close`; 950 the cover kinds (open-close-controls design §5.1) |
| docs/sdd/design/cover-controls.md | §5.2 Adapter and use cases | "maps `possibleActions[].name` to `ActionKind`: `TURN_ON`, `TURN_OFF`, `REVEAL`, `SHUT`, `STOP`, `SHUT_PARTIALLY`, `HVAC_SET_TEMPERATURE`; every other name is ignored." | stale | `OPEN`, `CLOSE` and `OPEN_CLOSE` also map (open-close-controls design §5.2) |
| docs/sdd/design/cover-controls.md | §5.3 Card and list | "the row-wide layout (`isShutter`: the channel offers `stop`)" | stale | A card spans the row when it has a button row (`hasButtonRow`: it offers any of `reveal`, `shut`, `stop`, `open`, `close`, `openClose`); `isShutter` is removed (open-close-controls design §5.4) |
| docs/sdd/design/cover-controls.md | §5.3 Card and list | "A cover card spans the row, as the shutter card does, and shows Reveal, Shut and Stop for the actions offered." | stale | The 950 cover card shows Open, Close and Stop (`actionLabel`), and its actions but Stop ask for confirmation (open-close-controls design §5.3, §5.4) |
| docs/sdd/design/cover-controls.md | §7 Security-relevant surface | "covers receive no new safeguard beyond the cloud's checks, as the roller shutter today" | stale | Still for the covers of cover-controls; the roller garage door 950 asks for confirmation before every action but Stop (open-close-controls design §5.3, ADR-0013) |
| docs/sdd/design/cover-controls.md | §5.4 Cover screen | "Reveal, Shut, Stop as on the card, and a Set button that sends one `ShutPartially` with only the values the user changed." | stale | On 950 the buttons read Open, Close, Stop, and every action but Stop, Set included, asks for confirmation first (open-close-controls design §5.3, §5.4) |
| docs/sdd/design/cover-controls.md | §10 Behaviour changes and consequences | "including a roller shutter without `STOP`, which also loses the row-wide layout" | stale | A roller shutter without `STOP` keeps the row-wide layout when it offers `reveal` or `shut` (open-close-controls design §5.4) |
| docs/sdd/design/ux-refresh.md | §5.3 Home screen | "\| Every other kind \| today's single value text \| none \|" | stale | A valve's secondary line is its first true flag ("Flood alarm", "Closed by hand", "Motor problem"), or none (open-close-controls design §5.4) |
| docs/sdd/design/ux-refresh.md | §5.3 Home screen, Controls | "for roller shutters the card spans the full row and shows the "Reveal", "Shut", "Stop" buttons as today" | stale | Every card with a button row spans the full row; gates, garage doors, locks and valves show Open, Close, Open/close for the actions offered, 950 Open, Close, Stop (open-close-controls design §5.4) |
| docs/sdd/design/ux-refresh.md | §5.3 Home screen, Attention styles | "`errorContainer` is used exactly for: a flood, no-liquid or container-level sensor whose `hi` is true ("Alarm"), and a tank whose `alarm` or `invalidSensor` is set." | contradiction | `errorContainer` is also used for a valve whose `flooding` is true (open-close-controls design §5.4) |
| docs/adr/0003-test-strategy-fake-cloud-live-suite-patrol.md | Decision | "Fixtures are refreshed by a recording command that strips identifiers and secrets; changes are reviewed before commit." | stale | Recording stays the way fixtures are refreshed; open-close-controls adds its hand-made entries and three valve flags by hand once, and recording regenerates them (open-close-controls design §5.7) (ADR, not annotated) |
| docs/adr/0007-channel-state-sealed-per-kind.md | Decision | "`ChannelState` (in `apps/mobile/lib/domain/entities/`) is a sealed class with one subtype per state kind: `SwitchState`, `ShutterState`, `ThermostatState`, `ClimateState`, `ScalarState`, `BinaryState`, `TankState`, `ElectricityMeterState`, `ImpulseCounterState` and `UnsupportedState`." | stale | Also `ValveState` (open-close-controls design §5.1), besides `LightState` from lighting-controls (ADR, not annotated) |
| docs/adr/0007-channel-state-sealed-per-kind.md | Decision | "A new state shape is a new subtype; code that handles states uses exhaustive `switch` over the sealed type." | assumption | Still holds: gates, garage doors and locks report the binary sensor's own shape, so they use `BinaryState`; the valve's new shape is the new `ValveState` (open-close-controls design §4) (ADR, not annotated) |

## 12. Assumptions

- The hand-made `possibleActions` for 10, 20, 30, 90 and 950 match the real cloud's (research K3, K4 from
  `ChannelFunction.php`; no such channel on the account to check).
- The valve guard answers 409 (research K6: "conflict", status not observed). The design does not depend on the code:
  any 4xx is the generic action error.
- The cloud's guard treats a missing `flooding` or `manuallyClosed` as set (research supla-source-control §7); the app
  and the fake follow it. The live check (§5.8) confirms the live valve reports both.
- An opening sensor's `hi` true means closed for the controlling channel as for the sensor itself (research K3; the
  server applies `invertedLogic` before the cloud, sensors-meters-icons design §5.1).
