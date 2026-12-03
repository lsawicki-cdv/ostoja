# Review — open-close-controls

Status: open
Reads: docs/sdd/plan/open-close-controls.md

## Departures

- T1 (hook)
  - Planned: the T1 `Files:` line, wrapped over several lines, lists these files
  - Done: all of them are changed as planned; none is outside the plan
  - Why: the plan-sync hook reads only the first path of a wrapped `Files:` line
  - Files: `apps/mobile/lib/domain/entities/channel_action.dart`, `apps/mobile/lib/entry/adapters/supla_cloud_rest_client.dart`, `apps/mobile/lib/entry/flutter/pending_tracker.dart`, `apps/mobile/test/unit/domain/channel_action_test.dart`, `apps/mobile/test/unit/entry/pending_tracker_test.dart`, `apps/mobile/test/integration/supla_cloud_rest_client_test.dart`
- T2 (hook)
  - Planned: the T2 `Files:` line, wrapped over several lines, lists these files
  - Done: all of them are changed as planned; none is outside the plan
  - Why: the plan-sync hook reads only the first path of a wrapped `Files:` line
  - Files: `apps/mobile/lib/domain/entities/channel_state.dart`, `apps/mobile/lib/domain/entities/state_kind.dart`, `apps/mobile/lib/entry/flutter/channel_texts.dart`, `apps/mobile/lib/entry/flutter/icons/channel_icon.dart`, `apps/mobile/lib/entry/flutter/ui/channel_card.dart`, `apps/mobile/test/live/supla_cloud_live_test.dart`, `apps/mobile/test/unit/domain/channel_function_test.dart`, `apps/mobile/test/unit/domain/channel_state_test.dart`, `apps/mobile/test/unit/entry/channel_icon_test.dart`, `apps/mobile/test/unit/entry/channel_texts_test.dart`, `apps/mobile/test/widget/channel_card_test.dart`
- T3 (hook)
  - Planned: the T3 `Files:` line, wrapped over several lines, lists these files
  - Done: all of them are changed as planned; none is outside the plan
  - Why: the plan-sync hook reads only the first path of a wrapped `Files:` line
  - Files: `apps/mobile/lib/entry/flutter/channels/channel_list_screen.dart`, `apps/mobile/lib/entry/flutter/covers/cover_screen.dart`, `apps/mobile/lib/entry/flutter/lights/light_screen.dart`, `apps/mobile/lib/entry/flutter/thermostat/thermostat_screen.dart`, `apps/mobile/test/widget/channel_list_screen_test.dart`, `apps/mobile/test/widget/confirm_action_test.dart`, `apps/mobile/test/widget/cover_screen_test.dart`

## Findings

- T1 code review 1 · Minor 1 — the implementer did not observe the tests fail before the code; the new kinds and
  classes would not compile without the change, so red is implied — noted, not fixed: no effect on the result
- T1 code review 1 · Minor 2 — `pending_tracker_test.dart` puts the `BinaryState` on a `powerSwitch` channel, as the
  task says; the valve rule is tested in T2 — noted, not fixed: matches the task text
- T2 code review 1 · Minor 1 — `channel_texts.dart` valve `cardSecondary` uses a nested ternary chain that would read
  more simply as an if-chain; it is correct — noted, not fixed: style only

## Summary

—
