# Review — scenes-groups-schedules

Status: open
Reads: docs/sdd/plan/scenes-groups-schedules.md

## Departures

- T1
  - Planned: "`GroupSummary`, computed from the members (`summary` getter), with four fields" (design §5.1, traced by
    T1)
  - Done: `GroupSummary` also carries `word` ("on", "closed", or null for kinds with no value), which
    `groupSummaryText(GroupSummary)` reads; `word` is non-null whenever `known` > 0.
  - Why: the word depends on the state kind, which the summary already decides; no behaviour changes. The plan-sync
    hook also did not read T1's multi-line `Files:` list, so the files are listed here.
  - Files: `apps/mobile/lib/domain/entities/scene.dart`, `apps/mobile/lib/domain/entities/channel_group.dart`,
    `apps/mobile/lib/domain/repositories/scene_repository.dart`,
    `apps/mobile/lib/domain/repositories/channel_group_repository.dart`, `apps/mobile/lib/entry/flutter/channel_texts.dart`,
    `apps/mobile/test/unit/domain/scene_test.dart`, `apps/mobile/test/unit/domain/channel_group_test.dart`,
    `apps/mobile/test/unit/entry/channel_texts_test.dart`
- T2
  - Planned: the files in T2's multi-line `Files:` list.
  - Done: those files, as planned. The use cases take the whole `Scene` or `ChannelGroup` (not an id), so they can check
    `canRun`, `canStop` and `offers` before any request.
  - Why: this is a plan-sync tooling issue: the hook did not read T2's multi-line `Files:` list. The use-case
    signatures follow from the refusal rule in design §5.1.
  - Files: `apps/mobile/lib/use_cases/list_scenes.dart`, `apps/mobile/lib/use_cases/run_scene.dart`, `apps/mobile/lib/use_cases/interrupt_scene.dart`, `apps/mobile/lib/use_cases/list_channel_groups.dart`, `apps/mobile/lib/use_cases/execute_group_action.dart`, `apps/mobile/lib/use_cases/load_user_icons.dart`, `apps/mobile/lib/entry/flutter/channels/channel_list_controller.dart`, `apps/mobile/test/unit/use_cases/fake_scene_repository.dart`, `apps/mobile/test/unit/use_cases/fake_channel_group_repository.dart`, `apps/mobile/test/unit/use_cases/run_scene_test.dart`, `apps/mobile/test/unit/use_cases/interrupt_scene_test.dart`, `apps/mobile/test/unit/use_cases/list_scenes_test.dart`, `apps/mobile/test/unit/use_cases/list_channel_groups_test.dart`, `apps/mobile/test/unit/use_cases/execute_group_action_test.dart`, `apps/mobile/test/unit/use_cases/load_user_icons_test.dart`, `apps/mobile/test/unit/entry/channel_list_controller_test.dart`
- T3
  - Planned: the files in T3's multi-line `Files:` list.
  - Done: those files, as planned. `sign_in_screen_test.dart` also scrolls to "Confirm and sign in" before tapping,
    because the longer hint pushes the button off the test surface.
  - Why: this is a plan-sync tooling issue: the hook did not read T3's multi-line `Files:` list.
  - Files: `apps/mobile/README.md`, `apps/mobile/lib/entry/flutter/sign_in/sign_in_screen.dart`, `apps/mobile/lib/use_cases/save_access_token.dart`, `apps/mobile/test/goldens/goldens/ci/sign_in.png`, `apps/mobile/test/unit/use_cases/check_saved_token_test.dart`, `apps/mobile/test/unit/use_cases/save_access_token_test.dart`, `apps/mobile/test/unit/use_cases/sign_in_with_password_test.dart`, `apps/mobile/test/widget/app_test.dart`, `apps/mobile/test/widget/sign_in_screen_test.dart`, `packages/supla_fake_cloud/fixtures/token_info.json`, `packages/supla_fake_cloud/lib/src/sanitiser.dart`, `packages/supla_fake_cloud/lib/src/server.dart`, `packages/supla_fake_cloud/test/sanitiser_test.dart`, `packages/supla_fake_cloud/test/server_test.dart`

## Findings

- T1 code review 1 · Minor 1 — `GroupSummary` has a fifth field `word` not in design §5.1; nullable, safe only because `known` > 0 implies non-null (channel_group.dart:20-33) — noted, not fixed: recorded as a T1 departure
- T1 code review 1 · Minor 2 — the T1 departure recorded a plan-sync denial, not the `word` field — fixed in T1
- T1 code review 1 · Minor 3 — no test for a shutter with null `shutPercent` or a valve with null `closed` left out of `known` (channel_group_test.dart) — noted, not fixed: the rule is shared and covered by the switch case
- T2 code review 1 · Minor 1 — no test for `ListScenes`/`ListChannelGroups` passing a domain error through — noted, not fixed: already covered in list_scenes_test.dart:37 and list_channel_groups_test.dart:30
- T2 code review 1 · Minor 2 — `ActionRejected` wording differs per use case (run_scene.dart:13, interrupt_scene.dart:13, execute_group_action.dart:14) — noted, not fixed: checked against the cards in T10–T12
- T3 code review 1 · Minor 1 — apps/mobile/README.md:10 is 166 characters, neighbours wrap at 120 — noted, not fixed: cosmetic, the README has no wrap check
- T3 code review 1 · Minor 2 — the eight-scope string is one long literal in sanitiser.dart:8 and sanitiser_test.dart:198 — noted, not fixed: style only
- T3 code review 1 · Minor 3 — live test name still says "four required scopes" (test/live/supla_cloud_live_test.dart:42) — noted, not fixed: T15 replaces that test

## Summary

—
