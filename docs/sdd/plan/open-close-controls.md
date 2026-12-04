# Plan — open-close-controls

Status: approved
Approved-by: Łukasz Sawicki · 2026-12-03
Reads: docs/sdd/design/open-close-controls.md, docs/sdd/threats/open-close-controls.md,
docs/adr/0013-confirm-gate-lock-and-valve-actions.md, docs/adr/0012-controls-offered-from-possible-actions.md,
docs/adr/0007-channel-state-sealed-per-kind.md, docs/sdd/pipeline-review.md

Build the approved open-close controls: gateway lock 10, gate 20, garage door 30, door lock 90 on the binary kind with
`OPEN`/`CLOSE`/`OPEN_CLOSE`, valve 500 with a new `ValveState` and an Open that fails closed, roller garage door 950 as
a cover labelled Open/Close/Stop, a confirmation before every action on these six except `STOP` with a repeat guard
(ADR-0013), pending rules, and fake-cloud, fixture, golden, Patrol and read-only live coverage. The threat model
changes nothing in the design (O1, O3, O6, O7 accepted). Local checks come from `docs/sdd/pipeline-review.md` §2:
every task runs `just check` (format, `flutter analyze`, `just lint-ci`, unit, widget, integration, golden and
fake-cloud tests, `architecture_test.dart`) before its commit; T6 also runs `just ux` and `just live`; gitleaks runs
on every commit. Order: the actions and their wire format first, then the six functions and the valve state
read-only, then the confirmation with 950 as its first user, then the gate, lock and valve controls, then the fake
cloud and fixtures, and last goldens, Patrol, live and docs. No task makes a control of the six functions reachable
before the confirmation exists (T3): until T3, `supports` lists nothing for them.

Conventions for every task: widget tests and goldens use in-memory fakes with made-up captions and values, never HTTP
or fixtures; tests find channels by function, never by recorded id; adapter edge cases use `package:http/testing.dart`
`MockClient`; tests that open sockets use `test()`, not `testWidgets()`; in-memory channels get their actions from
`test/support/channel_actions.dart` (`actionsFor`); a task that changes how a widget with a golden looks runs
`just goldens` and commits the images in `apps/mobile/test/goldens/goldens/ci/` with the code (ADR-0011); colours and
text styles come only from the theme (ADR-0010). Commits follow CLAUDE.md (subject starts with `NO_TICKET`, at most 72
characters, `git commit` in its own shell call).

- [x] **T1: `Open`, `Close`, `OpenClose` and their wire format**
  - Traces: design §5.1 Domain (`ActionKind`, `ChannelAction`); §5.2 Adapter (action names, bodies); §5.5 Pending
    (non-valve rule); threats O3
  - Files: `apps/mobile/lib/domain/entities/action_kind.dart`,
    `apps/mobile/lib/domain/entities/channel_action.dart`,
    `apps/mobile/lib/entry/adapters/supla_cloud_rest_client.dart`,
    `apps/mobile/lib/entry/flutter/pending_tracker.dart`,
    `apps/mobile/test/unit/domain/channel_action_test.dart`,
    `apps/mobile/test/unit/entry/pending_tracker_test.dart`,
    `apps/mobile/test/integration/supla_cloud_rest_client_test.dart`
  - Test first: `channel_action_test.dart`: `Open().kind` is `open`, `Close().kind` `close`, `OpenClose().kind`
    `openClose`. Rest-client test with `MockClient`: `possibleActions` `OPEN`, `CLOSE`, `OPEN_CLOSE` parse to the three
    kinds; `execute` sends exactly `{"action":"OPEN"}`, `{"action":"CLOSE"}`, `{"action":"OPEN_CLOSE"}`.
    `pending_tracker_test.dart`: `Open`, `Close` and `OpenClose` on a channel with a `BinaryState` (hi null, true or
    false) are confirmed by the first refresh after the action, as `Stop` is.
  - Steps:
    1. `ActionKind` gains `open`, `close`, `openClose`; `Open`, `Close`, `OpenClose` (const, no fields) with `kind`.
    2. Adapter name map gains `OPEN`, `CLOSE`, `OPEN_CLOSE`; `execute` maps the three actions to their names, no other
       key.
    3. `PendingTracker._confirms`: `Open() || Close() || OpenClose()` → true (the valve rule comes in T2).
  - Done when: `just check` passes; no function `supports` the new kinds yet, so no UI offers them.

- [x] **T2: Six functions, `ValveState` and their display, read-only**
  - Traces: design §5.1 Domain (functions, `kind`, `StateKind.valve`, `ValveState`, `canOpen`, `needsConfirmation`);
    §5.2 Adapter (binary branch for 10/20/30/90, shutter branch for 950, valve keys); §5.4 Card (valve value and
    secondary line, alarm style, gate/lock value line, built-in icons, user icon index); §5.5 Pending (valve rule);
    §10 functions, replies that fail, alarm style; ADR-0007, ADR-0013; threats O3, O4
  - Files: `apps/mobile/lib/domain/entities/channel_function.dart`,
    `apps/mobile/lib/domain/entities/state_kind.dart`,
    `apps/mobile/lib/domain/entities/channel_state.dart`,
    `apps/mobile/lib/entry/adapters/supla_cloud_rest_client.dart`,
    `apps/mobile/lib/entry/flutter/channel_texts.dart`,
    `apps/mobile/lib/entry/flutter/ui/channel_card.dart` (attention),
    `apps/mobile/lib/entry/flutter/icons/channel_icon.dart`,
    `apps/mobile/lib/entry/flutter/pending_tracker.dart`,
    `apps/mobile/test/live/supla_cloud_live_test.dart` (`_isKind` gains `StateKind.valve => s is ValveState`; it is
    an exhaustive switch over `StateKind` that `flutter analyze` checks);
    tests: `test/unit/domain/channel_function_test.dart`, `test/unit/domain/channel_state_test.dart`,
    `test/unit/entry/channel_texts_test.dart`, `test/unit/entry/channel_icon_test.dart`,
    `test/unit/entry/pending_tracker_test.dart`, `test/integration/supla_cloud_rest_client_test.dart`,
    `test/widget/channel_card_test.dart`
  - Test first: `channel_function_test.dart`: `fromId` 10, 20, 30, 90, 500, 950 give `gatewayLock`, `gate`,
    `garageDoor`, `doorLock`, `valve`, `rollerGarageDoor`; `kind` binary for the first four, `valve` for 500,
    `shutter` for 950; `hasTilt` false for 950; `supports` is false for every kind on the six (until T3/T4);
    `needsConfirmation` true for every `ActionKind` except `stop` on each of the six, false for every kind on every
    other value of `ChannelFunction.values`. `channel_state_test.dart`: `ValveState.canOpen` true only when
    `manuallyClosed` and `flooding` are
    both false; false when either is true or null; equality includes all four flags and the battery. Rest-client
    (`MockClient`): a 500 with `closed`, `manuallyClosed`, `flooding`, `motorProblem` parses to `ValveState`; missing
    keys give null; a string `closed` or a number `flooding` gives `ServerError`; a 20 with `hi` true parses to
    `BinaryState(hi: true)`, a 90 with no `hi` to `BinaryState(hi: null)`, and `partial_hi` is ignored; a 950 with
    `shut` 100 parses to `ShutterState(shutPercent: 100)` with no tilt. `channel_texts_test.dart`: a gate reads
    "Closed"/"Open"/"—"; a valve reads "Closed"/"Open"/"—", secondary "Flood alarm" over "Closed by hand" over "Motor
    problem", none when no flag is true; `builtInIcon` gives `lock` (10, 90), `fence` (20), `garage` (30, 950),
    `plumbing` (500). `channel_icon_test.dart`: a valve picks image 1 when `closed` is true, else 0.
    `pending_tracker_test.dart`: on a `ValveState`, `Open` is confirmed by `closed` false and not by true or null,
    `Close` by `closed` true. `channel_card_test.dart`: a flooded valve card uses `errorContainer`, a valve with only
    `manuallyClosed` does not.
  - Steps:
    1. `ChannelFunction` gains the six ids, their `kind`, `needsConfirmation(ActionKind)`; `supports` unchanged (false).
    2. `StateKind.valve`; `ValveState` (four nullable bools, battery, `canOpen` failing closed).
    3. Adapter: `StateKind.valve` branch reading the four keys under the existing typed-key rules.
    4. Texts: valve primary and secondary (`cardSecondary`), gate/lock through `formatBinary`; per-function icons in
       `builtInIcon` before the per-kind fallback; valve image index; card `_attention` alarm on `flooding` true.
    5. `PendingTracker._confirms`: `Open`/`Close` on a `ValveState` match `closed`.
    6. Add the valve case to the live test's `_isKind`; no other exhaustive switch needs one beyond the files listed.
  - Done when: `just check` passes; the six functions show as cards with values but no controls.

- [x] **T3: Confirmation before sending (ADR-0013), first on the roller garage door**
  - Traces: design §5.3 Confirmation (helper, order, repeat guard, call sites incl. light and thermostat screens, as
    revised before this plan's approval); §5.4 Labels (`actionLabel` as dialog verb and as the card's and cover
    screen's button labels); §5.1 `supports` for 950; §10 Confirmation, Cover button labels; ADR-0013; threats O1, O2
  - Files: `apps/mobile/lib/entry/flutter/ui/confirm_action.dart` (new),
    `apps/mobile/lib/entry/flutter/channel_texts.dart` (`actionLabel`),
    `apps/mobile/lib/domain/entities/channel_function.dart` (`supports` for 950),
    `apps/mobile/lib/entry/flutter/channels/channel_list_screen.dart` (`onAction`),
    `apps/mobile/lib/entry/flutter/covers/cover_screen.dart` (`send`, button labels),
    `apps/mobile/lib/entry/flutter/ui/channel_card.dart` (cover button labels),
    `apps/mobile/lib/entry/flutter/lights/light_screen.dart`,
    `apps/mobile/lib/entry/flutter/thermostat/thermostat_screen.dart` (every `list.act` call),
    `apps/mobile/test/widget/light_screen_test.dart`,
    `apps/mobile/test/widget/thermostat_screen_test.dart`,
    `apps/mobile/test/widget/confirm_action_test.dart` (new), `apps/mobile/test/widget/channel_card_test.dart`,
    `apps/mobile/test/widget/channel_list_screen_test.dart`, `apps/mobile/test/widget/cover_screen_test.dart`,
    `apps/mobile/test/unit/entry/channel_texts_test.dart`, `apps/mobile/test/unit/domain/channel_function_test.dart`
  - Test first: `channel_texts_test.dart`: `actionLabel` gives "Reveal"/"Shut"/"Stop" for 110, "Open"/"Close"/"Stop"
    for 950, "Open"/"Close"/"Open/close" for `open`/`close`/`openClose`, "Set position" for `shutPartially`.
    `confirm_action_test.dart`: for a 950 channel and `Reveal`, the dialog title is "Open `<caption>`?" with "Cancel"
    and "Open"; Cancel, the back button and a tap on the barrier complete false; "Open" completes true; two calls for
    the same channel before a pump show one dialog and the second completes false at once; after the dialog closes a
    new call shows it again; `Stop` on 950 and `TurnOn` on a 130 complete true with no dialog, even while a dialog for
    that channel is open. `channel_card_test.dart`: a 950 card's buttons read "Open", "Close", "Stop"; a 110 card's
    "Reveal", "Shut", "Stop". `channel_list_screen_test.dart`: tapping Open on a 950 card and confirming sends one
    `Reveal`; cancelling sends none; Stop sends at once; a switch toggle still sends its action (after a pump).
    `cover_screen_test.dart`: a 950 screen's buttons read "Open", "Close", "Stop" and Set still reads "Set"; a 110
    screen keeps "Reveal", "Shut", "Stop"; Set on a 950 shows "Set position `<caption>`?" and sends one
    `ShutPartially` only after confirming; Set on a 110 sends without a dialog. `light_screen_test.dart` and
    `thermostat_screen_test.dart`: their existing send tests still pass with a pump after the tap and show no dialog
    (these functions need no confirmation); a test double of `confirmAction` is not used, the real helper runs.
  - Steps:
    1. `actionLabel(ChannelFunction, ActionKind)` in `channel_texts.dart` (all kinds the six and the covers use).
    2. `confirmAction(BuildContext, Channel, ChannelAction) -> Future<bool>`: `needsConfirmation` first; then the
       open-ids guard; `AlertDialog` "`<verb>` `<caption>`?" with Cancel and `<verb>`; id removed when the dialog
       closes.
    3. `supports` for 950: `reveal`, `shut`, `stop`, `shutPartially`.
    4. The card's cover buttons and `CoverScreen`'s Reveal/Shut/Stop buttons take their labels from `actionLabel`;
       Set keeps "Set".
    5. `ChannelListScreen.onAction`, `CoverScreen.send`, and every `list.act` call in `LightScreen` and
       `ThermostatScreen` await `confirmAction` and call `list.act` only on true and while mounted.
  - Done when: `just check` passes; the four screens' tests show every send passes through `confirmAction`
    (ADR-0013); `grep -rn "\.act(" apps/mobile/lib/entry/flutter` helps check no call was missed.

- [x] **T4: Gate, lock and valve controls, full-row cards**
  - Traces: design §5.4 Card, list and cover screen (`hasButtonRow`, gate/lock buttons, valve buttons and Open guard,
    offline); §5.1 `supports` for 10, 20, 30, 90, 500; §10 Full-row cards; ADR-0012; threats O1, O4, O5, O6
  - Files: `apps/mobile/lib/domain/entities/channel_function.dart`,
    `apps/mobile/lib/entry/flutter/ui/channel_card.dart`,
    `apps/mobile/lib/entry/flutter/channels/channel_list_screen.dart` (`_rows`, spacer),
    `apps/mobile/test/unit/domain/channel_function_test.dart`, `apps/mobile/test/widget/channel_card_test.dart`,
    `apps/mobile/test/widget/channel_list_screen_test.dart`
  - Test first: `channel_function_test.dart`: `supports` 10 and 90 `open` only; 20 and 30 `open`, `close`,
    `openClose`; 500 `open`, `close`. `channel_card_test.dart`: a gate offering all three shows "Open", "Close",
    "Open/close", one offering only `openClose` shows only "Open/close"; a lock shows "Open"; buttons disabled offline;
    a valve with both flags false has Open and Close enabled; with `flooding` true, `manuallyClosed` true, or a flag
    null, Open is disabled, Close enabled, and "Open it at the valve" shows.
    `channel_list_screen_test.dart`: gate, lock and valve cards span the full row; a cover offering `reveal` and
    `shut` without `stop` spans too; confirming Open on a gate sends one `Open`, on a valve one `Open`.
  - Steps:
    1. `supports` for 10, 20, 30, 90, 500.
    2. `hasButtonRow(channel)` replaces `isShutter` in the card, `_rows` and the spacer check; remove `isShutter`.
    3. Card button row: buttons for each offered kind of `reveal`, `shut`, `stop`, `open`, `close`, `openClose`,
       labelled by `actionLabel`; valve Open disabled while `!canOpen`, with "Open it at the valve" in the row.
  - Done when: `just check` passes; `just goldens` run if any existing golden changes, images committed.

- [x] **T5: Fake cloud and fixtures for open-close channels**
  - Traces: design §5.7 Fake cloud and fixtures; §8 Integration, Fake cloud; §10 Fake cloud actions, Sanitiser
    allow-list, Hand-edited recorded entry; ADR-0003; threats O4, O7, O9
  - Files: `packages/supla_fake_cloud/lib/src/sanitiser.dart`, `packages/supla_fake_cloud/lib/src/state.dart`,
    `packages/supla_fake_cloud/fixtures/channels.json`, `packages/supla_fake_cloud/fixtures/states.json`,
    `packages/supla_fake_cloud/test/sanitiser_test.dart`, `packages/supla_fake_cloud/test/server_test.dart`,
    `apps/mobile/test/integration/supla_cloud_rest_client_test.dart`
  - Test first: `sanitiser_test.dart`: `manuallyClosed`, `flooding`, `motorProblem` survive sanitising; the existing
    "hand-made entries match the fixture files" test covers the seven new entries. `server_test.dart` (channels found
    by function): `OPEN` on a gate with `hi` true gives 202 and `hi` false, `CLOSE` true, `OPEN_CLOSE` flips it; on the
    gate without `hi` and on locks 202 and no state change; `OPEN` with an extra key gives 400; `OPEN` on the flooded
    hand-made valve gives 409 and `closed` stays true; `CLOSE` gives 202; on the recorded valve `CLOSE` gives 202 and
    `closed` true, then `OPEN` gives 202 and `closed` false; after removing `flooding` from the recorded valve's state
    map in `CloudState` (as `server_test.dart` already drives `cloud.apply` directly), `OPEN` gives 409.
    Rest-client against the fake: the six
    functions parse to their kinds with actions (gate with and without `hi`, flooded valve flags, 950 `shut` 100), and
    `OPEN` on the flooded valve surfaces as `ActionRejected`.
  - Steps:
    1. `_stateKeys` gains the three valve flags.
    2. `addHandmade` appends the seven entries of design §5.7 after the existing ones.
    3. `fixtures/channels.json` and `states.json` gain the same entries by hand, `"_handmade": true`; the recorded
       valve's state gains `manuallyClosed`, `flooding`, `motorProblem` false.
    4. `CloudState.apply`: `OPEN`/`CLOSE`/`OPEN_CLOSE` with no other key (400 otherwise), gate/garage `hi` changes,
       valve guard failing closed (409) and `closed` changes.
  - Done when: `just check` passes; gitleaks passes on the fixture diff; no caption, id or host from the live account
    in the hand-written entries.

- [x] **T6: Goldens, Patrol, live check and docs**
  - Traces: design §2 G6; §5.8 Live check; §5.9 Docs; §8 Golden, Live, UX; §10 CLAUDE.md; threats O8
  - Files: `apps/mobile/test/goldens/screens_golden_test.dart`, `apps/mobile/test/goldens/goldens/ci/` (images),
    `apps/mobile/patrol_test/app_test.dart`, `apps/mobile/test/live/supla_cloud_live_test.dart`, `CLAUDE.md`,
    `docs/sdd/evidence/open-close-controls/ux-live.md` (new)
  - Test first: goldens (made-up data), light and dark: a list with a gate, a lock, a normal valve, a flooded valve
    and a 950 card; the confirmation dialog over the list. Patrol, channels found by function through
    `/api/3/channels` and revealed by key `channel-card-<id>`: "open a gate after confirming" on the hand-made gate
    with `hi` (tap Open, Cancel, `_control/actions` has none; tap Open, confirm, exactly one `OPEN`; the card reads
    "Open" after the refresh); "close a valve" on the recorded valve (confirm, one `CLOSE`, pending clears when
    `closed` is true); "flooded valve cannot be opened" (Open disabled, "Open it at the valve" shows). Live: a
    read-only test that the account's valve 500 (found by function) parses to `ValveState` with all four keys present
    as bools and `possibleActions` `open`, `close`; when the account has no 500 it calls `markTestSkipped`, as the
    safe-channel tests do; it sends nothing and prints no caption, id or host; the `STOP` test is unchanged.
  - Steps:
    1. Goldens; `just goldens`.
    2. Patrol tests; run `just ux`.
    3. Live test; run `just live` (no action on the valve; `STOP` only on the safe shutter).
    4. CLAUDE.md "Supla Cloud facts": gateway lock 10 and door lock 90 take `OPEN`; gate 20 and garage door 30 take
       `OPEN`, `CLOSE`, `OPEN_CLOSE` and report only the paired sensor's `hi` (none without a sensor); valve 500 takes
       `OPEN`/`CLOSE`, state `closed`, `manuallyClosed`, `flooding`, `motorProblem`, and the cloud refuses `OPEN` while
       flooded or closed by hand, treating a missing flag as set; roller garage door 950 uses the cover actions;
       actions on these six are confirmed in the app except `STOP` (ADR-0013).
    5. Evidence file: `just ux` and `just live` results (pass counts, no ids, captions or host).
  - Done when: `just check`, `just ux` and `just live` pass; evidence committed.

- [x] **T7: Fake valve guard fails closed without a state; locks never change**
  - Traces: feature review; design §5.7 Fake cloud and fixtures; ADR-0003; threats O4
  - Files: `packages/supla_fake_cloud/lib/src/state.dart`, `packages/supla_fake_cloud/test/server_test.dart`
  - Test first: `server_test.dart`: `OPEN` on a valve whose state entry is removed from `CloudState` is rejected with
    status 409 and its state stays absent; the existing "OPEN on a valve with a missing flag" test asserts status 409,
    not only `isA<Rejected>()`; `OPEN`, `CLOSE` and `OPEN_CLOSE` on a lock (10 or 90) whose state is given `hi` true
    answer 202 and leave `hi` true.
  - Steps:
    1. In `_openClose`, run the valve `OPEN` guard before the null-state early return, reading the flags from
       `state?[...]`, so a valve with no state answers 409.
    2. Limit the `hi` change to gates and garage doors (function 20, 30); locks change nothing.
  - Done when: `just check` passes.

- [x] **T8: Confirm dialog golden through alchemist (ADR-0011)**
  - Traces: consistency review; ADR-0011; design §5.3 Confirmation; design §8 Testing approach
  - Files: `apps/mobile/lib/entry/flutter/ui/confirm_action.dart`, `apps/mobile/test/goldens/screens_golden_test.dart`, `apps/mobile/test/goldens/goldens/ci/confirm_dialog.png`, `apps/mobile/test/widget/confirm_action_test.dart`
  - Test first: an alchemist `goldenTest` of the confirmation dialog widget itself (made-up caption, light and dark,
    for a gate's Open and a 950's Set position), rendered directly rather than through `showDialog`, so alchemist's
    wrapper needs no Material localizations; `confirm_action_test.dart` still shows the same title and buttons
    through `confirmAction`.
  - Steps:
    1. Expose the dialog widget that `confirmAction` shows (for example `ConfirmActionDialog(verb, caption)`) and have
       `confirmAction` show it; behaviour unchanged.
    2. Replace the plain `testWidgets` + `matchesGoldenFile` dialog test with the alchemist `goldenTest`; run
       `just goldens`; `goldens/ci/confirm_dialog.png` is then an alchemist CI golden (text as blocks).
  - Done when: `just check` passes; no `matchesGoldenFile` call remains in `apps/mobile/test/goldens/`; ADR-0011 and
    ux-refresh threats U1 hold again.

- [x] **T9: ADR-0010's list of `ui/` files** — not annotated: ADR
  - Traces: consistency review
  - Files: none
  - Test first: none
  - Steps: ADR-0010 Decision says "The app's look lives in `apps/mobile/lib/entry/flutter/ui/`: `theme.dart` (…),
    `temperature_tint.dart` (…), `channel_card.dart` (…), `temperature_dial.dart` (…) and `channel_screen.dart` (…)."
    What holds now: `ui/` also holds `confirm_action.dart`, the confirmation dialog helper of ADR-0013
    (open-close-controls design §5.3). An accepted ADR is not annotated; this task is the record.

Feature review: PASS — fd95180
Consistency review: PASS — eda579d
