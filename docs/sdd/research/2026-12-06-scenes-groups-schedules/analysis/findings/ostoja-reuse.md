# Findings: ostoja-reuse (RQ7)

Category: `ostoja-reuse` (local). Question: what in the Ostoja app can serve scenes, channel groups and schedules
(roadmap M4), and what must be new.

Repository state: branch `scenes-groups-schedules`, HEAD `304853a` (from the session git status). Files were read
directly from the working tree under `apps/mobile/lib`. No live request, no `~/.config/ostoja.env`, no fixture read.
Paths below are relative to `apps/mobile/lib/` unless stated.

Confidence: High for every code fact (read in full, cited `file:line`). Low or none for what the Supla cloud returns
for scenes, groups and schedules: that is the other gatherers' job (RQ1-RQ3); where this file assumes a cloud
shape, it says so.

## Summary

1. The reusable core is the transport and error layer: `SuplaCloudRestClient._read`/`_send`, `sendMapped`, the
   `DomainError` set, `PollController`, the `MissingScopes` check and the `UserIconRepository` path. These are
   subject-agnostic or nearly so.
2. Everything keyed on a channel is not reusable as is: `ChannelRepository`, `ChannelAction`/`ActionKind`,
   `PendingTracker`, `ChannelListController`, `ChannelCard`, `ChannelIcon` and `confirmAction` all take a `Channel` or
   an `int` channel id, and `execute` hard-codes `PATCH channels/{id}`. Scenes, groups and schedules have their own id
   space that would collide with channel ids in every `int`-keyed map.
3. The name `schedule` is already taken: `Channel.schedule`, `ChannelRepository.saveSchedule` and the `SaveSchedule`
   use case are the thermostat's weekly program (not the Supla schedules API). A Supla schedule port needs another name.
4. Scopes: `requiredScopes` is one set used for the sign-in check, the start check and the PAT minted by e-mail
   sign-in. Adding scene, group or schedule scopes changes all three at once (see "Scopes" below).
5. Rough verdict per subject: scenes and groups reuse the transport, poll, pending and error plumbing with a
   small-to-medium change and need new domain types and a new card; schedules need a new port, entity and screen,
   plus the scope decision. Nothing reusable needs a new library.

## Reuse map

Verdict key: **R** = reusable as is; **S** = reusable with a small change; **N** = new code needed.

| Component | file:line | Scenes | Channel groups | Schedules | Note |
| --- | --- | --- | --- | --- | --- |
| `ChannelRepository` port | domain/repositories/channel_repository.dart:7-15 | N (new port) | N | N | Channel-only methods; pattern reusable |
| `SuplaCloudRestClient._read` / `_send` | entry/adapters/supla_cloud_rest_client.dart:587-634 | S | S | S | Status mapping is PUT- and PATCH-specific (see below) |
| `sendMapped` transport errors | entry/adapters/http_errors.dart:10-28 | R | R | R | Maps timeout, socket, client exception, handshake |
| Error set | domain/errors/errors.dart:1-33 | R | R | R | Five errors, reused as is |
| `verify` (token-info scopes) | entry/adapters/supla_cloud_rest_client.dart:46-51 | R | R | R | Returns all granted scopes |
| `PollController` | entry/flutter/poll_controller.dart:11-115 | R | R | R | Takes any refresh closure |
| `PendingTracker` | entry/flutter/pending_tracker.dart:13-140 | S (key type) | S (key + confirm rule) | N or not used | `int channelId` keys; `_confirms` only knows `ChannelAction` |
| `ChannelListController` | entry/flutter/channels/channel_list_controller.dart:25-231 | N (sibling) | N (sibling) | N | Channel-only refresh, errors and reload |
| `_handle` error mapping | entry/flutter/channels/channel_list_controller.dart:207-219 | R | R | R | Exhaustive over `DomainError` |
| `ChannelListScreen` grouping and rows | entry/flutter/channels/channel_list_screen.dart:93-163 | S | S | N | Groups by `location.id`; needs a `Location` on the item |
| `ChannelCard` | entry/flutter/ui/channel_card.dart:27-277 | N (new card) | N or S | N | Takes `Channel`; widget pieces reusable |
| `ConfirmActionDialog` | entry/flutter/ui/confirm_action.dart:32-55 | R | R | R | Takes verb and caption only |
| `confirmAction` helper | entry/flutter/ui/confirm_action.dart:12-29 | S | S | n/a | Takes `Channel`; `_open` set keyed by channel id |
| `ChannelIcon` / `userIconImageIndex` | entry/flutter/icons/channel_icon.dart:11-68 | S | S | N | Image choice reads `channel.state` |
| `UserIconRepository` / `userIcons` | domain/repositories/user_icon_repository.dart:25-27; entry/adapters/supla_cloud_rest_client.dart:236-292 | R | R | n/a | Takes ids; no channel dependency |
| `LoadUserIcons` | use_cases/load_user_icons.dart:121-134 | S | S | n/a | Collects ids from channels only (128-131) |
| `ChannelAction` / `ActionKind` | domain/entities/channel_action.dart:60-64; domain/entities/action_kind.dart:2-17 | N or S | S (if group uses same kinds) | n/a | Sealed; scene execute/stop are not channel actions |
| `ChannelFunction.supports` / `needsConfirmation` | domain/entities/channel_function.dart:146, 185-195 | n/a | S (only for one-function groups) | n/a | Per function; a mixed-function group has none |
| `ChannelState` (sealed) | domain/entities/channel_state.dart:3-19 | N (new state) | N (new state) | n/a | Per function kind |
| `requiredScopes` and `MissingScopes` | use_cases/save_access_token.dart:5-27 | S (set change) | S | S | Single set for three checks |
| `CheckSavedToken` | use_cases/check_saved_token.dart:49-58 | S | S | S | Start check; sign-out on missing scope |
| `SaveAccessToken` | use_cases/save_access_token.dart:36-41 | S | S | S | Sign-in check |
| `SignInWithPassword` PAT mint | use_cases/sign_in_with_password.dart:99-103 | S | S | S | Passes `requiredScopes` |
| `SaveSchedule` / `saveSchedule` | use_cases/save_schedule.dart:16-30; entry/adapters/supla_cloud_rest_client.dart:131-165 | not reusable | not reusable | name clash | Thermostat program editor |
| `app.dart` wiring | entry/config/app.dart:43-64, 284-296 | S | S | S | New port needs a `CloudClient` field |
| `OstojaApp` screen push pattern | entry/config/app.dart:337-368 | R | R | R | Per-visit controller pattern |

## Details by component

### Domain ports and entities

- `ChannelRepository` (`domain/repositories/channel_repository.dart:7-15`) has `listChannels`, `channelStates`
  (keyed by `Map<int, ChannelFunction>`, line 9-11), `execute(int channelId, ChannelAction)` (line 12), `rename` (13)
  and `saveSchedule` (14). Every method names a channel. New subjects need their own ports (`SceneRepository`,
  `ChannelGroupRepository`, and for schedules a port whose method names do not clash with `saveSchedule`).
- `Channel` (`domain/entities/channel.dart:22-57`) requires `location` (line 26), `state` (28), `online` (29),
  `actions` (30). `offers(kind)` (55-56) is true only when the function supports the kind and the cloud lists it. A
  group or scene that is not a channel cannot use `Channel` without a fake function; the entity is not reusable as a
  wrapper.
- `ChannelAction` is sealed (`domain/entities/channel_action.dart:60-64`); its subtypes cover channel writes only
  (lines 66-218). `ActionKind` (`domain/entities/action_kind.dart:2-17`) has 14 values, all channel wire names. The
  REST mapping is an exhaustive `switch` (`entry/adapters/supla_cloud_rest_client.dart:91-106`), so a new subtype
  breaks compilation there, which is a useful guard.
- `ChannelState` is sealed with one subtype per state kind (`domain/entities/channel_state.dart:3`, subtypes at
  30, 42, 69, 94, 131, 141, 150, 160, 188, 246, 283, 314). Its doc says it is chosen by the channel's function
  (lines 1-2). A scene's running state or a group's aggregate needs a new type outside this hierarchy, or a new
  subtype whose meaning is not per function.
- `ChannelFunction` (`domain/entities/channel_function.dart`): `fromId` maps unknown ids to `unsupported` (70-73);
  `kind` (76) gives the state kind; `supports` (146) and `needsConfirmation` (185-195) are per function. The ADR-0013
  set of confirm-needing functions is at 186-191 (gateway lock, gate, garage door, door lock, valve, roller garage
  door).
- `UserIcon` (`domain/entities/user_icon.dart:17-22`) and `UserIconRepository.userIcons(Set<int>)`
  (`domain/repositories/user_icon_repository.dart:25-27`) take ids, so they are reusable for any subject that has a
  `userIconId`.
- `Location` (`domain/entities/location.dart:1-13`) is a plain id and caption; reusable for any subject that is
  placed in a room.
- `DomainError` family (`domain/errors/errors.dart:1-33`): `Unauthorized` (11-13), `NotReachable` (16-18),
  `ActionRejected` (21-23), `Conflict` (26-28), `ServerError` (31-33). The doc comments give the mapping (lines 10,
  15, 20, 25, 30).

### Use cases

- `ExecuteChannelAction.call(int channelId, ChannelAction)` (`use_cases/execute_channel_action.dart:63-70`): channel
  only.
- `RefreshChannelStates` (`use_cases/refresh_channel_states.dart:74-105`): builds the `channelStates` map from the
  channel list (83-85), copies each channel with its new state (86-104). Scenes or groups need their own refresh; the
  copy-with-new-state shape is the pattern.
- `ListChannels` (`use_cases/list_channels.dart:110-115`): one call.
- `LoadUserIcons` (`use_cases/load_user_icons.dart:121-134`): collects `userIconId` from `Channel`s (128-131) and
  returns without a request when empty (132). Scenes or groups with icons need the id collection extended; the method
  shape is reusable.
- `SaveSchedule` (`use_cases/save_schedule.dart:16-30`) and `InvalidSchedule` (7-14) validate the thermostat's
  weekly program against the loaded one (`_validate`, 32-66). Not a Supla schedule. Its validation style is a
  reusable pattern, not code.
- `SignInWithPassword.call` (`use_cases/sign_in_with_password.dart:87-130`) names the PAT `Ostoja · <install id>`
  (88), mints it with `requiredScopes` (99-103), verifies and saves it (114), deletes the rollback token on failure
  (116-119) and deletes older same-name PATs (122-129). Reusable for any scope set because it takes the set from the
  shared constant.

### Scopes (RQ4 link)

- `requiredScopes` (`use_cases/save_access_token.dart:5-10`) holds `channels_r`, `channels_rw`, `channels_ea` and
  `locations_r`. `MissingScopes` (13-21) and `missingScopesText` (24-27) are generic over any scope name.
- `SaveAccessToken.call` (36-41) takes the granted set from `verify` (37), computes `requiredScopes.difference(granted)`
  (38) and throws on any gap (39). A token with extra scopes passes.
- `CheckSavedToken.call` (`use_cases/check_saved_token.dart:55-57`) runs the same check at session start. A `MissingScopes`
  there makes `_checkToken` (`entry/config/app.dart:306-322`, the `MissingScopes` catch at 311) call `onUnauthorized`,
  which signs out (`app.dart:180-196` and `_leave`, 199-215 region). ADR-0014 lines 26-28 record this as intended.
- `SuplaCloudRestClient.verify` (`entry/adapters/supla_cloud_rest_client.dart:46-51`) splits the `scope` string of
  `token-info`. Reusable for any new scope name.
- `SignInWithPassword` passes the same constant to `createPersonalToken` (`use_cases/sign_in_with_password.dart:99-103`),
  and the adapter sends it joined with spaces (`entry/adapters/supla_password_sign_in_client.dart:72`). So a scope
  added to `requiredScopes` widens the e-mail sign-in PAT too.

Consequences of changing `requiredScopes` (facts, no recommendation):

- Existing saved tokens without the new scope fail the start check and the user is signed out
  (`check_saved_token.dart:56-57`, `app.dart:306-322`). ADR-0014 lines 12-13 say a PAT's scopes cannot be edited, so
  such users must make a new token.
- The e-mail sign-in PAT gets the wider set (`sign_in_with_password.dart:99-103`). ADR-0015 line 36 and its
  consequence line 49 say "exactly the four scopes" and "never the password route's broader set". The code keeps
  the minted set equal to `requiredScopes`, so the ADR and the code move together or the ADR needs a new revision.
- CLAUDE.md says "Required token scopes: exactly `channels_r`, `channels_rw`, `channels_ea` and `locations_r`". The
  code checks a subset (`difference`, `save_access_token.dart:38`), so "exactly" describes the minted PAT, not the
  check. Worth a wording fix when scopes change.

### Repository, adapter and transport

- Factory and bundle: `CloudClient` (`entry/config/app.dart:43-49`) bundles `repository`, `verifier`, `icons`, `logs`
  and `close`. `restClientFactory` (55-64) builds one `SuplaCloudRestClient` for all of them. A new port needs a field
  here and a line at 62.
- `listChannels` GET `channels?include=location,state` (`supla_cloud_rest_client.dart:54-62`).
- `channelStates` GET `channels/states` (65-86). It parses `devices` for `connected` (70-73), keeps only states whose
  id is in the `functions` map (76), and reads `online` by `iodeviceId` (82). Keeping only ids the caller asked for is
  the reusable idea.
- `execute` (89-124) hard-codes `PATCH channels/$channelId` (123) and a body of `action` plus optional fields
  (107-121). Scenes and groups need other paths and possibly other verbs; the method cannot be reused as is.
- `rename` (127-128) and `saveSchedule` (131-165) use `PUT channels/$channelId`. `saveSchedule` sends `config` and
  `configBefore` (160-163) for the thermostat program, which is not the Supla schedules API.
- `_read` (587-599) parses the body and turns any decode or parse failure into `ServerError` (597). Reusable for any
  new GET.
- `_send` (601-634): a 401 or 403 becomes `Unauthorized` (619-621). For `PUT` only: 409 becomes `Conflict` (623) and
  other 4xx become `ActionRejected` (624-626). Then 5xx becomes `ServerError` (628). For any other 4xx: `ActionRejected`
  only when `isAction` is set (630), otherwise `ServerError` (631). Consequences for new calls:
  - A 409 on a `POST` or `DELETE` is not `Conflict`: it becomes `ServerError` unless `isAction` is passed. Scene or
    group "already running" or "changed elsewhere" answers need a branch for those methods.
  - Only `execute` passes `isAction: true` (line 123), and the flag is checked only after the `PUT` branch.
- A 2xx answer is returned as bytes (633); `execute` ignores the body, so the 202 accepted by the channel PATCH is
  not inspected. A 2xx for a scene or group action would be handled the same way unless the new method reads its body.
- `sendMapped` (`entry/adapters/http_errors.dart:10-28`) applies the timeout (10 s default, `supla_cloud_rest_client.dart:34`)
  and maps transport errors to `NotReachable`. Reusable.
- `userIcons` (236-254) batches 50 ids per request (230), checks PNG signature and size (232-233, 256-292), and drops
  invalid icons. Reusable for any subject with `userIconId`.
- `_channel` (318-340) is the mapper pattern: a missing `location` falls back to `locationId` (326), `online` reads
  `state.connected` (331), actions come from `possibleActions` (332). A scene or group mapper would follow it.
- `_actions` (312-316) is tolerant: a bad list means no controls (line 311 comment). `_actionNames` (294-309) maps
  wire names to `ActionKind` and ignores unknown names (`_actions`, 315).
- `_state` (399-461) is an exhaustive switch over `StateKind` with no default. A new state kind for scenes or groups
  breaks compilation here, which is a guard but also forces the change into this adapter.
- `_schedule` (362-397) parses `config.weeklySchedule` and returns `null` for any malformed part (tolerant). This is
  the thermostat program, not the Supla schedules collection, so it is not a template for schedules.

### Polling

- `PollController` (`entry/flutter/poll_controller.dart:11-115`) takes a `Future<void> Function()` (line 12, 18), so it
  is not bound to channels. Interval 10 s (14), backoff 60 s after 3 failures (15-16, 28-29). `_run` counts any
  `Exception` as a failure (79-80), so a `DomainError` counts (`DomainError implements Exception`, errors.dart:1).
- `refreshNow` (58) restarts the cadence and is used after an action (`channel_list_controller.dart:204`).
- `RouteAware` (98-108): the screen registers the controller with the app's `RouteObserver`, so a new screen can own
  its own `PollController` and get the same route and lifecycle behaviour (`channel_list_screen.dart:48-65`).
- Using one controller for two collections: the list's `_refresh` (`channel_list_controller.dart:88-111`) picks
  `_list()` or `_refreshStates(current)` (94). Adding a second collection there would make one failed request fail both
  and would count both toward backoff. A separate `PollController` per screen avoids that; the choice is a design
  question for the design phase.
- Each poll counts one request per 10 s. Scenes or groups polled while the list is visible add to that rate. (The
  rate is a fact of the existing design; the cloud's load is not evidence here.)

### Pending tracker and action state

- `PendingTracker` (`entry/flutter/pending_tracker.dart`):
  - Keys are `int channelId` (`_entries`, line 18; `statusOf`, 20; `start`, 24-28). A scene id and a channel id can be
    equal, so scenes need a key that carries the kind (a sealed key type or a separate tracker).
  - The 30 s timeout (14) and the `afterGeneration` rule (45-58) are subject-agnostic and reusable.
  - `_confirms` (60-87) is an exhaustive switch over `ChannelAction`. A scene execute has no state to confirm
    against; the existing answer for kinds with no readable state is `true` (line 86: `Reveal() || Shut() || Stop() ||
    ShutPartially() || OpenClose() => true`). That is a precedent, not a decision.
  - `onRefresh` (45-58) takes `List<Channel>`. Confirming a group action from its state needs a new overload.
  - Comment says "One app-wide instance" (line 12), but it is created per signed-in session in `_SignedInState`
    (`entry/config/app.dart:285`) and disposed with it. Contradiction to note; see the list below.
- `pendingText` (`entry/flutter/channel_texts.dart:105-108`) is reusable for any subject that uses `PendingStatus`.
- `ChannelListController.act` (`channel_list_controller.dart:184-205`):
  - `_actionErrors` is keyed by `int` channel id (61, 86, 185) and set on `ActionRejected` (194). Same key collision.
  - It calls `_execute(channel.id, action)` (191) and `tracker.start(channel.id, action, ...)` (202), then
    `poll.refreshNow()` (204). The shape (send, start pending, refresh) is the reusable pattern.
  - `SetTemperature` is special-cased (188-189) to the thermostat use case; `default` goes to `_execute` (190-191).
- `_write` (`channel_list_controller.dart:142-153`) reloads the list after a write and handles `Conflict` by
  reloading and rethrowing (145-147). `reload()` (115-131) reloads the channel list only. A scene or group write
  that changes the list needs its own reload.
- `_handle` (207-219) is reusable: `Unauthorized` signs out (209-211), `NotReachable` and `ServerError` set the banner
  (212-215), `ActionRejected` and `Conflict` are left to the caller (216-217).

### Screens, cards and confirmation

- `ChannelListScreen` (`entry/flutter/channels/channel_list_screen.dart`):
  - Title "Channels" (line 71); one scrolling list (106-137) grouped by `location.id` (98-101) with the location caption
    as a section header (111-113). The list rebuilds on controller and tracker changes (82).
  - Two or three columns by width (104); a card with buttons takes a row of its own (145-163, `hasButtonRow`).
  - Long press opens a rename-only sheet (187-206).
  - The mixed-list layout (scenes, groups and channels in location sections) could reuse this screen with an item
    type that has a location; a separate tab needs a new screen. This is a design choice; the code does not decide it.
- `ChannelCard` (`entry/flutter/ui/channel_card.dart`):
  - Takes a `Channel` (line 43); the key is `channel-card-${c.id}` (125), so scene cards need their own key scheme.
  - `_onTap` (63-74) opens a screen by state kind; a scene card has no such screen today.
  - `_control` (223-241) shows a `Switch` for `TurnOn`/`TurnOff` when the channel offers both; reusable as a pattern for
    a group that is on or off.
  - `_buttons` (243-276) lists buttons per `ActionKind` and disables them offline (255); `hasButtonRow` (15-22) controls
    row spanning. A scene "run" or "stop" button is the same widget pattern.
  - The offline rule is `c.online` (117, 120, 236, 255). Scenes and groups have no `online` flag in the entity; the
    brief's "offline device" error case needs a new field or an error path.
  - Pending line (193) and action error line (194-201) are reusable.
  - Attention colouring (76-86) falls through to `_` for unknown states, so new state types do not break it.
  - Primary and secondary text come from `cardPrimary` and `cardSecondary` (`channel_texts.dart:227`, `246`), which
    switch on `ChannelState`. New state types need new cases there.
- `confirmAction` (`entry/flutter/ui/confirm_action.dart:12-29`) takes a `Channel`, uses `channel.function` for the
  rule (17), keeps an open-dialog set keyed by `channel.id` (8, 18, 27), and shows `ConfirmActionDialog` (21-23).
  `ConfirmActionDialog` (32-55) takes `verb` and `caption` only and is reusable as is. ADR-0013 line 31 says any new
  entry point that sends actions must call `confirmAction`, so a scene run that moves gates, doors or valves falls
  under that rule even though the scene is not a channel. The rule is per function, so a scene or a group has no
  function to test (see the list of open questions).
- `ChannelIcon` (`entry/flutter/icons/channel_icon.dart:33-68`): built-in icon per function (`builtInIcon`,
  `channel_texts.dart:112-...`) and user-icon image by state (`userIconImageIndex`, lines 11-30). A scene has no
  function or state, so it needs a built-in icon outside `builtInIcon` and index 0 (the fallback at line 29).
- `ChannelScreenState` mixin (`entry/flutter/ui/channel_screen.dart:8-27`): finds the screen's `Channel` by id (12-17)
  and makes the poll visible. Scene or group detail screens can reuse the mixin shape but not the `Channel` lookup.
- `OstojaApp` opens screens with `MaterialPageRoute` and a new controller per visit (`entry/config/app.dart:337-368`,
  comment at 368, push at 384). A scene or group screen can follow the same route pattern.

### Test-facing code (pointer only)

- Fake cloud, sanitiser, live suite and `/_control/` are RQ8 (`ostoja-test-safety`). Not read here beyond what the
  app code above needs.

## Contradictions and stale statements found (app vs docs)

1. `PendingTracker` is documented as "One app-wide instance" (`pending_tracker.dart:12`) and CLAUDE.md says "one per
   app", but `_SignedInState` creates it per signed-in session (`entry/config/app.dart:285`).
2. `requiredScopes` is "required" in code (`save_access_token.dart:5`) while CLAUDE.md and ADR-0015 say "exactly"
   (see Scopes above). The check is a subset; the minted PAT is the set.
3. The term "schedule" means the thermostat's weekly program everywhere in the app (`channel.dart:47`,
   `channel_repository.dart:14`, `save_schedule.dart`, `supla_cloud_rest_client.dart:131-165`). The M4 roadmap item
   (`docs/roadmap.md:20`) means the Supla schedules collection. The two must be named apart in the design.
4. `ChannelListController` documents that a reload failure "leaves the next poll to run a full load"
   (`channel_list_controller.dart:70-72`, `_reloadPending`); no contradiction, noted for any new list that copies it.

## Open questions for the design (no decision taken)

- Are scenes, groups and schedules shown in the channel list's location sections, or in their own tabs or screens?
  The reuse cost differs (`channel_list_screen.dart:93-163` vs a new screen).
- Does a scene or group action use the existing `ChannelAction`/`ActionKind` set, a new sealed type, or separate
  methods? `ChannelAction` is sealed and the REST switch is exhaustive (`channel_action.dart:60`,
  `supla_cloud_rest_client.dart:91-106`), so either choice touches the adapter and `PendingTracker`.
- How does the ADR-0013 confirm rule apply to a scene or group that includes gates, doors or valves, when
  `needsConfirmation` is per function (`channel_function.dart:185-195`)?
- Which id key does `PendingTracker` and `_actionErrors` use for scenes and groups (`pending_tracker.dart:18`,
  `channel_list_controller.dart:61`)?
- Does a group or scene need `online`, and where does it come from? `Channel.online` (`channel.dart:42`) is the only
  online flag today.
- Are scopes added to `requiredScopes` (`save_access_token.dart:5-10`)? That one choice moves the start check, the
  sign-in check and the e-mail PAT together (see Scopes).
- Is one `PollController` per screen, or one shared refresh (`channel_list_controller.dart:88-111`)?

## Rejected Information

| # | Information | Source | Rejection Reason | Re-include If |
| --- | --- | --- | --- | --- |
| 1 | `save_schedule.dart` validates thermostat setpoints and program keys (`save_schedule.dart:32-66`) | `use_cases/save_schedule.dart` | Thermostat program editor, not the Supla schedules API | Scope includes the thermostat weekly program editing |
| 2 | `_schedule` parser and `WeeklySchedule` 672-quarter model (`supla_cloud_rest_client.dart:362-397`) | `entry/adapters/supla_cloud_rest_client.dart` | Thermostat program, not schedule subjects | A schedule's own fields need the same parsing style |
| 3 | Thermostat temperature dial and `SetThermostatTemperature` (`use_cases/set_thermostat_temperature.dart`) | app | Channel-only control | A scene or group sets a thermostat target |
| 4 | Battery level display (`channel_card.dart:150-151`, `211-221`) | app | Per device; no scene or group battery | Groups aggregate member battery levels |
| 5 | History store, sync and prune (`use_cases/sync_channel_history.dart`, `prune_history.dart`) | app | Channel history only | Scene or group history is wanted |
| 6 | `MeasurementLogRepository` (`domain/repositories/measurement_log_repository.dart`) | app | Channel measurement logs | Scene or group logs exist in the cloud |
| 7 | Sign-out and history clearing (`use_cases/sign_out.dart`, `entry/config/app.dart:199-215`) | app | Unchanged by new subjects unless they store data | New on-device cache for scenes or groups |
| 8 | Fake cloud route and scope validation (RQ8) | `packages/supla_fake_cloud` | Other gatherer | Test gatherer reports on it |
