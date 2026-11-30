# Plan — lighting-controls

Status: approved
Approved-by: Łukasz Sawicki · 2026-11-30
Reads: docs/sdd/design/lighting-controls.md, docs/sdd/threats/lighting-controls.md,
docs/adr/0012-controls-offered-from-possible-actions.md, docs/adr/0007-channel-state-sealed-per-kind.md,
docs/adr/0010-ostoja-ui-kit-and-theme.md, docs/sdd/pipeline-review.md

Build the approved lighting controls: five light functions (180, 185, 190, 200, 205) as a new `light` state kind with
`LightState`, the staircase timer (300) as a switch, a `SetLight` action sent as `SET_RGBW_PARAMETERS`, pending that
matches the sent values, a light screen with sliders that send on release, and fake-cloud, fixture, golden and Patrol
coverage. The threat model changes nothing in the design (L1, L4, L7, L8 accepted). Local checks come from
`docs/sdd/pipeline-review.md` §2: every task runs `just check` (format, `flutter analyze`, `just lint-ci`, unit,
widget, integration, golden and fake-cloud tests, `architecture_test.dart`) before its commit; T3 and T6 also run
`just ux`, T6 `just live`; gitleaks runs on every commit. Order: the read side first (lights and the staircase timer
on the list with their values and on/off), then the `SetLight` action and its pending match, the fake cloud and
fixtures, the light screen, opening it from the card, and last goldens, Patrol and docs. Adding `StateKind.light` and
`LightState` forces a case in every exhaustive switch (adapter `_state`, `builtInIcon`, `tileValueText`, and the live
suite's `_isKind`), so T1 adds them with their real behaviour.

Conventions for every task: widget tests and goldens use in-memory fakes with made-up captions and values, never HTTP
or fixtures; in-memory channels get their actions from `test/support/channel_actions.dart` (`actionsFor`); tests
find channels by function, never by recorded id; adapter edge cases use `package:http/testing.dart` `MockClient`;
tests that open sockets use `test()`, not `testWidgets()`; a task that changes how a widget with a golden looks runs
`just goldens` and commits the images in `apps/mobile/test/goldens/goldens/ci/` with the code (ADR-0011); colours
and text styles come only from the theme, except the hue gradient in `ui/hue_track.dart` (ADR-0010, design §5.4).
Commits follow CLAUDE.md (subject starts with `NO_TICKET`, at most 72 characters, `git commit` in its own shell
call).

- [x] **T1: Lights and the staircase timer on the list**
  - Traces: design §2 G1, G3; §5.1 Domain (`StateKind`, `ActionKind`, `ChannelFunction`, `LightState`); §5.2 Adapter
    and use cases (`possibleActions` name, `_state`); §5.3 Card and list (value line, staircase card, icon, user
    icon image); §10 newly supported functions, Switch card `Switch`, `PendingTracker` on/off matching, Replies that
    fail; threats L2, L3
  - Files: `apps/mobile/lib/domain/entities/state_kind.dart`, `apps/mobile/lib/domain/entities/action_kind.dart`,
    `apps/mobile/lib/domain/entities/channel_function.dart`, `apps/mobile/lib/domain/entities/channel_state.dart`,
    `apps/mobile/lib/entry/adapters/supla_cloud_rest_client.dart`, `apps/mobile/lib/entry/flutter/channel_texts.dart`,
    `apps/mobile/lib/entry/flutter/icons/channel_icon.dart`, `apps/mobile/lib/entry/flutter/ui/channel_card.dart`,
    `apps/mobile/lib/entry/flutter/pending_tracker.dart`,
    `apps/mobile/test/unit/domain/channel_function_test.dart`, `apps/mobile/test/unit/domain/channel_state_test.dart`,
    `apps/mobile/test/integration/supla_cloud_rest_client_test.dart`,
    `apps/mobile/test/unit/entry/channel_texts_test.dart`, `apps/mobile/test/unit/entry/channel_icon_test.dart`,
    `apps/mobile/test/unit/entry/pending_tracker_test.dart`, `apps/mobile/test/widget/channel_card_test.dart`,
    `apps/mobile/test/live/supla_cloud_live_test.dart` (`_isKind` gains `StateKind.light => s is LightState`; the
    suite's behaviour is unchanged)
  - Test first: `channel_function_test.dart` (the id/kind table and the exclusion set of "actions supported per
    function" gain the six functions): `fromId` maps 180, 185, 190, 200, 205 to `dimmer`, `dimmerCct`,
    `rgbLighting`, `dimmerAndRgb`, `dimmerCctAndRgb` with `kind == StateKind.light`, each supporting exactly `turnOn`,
    `turnOff`, `setLight`; 300 to `staircaseTimer` with `kind == StateKind.switchKind`, supporting exactly `turnOn`,
    `turnOff`; `hasDimmer` true only for 180, 185, 200, 205, `hasCct` only for 185, 205, `hasRgb` only for 190, 200,
    205; the id-count assertion is updated. `channel_state_test.dart`: two `LightState`s differing only in one of
    `on`, `brightness`, `whiteTemperature`, `hue`, `colorBrightness` are not equal. Rest client with `MockClient`:
    `possibleActions` `SET_RGBW_PARAMETERS` gives `setLight` (`TOGGLE` and `COPY` ignored); a 205 state `{on: true,
    brightness: 60, white_temperature: 50, hue: 120, color_brightness: 80}` gives `LightState` with all five; a 180
    state with `hue` and `white_temperature` keys gives them null (not read); `brightness` 60.0 gives 60; `hue` 360,
    `brightness` 101 and `color_brightness` −1 give null; a string `brightness`, a string `hue` on 190 and a string
    `on` on 180 give `ServerError`; a 300 state `{on: true}` gives `SwitchState(on: true)`.
    `channel_texts_test.dart` (card value line and `tileValueText`): "off"; "on, 60 %" (180, 185); "on, colour 80 %"
    (190); "on, 60 %, colour 80 %" (200, 205); "on, 0 %, colour 80 %" (200 lit by RGB only); "on" when the levels are
    null; "unknown" when `on` is null; staircase timer "on"/"off"/"unknown"; `builtInIcon` is `Icons.lightbulb` for
    the five lights and `Icons.power_settings_new` for 300. `channel_icon_test.dart`: `userIconImageIndex` is 1 for a
    `LightState` that is on, 0 when off or unknown. `pending_tracker_test.dart`: `TurnOn` on a light is confirmed by a
    refresh with `LightState(on: true)`, not by `on: false`; `TurnOff` the reverse. `channel_card_test.dart`: a light
    card offering `turnOn` and `turnOff` shows a `Switch` whose value is `LightState.on`, and toggling it sends
    `TurnOff`/`TurnOn`; a light without `turnOff` in `actions` shows no `Switch`; a staircase timer card shows the
    `Switch` and no chevron.
  - Steps:
    1. `StateKind.light`; `ActionKind.setLight` (no `ChannelAction` yet: T2).
    2. `ChannelFunction`: the six values, `kind`, `supports`, `hasDimmer`, `hasCct`, `hasRgb` (design §5.1).
    3. `LightState` with the five fields and `batteryLevel` in `_fields`.
    4. Adapter: `SET_RGBW_PARAMETERS` → `setLight` in the name map; `_state` for `StateKind.light` as design §5.2
       (`num` truncated to `int`, ranges to null, keys of absent parts not read, wrong types `ServerError`).
    5. `builtInIcon` light case; `tileValueText` light case (design §5.3 value line); `userIconImageIndex` light
       case; card `_control` reads `LightState.on`; `PendingTracker._isOn` matches `LightState.on`.
    6. Live suite `_isKind`: the `StateKind.light` case.
  - Done when: `just check` passes; goldens unchanged (no light in them).

- [x] **T2: `SetLight`, its wire body and its pending match**
  - Traces: design §5.1 Domain (`SetLight`); §5.2 Adapter and use cases (`execute`); §5.5 Pending; §7; threats L1, L8
  - Files: `apps/mobile/lib/domain/entities/channel_action.dart`,
    `apps/mobile/lib/entry/adapters/supla_cloud_rest_client.dart`,
    `apps/mobile/lib/entry/flutter/pending_tracker.dart`, `apps/mobile/test/unit/domain/channel_action_test.dart`,
    `apps/mobile/test/integration/supla_cloud_rest_client_test.dart`,
    `apps/mobile/test/unit/entry/pending_tracker_test.dart`
  - Test first: `channel_action_test.dart`: `SetLight(...).kind` is `setLight`; `SetLight()` with every value null,
    `brightness` −1 or 101, `whiteTemperature` −1 or 101, `colorBrightness` −1 or 101, `hue` −1 or 360, `hue` without
    `colorBrightness`, and `colorBrightness` without `hue` each throw `ArgumentError`; 0, 100 and hue 359 are
    accepted. Rest client with `MockClient`: `SetLight(brightness: 40)` sends
    `{"action":"SET_RGBW_PARAMETERS","brightness":40}`; `SetLight(whiteTemperature: 30)` sends
    `"white_temperature":30` only; `SetLight(hue: 120, colorBrightness: 80)` sends `"hue":120,"color_brightness":80`.
    `pending_tracker_test.dart`: `SetLight(brightness: 40)` is confirmed by `brightness` 38 or 42, not 37 or null;
    `SetLight(whiteTemperature: 30)` likewise on `whiteTemperature`; `SetLight(hue: 1, colorBrightness: 80)` is
    confirmed by hue 359 and 3 with `colorBrightness` 80, not by hue 4, nor by `colorBrightness` 77; a non-light
    state never confirms it.
  - Steps:
    1. `SetLight({int? brightness, int? whiteTemperature, int? hue, int? colorBrightness})`, validating at
       construction (not `const`).
    2. `execute` maps it to `SET_RGBW_PARAMETERS` with `brightness`, `white_temperature`, `hue`, `color_brightness`,
       leaving out nulls.
    3. `_confirms`: every non-null value within 2 of the `LightState` field; hue by circular distance
       `min(d, 360 - d) <= 2`.
  - Done when: `just check` passes; no UI sends `SetLight` yet.

- [x] **T3: Fake cloud and fixtures for lights**
  - Traces: design §5.6 Fake cloud and fixtures; §8 (Fake cloud, Integration); §10 Hand-made fixture entries and the
    sanitiser, Switch card `Switch` (Patrol); §12; ADR-0003; threats L4, L5
  - Files: `packages/supla_fake_cloud/lib/src/sanitiser.dart`, `packages/supla_fake_cloud/lib/src/state.dart`,
    `packages/supla_fake_cloud/fixtures/channels.json`, `packages/supla_fake_cloud/fixtures/states.json`,
    `packages/supla_fake_cloud/test/sanitiser_test.dart`, `packages/supla_fake_cloud/test/server_test.dart`,
    `apps/mobile/test/integration/supla_cloud_rest_client_test.dart`, `apps/mobile/patrol_test/app_test.dart`
  - Test first: `server_test.dart` on the hand-made lights: `SET_RGBW_PARAMETERS` `{brightness: 40}` on 180 → 202 and
    the next states show `brightness` 40, `on` true; `{hue: 200}` alone on 190 → 202 and stored; `{white_temperature:
    30}` on 180 → 202 and not stored; an empty body (only `action`), `{brightness: 101}`, `{hue: 360}`,
    `{brightness: 40.5}` and `{brightness: 40, color: "#ff0000"}` → 400; `{brightness: 0}` on 180 → `on` false;
    `TURN_OFF` on 205 → `on` false, `brightness` and `color_brightness` 0, `white_temperature` 50 and `hue` 120
    unchanged, then `TURN_ON` → `on` true with 60 and 80 again; `TURN_ON` on 300 → `on` true.
    `sanitiser_test.dart`: `addHandmade` appends six channels after the cover entries (180, 185, 190, 200, 205, 300,
    in that order) and leaves the ids of the earlier hand-made entries unchanged; the light states carry
    `connected`, `connectedCode`, `on` and only the keys of their parts; the allow-list keeps `brightness`,
    `white_temperature`, `hue`, `color_brightness`. The two tests that find the covers by position ("add the seven
    covers after the user-icon switch" and "the committed fixtures hold the same hand-made entries", which use
    `made.length - 7` / `- 8`) are re-sliced to the seven entries before the six lights, and the fixture check is
    extended so each of the six light entries (function, `possibleActions` ids and names, state keys and values,
    ignoring ids) must be present in both `channels.json` and `states.json`, not only allowed. Rest client
    against the fake: the five lights load as `StateKind.light` with `setLight` offered and only their parts set;
    300 loads as a switch offering `turnOn`/`turnOff`; `execute` of `SetLight(brightness: 40)` on the 180 completes.
  - Steps:
    1. Sanitiser: `_stateKeys` adds `brightness`, `white_temperature`, `hue`, `color_brightness`; a `_lights()` list
       appended in `addHandmade` after `_covers()`, unconditionally. Lights: type `{'id': 4020, 'name':
       'DIMMERANDRGBLED'}`, `possibleActions` `SET_RGBW_PARAMETERS` 80, `TURN_ON` 60, `TURN_OFF` 70, `TOGGLE` 110,
       `COPY` 10100; names `DIMMER`, `DIMMER_CCT`, `RGBLIGHTING`, `DIMMERANDRGBLIGHTING`, `DIMMER_CCT_AND_RGB`;
       state `connected`, `connectedCode`, `on` true, and by parts `brightness` 60, `white_temperature` 50, `hue` 120,
       `color_brightness` 80. Staircase timer: `STAIRCASETIMER`, type `RELAY`, `possibleActions` `TURN_ON` 60,
       `TURN_OFF` 70, `TOGGLE` 110, `COPY` 10100, state `connected`, `connectedCode`, `on` false.
    2. `CloudState.apply`: `SET_RGBW_PARAMETERS` rules from design §5.6 (1–4 keys from the four, integers in range,
       other keys 400, keys of absent parts accepted and not stored, `on` from the levels); `TURN_OFF`/`TURN_ON` on a
       light store and restore the levels (100 for a level never above 0).
    3. Add the six entries to `fixtures/channels.json` and `fixtures/states.json` by hand, `"_handmade": true`, in the
       existing hand-made location, ids continuing after the highest placeholder ids (channels 72–77, devices
       30–35), captions "Channel `<id>`".
    4. Patrol "sign in, see list, toggle a switch": find a `POWERSWITCH` whose state is off through
       `/api/3/channels?include=state`, reveal its card by key `channel-card-<id>` and tap that card's `Switch`
       (design §10); run `just ux`.
  - Done when: `just check` and `just ux` pass; `git diff` of the fixtures shows only added entries.

- [x] **T4: Light screen**
  - Traces: design §2 G2; §5.4 Light screen; §5.7 Errors; §6 (`ui/hue_track.dart`); threats L1, L9
  - Files: `apps/mobile/lib/entry/flutter/ui/hue_track.dart` (new),
    `apps/mobile/lib/entry/flutter/lights/light_screen.dart` (new),
    `apps/mobile/test/unit/entry/hue_track_test.dart` (new), `apps/mobile/test/widget/light_screen_test.dart` (new)
  - Test first: `hue_track_test.dart`: the gradient's colours at hue 0, 120 and 240 are full-saturation red, green
    and blue, and it covers 0–359. `light_screen_test.dart`, with an in-memory controller as
    `cover_screen_test.dart` uses: a 180 shows only "Brightness"; a 185 adds "White temperature" with "warm" and
    "cold" ends; a 190 shows only "Colour" and "Colour brightness"; a 205 shows all four; each starts at the reported
    value and labels it ("60 %", "50 %", "120°", "80 %"), with the same semantics value text; a null value disables
    its slider and shows "unknown"; the colour sliders are disabled unless both `hue` and `colorBrightness` are known;
    releasing the brightness slider at a new value sends exactly one `SetLight(brightness: v)`; releasing a colour
    slider sends one `SetLight(hue: h, colorBrightness: c)` with the other value from the screen; dragging without
    release sends nothing, and releasing at the reported value sends nothing; the screen's `Switch` sends
    `TurnOn`/`TurnOff`, and is absent unless the channel offers both `turnOn` and `turnOff`; the sliders carry the
    semantics labels "Brightness", "White temperature", "Colour" and "Colour brightness"; a new reported brightness
    resets the brightness slider but not a moved white-temperature slider; pending, "Not confirmed by the device",
    the action error and `ErrorBanner` show; offline disables the `Switch` and every slider.
  - Steps:
    1. `hueTrack` gradient helper in `ui/hue_track.dart`.
    2. `LightScreen` with `ChannelScreenState`, following `covers/cover_screen.dart` (per-slider chosen and seen
       values), sending through `list.act` in `onChangeEnd`.
    3. Keys: `brightness-slider`, `white-temperature-slider`, `hue-slider`, `colour-brightness-slider`,
       `light-switch`.
  - Done when: `just check` passes.

- [x] **T5: Open the light screen from the card**
  - Traces: design §5.3 Card and list (`onOpenLight`, tap, chevron); §6 Entry / Config
  - Files: `apps/mobile/lib/entry/flutter/ui/channel_card.dart`,
    `apps/mobile/lib/entry/flutter/channels/channel_list_screen.dart`, `apps/mobile/lib/entry/config/app.dart`,
    `apps/mobile/test/widget/channel_card_test.dart`, `apps/mobile/test/widget/channel_list_screen_test.dart`,
    `apps/mobile/test/widget/app_test.dart`, `apps/mobile/test/goldens/screens_golden_test.dart`
  - Test first: `channel_card_test.dart`: a light card offering `setLight` calls `onOpenLight` on tap and shows the
    chevron next to its `Switch`; without `setLight` it has no tap and no chevron; a card built without
    `onOpenLight` has no tap. `channel_list_screen_test.dart`: tapping a light card calls `onOpenLight`.
    `app_test.dart`: tapping a light card pushes `LightScreen`.
  - Steps:
    1. Optional `VoidCallback? onOpenLight` on `ChannelCard`, and `void Function(Channel)? onOpenLight` on
       `ChannelListScreen`, as `onOpenCover` is on each.
    2. `_onTap` for `LightState` when `setLight` is offered.
    3. Wire `app.dart` to push `LightScreen`.
    4. Pass `onOpenLight` in `screens_golden_test.dart`'s `ChannelListScreen` (no light in the goldens yet, so the
       images do not change).
  - Done when: `just check` passes and `just goldens` shows no diff.

- [x] **T6: Goldens, Patrol and docs**
  - Traces: design §2 G4, G5; §8 Testing approach (Golden, UX, Live); §10 CLAUDE.md line; threats L6
  - Files: `apps/mobile/test/goldens/screens_golden_test.dart`, `apps/mobile/test/goldens/goldens/ci/` (images),
    `apps/mobile/patrol_test/app_test.dart`, `CLAUDE.md`, `docs/sdd/evidence/lighting-controls/ux-live.md` (new)
  - Test first: goldens of the light screen for a 180 and a 205, light and dark, and a 205 light card added to the
    existing `list` golden's `_listChannels` (made-up data; the `list` images change and are regenerated, the canvas
    grown if needed). Patrol "set a light's brightness": opens the hand-made `DIMMER_CCT_AND_RGB` (found by function
    through `/api/3/channels`), drags the brightness slider, and checks that `_control/actions` records one
    `SET_RGBW_PARAMETERS` for that channel and that "pending" clears. Patrol "switch a light off from its card":
    finds the hand-made `DIMMER` by function through `/api/3/channels`, reveals its card by key `channel-card-<id>`,
    taps that card's `Switch`, and checks a `TURN_OFF` is recorded for it and the light reports off.
  - Steps:
    1. Goldens; `just goldens`.
    2. Patrol tests; run `just ux`.
    3. Run `just live` (unchanged suite: `STOP` only on the safe shutter) to confirm the adapter still parses the
       real account.
    4. CLAUDE.md "Supla Cloud facts": a line "Lights (180, 185, 190, 200, 205) use `TURN_ON`/`TURN_OFF` and
       `SET_RGBW_PARAMETERS` (`brightness`, `white_temperature` 0–100, `hue` 0–359 with `color_brightness` 0–100);
       the staircase timer (300) is a switch."
    5. Evidence file: `just ux` and `just live` results (pass counts, no ids or captions).
  - Done when: `just check`, `just ux` and `just live` pass; evidence committed.

- [x] **T7: Light screen sliders ask `offers(setLight)`**
  - Traces: feature review; design §5.4 Light screen; ADR-0012
  - Files: `apps/mobile/lib/entry/flutter/lights/light_screen.dart`, `apps/mobile/test/widget/light_screen_test.dart`
  - Test first: `light_screen_test.dart`: a 205 light whose `actions` hold `turnOn` and `turnOff` but not `setLight`
    has all four sliders disabled (and its `Switch` still enabled); one with `setLight` keeps them enabled as today.
  - Steps:
    1. A shared `canSet` (`online` and `channel.offers(ActionKind.setLight)`) used by the `enabled:` of all four
       sliders, together with each slider's known-value rule.
    2. Remove the comment "Sends the released value unless it is the reported one.", which restates the code.
  - Done when: `just check` passes.

- [x] **T8: Keep three comments true**
  - Traces: feature review
  - Files: `packages/supla_fake_cloud/lib/src/sanitiser.dart`, `apps/mobile/lib/entry/flutter/pending_tracker.dart`,
    `packages/supla_fake_cloud/lib/src/state.dart`
  - Test first: none (comments only); `just check` must still pass.
  - Steps:
    1. `sanitiser.dart` `_covers()` comment "Cover functions no account channel has; always added, last." no longer
       holds (the lights come after them): say they are always added, after the user-icon switch.
    2. `pending_tracker.dart` class doc "shared by the channel list and the thermostat screen": say it is shared by
       the channel list and every channel screen.
    3. `state.dart` `_turn` comment "Off reports the brightness levels as 0; on restores the last ones." restates the
       code: replace it with the constraint it leaves out (a level never above 0 is restored as 100), or drop it.
  - Done when: `just check` passes.

- [x] **T9: Move the hue slider's transparent track colours into `ui/`**
  - Traces: consistency review; design §5.4, §6 (`ui/hue_track.dart`); ADR-0010
  - Files: `apps/mobile/lib/entry/flutter/ui/hue_track.dart`, `apps/mobile/lib/entry/flutter/lights/light_screen.dart`,
    `apps/mobile/test/unit/entry/hue_track_test.dart`
  - Test first: `hue_track_test.dart`: the hue slider theme helper in `ui/hue_track.dart`, given a base
    `SliderThemeData`, returns one whose active and inactive track colours (and the other colours the screen now
    sets) are transparent, and keeps the base thumb colour.
  - Steps:
    1. A helper in `ui/hue_track.dart` (for example `hueSliderTheme(SliderThemeData base)`) that holds the
       `Colors.transparent` values `light_screen.dart` sets today.
    2. `light_screen.dart` uses it, so no colour literal is left outside `ui/` (ADR-0010 Decision: "no colour literal
       outside `ui/`").
  - Done when: `just check` passes and `just goldens` shows no diff.

- [x] **T10: ADR-0010's list of `ui/` files** — not annotated: ADR
  - Traces: consistency review
  - Files: none
  - Test first: none
  - Steps: ADR-0010 Decision says "The app's look lives in `apps/mobile/lib/entry/flutter/ui/`: `theme.dart` (…),
    `temperature_tint.dart` (…), `channel_card.dart` (…), `temperature_dial.dart` (…) and `channel_screen.dart` (…)."
    What holds now: `ui/` also holds `hue_track.dart`, the hue gradient and slider theme for the light screen's colour
    slider (lighting-controls design §6). An accepted ADR is not annotated; this task is the record.

Feature review: PASS — e8ff5e0
Consistency review: PASS — 08f097b
