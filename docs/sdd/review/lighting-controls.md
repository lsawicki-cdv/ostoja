# Review — lighting-controls

Status: done
Reads: docs/sdd/plan/lighting-controls.md

## Departures

- T1
  - Planned: the `Files:` line of T1, wrapped over several lines
  - Done: all listed files changed as planned; none outside the list
  - Why: the plan-sync hook reads only the first path of the wrapped `Files:` line and denies the others
  - Files: `apps/mobile/lib/domain/entities/channel_function.dart`, `apps/mobile/lib/domain/entities/channel_state.dart`, `apps/mobile/lib/entry/adapters/supla_cloud_rest_client.dart`, `apps/mobile/lib/entry/flutter/channel_texts.dart`, `apps/mobile/lib/entry/flutter/icons/channel_icon.dart`, `apps/mobile/lib/entry/flutter/pending_tracker.dart`, `apps/mobile/test/integration/supla_cloud_rest_client_test.dart`, `apps/mobile/test/live/supla_cloud_live_test.dart`, `apps/mobile/test/unit/domain/channel_function_test.dart`, `apps/mobile/test/unit/domain/channel_state_test.dart`, `apps/mobile/test/unit/entry/channel_icon_test.dart`, `apps/mobile/test/unit/entry/channel_texts_test.dart`, `apps/mobile/test/unit/entry/pending_tracker_test.dart`, `apps/mobile/test/widget/channel_card_test.dart`
- T3
  - Planned: the `Files:` line of T3, wrapped over several lines
  - Done: all listed files changed as planned; none outside the list
  - Why: the plan-sync hook reads only the first path of the wrapped `Files:` line and denies the others
  - Files: `packages/supla_fake_cloud/lib/src/sanitiser.dart`, `packages/supla_fake_cloud/lib/src/state.dart`, `packages/supla_fake_cloud/fixtures/channels.json`, `packages/supla_fake_cloud/fixtures/states.json`, `packages/supla_fake_cloud/test/sanitiser_test.dart`, `packages/supla_fake_cloud/test/server_test.dart`, `apps/mobile/test/integration/supla_cloud_rest_client_test.dart`, `apps/mobile/patrol_test/app_test.dart`
- T4
  - Planned: the `Files:` line of T4, wrapped over several lines
  - Done: all listed files changed as planned; none outside the list
  - Why: the plan-sync hook reads only the first path of the wrapped `Files:` line and denies the others
  - Files: `apps/mobile/lib/entry/flutter/lights/light_screen.dart`, `apps/mobile/test/unit/entry/hue_track_test.dart`, `apps/mobile/test/widget/light_screen_test.dart`
- T5
  - Planned: the `Files:` line of T5, wrapped over several lines
  - Done: all listed files changed as planned; none outside the list
  - Why: the plan-sync hook reads only the first path of the wrapped `Files:` line and denies the others
  - Files: `apps/mobile/lib/entry/flutter/ui/channel_card.dart`, `apps/mobile/lib/entry/flutter/channels/channel_list_screen.dart`, `apps/mobile/lib/entry/config/app.dart`, `apps/mobile/test/widget/channel_card_test.dart`, `apps/mobile/test/widget/channel_list_screen_test.dart`, `apps/mobile/test/widget/app_test.dart`, `apps/mobile/test/goldens/screens_golden_test.dart`
- T6
  - Planned: the `Files:` line of T6, wrapped over several lines
  - Done: all listed files changed as planned; none outside the list
  - Why: the plan-sync hook reads only the first path of the wrapped `Files:` line and denies the others
  - Files: `CLAUDE.md`, `apps/mobile/patrol_test/app_test.dart`, `apps/mobile/test/goldens/goldens/ci/light.png`, `apps/mobile/test/goldens/goldens/ci/list.png`, `docs/sdd/evidence/lighting-controls/ux-live.md`

## Findings

- T1 code review 1 · Minor 1 — `_light` in `supla_cloud_rest_client.dart` gets `ServerError` for non-numeric levels only through the generic TypeError catch around `_state` — noted, not fixed: the catch is the existing parsing rule and the planned `ServerError` tests pass
- T1 code review 1 · Minor 2 — `formatLight` in `channel_texts.dart` guards on `hasDimmer`/`hasRgb` though `_light` already nulls absent parts — noted, not fixed: harmless, matches the design's "levels the function has"
- T2 code review 1 · Minor 1 — `pending_tracker.dart` uses `_shutTolerance` for the light 2-point tolerance, a shutter-sounding name — noted, not fixed: same value by design §5.5, naming only
- T2 code review 1 · Minor 2 — `pending_tracker.dart` `SetLight()` case casts `c.state as LightState` instead of binding the pattern — noted, not fixed: style only
- T4 code review 1 · Minor 1 — `light_screen.dart` uses `Colors.transparent` for the hue slider track, a colour literal outside `ui/` (ADR-0010) — fixed in T9
- T4 code review 1 · Minor 2 — `light_screen.dart` gradient padding 24 and height 4 are hard-coded to line up with the Slider track — noted, not fixed: the T6 light-screen goldens show the alignment
- T4 code review 1 · Minor 3 — `light_screen.dart` comment "Sends the released value unless it is the reported one." restates the code — fixed in T7
- T4 code review 1 · Minor 4 — the hue-track tests were not run red first — noted, not fixed: process only; both tests check behaviour the code has
- T6 code review 1 · Minor 1 — `screens_golden_test.dart` light golden canvas 760 high leaves about 60% of `light.png` empty — noted, not fixed: the images show every slider and nothing is clipped
- T6 code review 1 · Minor 2 — `patrol_test/app_test.dart` "set a light's brightness" drags a fixed `Offset(-60, 0)` — noted, not fixed: the test asserts the recorded action and pending clearing, and passes on the project emulator
- feature review 1 · Important 1 — `light_screen.dart` sliders never ask `channel.offers(ActionKind.setLight)` (ADR-0012), unlike `cover_screen.dart` — added as T7
- feature review 1 · Important 2 — `light_screen.dart` comment "Sends the released value unless it is the reported one." restates the code (T4 Minor 3) — added as T7
- feature review 1 · Minor 1 — `_slider` and the pending/error tail are duplicated between `light_screen.dart` and `cover_screen.dart` — noted, not fixed: a shared labelled-slider widget is a refactor of cover-controls code beyond this design
- feature review 1 · Minor 2 — `pending_tracker.dart` still reuses `_shutTolerance` and casts `c.state as LightState` (T2 Minors 1, 2) — noted, not fixed: naming and style only
- feature review 1 · Minor 3 — `pending_tracker.dart` class doc says it is shared by the list and the thermostat screen only — added as T8
- feature review 1 · Minor 4 — `light_screen.dart` hue gradient looks the same when the colour slider is disabled — noted, not fixed: the thumb shows the disabled state; no design rule for the track
- feature review 1 · Minor 5 — `state.dart` `_turn` creates an empty `_lastLevels` entry for every switch toggle — noted, not fixed: harmless, cleared on reset
- feature review 1 · Minor 6 — Patrol "set a light's brightness" does not assert the body holds only `brightness` (see T6 Minor 2) — noted, not fixed: the widget and integration tests cover the body
- feature review 2 · Important 1 — `sanitiser.dart:204` comment says the covers are added last, but the lights now follow them — added as T8
- feature review 2 · Important 2 — `pending_tracker.dart:12` class doc still names only the list and the thermostat screen (feature review 1 Minor 3, raised again; engineer chose to fix) — added as T8
- feature review 2 · Minor 1 — `state.dart` `_turn` comment restates the code and leaves out the 100 rule — added as T8
- branch check 1 · Important 1 — `light_screen.dart` sets `Colors.transparent` outside `ui/`, which makes ADR-0010's "no colour literal outside `ui/`" false (T4 Minor 1 raised again) — added as T9
- branch check 1 · Important 2 — ADR-0010 Decision's list of `ui/` files lacks `hue_track.dart` — added as T10, not annotated: ADR
- branch check 1 · Minor 1 — design §6 and the `hue_track.dart` comment call it the only non-theme colours while `light_screen.dart` holds `Colors.transparent` — added as T9
- branch check 1 · Minor 2 — ADR-0003 Consequences "the live suite catches drift between the fake and the real cloud" does not reach the hand-made lights — noted, not fixed: stated in design §10 and §11's ADR-0003 row; the gap predates this feature
- branch check 2 · Minor 1 — `ui/hue_track.dart` `hueColor` doc says its colours are the only ones outside the theme besides the temperature scale, while `hueSliderTheme` in the same file adds transparent ones — noted, not fixed: every literal is inside `ui/`, so ADR-0010 holds; wording only

## Summary

Built the lighting controls: dimmer (180), CCT dimmer (185), RGB (190), dimmer and RGB (200) and CCT dimmer and RGB
(205) as a new light kind with `LightState`, and the staircase timer (300) as a switch. Light cards keep their on/off
`Switch`, show "on, 60 %, colour 80 %"-style value lines and open a light screen with brightness, white temperature,
colour (hue) and colour brightness sliders that send one `SET_RGBW_PARAMETERS` on release. Pending clears within 2
points (hue wrapping at 359–0). The fake cloud gained six hand-made channels and the light rules; Patrol gained two
light tests and "toggle a switch" now finds the power switch by function. Feature review needed T7 (sliders ask
`offers(setLight)`) and T8 (stale comments); the branch check needed T9 (transparent slider colours moved into `ui/`)
and T10 (ADR-0010's `ui/` list, recorded only). A reviewer should look first at `lights/light_screen.dart` (send on
release, slider reset), `supla_cloud_rest_client.dart` `_light` (parsing and ranges) and the fake's
`SET_RGBW_PARAMETERS` rules in `state.dart`, which rest on research only (threat L4).
