# Plan — scenes-groups-schedules

Status: approved
Approved-by: Łukasz Sawicki · 2026-12-06
Reads: docs/sdd/design/scenes-groups-schedules.md, docs/sdd/threats/scenes-groups-schedules.md,
docs/adr/0016-token-requires-scene-and-group-scopes.md, docs/adr/0017-confirm-scene-runs-and-group-actions.md,
docs/adr/0005-flutter-app-structure-and-rest-client.md, docs/adr/0007-channel-state-sealed-per-kind.md,
docs/adr/0010-ostoja-ui-kit-and-theme.md, docs/adr/0011-golden-tests-with-alchemist.md,
docs/adr/0012-controls-offered-from-possible-actions.md, docs/adr/0013-confirm-gate-lock-and-valve-actions.md,
docs/sdd/pipeline-review.md

## Summary

This plan builds the approved scenes and channel groups (roadmap M4; cloud schedules moved to M4b). The signed-in
home gets three tabs, Channels, Groups and Scenes. A scene can be run after a confirmation, shows its time left while
it runs, and can be stopped with one tap. A group card shows its members' summary and one button per offered action,
confirmed by function (ADR-0017), and stays pending until every online member matches. The token needs eight scopes
(ADR-0016), so every existing user signs in again once. The threat model changes nothing in the design (G1, G3, G8
and G10 accepted).

> Superseded by cloud-schedules design §11 · 2026-12-08: the home has four tabs, with Schedules, and the token needs
> the ten scopes of ADR-0018 (cloud-schedules).
>
> Superseded by management-token design §11 · 2026-12-23: the token needs the fourteen scopes of ADR-0024.
>
> Superseded by management-read-views design §11 · 2026-12-23: the home has five tabs, with Manage last.

**Local checks** come from `docs/sdd/pipeline-review.md` §2. Every task runs `just check` before its commit: format,
`flutter analyze`, `just lint-ci`, the unit, widget, integration, golden and fake-cloud tests, and
`architecture_test.dart`. Beyond that:

- T14 also runs `just ux`;
- T15 runs `just live`, after the engineer has regenerated the live token with the eight scopes;
- gitleaks runs on every commit.

**Order:**

1. Domain, use cases and the scope change (with the fake's scope names, so `just check` stays green).
2. The adapter, then the fake cloud's fixtures and routes, then the end-to-end integration test.
3. The shared UI primitives (poll visibility, `confirmSubject`, the tracker's group rule), then the two controllers,
   then the two tabs' cards and screens.
4. `HomeScreen` and the wiring, then Patrol, live and docs.

No tab reaches the cloud before its use case, adapter and fake routes exist.

**Conventions for every task:**

- **Fakes, not HTTP:** widget tests and goldens use in-memory fakes with made-up captions and ids, never HTTP or
  fixtures (`golden_fixture_guard_test.dart`). Adapter edge cases use `package:http/testing.dart` `MockClient`. Tests
  that open sockets use `test()`, not `testWidgets()`.
- **Fake-cloud lookups:** tests find hand-made scenes and groups by their hand-made captions, and channels by
  function, never by recorded id.
- **Goldens:** a task that changes how a widget with a golden looks runs `just goldens` and commits the images with
  the code (ADR-0011).
- **Theme:** colours and text styles come only from the theme (ADR-0010).
- **Safety:** no test runs a scene or acts on a group against the real cloud. No test, log or error message prints a
  token, host, caption or id of the real account.
- **Commits** follow CLAUDE.md: the subject starts with `NO_TICKET` and has at most 72 characters, and `git commit`
  runs in its own shell call.

## Tasks

- [x] **T1: Domain: scenes, channel groups, summary, ports**
  - Traces: design §5.1; §6 Domain rows; §8 first Unit row
  - Files:
    - new: `apps/mobile/lib/domain/entities/scene.dart` (`Scene`, `SceneState`, `SceneIdle`, `SceneRunning`,
      `SceneActionKind`), `apps/mobile/lib/domain/entities/channel_group.dart` (`ChannelGroup`, `GroupMember`,
      `GroupSummary`), `apps/mobile/lib/domain/repositories/scene_repository.dart`,
      `apps/mobile/lib/domain/repositories/channel_group_repository.dart`;
    - changed: `apps/mobile/lib/entry/flutter/channel_texts.dart` (`groupSummaryText`);
    - tests: new `apps/mobile/test/unit/domain/scene_test.dart`, new
      `apps/mobile/test/unit/domain/channel_group_test.dart`, `apps/mobile/test/unit/entry/channel_texts_test.dart`.
  - Test first:
    - **`Scene`:** `canRun` only when enabled, idle and offering `execute`; `canStop` only when running and offering
      `interrupt`; a disabled running scene can still stop.
    - **`SceneRunning`:** `left` may be null.
    - **`ChannelGroup.offers`:** true only when the function supports the kind and `actions` contains it; false for
      `shutPartially`, `setLight` and the thermostat kinds even when listed.
    - **`ChannelGroup.canOpen`:** false on a valve group when an online member's `ValveState.canOpen` is false
      (flooding, closed by hand, flag unknown); an offline member does not count; true for other functions.
    - **`GroupSummary`:** per kind — switch and light (`on`), shutter (`shutPercent` ≥ 98), valve (`closed`), binary
      (`hi`), and a kind with no value (`known` 0); a null value is left out of `known`; `offline` counts members with
      `online` false; `total` counts all.
    - **`groupSummaryText`:** "2 of 3 on", "3 of 3 closed · 1 offline", "All offline" (total > 0, all offline), "No
      state" for a group with no members, and for an online group of a kind with no value.
  - Steps:
    1. Entities and ports as §5.1 says, with no Flutter or `http` imports.
    2. `groupSummaryText` in `channel_texts.dart`.
  - Done when: `just check` passes, `architecture_test.dart` included.

- [x] **T2: Use cases and `LoadUserIcons` by ids**
  - Traces: design §5.1 Use cases; §5.3 Icons; §10 "`LoadUserIcons` takes ids"; §8 second Unit row
  - Files:
    - new: `apps/mobile/lib/use_cases/list_scenes.dart`, `run_scene.dart`, `interrupt_scene.dart`,
      `list_channel_groups.dart`, `execute_group_action.dart` (all under `apps/mobile/lib/use_cases/`);
    - changed: `apps/mobile/lib/use_cases/load_user_icons.dart` (`call(Iterable<int?> ids)`),
      `apps/mobile/lib/entry/flutter/channels/channel_list_controller.dart` (passes its channels' `userIconId`s);
    - tests: new `apps/mobile/test/unit/use_cases/fake_scene_repository.dart` and
      `fake_channel_group_repository.dart` (recording, scriptable), one test file per new use case under
      `apps/mobile/test/unit/use_cases/`, `load_user_icons_test.dart`,
      `apps/mobile/test/unit/entry/channel_list_controller_test.dart` (its `FakeLoadIcons` overrides `call` with ids).
  - Test first:
    - `RunScene` refuses a scene that cannot run (disabled, running, no `execute`) with `ActionRejected` and sends
      nothing; otherwise calls `execute(id)` once.
    - `InterruptScene` refuses a scene that cannot stop the same way; otherwise calls `interrupt(id)`.
    - `ExecuteGroupAction` refuses a kind the group does not offer with `ActionRejected` and sends nothing; otherwise
      calls `execute(groupId, action)`.
    - `ListScenes` and `ListChannelGroups` return the repository's list and let domain errors through.
    - `LoadUserIcons` asks once for the distinct non-null ids, and returns `{}` without a request when there are
      none.
    - The channel list's icon tests keep their cases, with `FakeLoadIcons` taking ids; a new case checks that the
      controller passes its channels' `userIconId`s.
  - Steps: 1. Fakes and tests. 2. The five use cases. 3. `LoadUserIcons` by ids and the channel list's call.
  - Done when: `just check` passes.

- [x] **T3: Eight required scopes, the sign-in hint and the fake's scope names**
  - Traces: design §5.1 Scopes; §5.7; §5.8 Scope names and `token_info.json`; §10 first, second and fourth entries;
    ADR-0016; threats G7
  - Files:
    - `apps/mobile/lib/use_cases/save_access_token.dart` (`requiredScopes`);
    - `apps/mobile/lib/entry/flutter/sign_in/sign_in_screen.dart` (the hint text of §5.7);
    - `packages/supla_fake_cloud/lib/src/server.dart` (`_scopeNames` gains the six names),
      `packages/supla_fake_cloud/lib/src/sanitiser.dart` (`_scope` lists the eight),
      `packages/supla_fake_cloud/fixtures/token_info.json` (the eight, as the sanitiser writes it);
    - tests that list scopes: `apps/mobile/test/unit/use_cases/save_access_token_test.dart`,
      `check_saved_token_test.dart`, `sign_in_with_password_test.dart`,
      `apps/mobile/test/unit/entry/sign_in_controller_test.dart`,
      `apps/mobile/test/integration/supla_cloud_rest_client_test.dart`,
      `apps/mobile/test/integration/supla_password_sign_in_client_test.dart`, `apps/mobile/test/widget/app_test.dart`,
      `apps/mobile/test/widget/sign_in_screen_test.dart`, `packages/supla_fake_cloud/test/server_test.dart`,
      `packages/supla_fake_cloud/test/sanitiser_test.dart`; the token-mode sign-in goldens;
    - docs that name the four scopes: `apps/mobile/README.md` (line 10).
  - Test first:
    - `requiredScopes` is exactly the eight of ADR-0016.
    - A token with today's four gives `MissingScopes` naming `scenes_r`, `scenes_ea`, `channelgroups_r`,
      `channelgroups_ea`, at sign-in and at the start check.
    - `SignInWithPassword` creates the PAT with exactly the eight.
    - The fake accepts a PAT `POST` with the eight names, and `start(token:)` reports the eight in `token-info`.
    - The sign-in screen shows the §5.7 hint.
    - Tests that pass explicit four-scope lists to check `MissingScopes` keep working.
  - Steps:
    1. The constant, the hint, the fake's names, the sanitiser constant and the fixture.
    2. Update the tests; `just goldens` for the token-mode sign-in images.
  - Done when: `just check` passes, with the regenerated goldens committed.

- [x] **T4: Adapter: scene and group routes in `SuplaCloudRestClient`**
  - Traces: design §5.2; §7 Inputs; §8 Adapter row; ADR-0005; threats G6
  - Files: `apps/mobile/lib/entry/adapters/supla_cloud_rest_client.dart` (implements `SceneRepository` and
    `ChannelGroupRepository`; the channel `execute` body moves into a shared private helper used by both `execute`
    methods), new `apps/mobile/test/integration/supla_cloud_scenes_groups_test.dart` (`MockClient`)
  - Test first (`MockClient`):
    - **Scenes list:** `GET …/api/3/scenes?include=location,state`; hidden scenes dropped; `EXECUTE` and
      `INTERRUPT` mapped, other names (`INTERRUPT_AND_EXECUTE`) ignored; `executing` false gives `SceneIdle`;
      `executing` true with `millisecondsToEnd` 65000 gives 65 s left, with 0 gives `left` null, with a negative value
      gives 0, with a value above 24 h gives 24 h; `location` falls back to `locationId`; an entry with a missing or
      non-int `id`, or no location, is dropped; a body that is not a list, or undecodable, is `ServerError`.
    - **Scene actions:** `PATCH …/scenes/7` with exactly `{"action":"EXECUTE"}` or `{"action":"INTERRUPT"}`; 202
      returns normally; 409 gives `ActionRejected('The scene is running or cannot run now.')`; another 4xx gives
      `ActionRejected`; 401 and 403 give `Unauthorized`; a timeout gives `NotReachable`.
    - **Groups list:** `GET …/channel-groups?include=location,state`; hidden dropped; `function` from `functionId`,
      an unknown function kept as `unsupported` with no actions; the state map becomes members, each value parsed
      into the function's state kind; a missing `connected` is offline; a non-int key is skipped; no `state` gives no
      members; bad id or no location dropped; a bad body is `ServerError`.
    - **Group action:** `PATCH …/channel-groups/3` with the same body a channel gets for the same action (switch,
      shutter, open-close); errors map as for channel actions.
    - **Unchanged:** the existing channel adapter tests pass.
  - Steps: 1. Tests. 2. Move the channel action body into the shared helper. 3. The four port methods.
  - Done when: `just check` passes.

- [x] **T5: Fake cloud: fixtures, sanitiser and recorder for scenes and groups**
  - Traces: design §5.8 Fixtures; §5.9; §10 "The recorder writes two more files"; threats G9
  - Files: `packages/supla_fake_cloud/lib/src/sanitiser.dart` (`_scene`, `_group`, and the hand-made scenes and
    groups added by `addHandmade`), `packages/supla_fake_cloud/bin/record.dart` (two more GETs, two more files),
    `packages/supla_fake_cloud/fixtures/channels.json` and `states.json` (the extra hand-made member channels), new
    `packages/supla_fake_cloud/fixtures/scenes.json` and `channel_groups.json` (hand-made entries only, written by
    hand to equal what `addHandmade` produces, until the next recording),
    `packages/supla_fake_cloud/test/sanitiser_test.dart`
  - **Hand-made entries, fixed here so later tasks can rely on them:**
    - `addHandmade(channels, states, {List? scenes, List? groups})` appends to the lists given; the existing calls
      without `scenes`/`groups` (in `record.dart` and `sanitiser_test.dart`) keep working, and `record.dart` passes
      both.
    - Groups: "Hand-made switch group" with exactly three hand-made power switches as members, "Hand-made shutter
      group" with two hand-made roller shutters, "Hand-made valve group" with two hand-made valves, and "Hand-made
      hidden group" (`hidden: true`). `addHandmade` adds the member channels the groups need and stores each group's
      member ids in a fake-only key `_members`, written only on hand-made entries, as `_handmade` is.
    - The new member channels are appended after today's hand-made entries, so existing ids and the Patrol and
      `server_test` `firstWhere` lookups do not change (as cover-controls and open-close-controls did).
    - Each hand-made group has the same location as the hand-made channels, the `functionId`/`function` of its
      members, and `possibleActions`: switch `TURN_ON`, `TURN_OFF`; shutter `REVEAL`, `SHUT`, `STOP`; valve `OPEN`,
      `CLOSE`. Member states: the three switches off; the two shutters open; of the two valves one flooded and
      closed, one open and not flooded.
    - Scenes: "Hand-made idle scene", "Hand-made running scene" (fake-only key `_runningMs`, 120000, which the fake
      applies at start and on `reset`), "Hand-made disabled scene" (`enabled: false`) and "Hand-made hidden scene";
      each with `estimatedExecutionTime` 120000 and `possibleActions` `EXECUTE`, `INTERRUPT`.
  - Test first (`sanitiser_test.dart`):
    - `_scene` keeps only the §5.9 keys, replaces the caption with `Scene <id>` and the location caption, sets
      `userIconId` to null, and drops operations, activity windows and initiators.
    - `_group` keeps only its §5.9 keys, with `Group <id>` and `userIconId` null.
    - `addHandmade` with `scenes` and `groups` adds the entries above with `"_handmade": true`; every `_members` id is
      a hand-made channel of the group's function; recorded entries never carry `_members` or `_runningMs`.
    - The committed fixture files equal `addHandmade`'s output, as for channels.
  - Steps:
    1. Sanitiser functions and hand-made entries.
    2. The recorder: `scenes?include=location` and `channel-groups?include=location`, through the sanitiser.
    3. The fixture files. `just record-fixtures` is not run in this task.
  - Done when: `just check` passes.

- [x] **T6: Fake cloud: scene and group routes, scope checks, controls**
  - Traces: design §5.8 Routes, Scope checks, Controls; §10 "The fake cloud gains routes…"; threats G10
  - Files: `packages/supla_fake_cloud/lib/src/server.dart`, `packages/supla_fake_cloud/lib/src/state.dart` (scene
    running state on the server clock, members from `_members` or, for recorded groups, by function,
    `applyToMember`, `reset` restoring scene and group state), `packages/supla_fake_cloud/test/server_test.dart`,
    `packages/supla_fake_cloud/README.md` (fixtures list, routes and controls table)
  - Test first (`server_test.dart`):
    - **GET routes:** `scenes` and `channel-groups` with `include=state` return the fixture entries without the
      fake-only keys (`_handmade`, `_members`, `_runningMs`); a hand-made group's members are its `_members`; a
      group's state is built from its members' current channel states, so a `TURN_ON` on a member channel shows up;
      a recorded group gets the hand-made channels of its function as members, or none (tested with
      `FakeSuplaCloud.start(fixturesDir:)` on a temporary directory holding a recorded-style group, since the
      committed fixture has hand-made groups only). Scene and group answers strip `_handmade`, while
      `/api/3/channels` still serves it as today; tests find scenes and groups by caption.
    - **Start state:** "Hand-made running scene" is running at start and again after `reset`; the others are idle.
    - **Scene PATCH:** `EXECUTE` gives 202 and the scene is running for its `estimatedExecutionTime`, then idle;
      `EXECUTE` while running gives 409; `INTERRUPT` gives 202 and the scene is idle.
    - **Group PATCH:** an action not in the group's `possibleActions` gives 400 and changes nothing; an accepted one
      gives 202 and changes every online member; an offline member is unchanged; `OPEN` on a valve group with a
      flooded member gives 202 and opens it (no 409, as in the cloud).
    - **Log:** each PATCH adds one `{subject, id, action}` entry to `/_control/actions`; channel entries keep their
      `{channelId, action}` shape.
    - **Scopes:** a token without `scenes_r` or `channelgroups_r` gets 403 on the GET; without `scenes_ea` or
      `channelgroups_ea` 403 on the PATCH; the channel PATCH is unchanged.
    - **Controls:** `POST /_control/scenes/<id>/running` with `{ms}` sets running, with `{ms: 0}` clears it; `reset`
      restores the start state of scenes and members.
  - Note: design §5.8's "`reset` clears the scene and group state" is read as "back to the fixture start state", as
    `CloudState.reset()` reloads the fixtures today; this is not a departure.
  - Steps: 1. State and routes. 2. The package README's fixtures list and routes and controls table.
  - Done when: `just check` passes.

- [x] **T7: End-to-end against the fake cloud**
  - Traces: design §8 Integration row; §5.2; §5.8
  - Files: new `apps/mobile/test/integration/scenes_groups_fake_cloud_test.dart`. A mismatch found here is fixed in
    this commit, only in `supla_cloud_rest_client.dart`, `server.dart` or `state.dart`, with a covering test added
    to that file's test.
  - Test first (`test()`, a real fake cloud, `SuplaCloudRestClient`):
    - list scenes and groups and find the hand-made ones by caption;
    - `RunScene` on "Hand-made idle scene", then the list shows it running; a second
      `SuplaCloudRestClient.execute` on it (called directly, since `RunScene` refuses a running scene before any
      request) gives `ActionRejected` with the 409 text; `InterruptScene` makes it idle;
    - `ExecuteGroupAction(TURN_ON)` on "Hand-made switch group", then all three members are on in the group list and
      in `/channels/states`;
    - a token minted with four scopes gets `Unauthorized` on the four new routes;
    - a PAT minted by e-mail sign-in with the eight scopes works on every route.
  - Steps: 1. Write the tests. 2. Fix any mismatch as Files says.
  - Done when: `just check` passes.

- [x] **T8: `PollController` tab visibility and `confirmSubject`**
  - Traces: design §5.3 `PollController`; §5.6; §10 "Polling depends on the selected tab" and "The confirm helper is
    keyed by subject"; ADR-0017
  - Files: `apps/mobile/lib/entry/flutter/poll_controller.dart`,
    `apps/mobile/lib/entry/flutter/ui/confirm_action.dart`, `apps/mobile/test/unit/entry/poll_controller_test.dart`,
    `apps/mobile/test/widget/confirm_action_test.dart`
  - Test first:
    - **Poll:** with `shown: false`, `onTopRoute` and `onResumed` do not refresh; `onTabShown` refreshes at once when
      resumed and on top; `onTabHidden` cancels the timer; the default `shown: true` behaves as today (existing tests
      unchanged).
    - **Confirm:** `confirmSubject(needed: false)` returns true with no dialog; `needed: true` shows "`<verb>`
      `<caption>`?"; a second call with the same key while open returns false; `('channel', 5)` and `('group', 5)`
      each get their own dialog; the existing `confirmAction` tests pass unchanged.
  - Steps: 1. Tests. 2. The `shown` flag and the two methods. 3. `confirmSubject`, and `confirmAction` over it.
  - Done when: `just check` passes.

- [x] **T9: `PendingTracker`: rule on `ChannelState`, `onGroupRefresh`**
  - Traces: design §5.5 Pending; §10 "`PendingTracker`'s rule takes a state" and "There is a second `PendingTracker`
    per session"; threats G4
  - Files: `apps/mobile/lib/entry/flutter/pending_tracker.dart` (the rule takes a `ChannelState`; `onGroupRefresh`;
    the class comment no longer says one app-wide instance), `apps/mobile/test/unit/entry/pending_tracker_test.dart`
  - Test first:
    - `onGroupRefresh` confirms a `TurnOn` only when every online member is on; one member still off keeps it pending;
      offline members are ignored; a group with no online member stays pending and becomes "Not confirmed by the
      device" after 30 s; a refresh numbered at or before `afterGeneration` does not confirm.
    - A valve group's `Close` is confirmed when every online member is closed; a shutter group's `Shut` by the next
      refresh, as for a channel.
    - Every existing channel tracker test passes unchanged.
  - Steps: 1. Tests. 2. Refactor the rule to take a `ChannelState`. 3. `onGroupRefresh`. 4. The class comment.
  - Done when: `just check` passes.

- [x] **T10: `SceneListController` and `GroupListController`**
  - Traces: design §5.3 controllers and Icons; §5.4 Run and Stop; §5.5 Actions; §8 controller Unit row
  - Files: new `apps/mobile/lib/entry/flutter/scenes/scene_list_controller.dart`, new
    `apps/mobile/lib/entry/flutter/groups/group_list_controller.dart`, new
    `apps/mobile/test/unit/entry/scene_list_controller_test.dart` and `group_list_controller_test.dart`
  - Test first (in-memory fakes from T2):
    - each poll is a full list load; `poll` is created with `shown: false`;
    - `banner` is set on `NotReachable` and `ServerError` and cleared by the next successful poll;
    - `Unauthorized` calls `onUnauthorized` with its message;
    - an `ActionRejected` sets `actionError(id)`; a later successful action on that id clears it;
    - **scenes:** `run(scene)` calls `RunScene` then `poll.refreshNow()`; `stop(scene)` calls `InterruptScene` then
      `refreshNow()`;
    - **groups:** `act(group, action)` calls `ExecuteGroupAction`, then `tracker.start(group.id, action,
      afterGeneration)`, then `refreshNow()`; every poll calls `tracker.onGroupRefresh`;
    - **icons:** loaded after the first successful load with the list's ids, retried once after the next successful
      poll if that failed, then never again; icon errors are never shown.
  - Steps: 1. Tests. 2. The two controllers, built like `ChannelListController`.
  - Done when: `just check` passes.

- [x] **T11: Scenes tab: `SceneCard`, `SceneCountdown`, `SceneListScreen`**
  - Traces: design §5.4; §5.3 Icons (built-in scene icon); §5.6 Scenes; §8 Widget, Accessibility and Golden rows
    (scenes); ADR-0017; threats G2, G5
  - Files:
    - new: `apps/mobile/lib/entry/flutter/ui/scene_card.dart`, `apps/mobile/lib/entry/flutter/ui/scene_countdown.dart`,
      `apps/mobile/lib/entry/flutter/scenes/scene_list_screen.dart`,
      `apps/mobile/test/widget/scene_list_screen_test.dart`;
    - shared parts, extracted with no change in how channels look:
      - `apps/mobile/lib/entry/flutter/icons/channel_icon.dart`: the user-icon image part of `ChannelIcon` becomes a
        public `UserIconImage(icon, index, fallback)`, used by `ChannelIcon` and by the scene and group cards (index 0,
        with the built-in icon as fallback);
      - `apps/mobile/lib/entry/flutter/ui/channel_card.dart`: the inline action-error row becomes a public
        `ActionErrorLine(message)`, used by `ChannelCard` and the scene card;
    - tests: `apps/mobile/test/unit/entry/channel_icon_test.dart` and `apps/mobile/test/widget/channel_card_test.dart`
      unchanged and passing; `apps/mobile/test/widget/accessibility_test.dart` (the tab, light and dark);
      `apps/mobile/test/goldens/screens_golden_test.dart` (cards and the tab); the new golden images. The existing
      channel goldens must not change.
  - Goldens: `SceneCard` idle, running (the countdown frozen at a fixed `left`, no ticker advance) and disabled, and the
    Scenes tab, each light and dark.
  - Test first (widget, fake controller data):
    - sections by location; empty list shows "No scenes. Create them in Supla Cloud.";
    - idle with `canRun` shows "Run"; Run opens the dialog "Run `<caption>`?", Cancel sends nothing, Run sends once;
    - running shows "Running · 1:05 left" counting down with the clock (`tester.pump(Duration)`), "Finishing…" at
      zero, "Running" when `left` is null; no Run while running; Stop sends `INTERRUPT` without a dialog;
    - disabled shows "Disabled", greyed, no Run, and Stop if running;
    - a rejected action shows its message on the card;
    - a user icon shows its first image; without one, `Icons.play_circle_outline`.
  - Steps: 1. Widgets and screen. 2. Tests. 3. `just goldens`; review and commit the images.
  - Done when: `just check` passes, with the new goldens committed.

- [x] **T12: Groups tab: `GroupCard`, `GroupListScreen`**
  - Traces: design §5.5; §5.3 Icons (group icon); §5.6 Groups; §8 Widget, Accessibility and Golden rows (groups);
    ADR-0017; threats G3, G4
  - Files:
    - new: `apps/mobile/lib/entry/flutter/ui/group_card.dart` (using `UserIconImage` and `ActionErrorLine` from T11),
      `apps/mobile/lib/entry/flutter/groups/group_list_screen.dart`,
      `apps/mobile/test/widget/group_list_screen_test.dart`;
    - shared part, extracted with no change in how channels look: `apps/mobile/lib/entry/flutter/ui/channel_card.dart`
      (the pending line, "pending" or "Not confirmed by the device", becomes a public `PendingLine(status)` used by
      `ChannelCard` and `GroupCard`);
    - tests: `apps/mobile/test/widget/channel_card_test.dart` unchanged and passing;
      `apps/mobile/test/widget/accessibility_test.dart`; `apps/mobile/test/goldens/screens_golden_test.dart`; the new
      golden images. The existing channel goldens must not change.
  - Goldens: `GroupCard` mixed ("2 of 3 on"), all on, all offline and pending, and the Groups tab, each light and
    dark.
  - Test first (widget):
    - sections by location; empty list shows "No channel groups. Create them in Supla Cloud.";
    - the summary line is `groupSummaryText`;
    - one button per offered kind with `actionLabel` texts: "Turn on" and "Turn off"; "Reveal", "Shut" and "Stop";
      "Open", "Close" and "Open/close"; a roller-garage-door (950) group shows "Open", "Close" and "Stop"; none for
      kinds not offered;
    - all buttons disabled when no member is online;
    - a valve group with an online flooded member has Open disabled and Close enabled;
    - a switch group's "Turn on" sends without a dialog; a gate or valve group asks "Open `<caption>`?" first;
      a shutter group's "Stop" never asks;
    - after an action the card shows "pending", and "Not confirmed by the device" after the tracker's timeout;
    - a rejected action shows its message;
    - the icon is the user icon's first image, or the function's channel icon.
  - Steps: 1. Widgets and screen. 2. Tests. 3. `just goldens`; review and commit the images.
  - Done when: `just check` passes, with the new goldens committed.

- [x] **T13: `HomeScreen` and wiring**
  - Traces: design §5.3 `HomeScreen`; §5.2 `CloudClient`; §6 Entry / Config row; §10 "The signed-in home has three
    tabs"
  - Files: new `apps/mobile/lib/entry/flutter/home/home_screen.dart`, `apps/mobile/lib/entry/config/app.dart`
    (`CloudClient.scenes` and `.groups`, `restClientFactory`; `_SignedInState` builds the scene and group
    controllers, the group `PendingTracker` and `HomeScreen`, and disposes them),
    `apps/mobile/test/widget/app_test.dart` (its `CloudClient` fakes gain the two fields),
    `apps/mobile/patrol_test/app_test.dart` (compiles with the new fields), new
    `apps/mobile/test/widget/home_screen_test.dart`, `apps/mobile/test/widget/accessibility_test.dart`,
    `apps/mobile/test/goldens/screens_golden_test.dart` (new `HomeScreen` goldens, one per selected tab, light and
    dark; the existing `channels` golden of the bare `ChannelListScreen` stays as it is), the new golden images
  - Test first (widget):
    - after sign-in the Channels tab is selected and today's channel list tests in `app_test.dart` pass;
    - the bar shows Channels, Groups and Scenes; each tab has its own app bar with sign-out;
    - at start only the channel controller polls; selecting Groups starts the group poll and stops the channel poll;
      selecting Channels again resumes it;
    - a pushed channel screen pauses all tabs;
    - sign-out disposes all three controllers and both trackers;
    - `Unauthorized` from the Scenes tab signs out like the channel list.
  - Steps: 1. `HomeScreen`. 2. Wiring. 3. Tests. 4. `just goldens`; review and commit the images.
  - Done when: `just check` passes, with the regenerated goldens committed.

- [x] **T14: Patrol: scenes and groups on the fake cloud**
  - Traces: design §8 Patrol row
  - Files: `apps/mobile/patrol_test/app_test.dart`, new `docs/sdd/evidence/scenes-groups-schedules/ux.md`
  - Test first:
    - Scenes tab: run "Hand-made idle scene" (confirm), see "Running", tap Stop, see Run again.
    - Groups tab: tap "Turn on" on "Hand-made switch group" (three members, T5); the card shows "3 of 3 on".
    - Existing Patrol tests pass with the tab bar.
  - Steps:
    1. The tests.
    2. Run `just ux` on the emulator and record the result in `docs/sdd/evidence/scenes-groups-schedules/ux.md`:
       date, pass or fail, test count.
  - Done when: `just check` passes and `just ux` passes.

- [x] **T15: Live suite: eight scopes and read-only lists**
  - Traces: design §5.10; §12 web-app scope labels; §10 "The live suite reads scenes and groups"; threats G9
  - Files: `apps/mobile/test/live/supla_cloud_live_test.dart`, `docs/development-setup.md` (§8: the live token needs
    the eight scopes), new `docs/sdd/evidence/scenes-groups-schedules/live.md`
  - Test first (tagged `live`):
    - `token-info` grants the eight scopes (replaces the four-scope test);
    - `listScenes()` parses and every scene state is `SceneIdle` or `SceneRunning`;
    - `listGroups()` parses and every member state is the kind of the group's function.

    No scene is run or stopped and no group action is sent; nothing about the account is printed.
  - Steps:
    1. The tests and the docs.
    2. The engineer regenerates the live token with the eight scopes and confirms the web app's scope labels. If
       they differ from §12, the hint text in `sign_in_screen.dart`, its test and the token-mode goldens change in
       this commit, and the difference is recorded in review.md.
    3. Run `just live` and record in `docs/sdd/evidence/scenes-groups-schedules/live.md` the date, pass or fail and
       the test count, and whether the labels matched.
  - Done when: `just check` passes and `just live` passes.

- [x] **T16: Docs: CLAUDE.md, README and roadmap**
  - Traces: design §5.11
  - Files: `CLAUDE.md`, `README.md`, `docs/roadmap.md`
  - Test first: none (docs only). The check is `just check` staying green, plus gitleaks.
  - Steps:
    1. CLAUDE.md:
       - required token scopes: the eight;
       - endpoints used: `GET /scenes?include=location,state`, `PATCH /scenes/{id}`,
         `GET /channel-groups?include=location,state`, `PATCH /channel-groups/{id}`;
       - Supla Cloud facts for scenes and groups (research K1–K5: 202 and 409, `millisecondsToEnd`, the per-member
         state map, no flooding guard on a group `OPEN`);
       - Architecture: `HomeScreen` tabs, the two ports and five use cases, the two controllers, `confirmSubject`,
         and "`PendingTracker` (one per app)" becoming one for channels and one for groups per session;
       - fake cloud: the new routes, scope checks, `/_control/scenes/<id>/running`, the `subject` entries in
         `/_control/actions`;
       - safety rules: the live suite never runs a scene or acts on a group.
    2. `README.md` (root): the token section names the eight scopes.
    3. Roadmap: M4 is scenes and channel groups, done on this branch; new row M4b, cloud schedules (planned), pointing
       to research K6 and K7.
  - Done when: `just check` passes.

- [x] **T17: Superseded notes in the sensors-meters-icons design**
  - Traces: consistency review
  - Files: `docs/sdd/design/sensors-meters-icons.md`
  - Test first: none (annotation only).
  - Steps: 1. Add, with the Edit or Write tool (never a shell command), a note
    `> Superseded by scenes-groups-schedules plan T17 · 2026-12-08: <what holds now>.` under each statement below,
    leaving the old text, `Status` and `Approved-by` unchanged. If the claim guard refuses the write, stop and
    report it; do not retry or get around it.
    - §3 Constraints, "The token scopes stay `channels_r`, `channels_ea`, `locations_r`": now the token needs the eight
      scopes of ADR-0016: `channels_r`, `channels_rw`, `channels_ea`, `locations_r`, `scenes_r`, `scenes_ea`,
      `channelgroups_r`, `channelgroups_ea`.
    - §10, the "User icons on all channels" bullet ("per session one request per 50 icon ids after the first load, plus
      at most one retry round … at most 2 × ⌈ids/50⌉ requests per session"): now the rule holds per tab; the channel
      list, the Groups tab and the Scenes tab each send at most two rounds after their own first load.
    - §5.5, "Fixtures are re-recorded with `just record-fixtures` and the diff reviewed before commit, as in M1.":
      scenes.json and channel_groups.json, and the hand-made group-member channels in channels.json and states.json,
      were written by hand once to equal `addHandmade` (scenes-groups-schedules T5); the next `just record-fixtures`
      regenerates them.
  - Done when: each statement carries its note and `just check` passes.

- [x] **T18: Superseded notes in the cover-controls design**
  - Traces: consistency review
  - Files: `docs/sdd/design/cover-controls.md`
  - Test first: none (annotation only).
  - Steps: 1. Add, with the Edit or Write tool (never a shell command), a note
    `> Superseded by scenes-groups-schedules plan T18 · 2026-12-08: <what holds now>.` under each statement below,
    leaving the old text, `Status` and `Approved-by` unchanged. If the claim guard refuses the write, stop and
    report it; do not retry or get around it.
    - §3 Constraints, "Token scopes stay `channels_r`, `channels_ea`, `locations_r`.": now the token needs the eight
      scopes of ADR-0016: `channels_r`, `channels_rw`, `channels_ea`, `locations_r`, `scenes_r`, `scenes_ea`,
      `channelgroups_r`, `channelgroups_ea`.
  - Done when: each statement carries its note and `just check` passes.

- [x] **T19: Superseded notes in the lighting-controls design**
  - Traces: consistency review
  - Files: `docs/sdd/design/lighting-controls.md`
  - Test first: none (annotation only).
  - Steps: 1. Add, with the Edit or Write tool (never a shell command), a note
    `> Superseded by scenes-groups-schedules plan T19 · 2026-12-08: <what holds now>.` under each statement below,
    leaving the old text, `Status` and `Approved-by` unchanged. If the claim guard refuses the write, stop and
    report it; do not retry or get around it.
    - §3 Constraints, "Token scopes stay `channels_r`, `channels_ea`, `locations_r`.": now the token needs the eight
      scopes of ADR-0016: `channels_r`, `channels_rw`, `channels_ea`, `locations_r`, `scenes_r`, `scenes_ea`,
      `channelgroups_r`, `channelgroups_ea`.
  - Done when: each statement carries its note and `just check` passes.

- [x] **T20: Superseded notes in the open-close-controls design**
  - Traces: consistency review
  - Files: `docs/sdd/design/open-close-controls.md`
  - Test first: none (annotation only).
  - Steps: 1. Add, with the Edit or Write tool (never a shell command), a note
    `> Superseded by scenes-groups-schedules plan T20 · 2026-12-08: <what holds now>.` under each statement below,
    leaving the old text, `Status` and `Approved-by` unchanged. If the claim guard refuses the write, stop and
    report it; do not retry or get around it.
    - §3 Constraints, "Token scopes stay `channels_r`, `channels_ea`, `locations_r`.": now the token needs the eight
      scopes of ADR-0016: `channels_r`, `channels_rw`, `channels_ea`, `locations_r`, `scenes_r`, `scenes_ea`,
      `channelgroups_r`, `channelgroups_ea`.
  - Done when: each statement carries its note and `just check` passes.

- [x] **T21: Superseded notes in the mobile-app-foundation design**
  - Traces: consistency review
  - Files: `docs/sdd/design/mobile-app-foundation.md`
  - Test first: none (annotation only).
  - Steps: 1. Add, with the Edit or Write tool (never a shell command), a note
    `> Superseded by scenes-groups-schedules plan T21 · 2026-12-08: <what holds now>.` under each statement below,
    leaving the old text, `Status` and `Approved-by` unchanged. If the claim guard refuses the write, stop and
    report it; do not retry or get around it.
    - §3 Constraints, "PAT scopes needed: `channels_r` …, `channels_ea` …, `locations_r` …": now the token needs the
      eight scopes of ADR-0016: `channels_r`, `channels_rw`, `channels_ea`, `locations_r`, `scenes_r`, `scenes_ea`,
      `channelgroups_r`, `channelgroups_ea`; `scenes_r`/`scenes_ea` list and run or stop scenes,
      `channelgroups_r`/`channelgroups_ea` list groups and act on them.
    - §5.4 Fake Supla Cloud, "Fixtures are recorded from the engineer's account by `just record-fixtures` … the engineer
      reviews the diff before committing.": scenes.json and channel_groups.json, and the hand-made group-member channels
      in channels.json and states.json, were written by hand once to equal `addHandmade` (scenes-groups-schedules T5);
      the next `just record-fixtures` regenerates them.
  - Done when: each statement carries its note and `just check` passes.

- [x] **T22: Superseded notes in the open-close-controls threats**
  - Traces: consistency review
  - Files: `docs/sdd/threats/open-close-controls.md`
  - Test first: none (annotation only).
  - Steps: 1. Add, with the Edit or Write tool (never a shell command), a note
    `> Superseded by scenes-groups-schedules plan T22 · 2026-12-08: <what holds now>.` under each statement below,
    leaving the old text, `Status` and `Approved-by` unchanged. If the claim guard refuses the write, stop and
    report it; do not retry or get around it.
    - O10, "Token handling is unchanged (secure storage, exactly `channels_r`, `channels_ea`, `locations_r` …) … the app
      adds no capability to it": now the token holds the eight scopes of ADR-0016 and, through scenes and channel
      groups, can also reach locks, gates and valves (scenes-groups-schedules threats G1).
  - Done when: each statement carries its note and `just check` passes.

- [x] **T23: Superseded notes in the sensors-meters-icons threats**
  - Traces: consistency review
  - Files: `docs/sdd/threats/sensors-meters-icons.md`
  - Test first: none (annotation only).
  - Steps: 1. Add, with the Edit or Write tool (never a shell command), a note
    `> Superseded by scenes-groups-schedules plan T23 · 2026-12-08: <what holds now>.` under each statement below,
    leaving the old text, `Status` and `Approved-by` unchanged. If the claim guard refuses the write, stop and
    report it; do not retry or get around it.
    - S4, "rate limiting from icon requests, bounded to two rounds per session on top of M1's 360 polling requests an
      hour": now at most two rounds per tab, up to six per session; an id shared between tabs may be fetched twice.
  - Done when: each statement carries its note and `just check` passes.

- [x] **T24: Stale line in ADR-0003** — not annotated: ADR
  - Traces: consistency review
  - Files: `docs/adr/0003-test-strategy-fake-cloud-live-suite-patrol.md`
  - Test first: none.
  - Steps: 1. Record only. Decision, "Fixtures are refreshed by a recording command that strips identifiers and
    secrets; changes are reviewed before commit.": recording is still how fixtures are refreshed, but this feature
    wrote its hand-made scenes, groups and member channels by hand once (T5).
  - Done when: recorded here.

- [x] **T25: Stale lines in ADR-0012** — not annotated: ADR
  - Traces: consistency review
  - Files: `docs/adr/0012-controls-offered-from-possible-actions.md`
  - Test first: none.
  - Steps: 1. Record only.
    - Decision, "Every control in the UI asks `Channel.offers`.": group card buttons ask `ChannelGroup.offers`, and
      scene Run and Stop ask `Scene.canRun` and `canStop`.
    - Consequences, "`possibleActions` is read only with the channel list, once per session …": still true for
      channels; the `possibleActions` of scenes and groups are read on every poll of their tab (design §5.3).
  - Done when: recorded here.

Feature review: PASS — 6dce1e3
Consistency review: PASS — e55f2bc
