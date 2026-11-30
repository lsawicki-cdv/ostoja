# Plan — cover-controls

Status: approved
Approved-by: Łukasz Sawicki · 2026-11-30
Reads: docs/sdd/design/cover-controls.md, docs/sdd/threats/cover-controls.md,
docs/adr/0012-controls-offered-from-possible-actions.md, docs/adr/0007-channel-state-sealed-per-kind.md,
docs/sdd/pipeline-review.md

Build the approved cover controls: six more cover functions (115, 900, 910, 920, 930, 940) on the shutter kind,
`ShutterState` with `tiltPercent` and `notCalibrated`, a `ShutPartially` action sent as `SHUT_PARTIALLY`, controls
offered only when the cloud's `possibleActions` lists them (ADR-0012), a cover screen with position and tilt sliders
and a Set button, pending that matches the position, and fake-cloud, fixture, golden, Patrol and live coverage. The
threat model changes nothing in the design (C1, C3, C5 accepted). Local checks come from `docs/sdd/pipeline-review.md`
§2: every task runs `just check` (format, `flutter analyze`, `just lint-ci`, unit, widget, integration, golden and
fake-cloud tests, `architecture_test.dart`) before its commit; T5 and T8 also run `just ux`, T8 `just live`; gitleaks
runs on every commit. Order: the action and its wire format first, then ADR-0012's offer model across the app, then
the new functions, the state fields, the fake cloud and fixtures, the screen and its wiring, and last goldens, Patrol,
live and docs. Design §8 puts the fake's answers and the `SHUT_PARTIALLY` body under "Integration"; this plan tests
the body and the parsing edge cases with `MockClient` (T1, T4), the fake's answers in `server_test.dart` (T5), and the
adapter against the fake for the new functions (T5), deliberately, so each check sits next to the code it proves.

Conventions for every task: widget tests and goldens use in-memory fakes with made-up captions and values, never HTTP
or fixtures; tests find channels by function, never by recorded id; adapter edge cases use `package:http/testing.dart`
`MockClient`; tests that open sockets use `test()`, not `testWidgets()`; a task that changes how a widget with a golden
looks runs `just goldens` and commits the images in `apps/mobile/test/goldens/goldens/ci/` with the code (ADR-0011);
colours and text styles come only from the theme (ADR-0010). Commits follow CLAUDE.md (subject starts with
`NO_TICKET`, at most 72 characters, `git commit` in its own shell call).

- [x] **T1: `ActionKind`, `ShutPartially` and its wire body**
  - Traces: design §5.1 Domain (`ActionKind`, `ChannelAction`, `ShutPartially`); §5.2 Adapter and use cases
    (`execute`); §5.5 Pending; §7; threats C1, C3
  - Files: `apps/mobile/lib/domain/entities/action_kind.dart` (new),
    `apps/mobile/lib/domain/entities/channel_action.dart`,
    `apps/mobile/lib/entry/adapters/supla_cloud_rest_client.dart`,
    `apps/mobile/lib/entry/flutter/pending_tracker.dart`,
    `apps/mobile/test/unit/domain/channel_action_test.dart` (new),
    `apps/mobile/test/unit/entry/pending_tracker_test.dart`,
    `apps/mobile/test/integration/supla_cloud_rest_client_test.dart`
  - Test first: `channel_action_test.dart`: each action's `kind` (`TurnOn` → `turnOn` … `SetTemperature` →
    `setTemperature`, `ShutPartially` → `shutPartially`); `ShutPartially()` with both null, `percent: -1`,
    `percent: 101`, `tilt: -1` and `tilt: 101` throws `ArgumentError`; 0 and 100 are accepted. Rest-client test with
    `MockClient`: `ShutPartially(percent: 40)` sends `{"action":"SHUT_PARTIALLY","percentage":40}`,
    `ShutPartially(percent: 40, tilt: 20)` adds `"tilt":20`, `ShutPartially(tilt: 20)` sends only `tilt`.
    `pending_tracker_test.dart`: a `ShutPartially(percent: 40)` is confirmed by a refresh with `shutPercent` 38 or 42,
    not 37 or null; a tilt-only `ShutPartially` is confirmed by the next refresh, as `Stop` is.
  - Steps:
    1. `ActionKind` enum (design §5.1) with no wire names; `ChannelAction.kind` getter on each subtype.
    2. `ShutPartially({int? percent, int? tilt})` validating at construction (not `const`).
    3. `execute` maps `ShutPartially` to `SHUT_PARTIALLY` and adds `percentage`/`tilt` only when non-null.
    4. `PendingTracker._confirms`: `ShutPartially(:final percent?)` → `ShutterState.shutPercent` within 2;
       tilt-only → true.
  - Done when: `just check` passes; no UI offers `ShutPartially` yet.

- [x] **T2: Controls offered from `possibleActions` (ADR-0012)**
  - Traces: design §5.1 Domain (`Channel.actions`, `Channel.offers`, `ChannelFunction.supports`); §5.2 Adapter and use
    cases (`possibleActions`, `RefreshChannelStates`); §5.3 Card and list (first, second and last bullets); §10
    Controls offered, `ChannelFunction.offers` and `isControllable`; ADR-0012; threats C4, C8
  - Files: `apps/mobile/lib/domain/entities/channel.dart`,
    `apps/mobile/lib/domain/entities/channel_function.dart`,
    `apps/mobile/lib/entry/adapters/supla_cloud_rest_client.dart`,
    `apps/mobile/lib/use_cases/refresh_channel_states.dart`,
    `apps/mobile/lib/entry/flutter/ui/channel_card.dart`,
    `apps/mobile/test/unit/domain/channel_test.dart` (new),
    `apps/mobile/test/unit/domain/channel_function_test.dart`,
    `apps/mobile/test/integration/supla_cloud_rest_client_test.dart`, and every test that builds a `Channel`:
    `apps/mobile/test/unit/entry/channel_icon_test.dart`, `channel_list_controller_test.dart`,
    `channel_texts_test.dart`, `pending_tracker_test.dart` (same directory);
    `apps/mobile/test/unit/use_cases/list_channels_test.dart`, `load_user_icons_test.dart`, `prune_history_test.dart`,
    `refresh_channel_states_test.dart` (same directory);
    `apps/mobile/test/widget/accessibility_test.dart`, `app_test.dart`, `channel_card_test.dart`,
    `channel_list_screen_test.dart`, `channel_screen_test.dart`, `history_screen_test.dart`,
    `meter_screen_test.dart`, `thermostat_screen_test.dart` (same directory);
    `apps/mobile/test/goldens/screens_golden_test.dart`. `channel_list_screen.dart` needs no change: it uses
    `isShutter`, which this task re-bases on `channel.offers`.
  - Test first: `channel_test.dart`: `offers(kind)` is true only when the function `supports` it and `actions`
    contains it (a power switch without `turnOn` in `actions` offers nothing; a thermometer with `turnOn` in
    `actions` offers nothing). `channel_function_test.dart`: `supports` per function as design §5.1 lists (130/140
    `turnOn`/`turnOff`, 110 `reveal`/`shut`/`stop`/`shutPartially`, 420 `setTemperature`, every other function none);
    the `isControllable` tests are removed. `refresh_channel_states_test.dart`: the refreshed channel keeps `actions`.
    Rest client against the fake cloud: a recorded roller shutter has `{reveal, shut, stop, shutPartially}`; a
    recorded thermostat has `{turnOn, turnOff, setTemperature}` (its `SWITCH_TO_*` names are ignored) yet offers only
    `setTemperature`. `MockClient`: a missing `possibleActions`, a non-list, and an item without a string `name` each
    give an empty set and no `ServerError`; unknown names are ignored. `channel_card_test.dart`: a switch whose
    `actions` lacks `turnOn` shows no `Switch`; a shutter shows exactly the Reveal/Shut/Stop buttons its `actions`
    list, so one without `stop` still shows Reveal and Shut; a thermostat without `setTemperature` has no tap and no
    chevron. `channel_list_screen_test.dart`: a roller shutter without `stop` is not row-wide.
  - Steps:
    1. `Channel.actions: Set<ActionKind>` (required) and `offers(ActionKind)`.
    2. Replace `ChannelFunction.offers(ChannelAction)` and `isControllable` with `supports(ActionKind)`.
    3. Adapter `_channel` maps `possibleActions[].name` (`TURN_ON`, `TURN_OFF`, `REVEAL`, `SHUT`, `STOP`,
       `SHUT_PARTIALLY`, `HVAC_SET_TEMPERATURE`), tolerant as design §5.2 says.
    4. `RefreshChannelStates` copies `actions`.
    5. `ChannelCard`: `isShutter` (row-wide layout) is `channel.offers(stop)`; `_onTap` and `_control` ask
       `channel.offers`; the button row shows when the channel offers any of `reveal`, `shut`, `stop` (not gated on
       `isShutter`), each button only when offered.
    6. Give every in-memory channel in the listed tests and goldens the actions its function supports (a shared test
       helper is fine); goldens must not change (`just goldens` shows no diff).
  - Done when: `just check` passes and the goldens are unchanged.

- [x] **T3: Six cover functions on the shutter kind**
  - Traces: design §2 G1; §5.1 Domain (`ChannelFunction` new values, `kind`, `supports`, `hasTilt`); §10 Roof window,
    facade blind, terrace awning, projector screen, curtain, vertical blind
  - Files: `apps/mobile/lib/domain/entities/channel_function.dart`,
    `apps/mobile/test/unit/domain/channel_function_test.dart`
  - Test first: `channel_function_test.dart`: `fromId` maps 115, 900, 910, 920, 930, 940 to `roofWindow`,
    `facadeBlind`, `terraceAwning`, `projectorScreen`, `curtain`, `verticalBlind`; each has
    `kind == StateKind.shutter` and supports `reveal`, `shut`, `stop`, `shutPartially`; `hasTilt` is true only for
    `facadeBlind` and `verticalBlind`; 950 stays `unsupported`; the id-count assertion is updated.
  - Steps: add the six enum values and their cases; add `hasTilt`.
  - Done when: `just check` passes.

- [x] **T4: `ShutterState` tilt and calibration, and the value line**
  - Traces: design §5.1 Domain (`ShutterState`); §5.2 Adapter and use cases (`_state`); §5.3 Card and list (value
    line); §10 Shutter value line, Out-of-range position, Replies that fail, Leading icon; threats C2
  - Files: `apps/mobile/lib/domain/entities/channel_state.dart`,
    `apps/mobile/lib/entry/adapters/supla_cloud_rest_client.dart`,
    `apps/mobile/lib/entry/flutter/channel_texts.dart`,
    `apps/mobile/test/integration/supla_cloud_rest_client_test.dart`,
    `apps/mobile/test/unit/entry/channel_texts_test.dart`, `apps/mobile/test/unit/domain/channel_state_test.dart`
  - Test first: `MockClient` cases: `shut` 40 → 40; `tiltPercent` 20 on a facade blind → 20, on a roller shutter →
    null; `notCalibrated: true` with `shut` 0 → `shutPercent` null and `notCalibrated` true; `shut` 150 and
    `tiltPercent` −5 → null; a string `shut`, a string `tiltPercent` on 900, and a non-bool `notCalibrated` →
    `ServerError`; missing keys → null and false. `channel_state_test.dart`: two states differing only in
    `tiltPercent` or `notCalibrated` are not equal. `channel_texts_test.dart`: "Shut 40 %", "Shut 40 %, tilt 20 %",
    "unknown", "unknown, tilt 20 %", "Not calibrated" (card value line and `tileValueText`).
  - Steps:
    1. `ShutterState` gains `tiltPercent` and `notCalibrated` (default false) in `_fields`.
    2. `_state` for the shutter kind as design §5.2; tilt only when `function.hasTilt`.
    3. Texts per design §5.3.
  - Done when: `just check` passes; goldens unchanged (no golden has these values yet).

- [x] **T5: Fake cloud and fixtures for covers**
  - Traces: design §5.6 Fake cloud and fixtures; §3 (cloud tilt rule); §10 Hand-made fixture entries; §12; ADR-0003;
    threats C5, C6
  - Files: `packages/supla_fake_cloud/lib/src/sanitiser.dart`, `packages/supla_fake_cloud/lib/src/state.dart`,
    `packages/supla_fake_cloud/fixtures/channels.json`, `packages/supla_fake_cloud/fixtures/states.json`,
    `packages/supla_fake_cloud/test/sanitiser_test.dart`, `packages/supla_fake_cloud/test/server_test.dart`,
    `apps/mobile/test/integration/supla_cloud_rest_client_test.dart`, `apps/mobile/patrol_test/app_test.dart`
  - Test first: `server_test.dart`: on the hand-made facade blind, `SHUT_PARTIALLY` `{percentage: 40, tilt: 20}` →
    202 and the next states show `shut` 40, `tiltPercent` 20; on the roof window `{percentage: 40, tilt: 20}` → 202
    with tilt dropped, `{tilt: 20}` → 400, `{percentage: 101}` → 400, `{percentage: 40, speed: 1}` → 400; `SHUT` on the
    facade blind sets `tiltPercent` 100. `sanitiser_test.dart`: `addHandmade` adds one channel for each of 115, 900,
    910, 920, 930, 940 plus a second 930 with `notCalibrated` true, after the user-icon switch (the ids of the existing
    hand-made entries are unchanged); the allow-list keeps `tiltPercent` and `notCalibrated`; a test loads the
    committed fixture files and checks that, ignoring ids, each hand-made function, its `possibleActions` (`id` and
    `name`) and its state keys and values equal what `addHandmade` produces. Rest-client integration test against the
    fake: the six functions load as shutter-kind channels with `shutPartially` offered, `tiltPercent` only on 900 and
    940, the uncalibrated curtain has a null position. `channel_list_screen_test.dart` is not needed here: a facade
    blind card spans the row as soon as T2 and T3 are in.
  - Steps:
    1. Sanitiser: state allow-list adds `tiltPercent`, `notCalibrated`; `addHandmade` appends the seven cover entries
       unconditionally (not through the `!recorded.contains` loop) after `add(handmade.first, userIconId: 1)`, in the
       same hand-made location, with type `RELAY` and `possibleActions` as on the recorded shutter: `REVEAL` 40,
       `SHUT` 30, `REVEAL_PARTIALLY` 50, `SHUT_PARTIALLY` 51, `STOP` 100, `COPY` 10100. Function names (research
       gaps-core-android §1.1): 115 `CONTROLLINGTHEROOFWINDOW`, 900 `CONTROLLINGTHEFACADEBLIND`, 910
       `TERRACE_AWNING`, 920 `PROJECTOR_SCREEN`, 930 `CURTAIN` (twice), 940 `VERTICAL_BLIND`.
    2. `CloudState.apply`: `SHUT_PARTIALLY` rules from design §5.6; `SHUT` on 900/940 also sets `tiltPercent` 100.
    3. Add the same seven entries to `fixtures/channels.json` and `fixtures/states.json` by hand, marked
       `"_handmade": true`, in the existing hand-made location id, channel and device ids continuing after the highest
       existing placeholder ids, captions "Channel `<id>`".
    4. Patrol "stop a shutter": tap the Stop of the card whose channel is a roller shutter (found by function through
       `/api/3/channels` and its card key), since the new covers also have Stop; run `just ux`.
  - Done when: `just check` and `just ux` pass; `git diff` of the fixtures shows only added entries.

- [x] **T6: Cover screen**
  - Traces: design §2 G2, G5; §5.4 Cover screen; §5.7 Errors; threats C1, C2
  - Files: `apps/mobile/lib/entry/flutter/covers/cover_screen.dart` (new),
    `apps/mobile/test/widget/cover_screen_test.dart` (new)
  - Test first: `cover_screen_test.dart` with an in-memory controller as `thermostat_screen_test.dart` uses: the
    position slider shows the reported value and labels the chosen value ("40 %"); tilt slider only for facade and
    vertical blinds; a null position or tilt disables that slider and shows "unknown"; Set is disabled while
    unchanged, offline and not calibrated ("Not calibrated" shown); moving the position and pressing Set sends exactly
    one `ShutPartially(percent: v)` (no tilt); moving only tilt sends `ShutPartially(tilt: t)`; moving both sends one
    `ShutPartially(percent: v, tilt: t)`; a new reported position resets the position slider but not a moved tilt
    slider; Reveal/Shut/Stop show only when offered and send their action; pending, "Not confirmed by the device", the
    action error and `ErrorBanner` show; the sliders have semantics labels "Position" and "Tilt" with value texts.
  - Steps: build `CoverScreen` with `ChannelScreenState`, following `thermostat_screen.dart` (`_chosen`/`_seenTarget`
    pattern per slider), sending through `list.act`.
  - Done when: `just check` passes.

- [x] **T7: Open the cover screen from the card**
  - Traces: design §5.3 Card and list (`onOpenCover`, tap, chevron, row-wide cover cards); §6 Entry / Config; §10
    Shutter card tap
  - Files: `apps/mobile/lib/entry/flutter/ui/channel_card.dart`,
    `apps/mobile/lib/entry/flutter/channels/channel_list_screen.dart`, `apps/mobile/lib/entry/config/app.dart`,
    `apps/mobile/test/widget/channel_card_test.dart`, `apps/mobile/test/widget/channel_list_screen_test.dart`,
    `apps/mobile/test/widget/app_test.dart`, `apps/mobile/test/goldens/screens_golden_test.dart`,
    `apps/mobile/test/goldens/goldens/ci/` (images)
  - Test first: `channel_card_test.dart`: the `_pump` helper gains a default `onOpenCover`; a cover card offering
    `shutPartially` calls `onOpenCover` on tap and shows the chevron; without `shutPartially` it has no tap; a card
    built directly with `ChannelCard(...)` and no `onOpenCover` (as the test near line 431 builds one) has no tap;
    the existing test "switch, shutter and sensors have none" (line 219) is updated: the shutter now has a chevron.
    `channel_list_screen_test.dart`: tapping a shutter card calls `onOpenCover`.
    `app_test.dart`: tapping a cover card pushes `CoverScreen`.
  - Steps: add an optional `VoidCallback? onOpenCover` to `ChannelCard` and a nullable `onOpenCover` to
    `ChannelListScreen` (as `onOpenHistory` is), so the other tests that build them still compile; `_onTap` for
    `ShutterState` with `shutPartially` offered; wire `app.dart`; pass `onOpenCover` in `screens_golden_test.dart`'s
    `ChannelListScreen` and regenerate the goldens for the chevron on shutter cards.
  - Done when: `just check` passes with the regenerated goldens committed.

- [x] **T8: Goldens, Patrol, live check and docs**
  - Traces: design §2 G6; §8 Testing approach (Golden, Live, UX); §10 CLAUDE.md line; threats C7
  - Files: `apps/mobile/test/goldens/screens_golden_test.dart`, `apps/mobile/test/goldens/goldens/ci/` (images),
    `apps/mobile/patrol_test/app_test.dart`, `apps/mobile/test/live/supla_cloud_live_test.dart`, `CLAUDE.md`,
    `docs/sdd/evidence/cover-controls/ux-live.md` (new)
  - Test first: goldens of the cover screen with and without tilt, light and dark, and of a list with a facade blind
    card. Patrol "set a cover's position": opens the hand-made facade blind (found by function through
    `/api/3/channels`), moves position and tilt, presses Set, and checks that `_control/actions` records one
    `SHUT_PARTIALLY` and that "pending" clears. Live: a read-only test that the safe shutter's `actions` contain
    `reveal`, `shut`, `stop`, `shutPartially`, printing no caption, id or host; the STOP test is unchanged.
  - Steps:
    1. Goldens with made-up data; `just goldens`.
    2. Patrol test; run `just ux`.
    3. Live test; run `just live` (STOP only on the safe shutter).
    4. CLAUDE.md "Supla Cloud facts": the shutter line becomes "Shutters use `REVEAL`/`SHUT`/`STOP` and
       `SHUT_PARTIALLY` (`percentage`; `tilt` only for 900/940)".
    5. Evidence file: `just ux` and `just live` results (pass counts, no ids or captions).
  - Done when: `just check`, `just ux` and `just live` pass; evidence committed.

- [x] **T9: The switch control needs both `turnOn` and `turnOff`**
  - Traces: feature review; design §11 (ux-refresh §5.3 Controls row); ADR-0012
  - Files: `apps/mobile/lib/entry/flutter/ui/channel_card.dart`, `apps/mobile/test/widget/channel_card_test.dart`
  - Test first: `channel_card_test.dart`: a power switch whose `actions` hold `turnOn` but not `turnOff` shows no
    `Switch`, and one with `turnOff` but not `turnOn` shows none either; one with both still shows it.
  - Steps: `_control()` returns the `Switch` only when the channel offers both `turnOn` and `turnOff`.
  - Done when: `just check` passes.

- [x] **T10: Annotate the ux-refresh Patrol finder rule**
  - Traces: consistency review
  - Files: `docs/sdd/design/ux-refresh.md`
  - Test first: none (documentation); the note is the change.
  - Steps: under the list in ux-refresh design §5.7 Tests that holds "Patrol never uses ids: its `ListTile` scope for
    the user-icon check moves to `find.byType(ChannelCard)`", add, with the Edit tool (never a shell command):
    "> Superseded by cover-controls plan T10 · 2026-11-30: Patrol finds a card by `Key('channel-card-<id>')`, with
    the id read at runtime from the fake cloud's `GET /api/3/channels` by function name ("stop a shutter", "set a
    cover's position"); it still never uses a recorded id." If the claim guard refuses the write, stop and report it
    without retrying or working around it.
  - Done when: the note is committed below the statement; `just check` passes.

Feature review: PASS — e0bc106
Consistency review: PASS — a2dff5a
