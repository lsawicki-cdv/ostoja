# Findings: inv-automation (schedules, scenes, channel groups, reactions)

Category: inv-automation (local). Research: web-and-management (M7b, issue #27). Source root: `/home/lsawicki/Projects/CDV/supla/supla-cloud/` (read-only). No live probes were run (this category is local only). Ostoja side: `/home/lsawicki/Projects/CDV/ostoja/apps/mobile/lib/`.

Tags: **[V]** verified in code or Ostoja code read here. **[D]** declarative: stated in project docs (CLAUDE.md, ADR text) and not re-proven here.

## 1. Inventory

Columns: feature | method and path | scope (role) | PAT or webapp-only | destructive effect | source (file:line).
All rows are PAT-capable: none of these routes checks `ROLE_WEBAPP`. [V] (grep of `ROLE_WEBAPP` in `src/Controller/Api/` hits only IODeviceController:398 and OAuthController.)

| Feature | Method and path | Scope | PAT / webapp | Destructive effect | Source |
| --- | --- | --- | --- | --- | --- |
| Schedules: list (all, per channel, per channel group, per scene) | GET `/schedules`, `/channels/{id}/schedules`, `/channel-groups/{id}/schedules`, `/scenes/{id}/schedules` | `schedules_r`; channel/group/scene variants also `channels_r` / `channelgroups_r` / `scenes_r` | PAT | none | ScheduleController.php:121, 128-147 [V] |
| Schedules: one | GET `/schedules/{id}` (`include=subject,closestExecutions`) | `schedules_r` | PAT | none | ScheduleController.php:162-166 [V]; frontend schedule-executions-display.vue:55 [V] |
| Schedules: create | POST `/schedules` | `schedules_rw` | PAT | none; refused when limit exceeded (ScheduleController.php:175) | ScheduleController.php:170-184 [V] |
| Schedules: edit (full replace) | PUT `/schedules/{id}` (`?enable=true` turns on) | `schedules_rw` | PAT | deletes unconsumed scheduled executions, then regenerates them (ScheduleController.php:198-210) | ScheduleController.php:187-211 [V]; schedule-form.vue:204 [V] |
| Schedules: turn on | PATCH `/schedules` `{enable:[ids]}` (204) | `schedules_rw` | PAT | none | ScheduleController.php:242-258 [V] |
| Schedules: turn off | PUT `/schedules/{id}` with `enabled:false` (no separate disable call) | `schedules_rw` | PAT | removes unconsumed scheduled executions (ScheduleManager.php:229-235) | ScheduleController.php:201-205 [V]; schedule-details-page.vue:31, 181 [V] |
| Schedules: delete | DELETE `/schedules/{id}` (no `safe` check) | `schedules_rw` | PAT | removes the schedule and its unconsumed executions (ScheduleManager.php:258-263) | ScheduleController.php:260-268 [V]; schedule-details-page.vue:188 [V] |
| Schedules: next runs (preview) | POST `/schedules/next-schedule-executions` | `schedules_r` (read-only computation) | PAT | none | ScheduleController.php:285-308 [V]; next-run-dates-preview.vue:72 [V] |
| Schedules: deprecated next-run-dates | POST `/schedules/next-run-dates` | `schedules_r` | PAT | none; 404 at API v2.4+ | ScheduleController.php:270-283 [V] |
| Scenes: list | GET `/scenes` (`include=location,state`, `forIntegration=alexa|google-home` filter) | `scenes_r` | PAT | none | ScenesController.php:149-166 [V] |
| Scenes: list for channel / group / scene | GET `/channels/{id}/scenes`, `/channel-groups/{id}/scenes`, `/scenes/{id}/scenes` | `channels_r` / `channelgroups_r` / `scenes_r` | PAT | none | ScenesController.php:179-226 [V] |
| Scenes: one | GET `/scenes/{id}` (`include=location,state,subject,operations`) | `scenes_r` | PAT | none | ScenesController.php:239-245 [V] |
| Scenes: create | POST `/scenes` | `scenes_rw` | PAT | none; refused when scene limit exceeded (ScenesController.php:283) | ScenesController.php:271-289 [V]; scene-details.vue:227 [V] |
| Scenes: edit (full replace of operations) | PUT `/scenes/{id}` | `scenes_rw` | PAT | deletes all existing scene operations, then refills them (ScenesController.php:322-326) | ScenesController.php:316-332 [V]; scene-details.vue:233 [V] |
| Scenes: delete | DELETE `/scenes/{id}?safe=1` | `scenes_rw` | PAT | without `safe`: deletes the scene and clears dependants (see section 3). With `safe`: 409 listing dependants if any exist | ScenesController.php:340-359 [V]; SceneDependencies.php:52-74 [V]; scene-details.vue:246 [V] |
| Scenes: run / stop | PATCH `/scenes/{id}` `{action: EXECUTE | INTERRUPT | INTERRUPT_AND_EXECUTE}` (202) | `scenes_ea` plus `accessIdContains` | PAT | runs physical actions on member channels | ScenesController.php:382-393 [V]; `CLAUDE.md` says 409 when running or outside activity window [D] |
| Channel groups: list | GET `/channel-groups` (`function=` filter, `include=iodevice,location,state,relationsCount,userIcon`) | `channelgroups_r` | PAT | none | ChannelGroupController.php:117-128 [V] |
| Channel groups: groups of a channel | GET `/channels/{id}/channel-groups` | `channels_r` | PAT | none | ChannelGroupController.php:141-150 [V] |
| Channel groups: one | GET `/channel-groups/{id}` | `channelgroups_r` | PAT | none | ChannelGroupController.php:163-168 [V]; channel-group-details.vue (used) [V] |
| Channel groups: create | POST `/channel-groups` (`channelsIds`, `locationId`, `userIconId`, `caption`, `altIcon`, `hidden`) | `channelgroups_rw` | PAT | none; refused for thermostat and digiglass functions (ChannelGroupController.php:198-210); refused over the group limit (line 192-196) | ChannelGroupController.php:186-217 [V]; channel-group-details.vue:214 [V] |
| Channel groups: edit | PUT `/channel-groups/{id}` (same fields) | `channelgroups_rw` | PAT | replaces the member channel list; reconnects supla-server | ChannelGroupController.php:236-252 [V]; channel-group-details.vue:224 [V] |
| Channel groups: delete | DELETE `/channel-groups/{id}?safe=1` | `channelgroups_rw` | PAT | without `safe`: deletes the group and clears dependants (section 3). With `safe`: 409 listing dependants if any | ChannelGroupController.php:260-287 [V]; channel-group-details.vue:237 [V] |
| Channel groups: action | PATCH `/channel-groups/{id}` `{action}` (202 at v2.3+) | `channelgroups_ea` plus `accessIdContains` | PAT | runs the action on every online member; a partial failure shows only in a later read [D: CLAUDE.md] | ChannelGroupController.php:310-321 [V] |
| Reactions: list all | GET `/reactions` (API 2.4) | `channels_r` | PAT | none | ReactionController.php:159-174 [V] |
| Reactions: list / one per channel | GET `/channels/{id}/reactions`, `/channels/{id}/reactions/{reaction}` (API 2.4) | `channels_r` | PAT | none | ReactionController.php:139-156, 177-196 [V] |
| Reactions: create | POST `/channels/{id}/reactions` (API 2.4) | `channels_rw` | PAT | refused over the reactions limit (line 88) | ReactionController.php:59-95 [V] |
| Reactions: edit | PUT `/channels/{id}/reactions/{reaction}` (API 2.4) | `channels_rw` | PAT | overwrites trigger, action and enabled state | ReactionController.php:97-137 [V]; channel-reaction.vue (delete button) [V] |
| Reactions: delete | DELETE `/channels/{id}/reactions/{reaction}` (API 2.4; no `safe` check) | `channels_rw` | PAT | removes the reaction | ReactionController.php:198-215 [V]; channel-reaction.vue:183 [V] |

Scope names: the scopes in the table come from `DefaultController.php:99-114` (descriptions) and `OAuthScope.php:136-165` (known scopes). Role names are the token scope in upper case (`SuplaOAuth2Authenticator.php:86-90`), so `schedules_rw` gives `ROLE_SCHEDULES_RW`. [V]. The role hierarchy in `config/packages/security.yaml:76-96` has entries for schedules and channel groups but none for scenes. [V] Whether a token stored with `scenes_rw` also carries `scenes_r` is a question for the auth-scopes category. `OAuthScope::addImplicitScopes` (OAuthScope.php:72-83) adds the `_r` scope at scope level. The role check does not use that method, so the stored token must carry both. [V for code; the storage path is open]

API version: scenes, reactions and their 2.4 endpoints return 404 below API 2.4 (ScenesController.php:128-132; ReactionController.php:217-221). The version comes from the `version` request parameter (ApiVersions.php:34-35). [V]

## 2. Object shapes (design-relevant)

**Schedule** (ScheduleController.php:42-79; ScheduleController.php:134-145 of the entity fill): `caption`, `subjectType` (`channel`, `channelGroup` or `scene`) with `subjectId`, `mode` (`once` | `minutely` | `daily` | `crontab`), `dateStart`, `dateEnd`, `retry`, `enabled`, `config: [{crontab, action: {id, param}}]`. Checks in `ScheduleManager::validateSchedule` (ScheduleManager.php:156-200): config length under 2040 characters; action count within the user's `limitActionsPerSchedule`; the action must be among the subject's `possibleActions`; `HVAC_SET_TEMPERATURE` is refused in schedules; the schedule must produce at least one future execution. [V]

**Scene** (ScenesController.php:47-84; SceneRequestFiller): `caption` (max 100), `enabled`, `hidden`, `locationId`, `altIcon`, `userIconId`, `operations: [{subjectType, subjectId, actionId, actionParam, delayMs, waitForCompletion}]`. At least one operation; a maximum per scene (`limitOperationsPerScene`). Response has `estimatedExecutionTime`, `state`, `possibleActions`, `relationsCount`. [V]

**Channel group** (ChannelGroupController.php:44-67; ChannelGroupRequestFiller.php:33-70): `channelsIds` (at least one, all with the same function, at most `limitChannelPerGroup`), `locationId`, `caption` (max 100), `hidden`, `userIconId`, `altIcon`. `state` is a map of member channel id to that channel's state; the cloud gives no aggregate (the Ostoja summary is computed, per CLAUDE.md [D]). [V for shape]

**Reaction** (ReactionController.php:34-45; ValueBasedTriggerRequestFiller.php:22-48): `subjectType`, `subjectId`, `actionId`, `actionParam`, `trigger`, `enabled`, plus activity conditions `activeFrom`, `activeTo`, `activeHours`. The trigger has exactly one key (ValueBasedTriggerValidator.php:299-328):
- `on_change: {name}`: fires on every change of the named field.
- `on_change_to: {lt|le|gt|ge: number, name, resume, duration_sec}`: threshold, with a hysteresis `resume` (ValueBasedTriggerValidator.php:347-371). Only on channel functions in `THRESHOLD_SUPPORT`, except battery fields.
- `on_change_to: {eq|ne: value, name, duration_sec}`: equality (ValueBasedTriggerValidator.php:405-420).
The allowed `name` values depend on the channel function (`ReactionTriggerFieldNames` enum at ValueBasedTriggerValidator.php:23-63; `FIELD_NAMES` at lines 66-141). For example `temperature` needs a thermometer or humidity-and-temperature function, `fae_sum` an electricity meter, and `manually_closed`/`flooding` a valve. [V]

## 3. Destructive and hard-to-undo effects

- **Scene delete, no `safe`**: `SceneDependencies::clearDependencies` (SceneDependencies.php:52-74) deletes the scene's schedules (through `ScheduleManager::delete`), direct links, operations in other scenes that call this scene, reactions, and action triggers that reference it. Then the scene is removed. [V] With `safe=1`, `getDependencies` (lines 30-50) is checked first and a 409 with the lists is returned if any exist (ScenesController.php:345-353). [V] The frontend asks the user first and retries with `safe=0` after the 409 (scene-details.vue:243-246, `skipErrorHandler: [409]`). [V for the 409 path; the dialog text was not read]
- **Channel group delete, no `safe`**: `ChannelGroupDependencies::clearDependencies` (ChannelGroupDependencies.php:50-67) does the same for schedules, direct links, scene operations, reactions and action triggers. [V] The `safe` check is `$request->get('safe', false)` (ChannelGroupController.php:270). PHP treats the string `"0"` as false, so the frontend's `safe=0` works. [V, from PHP truthiness]
- **Schedule delete**: no `safe` check and no dependants to clear. Only the schedule's unconsumed executions are removed first. [V]
- **Reaction delete**: no confirmation and no `safe` check. [V]
- **Scene PUT**: removes every existing operation inside the transaction before refilling (ScenesController.php:322-326). An error in the refill leaves the transaction rolled back, because it runs inside `transactional`. [V]
- **Schedule PUT**: replaces config and dates; regenerates executions. Disabling inside PUT deletes unconsumed executions (ScheduleController.php:199-208; ScheduleManager.php:229-235). [V]
- **Automatic disable**: `ScheduleManager::generateScheduledExecutions` disables a schedule that has no future execution (ScheduleManager.php:107-125). This matches the "enable leaves the schedule off" note in CLAUDE.md [D]. [V for the code path]
- **Physical effects**: scene PATCH and group PATCH run device actions (including `OPEN` on a valve, which skips the flooding guard for groups, per CLAUDE.md [D]). Schedules run actions on their own. Reactions run actions when a trigger fires.
- **Schedule enable/disable**: PATCH enable is not destructive. Disabling through PUT removes queued runs. [V]

## 4. Ostoja coverage today (verified in code)

`apps/mobile/lib/entry/adapters/supla_cloud_rest_client.dart`:
- Schedules: list `schedules?include=…` (lines 163-164), one (168-169), enable by PATCH `schedules` (174-186), disable by reading and then PUT with `enabled: false` (188-201). No create, edit or delete. [V]
- Scenes: list `scenes?include=location,state` (283-284), EXECUTE and INTERRUPT by PATCH (288-291). No create, edit or delete. [V]
- Channel groups: list `channel-groups?include=location,state` (352-353), action by PATCH (357-360). No create, edit or delete. [V]
- Reactions: no code in `apps/mobile/lib` (grep for "reaction" returns nothing). [V]

Scope need, from the list in `CLAUDE.md` (ADR-0018) [D]: the token has `scenes_r`, `scenes_ea`, `channelgroups_r`, `channelgroups_ea`, `schedules_r`, `schedules_rw`, `channels_r`, `channels_rw`, `channels_ea`, `locations_r`. Against section 1 this means:
- Create, edit and delete of **schedules**: covered (`schedules_rw`).
- Create, edit and delete of **reactions**: covered (`channels_rw`).
- Create, edit and delete of **scenes**: needs `scenes_rw`, which is not in the ten scopes.
- Create, edit and delete of **channel groups**: needs `channelgroups_rw`, which is not in the ten scopes.
- Run and stop of scenes and groups: covered (`scenes_ea`, `channelgroups_ea`).

## 5. Observations to carry into the ADR input

1. Reaction PUT and DELETE check `channel.belongsToUser` and the `channels_rw` role, but not `accessIdContains` (ReactionController.php:120, 205). Scene and group routes do check it (ScenesController.php:383; ChannelGroupController.php:237, 261). Not checked whether the channel routes apply access IDs in another place. [V for the annotations; behaviour not tested]
2. Scenes have no role-hierarchy entry (security.yaml:76-96). Whether `scenes_rw` alone is enough for a write that also reads depends on how the token is stored (auth-scopes category).
3. Channel-group creation refuses thermostat and digiglass functions (ChannelGroupController.php:198-210). Ostoja's thermostat cards are therefore not groupable. [V]
4. Schedules do not accept `HVAC_SET_TEMPERATURE` (ScheduleManager.php:184-188). [V]
5. The cloud calls supla-server `reconnect()` after channel group create, edit and delete (ChannelGroupController.php:215, 250, 284). Scene and schedule controllers and `ScheduleManager` make no such call (grep for `suplaServer` in those files returns nothing). So schedule runs are picked up by the scheduler on its own schedule, not by a reload. [V for the cloud side; scheduler internals in supla-core not read, out of scope]

## Gaps and open items

- Behaviour was not probed live. Everything above is from code, not from a run against the account's cloud, so the 409 and 400 responses are unverified. [declarative for response behaviour]
- Dialog texts, UI flows for reaction create and edit (`frontend/src/channels/reactions/`) and the frontend `scenes-api.js` / `schedules-api.js` callers were only sampled, not read in full.
- Limits: defaults are in `src/Entity/Main/User.php:149-181` and the array around line 362. Exact per-plan values were not confirmed.
- Scope storage for implicit `_r` (see section 1) is deferred to the auth-scopes category.

## Rejected Information

| # | Information | Source | Rejection reason | Re-include if |
| --- | --- | --- | --- | --- |
| 1 | Android app's feature set for scenes, groups and schedules | supla-android (not read here) | Mobile gap is category 8 | Mobile gap is in scope for this task |
| 2 | Scheduler execution engine (planning, retry, execution) | supla-core `supla-scheduler` | Only the cloud relay side is in scope | Self-hosted cloud (M8) or scheduler design is in scope |
| 3 | Deprecated schedule endpoints for API below 2.4 (`timeExpression`, `actionId`, `next-run-dates`) | ScheduleController.php:219-228, 270-283, 291-300 | Ostoja uses current API | Ostoja has to support API below 2.4 |
| 4 | Direct links executed through `ExecuteDirectLinkController` | src/Controller | Category 3 (organisation) | Direct links are in scope for this research |
| 5 | Alexa and Google Home flags on scenes (`userConfig`, `forIntegration`) | ScenesController.php:155-163 | Integrations are category 4 | Integrations are in scope |
| 6 | Push notification as a reaction subject | ValueBasedTriggerRequestFiller.php:31-38 | Notifications are category 3 | Notifications are in scope |
| 7 | Dependency cascade for devices and channels | IODeviceDependencies, ChannelDependencies | Category 1 | Device deletion is in scope |
| 8 | Ostoja SRPC live updates and their relation to reactions | CLAUDE.md, ADR-0020/0021 | Live updates are a separate research set | Live reaction state is in scope |
