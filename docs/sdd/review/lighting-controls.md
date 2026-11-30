# Review — lighting-controls

Status: open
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
- T4 code review 1 · Minor 1 — `light_screen.dart` uses `Colors.transparent` for the hue slider track, a colour literal outside `ui/` (ADR-0010) — noted, not fixed: not a visible colour; the only visible non-theme colours are in `ui/hue_track.dart`
- T4 code review 1 · Minor 2 — `light_screen.dart` gradient padding 24 and height 4 are hard-coded to line up with the Slider track — noted, not fixed: the T6 light-screen goldens show the alignment
- T4 code review 1 · Minor 3 — `light_screen.dart` comment "Sends the released value unless it is the reported one." restates the code — noted, not fixed: wording only
- T4 code review 1 · Minor 4 — the hue-track tests were not run red first — noted, not fixed: process only; both tests check behaviour the code has
- T6 code review 1 · Minor 1 — `screens_golden_test.dart` light golden canvas 760 high leaves about 60% of `light.png` empty — noted, not fixed: the images show every slider and nothing is clipped
- T6 code review 1 · Minor 2 — `patrol_test/app_test.dart` "set a light's brightness" drags a fixed `Offset(-60, 0)` — noted, not fixed: the test asserts the recorded action and pending clearing, and passes on the project emulator

## Summary

—
