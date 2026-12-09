# Review — scenes-groups-schedules

Status: done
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
- T4
  - Planned: "`SuplaCloudRestClient` (… implements `SceneRepository` and `ChannelGroupRepository` …)" (design §5.2, T4)
  - Done: `SuplaCloudRestClient` keeps the HTTP code as private methods. Two small private wrapper classes in the same
    file implement `SceneRepository` and `ChannelGroupRepository` over the one client, and the client exposes them as
    `scenes` and `groups`. `CloudClient.scenes` and `.groups` (T13) take those views. The scene 409 text comes from a
    `conflictMessage` argument of `_send`.
  - Why: the three ports each declare `execute`, and Dart has no overloading, so one class cannot implement them all.
    The plan-sync hook also did not read T4's multi-line `Files:` list.
  - Files: `apps/mobile/lib/entry/adapters/supla_cloud_rest_client.dart`, `apps/mobile/test/integration/supla_cloud_scenes_groups_test.dart`
- T5
  - Planned: the files in T5's multi-line `Files:` list; the hand-made member channels are appended so that existing
    `firstWhere` lookups do not change.
  - Done: those files, and two existing tests that assumed one hand-made valve now take the first one (`.first`,
    `firstWhere`), because the valve group adds two more hand-made valves (the change in `apps/mobile/test/integration/supla_cloud_rest_client_test.dart` is outside the plan's Files). In `sanitiser_test.dart` the hand-made
    positional tests skip the group members, and the committed-fixtures test counts one more valve-shaped entry.
  - Why: a `.single` over hand-made valves cannot hold with the valve group the plan requires. This is also a
    plan-sync tooling issue: the hook did not read T5's multi-line `Files:` list.
  - Files: `packages/supla_fake_cloud/lib/src/sanitiser.dart`, `packages/supla_fake_cloud/bin/record.dart`, `packages/supla_fake_cloud/fixtures/channels.json`, `packages/supla_fake_cloud/fixtures/states.json`, `packages/supla_fake_cloud/fixtures/scenes.json`, `packages/supla_fake_cloud/fixtures/channel_groups.json`, `packages/supla_fake_cloud/test/sanitiser_test.dart`, `packages/supla_fake_cloud/test/server_test.dart`, `apps/mobile/test/integration/supla_cloud_rest_client_test.dart`
- T6
  - Planned: the files in T6's multi-line `Files:` list.
  - Done: those files, as planned.
  - Why: this is a plan-sync tooling issue: the hook did not read T6's multi-line `Files:` list.
  - Files: `packages/supla_fake_cloud/lib/src/server.dart`, `packages/supla_fake_cloud/lib/src/state.dart`, `packages/supla_fake_cloud/test/server_test.dart`, `packages/supla_fake_cloud/README.md`
- T7
  - Planned: the file in T7's multi-line `Files:` list.
  - Done: that file, as planned. No mismatch was found, so no client or fake-cloud code changed.
  - Why: this is a plan-sync tooling issue: the hook did not read T7's multi-line `Files:` list.
  - Files: `apps/mobile/test/integration/scenes_groups_fake_cloud_test.dart`
- T8
  - Planned: the files in T8's multi-line `Files:` list.
  - Done: those files, as planned.
  - Why: this is a plan-sync tooling issue: the hook did not read T8's multi-line `Files:` list.
  - Files: `apps/mobile/lib/entry/flutter/poll_controller.dart`, `apps/mobile/lib/entry/flutter/ui/confirm_action.dart`, `apps/mobile/test/unit/entry/poll_controller_test.dart`, `apps/mobile/test/widget/confirm_action_test.dart`
- T9
  - Planned: the files in T9's multi-line `Files:` list.
  - Done: those files, as planned.
  - Why: this is a plan-sync tooling issue: the hook did not read T9's multi-line `Files:` list.
  - Files: `apps/mobile/lib/entry/flutter/pending_tracker.dart`, `apps/mobile/test/unit/entry/pending_tracker_test.dart`
- T10
  - Planned: the files in T10's multi-line `Files:` list.
  - Done: those files, as planned.
  - Why: this is a plan-sync tooling issue: the hook did not read T10's multi-line `Files:` list.
  - Files: `apps/mobile/lib/entry/flutter/scenes/scene_list_controller.dart`, `apps/mobile/lib/entry/flutter/groups/group_list_controller.dart`, `apps/mobile/test/unit/entry/scene_list_controller_test.dart`, `apps/mobile/test/unit/entry/group_list_controller_test.dart`
- T11
  - Planned: the files in T11's multi-line `Files:` list.
  - Done: those files, as planned. `UserIconImage` takes a nullable icon and returns the fallback when it is null or
    has no images, so `ChannelIcon` and the scene card share one path.
  - Why: this is a plan-sync tooling issue: the hook did not read T11's multi-line `Files:` list.
  - Files: `apps/mobile/lib/entry/flutter/ui/scene_card.dart`, `apps/mobile/lib/entry/flutter/ui/scene_countdown.dart`, `apps/mobile/lib/entry/flutter/scenes/scene_list_screen.dart`, `apps/mobile/test/widget/scene_list_screen_test.dart`, `apps/mobile/lib/entry/flutter/icons/channel_icon.dart`, `apps/mobile/lib/entry/flutter/ui/channel_card.dart`, `apps/mobile/test/widget/accessibility_test.dart`, `apps/mobile/test/goldens/screens_golden_test.dart`, `apps/mobile/test/goldens/goldens/ci/scene_card.png`, `apps/mobile/test/goldens/goldens/ci/scenes.png`
- T12
  - Planned: the files in T12's multi-line `Files:` list.
  - Done: those files, as planned. The pending line is a public `PendingLine(status)` in `channel_card.dart`, used by
    `ChannelCard` and `GroupCard`. The location-grouping code of the scene screen is copied, not shared.
  - Why: this is a plan-sync tooling issue: the hook did not read T12's multi-line `Files:` list.
  - Files: `apps/mobile/lib/entry/flutter/ui/group_card.dart`, `apps/mobile/lib/entry/flutter/groups/group_list_screen.dart`, `apps/mobile/lib/entry/flutter/ui/channel_card.dart`, `apps/mobile/test/widget/group_list_screen_test.dart`, `apps/mobile/test/widget/accessibility_test.dart`, `apps/mobile/test/goldens/screens_golden_test.dart`, `apps/mobile/test/goldens/goldens/ci/group_card.png`, `apps/mobile/test/goldens/goldens/ci/groups.png`
- T13
  - Planned: the files in T13's multi-line `Files:` list; `HomeScreen` holds the three tab screens.
  - Done: those files, as planned. `HomeScreen` takes the three built tab widgets and their three `PollController`s
    (not the controllers), so it owns no use cases. It wraps each tab in `TickerMode`, because `IndexedStack` keeps
    hidden tabs' tickers (the loading spinners) running and `pumpAndSettle` never ends. The goldens are one file per
    selected tab (`home_channels`, `home_groups`, `home_scenes`), light and dark side by side.
  - Why: this is a plan-sync tooling issue: the hook did not read T13's multi-line `Files:` list.
  - Files: `apps/mobile/lib/entry/flutter/home/home_screen.dart`, `apps/mobile/lib/entry/config/app.dart`, `apps/mobile/test/widget/app_test.dart`, `apps/mobile/test/widget/home_screen_test.dart`, `apps/mobile/test/widget/accessibility_test.dart`, `apps/mobile/test/goldens/screens_golden_test.dart`, `apps/mobile/test/goldens/goldens/ci/home_channels.png`, `apps/mobile/test/goldens/goldens/ci/home_groups.png`, `apps/mobile/test/goldens/goldens/ci/home_scenes.png`
- T15
  - Planned: the files in T15's multi-line `Files:` list.
  - Done: those files, as planned. The live scene and group tests go through `client.scenes` and `client.groups`. Group
    members of an `unsupported` function are skipped. The live run had 10 passed and 2 skipped; the web-app labels
    matched §12, so the sign-in hint did not change.
  - Why: this is a plan-sync tooling issue: the hook did not read T15's multi-line `Files:` list.
  - Files: `apps/mobile/test/live/supla_cloud_live_test.dart`, `docs/development-setup.md`, `docs/sdd/evidence/scenes-groups-schedules/live.md`
- T16
  - Planned: design §5.11's CLAUDE.md, README and roadmap edits.
  - Done: those edits, and the `just live` bullet in CLAUDE.md now says to run `(source ~/.config/ostoja.env; just
    live)` because the recipe does not read the file.
  - Why: found in T15, CLAUDE.md wrongly said the recipe sources the file; the change is outside §5.11's list.
  - Files: `CLAUDE.md`, `README.md`, `docs/roadmap.md`

## Findings

- T1 code review 1 · Minor 1 — `GroupSummary` has a fifth field `word` not in design §5.1; nullable, safe only because `known` > 0 implies non-null (channel_group.dart:20-33) — noted, not fixed: recorded as a T1 departure
- T1 code review 1 · Minor 2 — the T1 departure recorded a plan-sync denial, not the `word` field — fixed in T1
- T1 code review 1 · Minor 3 — no test for a shutter with null `shutPercent` or a valve with null `closed` left out of `known` (channel_group_test.dart) — noted, not fixed: the rule is shared and covered by the switch case
- T2 code review 1 · Minor 1 — no test for `ListScenes`/`ListChannelGroups` passing a domain error through — noted, not fixed: already covered in list_scenes_test.dart:37 and list_channel_groups_test.dart:30
- T2 code review 1 · Minor 2 — `ActionRejected` wording differs per use case (run_scene.dart:13, interrupt_scene.dart:13, execute_group_action.dart:14) — noted, not fixed: checked against the cards in T10–T12
- T3 code review 1 · Minor 1 — apps/mobile/README.md:10 is 166 characters, neighbours wrap at 120 — noted, not fixed: cosmetic, the README has no wrap check
- T3 code review 1 · Minor 2 — the eight-scope string is one long literal in sanitiser.dart:8 and sanitiser_test.dart:198 — noted, not fixed: style only
- T3 code review 1 · Minor 3 — live test name still says "four required scopes" (test/live/supla_cloud_live_test.dart:42) — noted, not fixed: T15 replaces that test
- T4 code review 1 · Minor 1 — `_scene` and `_group` hard-cast `caption`, `userIconId`, `altIcon`, `enabled`, `functionId`, so one wrongly typed field makes the whole list `ServerError` instead of dropping that entry (supla_cloud_rest_client.dart ~165-250) — noted, not fixed: fail-safe, and the channel parser treats wrong types the same way; the design's dropped cases (bad id, no location) are met
- T4 code review 1 · Minor 2 — `_send` gained `conflictMessage` for the scene 409; group and channel 409s keep the generic text, as designed — noted, not fixed: no change needed
- T4 code review 1 · Minor 3 — the wrapper departure is clean; the reviewer could not read review.md — noted, not fixed: the T4 bullet is in Departures
- T5 code review 1 · Important 1 — hand-made scenes and groups were captioned `Scene <id>`/`Group <id>`, not the plan's "Hand-made … scene/group" captions later tests look up (sanitiser.dart:198-200, 233-235) — fixed in T5
- T5 code review 1 · Minor 1 — the T5 departure did not say the supla_cloud_rest_client_test.dart change is outside Files — fixed in T5
- T5 code review 1 · Minor 2 — the hidden group reuses the switch group's first two members, which the plan does not specify (sanitiser.dart:240) — noted, not fixed: harmless
- T5 code review 2 · Minor 1 — the T5 departure line with the added parenthetical is long — noted, not fixed: cosmetic
- T6 code review 1 · Minor 1 — `groupAction` checks only the action name; a malformed body (HVAC or `SHUT_PARTIALLY` parameters) can fail on a later member after earlier members changed (state.dart ~226-233) — noted, not fixed: the app sends groups only one-tap actions without parameters, so the 400-before-change rule holds for every body it sends
- T6 code review 1 · Minor 2 — `sceneAction` does not reject extra body keys — noted, not fixed: consistent with `apply` for some channel actions
- T7 code review 1 · Important 1 — the group tests called `client.groups.execute` directly, so `ExecuteGroupAction` never ran against the fake (scenes_groups_fake_cloud_test.dart:98) — fixed in T7
- T7 code review 1 · Minor 1 — the e-mail-minted PAT test did not call `listScenes` or `channelStates` — fixed in T7
- T7 code review 1 · Minor 2 — the four-scope test did not check `scenes.interrupt` — fixed in T7
- T7 code review 1 · Minor 3 — the T7 departure would need the use-case deviation if it stayed — noted, not fixed: the deviation was removed
- T8 code review 1 · Minor 1 — no test for `onTabHidden` while a refresh runs, or `onTabShown` after dispose (poll_controller_test.dart:178-231) — noted, not fixed: the reviewer confirmed both paths are safe in the code
- T8 code review 1 · Minor 2 — the `PollController` class comment does not name `onTabShown` as a start trigger (poll_controller.dart:7-10) — noted, not fixed: wording only
- T9 code review 1 · Minor 1 — CLAUDE.md still says `PendingTracker` is one per app, while the class comment now names two instances (pending_tracker.dart:12-13) — noted, not fixed: T16 updates CLAUDE.md (design §5.11)
- T10 code review 1 · Minor 1 — the group test "act executes, starts the tracker, refreshes; a match confirms" would pass without `tracker.start` (group_list_controller_test.dart) — noted, not fixed: "a poll feeds the tracker" covers the behaviour
- T10 code review 1 · Minor 2 — no tests for a non-rejected domain error from `run`/`stop`/`act`, an in-flight poll not confirming, or `onCovered` on `Unauthorized` — noted, not fixed: the code matches `ChannelListController`, whose tests cover the same paths
- T10 code review 1 · Minor 3 — the two controllers repeat `_handle`, `_notify`, `dispose` and the icon rounds of `ChannelListController` — noted, not fixed: the design asks for controllers built like it
- T11 code review 1 · Minor 1 — `SceneCountdown` restarts only when `left` changes, so two polls with the same `left` would not replace the base (scene_countdown.dart:28) — noted, not fixed: the cloud counts `left` down between polls
- T11 code review 1 · Minor 2 — imports in scene_countdown.dart:1-2 are not alphabetical — noted, not fixed: the analyzer does not flag it
- T11 code review 1 · Minor 3 — location grouping and grid rows duplicate `ChannelListScreen` (scene_list_screen.dart:90-129) — noted, not fixed: the design asks to follow the channel list; reconsider a shared helper in T12
- T11 code review 1 · Minor 4 — no test that the ticker stops when a card leaves the tree (scene_list_screen_test.dart) — noted, not fixed: disposal is correct in code and the plan does not require the test
- T12 code review 1 · Important 1 — `dart format --set-exit-if-changed` failed on group_card.dart:68 and group_list_screen_test.dart:128, :254, :266, :329, so `just check` did not pass — fixed in T12
- T12 code review 1 · Minor 1 — the group-card golden showed "all offline" and "pending" as one combined case — fixed in T12
- T12 code review 1 · Minor 2 — group_list_screen.dart:94-130 repeats the location grouping and grid of `SceneListScreen` — noted, not fixed: the design asks to follow the channel list; a shared helper is left for later
- T12 code review 1 · Minor 3 — the new imports in screens_golden_test.dart and accessibility_test.dart were not alphabetical — fixed in T12
- T12 code review 1 · Minor 4 — no test of a usable group with some members offline — fixed in T12
- T13 code review 1 · Minor 1 — the test 'sign-out stops every poll' checks the polls, not that both trackers are disposed (app_test.dart) — noted, not fixed: `_SignedInState.dispose` (app.dart:354-363) disposes all five objects
- T13 code review 1 · Minor 2 — "a pushed channel screen pauses all tabs" is tested with a plain route over the Scenes tab, not a real channel screen (app_test.dart:371) — noted, not fixed: channel screens open only from the Channels tab and keep its poll as before; the hidden tabs are `shown: false`
- T14 code review 1 · Minor 1 — the group test's `find.text('pending')` is not scoped to the card (patrol_test/app_test.dart, ~line 836) — noted, not fixed: harmless with one pending card on screen
- T14 code review 1 · Minor 2 — a fixed `$.pump(2s)` after Stop precedes `_until` in the scene test — noted, not fixed: it only adds time; `_until` does the waiting
- T15 code review 1 · Minor 1 — the Scenes and Channel groups bullets in docs/development-setup.md:149-150 leave out the scope ids the Channels and Locations bullets give — noted, not fixed: the labels are what the user ticks; CLAUDE.md (T16) lists the ids
- T15 code review 1 · Minor 2 — the scene test name ends "; none run", which reads as an assertion it does not make (supla_cloud_live_test.dart:50) — noted, not fixed: wording only
- T15 code review 1 · Minor 3 — `expect(requiredScopes.length, 8)` checks a constant (supla_cloud_live_test.dart:44) — noted, not fixed: harmless; the live token check covers the scopes
- T16 code review 1 · Minor 1 — CLAUDE.md said `LoadUserIcons` runs once per session after the first channel load; each list controller now runs its own round — fixed in T16
- T16 code review 1 · Minor 2 — CLAUDE.md listed only four screens as sharing `ErrorBanner` — fixed in T16
- T16 code review 1 · Minor 3 — CLAUDE.md said the HTTP client is reused "to the channel list" — fixed in T16
- T16 code review 1 · Minor 4 — CLAUDE.md said the fake's routes check scopes without saying only for tokens whose scopes are known, nor that the GET routes check the `_r` scopes — fixed in T16
- T16 code review 1 · Minor 5 — lines T16 added to CLAUDE.md ran past the 120-column wrap — fixed in T16
- T16 code review 1 · Minor 6 — review.md's T16 departure names only the `just live` bullet as outside §5.11 — noted, not fixed: the README scope names are in scope
- Feature review 1 · Minor 1 — `PendingTracker.statusOf` and `start` still name their parameter `channelId` though the Groups tab's tracker passes group ids (pending_tracker.dart:22-41) — noted, not fixed: naming only; the class comment says which ids each instance holds
- Feature review 1 · Minor 2 — CLAUDE.md's `domain/` bullet omits `Scene`, `ChannelGroup` and the two ports, and the `client.scenes`/`client.groups` views are described under `entry/flutter/` rather than `entry/adapters/` (CLAUDE.md:54-57, 64, 82-83) — noted, not fixed: the facts are present; left for the next CLAUDE.md edit
- Feature review 1 · Minor 3 — the live scene test's `is! SceneIdle && is! SceneRunning` check cannot fail with a sealed two-subtype `SceneState`, so it proves only that the list parses (supla_cloud_live_test.dart:52) — noted, not fixed: parsing the real list is the contract being checked
- Feature review 1 · Minor 4 — the fake's `groupAction` skips only members with `connected == false`, so a member with no state entry is changed though the app treats it as offline (state.dart:202) — noted, not fixed: no fixture has such a member
- Consistency review 1 · Important 1 — the sensors-meters-icons, cover-controls, lighting-controls and open-close-controls designs (§3) say the token scopes "stay" `channels_r`, `channels_ea`, `locations_r` — added as T17, T18, T19, T20
- Consistency review 1 · Important 2 — the mobile-app-foundation design §3 lists the PAT scopes needed as the original three — added as T21
- Consistency review 1 · Important 3 — open-close-controls threats O10 says the token holds exactly the original scopes and gains no capability — added as T22
- Consistency review 1 · Important 4 — sensors-meters-icons design §10 bounds icon requests to two rounds per session — added as T17
- Consistency review 1 · Important 5 — sensors-meters-icons threats S4 bounds icon requests to two rounds per session — added as T23
- Consistency review 1 · Important 6 — mobile-app-foundation design §5.4 says fixtures come only from recording; T5 wrote the scene, group and member-channel entries by hand — added as T21
- Consistency review 1 · Important 7 — sensors-meters-icons design §5.5 says fixtures are re-recorded — added as T17
- Consistency review 1 · Important 8 — ADR-0003 Decision says fixtures are refreshed by recording — added as T24
- Consistency review 1 · Important 9 — ADR-0012 Decision says every control asks `Channel.offers` — added as T25
- Consistency review 1 · Important 10 — ADR-0012 Consequences says `possibleActions` is read once per session — added as T25
- Consistency review 1 · Minor 1 — CLAUDE.md's `domain/` bullet omits the scene and group ports and entities — noted, not fixed: same as feature review 1 Minor 2
- Consistency review 1 · Minor 2 — apps/mobile/README.md and the root README intro describe the app without scenes, groups or the tabs — noted, not fixed: they leave things out but say nothing untrue
- Consistency review 1 · Minor 3 — channel-writes design §5.9 and §10 still name four scopes — noted, not fixed: they record a past doc edit and a past consequence
- T17 code review 1 · Minor 1 — the §10 note sits indented under its bullet mid-list, which loosens the list's rendering (sensors-meters-icons.md:377-380) — noted, not fixed: the task asks for the note under the statement, as the design's thermostat-modes note does
- Feature review 2 · Minor 1 — the T22 note in threats/open-close-controls.md:49-53 was a second blockquote after a blank line (markdownlint MD028) — fixed with the feature review 2 record (formatting only)
- Feature review 2 · Minor 2 — the T17–T23 task lines in plan.md ran past 120 columns — fixed with the feature review 2 record (rewrapped, no wording changed)

## Summary

Built scenes and channel groups (roadmap M4; cloud schedules moved to M4b). The signed-in home is now `HomeScreen`
with Channels, Groups and Scenes tabs, and only the shown tab polls. A scene card runs a scene after a confirmation
(ADR-0017), counts down its time left and stops it with one tap; a group card shows its members' summary and one
button per offered action, confirmed by function, and stays pending until every online member matches. The token
needs eight scopes (ADR-0016), so every existing user signs in again once. The REST client exposes the two new ports
as `client.scenes` and `client.groups` (T4 departure: Dart has no overloading of `execute`). The fake cloud gained
hand-made scenes, groups and member channels, the two routes with scope checks and a scene-running control; Patrol
gained a scene and a group test (25/25), and the live suite reads both lists (10 passed, 2 skipped). The feature
review passed with Minor points only; the branch check needed T17–T23 (Superseded notes in five designs and two
threat models) and T24–T25 (ADR-0003 and ADR-0012 lines, recorded only). A reviewer should look first at
`group_card.dart` and `ChannelGroup.canOpen` (the valve Open guard the cloud does not apply to groups, threat G3),
`PendingTracker.onGroupRefresh` (threat G4), `home_screen.dart` with the `shown` flag in `poll_controller.dart`, and
the fake's `groupAction` and scene state in `state.dart`, whose 202 and 409 answers rest on reading the cloud's code
only (threat G10).
