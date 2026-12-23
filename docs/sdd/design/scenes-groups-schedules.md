# Design — scenes-groups-schedules

Status: approved
Approved-by: Łukasz Sawicki · 2026-12-06
Reads: docs/sdd/psp.md, docs/roadmap.md, docs/sdd/research/2026-12-06-scenes-groups-schedules/research.md,
docs/sdd/research/2026-12-06-scenes-groups-schedules/analysis/findings/00-summary.md,
docs/sdd/research/2026-12-06-scenes-groups-schedules/analysis/findings/99-verification.md,
docs/sdd/design/email-sign-in.md, docs/sdd/design/channel-writes.md, docs/sdd/threats/channel-writes.md,
docs/sdd/design/open-close-controls.md, docs/sdd/design/mobile-app-foundation.md, docs/sdd/design/ux-refresh.md,
docs/sdd/design/sensors-meters-icons.md, docs/sdd/plan/email-sign-in.md,
docs/adr/0003-test-strategy-fake-cloud-live-suite-patrol.md, docs/adr/0005-flutter-app-structure-and-rest-client.md,
docs/adr/0007-channel-state-sealed-per-kind.md, docs/adr/0010-ostoja-ui-kit-and-theme.md,
docs/adr/0012-controls-offered-from-possible-actions.md, docs/adr/0013-confirm-gate-lock-and-valve-actions.md,
docs/adr/0015-email-sign-in-creates-own-pat.md

## 1. Problem

Ostoja controls single channels only. Supla users also run scenes (a stored sequence of actions) and act on channel
groups (one command to several channels of one function) from the official app, which shows them in their own
tabs. Roadmap M4 asks for scenes, channel groups and cloud schedules. The engineer chose (2026-12-06) to build scenes
and groups now and to move schedules to a later milestone.

## 2. Goals and non-goals

Goals:

- **G1: scenes.** A Scenes tab lists the account's scenes by location. A scene can be run (after a confirmation) and,
  while it runs, stopped. A running scene shows the time left, counted down on the phone.
- **G2: channel groups.** A Groups tab lists the account's groups by location. Each card shows a summary of its
  members' state ("2 of 3 on · 1 offline") and one-tap buttons for the group's function. An action stays "pending"
  until every online member matches.
- **G3: navigation.** The signed-in home has three tabs, Channels, Groups and Scenes, as in the official apps. The
  Channels tab is today's list, unchanged.
- **G4: one token.** The token needs eight scopes: today's four plus `scenes_r`, `scenes_ea`, `channelgroups_r` and
  `channelgroups_ea`, all required (ADR-0016). E-mail sign-in creates the PAT with all eight.
- **G5: safety.** A scene run is always confirmed. Group actions are confirmed by function as ADR-0013 does for
  channels (ADR-0017). The live suite only reads scenes and groups.

> Superseded by cloud-schedules design §11 · 2026-12-08: G3 — the home has four tabs: Channels, Groups, Scenes and
> Schedules (cloud-schedules §5.3).
>
> Superseded by cloud-schedules design §11 · 2026-12-08: G4 — the token needs the ten scopes of ADR-0018, and e-mail
> sign-in creates the PAT with all ten.
>
> Superseded by management-token design §11 · 2026-12-23: G4 — the token needs, and e-mail sign-in creates the PAT with,
> the fourteen scopes of ADR-0024.
>
> Superseded by management-read-views design §11 · 2026-12-23: G3 — the home has five tabs, with Manage last
> (management-read-views design §5.4).

Non-goals:

- **Cloud schedules** (list, enable, disable). They move to a new roadmap milestone, M4b. Research K6 and K7 cover
  what that milestone needs.
- Creating, editing, renaming, hiding or reordering scenes and groups. The web UI does that, as in the official apps.
- Scene details (operations), scene history, and the initiator of a running scene.
- Group detail screens (brightness, colour, cover percentage) and group rename.
- Showing hidden scenes and groups.
- Optional scopes per feature: every scope is required (ADR-0016).
- SRPC push. M5 brings it; until then REST polling is used.

> Superseded by cloud-schedules design §11 · 2026-12-08: cloud schedules are cloud-schedules (M4b), which lists them
> and turns them on and off.

## 3. Constraints

- **API.** Supla Cloud REST v3 (`/api/3/`, ADR-0015/0016), with the facts from research K1–K9:
  - Scene routes exist from API 2.4.
  - The cloud has no bulk state call for scenes or groups.
  - A group's state is a per-member map.
  - Actions answer 202 with an empty body.
  - A scene 409 means "already running" or "outside its active hours".
- **Architecture.** Clean Architecture approach B (ADR-0005):
  - `ChannelState` is sealed per kind (ADR-0007);
  - controls are offered from `possibleActions` (ADR-0012);
  - the confirm rule follows ADR-0013;
  - UI parts live in the UI kit (ADR-0010);
  - goldens use alchemist (ADR-0011).
- **Tests.** Fake cloud, live suite and Patrol (ADR-0003). The live safe channel is a real roller shutter and takes
  only `STOP`.
- **Secrets.** No token, host, captions or ids are printed or committed. The sanitiser replaces captions and drops
  unknown fields.

## 4. Options considered

**Scope of M4** (chosen: scenes and groups only). The alternatives were:

- **Read-only schedules.** These need only `schedules_r`.
- **Schedules with enable and disable**, as the roadmap says. This needs `schedules_rw`, which also creates and
  deletes schedules. Disabling means sending the whole schedule back in a PUT, and enabling can fail silently.

Neither official app has schedules (research K10), so they wait for their own milestone.

**Scopes** (chosen: all eight required, ADR-0016). The alternatives were:

- **Optional per feature.** Scenes and groups would appear only when `token-info` lists their scopes. No user is
  signed out, but every new route needs a "feature off" path, and a 403 must not sign the user out.
- **Optional, with read-only fallbacks.** As above, but `_r` and `_ea` would be handled separately, for example
  scenes shown without Run. This means more states to build and test, for a token few users would make.

Requiring all eight costs one re-sign-in per user and keeps one simple rule.

**Placement** (chosen: three tabs). The alternatives were:

- **Mixed into the channel list's room sections.** One screen, but a busier list, and the channel list's code would
  have to handle three item types.
- **Scenes in a tab, groups in rooms.** Groups sit next to their channels, but this mixes the two weaknesses: the
  channel list still handles a second item type, and the app has a tab bar for a single tab.

**Code structure** (chosen: A). The alternatives were:

- **A. New ports, entities, controllers and cards per subject.** Groups reuse `ChannelAction`, `ActionKind`,
  `ChannelState` (for members) and the ADR-0013 rule. Scenes get their own small types. More new files, but nothing
  channel-only gains a second meaning.
- **B. Groups as synthetic channels.** Each group is folded into a `Channel` whose state says all-on or all-off.
  `ChannelCard`, `confirmAction` and `PendingTracker` would work unchanged. However, a mixed group (2 of 3 on) cannot
  be shown, and `Channel` would gain a meaning it was not built for. Scenes would still need A's parts.

**Group state** (chosen: poll the list with `include=state` and fold the member map on the phone). The alternatives
were:

- **Derive it from `/channels/states` plus each group's members.** Fewer cloud queries, but two data sources and one
  extra request per group.
- **Show no state.** The simplest option, but the user gets no feedback after an action, and pending tracking is
  impossible.

**Scene state** (chosen: poll the list with `include=state` and count down locally). The alternatives were:

- **Poll without a countdown.** Same requests, slightly less code, but "Running" alone does not say when a scene ends.
- **Read the list once, with no running state.** Fewest requests, but the user cannot see that a scene runs, and
  Stop would always be shown.

## 5. Chosen design

![Run and stop a scene](../diagrams/scenes-groups-schedules/run-scene.svg)

![Act on a channel group](../diagrams/scenes-groups-schedules/group-action.svg)

Diagram sources: [run-scene.puml](../diagrams/scenes-groups-schedules/run-scene.puml),
[group-action.puml](../diagrams/scenes-groups-schedules/group-action.puml).
ADRs:

- [0016. The app's token also needs the scene and channel-group scopes][adr-0016] (accepted, supersedes ADR-0015);
- [0017. Confirm every scene run, and group actions as for channels][adr-0017] (accepted).

[adr-0016]: ../../adr/0016-token-requires-scene-and-group-scopes.md
[adr-0017]: ../../adr/0017-confirm-scene-runs-and-group-actions.md

### 5.1 Domain

- **`Scene`** (`domain/entities/scene.dart`), immutable:
  - `id`, `caption`, `location` (`Location`), `enabled`, `userIconId?`, `altIcon`;
  - `actions` (`Set<SceneActionKind>`), from `possibleActions`;
  - `state` (`SceneState`).

  `SceneActionKind` is an enum with `execute` and `interrupt`. The adapter ignores `INTERRUPT_AND_EXECUTE`.
  `canRun` is true when the scene is `enabled`, idle and offers `execute`. `canStop` is true when it is running and
  offers `interrupt`. `RunScene` and `InterruptScene` refuse a scene that cannot, with `ActionRejected`, before any
  request.
- **`SceneState`**, sealed:
  - `SceneIdle`;
  - `SceneRunning(Duration? left)`. `left` is null when the cloud reports 0 left while the scene still runs
    (research 99 U5).
- **`ChannelGroup`** (`domain/entities/channel_group.dart`), immutable:
  - `id`, `caption`, `location`, `function` (`ChannelFunction`), `userIconId?`, `altIcon`;
  - `actions` (`Set<ActionKind>`), mapped from `possibleActions` as for channels (ADR-0012);
  - `members` (`List<GroupMember>`). `GroupMember` holds `channelId`, `online` and `state` (`ChannelState`, chosen
    by the group's function as ADR-0007 does for channels).
  - `offers(kind)` returns `function.supports(kind) && actions.contains(kind)`, minus the kinds a card cannot send in
    one tap (`shutPartially`, `setLight`, the thermostat kinds).
- **`GroupSummary`**, computed from the members (`summary` getter), with four fields:
  - **`total`:** the number of members.
  - **`offline`:** the members whose `online` is false.
  - **`known`:** the online members whose "active" value is not null.
  - **`active`:** how many of the `known` members are active, by the group's state kind:
    - switch and light kinds: `on`, shown with the word "on";
    - shutter kind: `shutPercent` ≥ 98, shown as "closed";
    - valve kind: `closed`, shown as "closed";
    - binary kind (gates, garage doors and locks with a sensor, where `hi` true means closed as in the fake and
      the cloud): `hi`, shown as "closed".
  - Other kinds have no "active" value, so `known` is 0. An online member whose value is null is left out of `known`.
- **`GroupSummary` text** (`entry/flutter/channel_texts.dart`, `groupSummaryText`), built from these parts, in order:
  - when `known` > 0: "`<active>` of `<known>` `<word>`";
  - when `offline` > 0: "`<offline>` offline";
  - when `total` > 0 and `offline` equals `total`: only "All offline";
  - when nothing else applies: "No state".

  The parts are joined with " · ". Examples: "2 of 3 on", "3 of 3 closed · 1 offline", "All offline".
- **`ChannelGroup.canOpen`:** false when the group's function is the valve and any online member's `ValveState`
  has `canOpen` false (flooding or closed by hand, or the flag unknown). This is the rule a valve card already uses
  (`channel_card.dart`, `ValveState.canOpen`).
- **Ports:**
  - `SceneRepository`: `listScenes()`, `execute(int sceneId)`, `interrupt(int sceneId)`;
  - `ChannelGroupRepository`: `listGroups()`, `execute(int groupId, ChannelAction action)`.
- **Use cases:** `ListScenes`, `RunScene`, `InterruptScene`, `ListChannelGroups` and `ExecuteGroupAction`.
  `ExecuteGroupAction` refuses a kind the group does not offer with `ActionRejected`, before any request.
- **Scopes:** `requiredScopes` becomes the eight names of ADR-0016. `MissingScopes`, `missingScopesText`,
  `SaveAccessToken`, `CheckSavedToken` and `SignInWithPassword` are unchanged in code and take the new set.

> Superseded by cloud-schedules design §11 · 2026-12-08: `requiredScopes` is the ten names of ADR-0018.
>
> Superseded by management-token design §11 · 2026-12-23: `requiredScopes` is the fourteen names of ADR-0024.

### 5.2 Adapter (`SuplaCloudRestClient`)

It implements both new ports. `CloudClient` (`entry/config/app.dart`) gains `scenes` and `groups` fields, both
filled by the same client.

- **`listScenes()`.** `GET scenes?include=location,state`.
  - Drops scenes with `hidden: true`.
  - Maps `possibleActions` names `EXECUTE` and `INTERRUPT`, ignoring others.
  - Reads `state.executing` and `millisecondsToEnd` into `SceneState`. The time left is clamped to 0–24 h, so a
    hostile value cannot freeze the countdown.
  - Reads `location`, falling back to `locationId` as `_channel` does.
  - A scene with a missing or non-int `id`, or without a location, is dropped. A body that is not a JSON list is
    `ServerError` (ADR-0005).
- **`execute` and `interrupt` (scenes).** `PATCH scenes/{id}` with `{"action":"EXECUTE"}` or
  `{"action":"INTERRUPT"}`, answering 202.
  - 409 gives `ActionRejected('The scene is running or cannot run now.')`.
  - Other 4xx give `ActionRejected` (`isAction`).
  - 401 and 403 give `Unauthorized`, as today.
- **`listGroups()`.** `GET channel-groups?include=location,state`.
  - Drops hidden groups.
  - `function` comes from `functionId` through `ChannelFunction.fromId`. A group whose function is `unsupported` is
    kept, with no actions.
  - `state` is the member map: each key is a member channel id. The value is parsed with today's `_state(function,
    value)`, and `online` comes from `connected`. A missing `connected` counts as offline. A key that is not an int
    is skipped. A missing `state` gives a group with no members.
  - A group with a missing or non-int `id`, or without a location, is dropped. A body that is not a JSON list is
    `ServerError`.
- **`execute` (groups).** `PATCH channel-groups/{id}` with the body today's channel `execute` builds for the action
  (a shared helper). It answers 202, and errors map as for channel actions.
- The 10 s timeout and the transport errors are unchanged (`sendMapped`).

### 5.3 Navigation and polling

- **`HomeScreen`** (`entry/flutter/home/home_screen.dart`). `_SignedInState` builds it in place of the bare
  `ChannelListScreen`.
  - It has a Material 3 `NavigationBar` with Channels, Groups and Scenes, and an `IndexedStack` of the three tab
    screens. Each tab keeps its own app bar with the sign-out action.
  - Channels is selected at start. The selected tab is not stored across sessions.
- **`PollController`** gains `onTabShown()`, `onTabHidden()` and a constructor flag `shown` (default true, so the
  channel screens are unchanged). It is active only when resumed, on the top route and shown.
  - The scene and group controllers create their `PollController` with `shown: false`, so they do not poll until
    their tab is first selected. `IndexedStack` builds all three tabs at once, and all three subscribe to the route.
  - `HomeScreen` calls `onTabShown()` on the selected tab and `onTabHidden()` on the one it leaves.
  - Each tab's controller has its own `PollController`, so a failing scenes poll never backs off the channel list.
  - The three tabs subscribe to the same route, so a pushed channel screen pauses all of them.
- **`SceneListController`** and **`GroupListController`** (`entry/flutter/scenes/`, `entry/flutter/groups/`) are
  `ChangeNotifier`s built like `ChannelListController`:
  - every poll is a full list load;
  - `banner` is set on `NotReachable` and `ServerError`;
  - `Unauthorized` calls `onUnauthorized`, which signs the user out;
  - `actionError(id)` holds the message of the last rejected action.
  - Each controller is created once per session in `_SignedInState` and disposed with it.
- **Icons.**
  - `LoadUserIcons.call` takes the icon ids (`Iterable<int?>`) instead of `List<Channel>`. `ChannelListController`
    passes its channels' `userIconId`s, and its budget is unchanged: the first load plus one retry after the next
    successful poll.
  - `SceneListController` and `GroupListController` each keep their own icon map and follow the same rule, after
    their own first successful load. Errors are never shown.
  - So each tab asks for its own icons at most twice per session. An id shared between tabs may be fetched twice,
    which is accepted.
  - With no user icon, a built-in icon is used: a new scene icon (`Icons.play_circle_outline`), or the function's
    channel icon for a group. A user icon always shows its first image for scenes and groups.

> Superseded by cloud-schedules design §11 · 2026-12-08: the `NavigationBar` and the `IndexedStack` also hold
> Schedules; all four tabs are built at once and subscribe to the route, so a pushed channel screen pauses all of them
> (cloud-schedules §5.3).
>
> Superseded by web-build design §11 · 2026-12-14: in a window at least 840 dp wide a `NavigationRail` with the same
> destinations replaces the `NavigationBar` (web-build design §5.8).
>
> Superseded by management-read-views design §11 · 2026-12-23: the home has five tabs, with Manage last. Every tab but
> Manage has its own `PollController` (management-read-views design §5.4).

### 5.4 Scenes tab

- **`SceneListScreen`.** Scenes grouped by location, with captions as section headers, in the channel list's grid.
  The cards are `SceneCard` (`entry/flutter/ui/scene_card.dart`).
- **`SceneCard`.** Shows the icon and caption, plus a state line and buttons that depend on the scene:
  - **idle:** a "Run" button when `canRun`;
  - **running:** "Running · m:ss left" (or "Running" when the time is unknown) and a "Stop" button when `canStop`.
    Run is hidden while the scene runs.
  - **disabled:** greyed, with a "Disabled" line and no Run button. Stop is still shown if the scene is running.
  - **a rejected action:** the card shows the controller's message under the buttons, as channel cards do.
- **Countdown.** `SceneCountdown` is a widget with one `Ticker` per running card. It computes the time left as the
  poll's `left` minus the time elapsed since that poll arrived. Each poll replaces the base value, and at zero the
  text shows "Finishing…" until the next poll.
- **Run.** It goes through `confirmSubject` (§5.6). On confirm, the controller calls `RunScene`, then
  `poll.refreshNow()`. There is no pending tracker for scenes: the running state comes from the cloud.
- **Stop.** One tap: `InterruptScene`, then `poll.refreshNow()`.
- **Empty list.** "No scenes. Create them in Supla Cloud." The app has no link and opens no web view.

### 5.5 Groups tab

- **`GroupListScreen`.** Groups grouped by location, with `GroupCard`s (`entry/flutter/ui/group_card.dart`).
- **`GroupCard`.** Shows the icon, caption, summary line and buttons:
  - **summary line:** `groupSummaryText` (§5.1).
  - **buttons:** one per offered kind, labelled with today's `actionLabel`: "Turn on" and "Turn off"; "Reveal",
    "Shut" and "Stop" ("Open" and "Close" for roller garage doors); "Open", "Close" and "Open/close"; "Open".
    - All buttons are disabled when no member is online.
    - On a valve group, "Open" is also disabled while `canOpen` is false, as on a valve card. The cloud does not
      guard a group `OPEN` (research K5), so the app does.
  - **pending and errors:** the pending line ("pending" or "Not confirmed by the device") and the action-error line
    reuse the channel card's parts.
- **Actions.** They go through `confirmSubject` with `group.function.needsConfirmation(kind)` (ADR-0017). Then:
  1. `ExecuteGroupAction`;
  2. `tracker.start(group.id, action, afterGeneration)`;
  3. `poll.refreshNow()`.
- **Pending.** The groups tab has its **own `PendingTracker` instance**, so group ids never collide with channel ids
  in the channel tracker.
  - `PendingTracker` gains `onGroupRefresh(List<ChannelGroup>, startedAt)`. It confirms an entry when every online
    member satisfies the same rule `_confirms` applies to a channel.
  - The rule is refactored to take a `ChannelState` instead of a `Channel`; its results are unchanged.
  - A group with no online member is not confirmed, and times out after 30 s as today.
- **Empty list.** "No channel groups. Create them in Supla Cloud."

### 5.6 Confirmation (ADR-0017)

- **`confirmSubject`** (`entry/flutter/ui/confirm_action.dart`): `confirmSubject(context, {key, required bool
  needed, verb, caption})`. It shows `ConfirmActionDialog` when `needed` is true. Its open-dialog set is keyed by
  `key`, a record `(String kind, int id)`, so channel 5 and group 5 do not block each other.
- **`confirmAction`.** Keeps its signature and calls `confirmSubject` with `('channel', id)`.
- **Groups.** Use `('group', id)` and the function rule.
- **Scenes.** Use `('scene', id)`, with `needed: true` for Run and the verb "Run".

### 5.7 Sign-in texts and scopes

- **Token hint.** The sign-in hint names the eight scopes by their web-app labels: "Make a token with Channels: Read,
  Modification, Action execution; Locations: Read; Scenes: Read, Action execution; Channel groups: Read, Action
  execution" (§12).
- **E-mail sign-in.** It creates `Ostoja · <install id>` with the eight scopes, because `SignInWithPassword` passes
  `requiredScopes`.
- **Existing users.** After the update, a saved token with four scopes fails the start check. The user is signed out,
  and the sign-in screen shows today's missing-scopes message with the four new names. An e-mail user signs in again;
  the earlier PAT is replaced through today's cleanup.

> Superseded by cloud-schedules design §11 · 2026-12-08: the hint names the ten scopes (cloud-schedules §5.5).
>
> Superseded by cloud-schedules design §11 · 2026-12-08: e-mail sign-in creates the PAT with the ten scopes of
> ADR-0018.
>
> Superseded by management-token design §11 · 2026-12-23: the hint names, and e-mail sign-in creates the PAT with, the
> fourteen scopes of ADR-0024.

### 5.8 Fake cloud

- **Fixtures.** New `scenes.json` and `channel_groups.json`:
  - recorded entries go through the sanitiser (§5.9);
  - hand-made entries (`"_handmade": true`) are added for each case tests need. Scenes: idle, running, disabled,
    hidden. Groups: a switch group, a roller-shutter group and a valve group, with hand-made channels as members, and
    a hidden group.
  - Tests find them by their hand-made captions, because scenes have no function and fixture ids are not stable.
- **Routes:**
  - `GET /api/3/scenes` and `GET /api/3/channel-groups`, with `include=state`. A group's state is built from its
    members' current channel states, so a channel action changes it.
  - `PATCH /api/3/scenes/{id}` with `EXECUTE`: 409 when the scene is running, otherwise 202. The scene is then marked
    running for its `estimatedExecutionTime` (fixed per fixture), using the server's clock.
  - `PATCH /api/3/scenes/{id}` with `INTERRUPT`: 202, and the scene becomes idle.
  - `PATCH /api/3/channel-groups/{id}`: checked only against the group's `possibleActions`, which gives 400 before
    anything changes. The action's state change is then applied to every online member. This uses a new
    `CloudState.applyToMember`, the state part of `apply` without its per-channel checks:
    - members' own `possibleActions` are not checked;
    - the valve's flooding and manual-close 409 is skipped, as in the cloud (research K5);
    - nothing is logged per member.

    The call answers 202. Offline members are left unchanged.
  - Both PATCH routes add one entry to `/_control/actions`: `{subject: 'scene' | 'group', id, action}`. Channel
    entries keep their `{channelId, action}` shape, so the tests that read the log are unchanged.
- **Scope checks.** The new GET routes check `_r` and the PATCH routes check `_ea` (403 otherwise), as the cloud does
  (research 99 C6). The channel `PATCH` keeps its current behaviour.
- **Scope names.** `_scopeNames` gains `scenes_r`, `scenes_rw`, `scenes_ea`, `channelgroups_r`, `channelgroups_rw`
  and `channelgroups_ea`.
- **`token_info.json`.** The fixture, written by the sanitiser, carries the eight scopes.
- **Controls:** `POST /_control/scenes/<id>/running` with `{ms}` or `{ms: 0}` sets or clears the running state.
  `reset` clears the scene and group state.

> Superseded by cloud-schedules design §11 · 2026-12-08: `token_info.json` carries the ten scopes (cloud-schedules
> §5.6).
>
> Superseded by management-token design §11 · 2026-12-23: `token_info.json` carries the fourteen scopes of ADR-0024.

### 5.9 Recorder and sanitiser

- **Recorder.** `bin/record.dart` adds two GETs, `scenes?include=location` and `channel-groups?include=location`.
  State is not recorded, because it is built by the fake.
- **Sanitiser.** New allow-list functions:
  - **`_scene`:** keeps `id`, `caption` (replaced by `Scene <id>`), `locationId`, `location` (caption replaced),
    `enabled`, `hidden`, `altIcon`, `estimatedExecutionTime` and `possibleActions`, and sets `userIconId` to null.
  - **`_group`:** keeps `id`, `caption` (replaced by `Group <id>`), `locationId`, `location` (caption replaced),
    `functionId`, `function`, `hidden`, `altIcon`, `possibleActions` and `userIconId` (set to null).
  - Members are not in the list answer. The fake gives recorded groups members by function: the hand-made channels
    of the same function, or none.
  - Operations, activity windows and initiators are dropped.

### 5.10 Live suite

New read-only tests:

- `token-info` grants the eight scopes. This replaces the four-scope test.
- `GET scenes?include=location,state` parses, and every scene state is idle or running.
- `GET channel-groups?include=location,state` parses, and every member state parses into the group function's kind.

> Superseded by cloud-schedules design §11 · 2026-12-08: `token-info` grants the ten scopes; the live suite also
> reads the schedules list (cloud-schedules §5.7).

No scene is run or stopped, and no group action is sent. The engineer's live token must be regenerated with the eight
scopes before the next `just live`.

> Superseded by cloud-schedules plan T20 · 2026-12-09: the live token must have the ten scopes of ADR-0018; one made
> with eight fails the live `token-info` test.
>
> Superseded by management-token design §11 · 2026-12-23: `token-info` grants, and the live token needs, the fourteen
> scopes of ADR-0024.

### 5.11 Docs

- **`CLAUDE.md`:**
  - the scopes line (eight);
  - the endpoints used;
  - the Supla Cloud facts for scenes and groups (research K1–K5);
  - the Architecture paragraph: tabs, ports, controllers, the group tracker and `confirmSubject`. "`PendingTracker`
    (one per app)" becomes one for channels and one for groups per session. The class comment in
    `pending_tracker.dart` ("One app-wide instance") changes the same way;
  - the fake cloud's routes and controls;
  - the safety rule: the live suite never runs a scene or acts on a group.
- **`README.md`.** The token section names the eight scopes.
- **`docs/development-setup.md`.** The §8 live token needs the eight scopes.
- **`docs/roadmap.md`.** M4 is scenes and channel groups, and the new row M4b covers cloud schedules (planned).

> Superseded by cloud-schedules plan T20 · 2026-12-09: the scopes line in CLAUDE.md ("the scopes line (eight)"), the
> `README.md` token section and the `docs/development-setup.md` §8 live token (both "the eight scopes") now name the
> ten scopes; `apps/mobile/README.md` names them too.
>
> Superseded by management-token design §11 · 2026-12-23: these documents name the fourteen scopes of ADR-0024.

## 6. Architecture

Approach B, Clean Architecture (ADR-0005), with no deviation.

| Layer | Directory | New or changed |
| --- | --- | --- |
| Domain / Entities | `lib/domain/entities/` | `scene.dart` (`Scene`, `SceneState`, `SceneActionKind`), `channel_group.dart` (`ChannelGroup`, `GroupMember`, `GroupSummary`) |
| Domain / Repositories (ports) | `lib/domain/repositories/` | `scene_repository.dart` (`SceneRepository`), `channel_group_repository.dart` (`ChannelGroupRepository`) |
| UseCases | `lib/use_cases/` | `ListScenes`, `RunScene`, `InterruptScene`, `ListChannelGroups`, `ExecuteGroupAction`; `requiredScopes` (eight); `LoadUserIcons` takes scene and group icon ids |
| Entry / Adapters | `lib/entry/adapters/` | `SuplaCloudRestClient` implements both ports; the shared action-body helper |
| Entry / Framework | `lib/entry/flutter/` | `home/home_screen.dart`; `scenes/` (`SceneListScreen`, `SceneListController`); `groups/` (`GroupListScreen`, `GroupListController`); `ui/scene_card.dart`, `ui/group_card.dart`, `ui/scene_countdown.dart`; `ui/confirm_action.dart` (`confirmSubject`); `poll_controller.dart` (tab visibility); `pending_tracker.dart` (`onGroupRefresh`, rule on `ChannelState`); sign-in hint |
| Entry / Config | `lib/entry/config/app.dart` | `CloudClient.scenes` and `.groups`; `_SignedInState` builds the two controllers, the group tracker and `HomeScreen` |
| Tests | `test/unit`, `test/widget`, `test/integration`, `test/goldens`, `patrol_test`, `test/live` | see §8 |
| Fake cloud | `packages/supla_fake_cloud` | routes, state, controls, scope names, fixtures, sanitiser, recorder |

> Superseded by cloud-schedules design §11 · 2026-12-08: the UseCases row's `requiredScopes` holds ten names
> (ADR-0018).
>
> Superseded by management-token design §11 · 2026-12-23: the UseCases row's `requiredScopes` holds fourteen names
> (ADR-0024).

## 7. Security-relevant surface

- **Inputs.** Scene and group lists from the cloud are untrusted:
  - captions are shown only through `Text`;
  - unknown action names are ignored;
  - malformed entries are dropped, and an unreadable body is `ServerError`;
  - `millisecondsToEnd` is clamped to 0–24 h (§5.2).
- **The token's power grows.** The PAT on the phone can run any scene and act on any group (ADR-0016). This moves
  real devices, including gates, locks, valves and heating. It is stored, logged and revoked as today. It cannot
  create, change or delete scenes, groups or schedules.
- **Indirect device control.** A scene or group reaches devices that the channel tab guards (ADR-0013):
  - every scene run is confirmed, and group actions are confirmed by function (ADR-0017);
  - the cloud does not refuse a group `OPEN` on a flooded valve (research K5), so the group card disables Open while
    any online member cannot open (§5.5). An offline member's flags are unknown, and the app cannot guard it.
  - A scene's own operations are not checked at all: the confirmation is the only guard.
- **Live suite.** It only reads scenes and groups. Running a scene or acting on a group live could move the safe
  shutter or any other device.
- **Trust boundaries.** Unchanged: the phone and the account's cloud over HTTPS.
- **PSP data.** The token's scopes widen. No new personal data is stored, and captions are not logged.
- **Polling load.** The polling load grows by one request per visible tab every 10 s. Each scene and each group
  member costs the cloud one supla-server query (research K3, K4).

> Superseded by cloud-schedules design §11 · 2026-12-08: the token can create, change and delete schedules
> (`schedules_rw`, ADR-0018); for scenes and groups it is as before.

## 8. Testing approach

| Level | What | Where |
| --- | --- | --- |
| Unit | `GroupSummary` per kind (switch, light, shutter, valve, binary, a kind with no value), null values left out, offline count, all offline; `groupSummaryText` for each case, including a group with no members ("No state"); `ChannelGroup.offers` and `canOpen`; `Scene.canRun` and `canStop`; `SceneState` from `left` | `test/unit/domain/` |
| Unit | Use cases with in-memory fakes: `RunScene` and `InterruptScene` (refuse a scene that cannot, before any request), `ExecuteGroupAction` (refuses an unoffered kind before any request), `ListScenes`, `ListChannelGroups`; `LoadUserIcons` with ids (distinct, none without ids); `requiredScopes` is the eight; `SignInWithPassword` mints eight | `test/unit/use_cases/` |
| Unit | `PendingTracker.onGroupRefresh`: confirmed only when all online members match, not by an earlier generation, timeout; channel behaviour unchanged | `test/unit/entry/` |
| Unit | `PollController` tab visibility and the `shown: false` start | `test/unit/entry/` |
| Unit | `SceneListController` and `GroupListController`: banner on `NotReachable` and `ServerError`, `onUnauthorized` on `Unauthorized`, `actionError` on `ActionRejected`, pending start and refresh after a group action, icon rounds (first load plus one retry) | `test/unit/entry/` |
| Adapter (`MockClient`) | `listScenes` and `listGroups` parsing, hidden dropped, unknown action names ignored, missing `connected`, bad bodies → `ServerError`, scene 409 → `ActionRejected` with its text, 403 → `Unauthorized`, request paths and bodies | `test/integration/` |
| Integration (fake cloud, `test()`) | List, run, 409 while running, interrupt, group action changes member states, scope 403 on the new routes, a PAT minted with the eight scopes works on all routes | `test/integration/` |
| Fake cloud package | Routes, scope checks, controls, `reset`, sanitiser functions for scenes and groups | `packages/supla_fake_cloud/test/` |
| Widget | `HomeScreen` tabs and per-tab polling (hidden tabs do not poll at start); `SceneCard` states (idle, running with countdown, disabled, rejected); `GroupCard` summary, buttons, pending, Open disabled on a valve group with a flooded member; confirm on scene Run, on valve/gate groups, none on Stop/interrupt and switch groups; `confirmSubject` keeps channel 5 and group 5 apart; empty lists; the sign-in hint names the eight scopes; existing channel tests pass inside `HomeScreen` | `test/widget/` |
| Accessibility | Both tabs, light and dark | `test/widget/accessibility_test.dart` |
| Golden | `SceneCard` (idle, running, disabled), `GroupCard` (mixed, all on, offline, pending), both tab screens, light and dark | `test/goldens/` |
| Patrol | Scenes tab: run (confirm), see running, stop. Groups tab: switch group on, card shows "3 of 3 on" | `patrol_test/` |
| Live | `token-info` eight scopes; scenes and groups lists parse (read-only) | `test/live/` |

> Superseded by cloud-schedules design §11 · 2026-12-08: the Unit, Integration, Widget and Live rows hold for the ten
> scopes of ADR-0018 (cloud-schedules §8).
>
> Superseded by management-token design §11 · 2026-12-23: these rows hold for the fourteen scopes of ADR-0024.

## 9. Open questions

None. Settled during the design (2026-12-06):

- schedules are out;
- all eight scopes are required;
- the app has three tabs;
- group state is polled with `include=state`;
- scene state is polled and counted down locally;
- confirmation is by function for groups and always for scenes;
- hidden items are hidden, and disabled scenes have no Run;
- group cards have buttons only;
- groups use pending tracking;
- live tests are read-only list GETs.

> Superseded by cloud-schedules design §11 · 2026-12-08: schedules are cloud-schedules (M4b); all ten scopes are
> required (ADR-0018); the app has four tabs.
>
> Superseded by management-token design §11 · 2026-12-23: all fourteen scopes of ADR-0024 are required.
>
> Superseded by management-read-views design §11 · 2026-12-23: the app has five tabs, with Manage last.

## 10. Behaviour changes and consequences

- **Every existing token fails the start check once.**
  - Before: a four-scope token passed.
  - Now: the start check needs eight scopes, so the user is signed out and the history is cleared.
  - Who relies on it: every signed-in user, the engineer's live token, and the `token-info` live test.
  - Consequence:
    - e-mail users sign in again, and today's cleanup replaces their PAT;
    - pasted-token users make a new token;
    - the live token is regenerated before the next `just live`;
    - the live test checks eight scopes.

  > Superseded by cloud-schedules plan T20 · 2026-12-09: the start check needs the ten scopes of ADR-0018, in
  > `requiredScopes`, and the live `token-info` test checks ten.
  >
  > Superseded by management-token design §11 · 2026-12-23: both check the fourteen scopes of ADR-0024.
- **E-mail sign-in creates a PAT with eight scopes.**
  - Before: four.
  - Now: eight, as `requiredScopes`.
  - Who relies on it: ADR-0015, the email-sign-in design G3 and §7, the fake cloud's `_scopeNames`, and the
    `sign_in_with_password` tests.
  - Consequence: ADR-0016 supersedes ADR-0015, §11 records the design lines, the fake accepts the new names, and the
    tests expect eight.

  > Superseded by cloud-schedules plan T20 · 2026-12-09: e-mail sign-in creates the PAT with the ten scopes of
  > ADR-0018, as `requiredScopes`.
  >
  > Superseded by management-token design §11 · 2026-12-23: the PAT has the fourteen scopes of ADR-0024.
- **The signed-in home has three tabs.**
  - Before: the channel list was the whole screen.
  - Now: `HomeScreen` holds Channels, Groups and Scenes, with Channels first.
  - Who relies on it: `app_test.dart`, the Patrol tests, the accessibility test and the list goldens, all of which
    find the channel list after sign-in; and the ux-refresh design, whose non-goals ruled out a bottom bar and tabs.
  - Consequence: the channel list is unchanged inside the first tab. Tests that look for it keep working, and the
    goldens of the full screen are regenerated with the navigation bar. §11 records the ux-refresh line.

  > Superseded by cloud-schedules plan T20 · 2026-12-09: `HomeScreen` holds four tabs, Channels, Groups, Scenes and
  > Schedules, with Channels first.
  >
  > Superseded by management-read-views design §11 · 2026-12-23: `HomeScreen` holds five tabs, with Manage last.
- **The sign-in hint names eight scopes.**
  - Before: "Make a token with Channels: Read, Modification, Action execution and Locations: Read".
  - Now: the §5.7 text.
  - Who relies on it: the sign-in widget tests that check the hint, and the token-mode sign-in goldens.
  - Consequence: those tests expect the new text, and the goldens are regenerated.

  > Superseded by cloud-schedules plan T20 · 2026-12-09: the sign-in hint names the ten scopes (ADR-0018), adding
  > "Schedules: Read, Modification".
  >
  > Superseded by management-token design §11 · 2026-12-23: the hint names the fourteen scopes of ADR-0024.
- **`LoadUserIcons` takes ids.**
  - Before: `LoadUserIcons(channels)`, called by the channel list once after its first load, with one retry.
  - Now: it takes icon ids. The channel list keeps its rule, and the scene and group controllers each follow the
    same rule for their own ids (§5.3).
  - Who relies on it: the sensors-meters-icons design §5.3, `load_user_icons_test.dart` and the list controller's
    icon tests.
  - Consequence: those tests pass ids. Each tab asks for its icons at most twice per session. §11 records the
    sensors-meters-icons line.
- **There is a second `PendingTracker` per session.**
  - Before: one tracker, keyed by channel id, shared by the list and the channel screens.
  - Now: the channels keep theirs, and the Groups tab has its own.
  - Who relies on it: CLAUDE.md ("one per app"), the class comment, and the mobile-app-foundation plan T13 (a
    finished task record).
  - Consequence: CLAUDE.md and the comment change (§5.11). The plan record stays.
- **Polling depends on the selected tab.**
  - Before: the channel list polled whenever it was the top route.
  - Now: each tab polls only while it is shown.
  - Who relies on it: `PollController` users and the 10 s cadence.
  - Consequence: the constructor flag `shown` defaults to true, so channel screens are unchanged. The Groups and
    Scenes tabs pass false and do not poll until first selected. With the Groups tab open, the channel list does
    not poll.
- **The confirm helper is keyed by subject.**
  - Before: `confirmAction(context, channel, action)` kept its open set by channel id.
  - Now: `confirmSubject` keys by kind and id, and `confirmAction` wraps it.
  - Who relies on it: every channel screen (ADR-0013).
  - Consequence: there is no change for channels, and their widget tests stay as they are.
- **`PendingTracker`'s rule takes a state.**
  - Before: `_confirms(action, Channel)`.
  - Now: `_confirms(action, ChannelState)`, with `onGroupRefresh` added.
  - Who relies on it: the channel list and the channel screens.
  - Consequence: the results are the same for channels, and the existing tracker tests cover it.
- **The fake cloud gains routes, scope names and a scope check on the new PATCH routes.**
  - Before: the fake had channel routes only, `_scopeNames` held ten names, and the fixture listed four scopes.
  - Now: §5.8.
  - Who relies on it: the integration and fake-cloud tests, the e-mail sign-in tests, and `just ux`.
  - Consequence: `start(token:)` without `scopes:` reports the fixture's eight scopes, so tests that pass explicit
    four-scope lists to test `MissingScopes` keep working. `/_control/actions` gains scene and group entries with a
    `subject` field. Channel entries are unchanged.

  > Superseded by cloud-schedules design §11 · 2026-12-08: `start(token:)` without `scopes:` reports the ten scopes
  > (cloud-schedules §10).
  >
  > Superseded by management-token design §11 · 2026-12-23: it reports the fourteen scopes of ADR-0024.

- **The recorder writes two more files.**
  - Before: three GETs and three files.
  - Now: five, with the sanitiser functions of §5.9.
  - Who relies on it: `just record-fixtures`.
  - Consequence: a recording needs a token with the eight scopes. Recorded scenes and groups have made-up captions
    and no icons.

  > Superseded by cloud-schedules plan T20 · 2026-12-09: the recorder writes six files, `token_info.json`,
  > `channels.json`, `states.json`, `scenes.json`, `channel_groups.json` and `schedules.json` (hand-made entries
  > only, no new GET), and a recording needs the ten scopes of ADR-0018.
  >
  > Superseded by management-token design §11 · 2026-12-23: a recording needs the fourteen scopes of ADR-0024.
- **The live suite reads scenes and groups.**
  - Before: it read channels only.
  - Now: it also makes two list GETs.
  - Who relies on it: the engineer's account.
  - Consequence: no device moves, and the cloud runs one supla-server query per scene and per group member per run.
- **Roadmap M4 loses schedules.**
  - Before: M4 included the schedules list and enable/disable.
  - Now: M4b holds them.
  - Who relies on it: the roadmap (a draft document, edited in place).
  - Consequence: research K6 and K7 are the starting point for M4b.

## 11. Effect on existing specs

| Artifact | Section | Statement | Kind | What holds now |
| --- | --- | --- | --- | --- |
| docs/sdd/design/email-sign-in.md | 2 Goals and non-goals, G3 | "The phone keeps only a token with exactly the four scopes of ADR-0014." | stale | The phone keeps only a token with exactly the eight scopes of ADR-0016 (scenes-groups-schedules §5.7) |
| docs/sdd/design/email-sign-in.md | 4 Options considered, A | "the app uses it to create a PAT with the four scopes, and keeps only the PAT" | stale | The PAT has the eight scopes of ADR-0016 |
| docs/sdd/design/email-sign-in.md | 5.3 Use case `SignInWithPassword`, step 6 | "`saveAccessToken(account)` checks the four scopes with `token-info`" | stale | It checks the eight scopes of ADR-0016 |
| docs/sdd/design/email-sign-in.md | 5.4 Adapter `SuplaPasswordSignInClient` | "`POST` sends `{"name": name, "scope": "channels_r channels_rw channels_ea locations_r"}`" | stale | The scope string holds the eight scopes of ADR-0016 |
| docs/sdd/design/email-sign-in.md | 5.7 Live suite, step 1 | "runs `SignInWithPassword` and checks the four scopes with `token-info`" | stale | It checks the eight scopes |
| docs/sdd/design/email-sign-in.md | 7 Security-relevant surface | "**The PAT.** Exactly four scopes, never expires, stored as today (ADR-0015)." | stale | Exactly eight scopes (ADR-0016); it can also run scenes and act on channel groups |
| docs/sdd/design/email-sign-in.md | 7 Security-relevant surface | "it keeps only the four-scope PAT" | stale | It keeps only the eight-scope PAT |
| docs/sdd/design/email-sign-in.md | 8 Testing approach, Unit row | "exactly the four scopes" | stale | Exactly the eight scopes |
| docs/sdd/plan/email-sign-in.md | Summary | "With it the app creates its own PAT, `Ostoja · <install id>`, with exactly the four scopes." | stale | The PAT has the eight scopes of ADR-0016 |
| docs/sdd/design/channel-writes.md | 5.1 Scopes and session start | "`requiredScopes` becomes `channels_r`, `channels_rw`, `channels_ea`, `locations_r`." | stale | `requiredScopes` is the eight scopes of ADR-0016 |
| docs/sdd/design/channel-writes.md | 5.1 Scopes and session start | "the hint names the four scopes as the Supla web app labels them, "Make a token with Channels: Read, Modification, Action execution and Locations: Read"" | stale | The hint names the eight scopes (scenes-groups-schedules §5.7) |
| docs/sdd/design/channel-writes.md | 5.8 Live check | "The `token-info` test checks that the token grants all four required scopes." | stale | It checks the eight scopes; the live suite also reads scenes and groups, read-only (scenes-groups-schedules §5.10) |
| docs/sdd/design/channel-writes.md | 8 Testing approach, Live row | "`token-info` grants the four scopes" | stale | It grants the eight scopes |
| docs/sdd/threats/channel-writes.md | W6 | "Covered by the sign-in hint naming exactly the four scopes by their web-app labels." | stale | The hint names the eight scopes; an over-scoped token still works |
| docs/sdd/threats/channel-writes.md | Accepted | "Accepted: W6 — a token with more scopes than the four required is accepted without a warning." | stale | A token with more scopes than the eight required is accepted without a warning; the acceptance stands |
| docs/sdd/design/mobile-app-foundation.md | 2 Goals and non-goals | "history charts, scenes, groups, schedules, notifications, …" (non-goals) | stale | Scenes and channel groups are goals of scenes-groups-schedules; cloud schedules move to roadmap M4b |
| docs/sdd/design/mobile-app-foundation.md | 5.3 Flows, Sign in | "if any of `channels_r`, `channels_ea`, `locations_r` is missing from the returned scope, sign-in fails and names the missing scopes" | stale | Sign-in, and the check at every session start, need the eight scopes of ADR-0016 |
| docs/sdd/design/mobile-app-foundation.md | 5.3 Flows, Poll | "A `PollController` runs it every 10 s while the app is in the foreground … and a channel screen is the top route" | stale | Each tab of the home screen has its own `PollController`, which also needs its tab to be shown (scenes-groups-schedules §5.3) |
| docs/sdd/design/mobile-app-foundation.md | 5.4 Fake Supla Cloud | "It serves `/token-info`, `/channels`, `/channels/states` and `PATCH /channels/{id}` from JSON fixtures" | stale | It also serves the scene and channel-group GET and PATCH routes and their controls (scenes-groups-schedules §5.8) |
| docs/sdd/design/mobile-app-foundation.md | 6 Architecture | "`ChannelRepository`, `CloudAccountVerifier`, `AccessTokenStore`" (Domain / Repositories row); "`DecodeCloudAccount`, `SaveAccessToken`, `SignOut`, …" (UseCases row) | stale | Also `SceneRepository` and `ChannelGroupRepository`, and the use cases `ListScenes`, `RunScene`, `InterruptScene`, `ListChannelGroups` and `ExecuteGroupAction` (scenes-groups-schedules §6) |
| docs/sdd/design/mobile-app-foundation.md | 7 Security-relevant surface | "**Least privilege:** the app requests and checks only `channels_r`, `channels_ea`, `locations_r`" | stale | The app requires the eight scopes of ADR-0016 |
| docs/sdd/design/ux-refresh.md | 2 Goals and non-goals | "New navigation: no bottom bar, tabs or room screen; the push routes stay." | contradiction | The signed-in home has a navigation bar with Channels, Groups and Scenes; the push routes stay (scenes-groups-schedules §5.3) |
| docs/sdd/design/sensors-meters-icons.md | 5.3 User icons | "New use case `LoadUserIcons(channels)` asks the repository for every distinct non-null `userIconId` of the channels" | stale | `LoadUserIcons` takes icon ids; the channel list, the Scenes tab and the Groups tab each call it with their own ids, under the same once-plus-one-retry rule, so a session sends at most two rounds of icon requests per tab (scenes-groups-schedules §5.3) |
| docs/sdd/design/sensors-meters-icons.md | 3 Constraints | "icons add one request per 50 icon ids after the first load of a session, and at most one more round if that fails (§5.3)" | stale | This holds per tab: the channel list, the Scenes tab and the Groups tab each load their own icons (scenes-groups-schedules §5.3) |
| docs/sdd/design/open-close-controls.md | 5.3 Confirmation | "Repeat guard: `confirmAction` keeps the ids of channels whose dialog is open" | stale | `confirmAction` wraps `confirmSubject`, whose guard keeps `(kind, id)` keys, so channels, groups and scenes are kept apart (scenes-groups-schedules §5.6) |
| docs/sdd/design/open-close-controls.md | 5.3 Confirmation | "so every place that sends an action goes through it, as ADR-0013 says" | stale | Channel actions go through `confirmAction`; group actions and scene runs go through `confirmSubject`, the same helper underneath (ADR-0017) |
| docs/adr/0013-confirm-gate-lock-and-valve-actions.md | Decision | "Every place in the app that sends a `ChannelAction` goes through one UI helper, `confirmAction`" | stale | Group actions send a `ChannelAction` through `confirmSubject`, which `confirmAction` also uses (ADR-0017) (ADR, not annotated) |
| docs/adr/0013-confirm-gate-lock-and-valve-actions.md | Consequences | "A new screen or entry point that sends actions must call `confirmAction`" | stale | It calls `confirmAction` for channels or `confirmSubject` for groups and scenes (ADR-0017) (ADR, not annotated) |
| docs/adr/0005-flutter-app-structure-and-rest-client.md | Decision | "each new endpoint is added with a fake-cloud fixture and a contract test" | stale | `PATCH scenes/{id}` and `PATCH channel-groups/{id}` have fake-cloud tests only; the live suite never sends them, because they move real devices (scenes-groups-schedules §5.10) (ADR, not annotated) |
| docs/adr/0003-test-strategy-fake-cloud-live-suite-patrol.md | Decision | "The same contract tests, tagged `live`, run on demand against the real cloud" | stale | The scene and group action tests are not run live; only their list reads are (scenes-groups-schedules §5.10) (ADR, not annotated) |

ADR-0015's token decision changes: ADR-0016 supersedes it (§5). ADR-0013 stands. ADR-0017 adds scenes and groups
without changing ADR-0013's channel rule.

## 12. Assumptions

- **Web-app scope labels.** The web app labels the new scopes "Scenes: Read", "Scenes: Action execution", "Channel
  groups: Read" and "Channel groups: Action execution". The web UI was not read (research gap). The plan's live or
  manual check confirms the labels before the hint text is final.
- **The deployed cloud matches supla-cloud `4e2bfb5b`** for the scene and group routes (research U8). The live list
  tests confirm the read side. The 202 and 409 answers are confirmed only by the fake and by code reading.
- **`millisecondsToEnd` is the time left** of a running scene (research U5).
- **Group members' state needs no extra request.** A group's state values have the same shape as `GET /channels`
  state, so `_state(function, value)` parses them.
- **The fake can serve recorded groups.** Recorded groups whose members are not in the fake get their members by
  function, which is enough for the tests.
