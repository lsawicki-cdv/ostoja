# Findings summary: scenes-groups-schedules

Research question (from `planning/research-brief.md`): what Supla Cloud REST API v3 offers for scenes, channel groups
and schedules (endpoints, shapes, scopes and PAT support, version gates, errors); how the official apps present them;
the impact on the app's four-scope PAT (ADR-0015) and e-mail sign-in; what the app can reuse; and how the fake cloud
and live suite can cover them without side effects.

Merged by the orchestrator on 2026-12-06. No live request was made by any gatherer (the orchestrator ruled live reads
out after the planner offered them).

## Files

| File | Category | Kind | Sources | Pin |
| --- | --- | --- | --- | --- |
| `cloud-scenes.md` | RQ1 | web | supla-cloud controller, entity, serializer, state getter, executors, exceptions (≈15 files) | supla-cloud `4e2bfb5b` (2026-11-23) |
| `cloud-channel-groups.md` | RQ2 | web | supla-cloud controller, entity, serializer, state getter, ≈10 executors, integration test | supla-cloud `4e2bfb5b` |
| `cloud-schedules.md` | RQ3 | web | supla-cloud controller, entity, manager, planners, enums, serializers | supla-cloud `4e2bfb5b` |
| `cloud-scopes-versions.md` | RQ4, RQ5 | web + local | `OAuthScope`, `OAuthController`, `TokenController`, `ApiVersions`, three controllers; ADR-0014/0015 and app code | supla-cloud `4e2bfb5b`; Ostoja `304853a` |
| `official-apps.md` | RQ6 | web | ≈25 Android and iOS files, full repo file lists | supla-android `a206dd38`, supla-ios `05bd9617` |
| `ostoja-reuse.md` | RQ7 | local | `apps/mobile/lib` (≈35 files) | Ostoja `304853a` |
| `ostoja-test-safety.md` | RQ8 | local | fake cloud, sanitiser, recorder, fixtures (keys and counts only), live suite, CLAUDE.md, ADRs, threat notes | Ostoja `304853a` |

## Merged facts

### Scenes (cloud-scenes, cloud-scopes-versions)

- `GET /scenes?include=location,state` (`scenes_r`); `GET /scenes/{id}` also takes `subject`, `operations`. Not
  paginated; `enabled` and `hidden` are fields, not filters. All scene routes 404 below API 2.4; `/api/3/` passes.
- Fields: `id`, `caption`, `enabled`, `hidden`, `estimatedExecutionTime`, `altIcon`, `userIconId`, `locationId`
  (always; `location` with include), `functionId` 2000, `possibleActions` (`EXECUTE`, `INTERRUPT`,
  `INTERRUPT_AND_EXECUTE`), `activeFrom`/`activeTo`/`activeHours`/`activityConditions`.
- `PATCH /scenes/{id}` `{"action": ...}` (`scenes_ea`): 202 empty. 400 missing or wrong action; 409 "being executed"
  (EXECUTE path) or "inactive right now" (outside the activity window); supla-server failure gives an error with
  `details.error = suplaServerError` (status not read). `INTERRUPT` of an idle scene is not distinguished.
- State: `{executing:false}` idle; running adds `initiatorType(Id)`, `initiatorId`, `initiatorName`,
  `millisecondsFromStart`, `millisecondsToEnd`. **No bulk states call**: one supla-server query per scene on every
  `include=state` list.
- Disabled scene: the cloud never checks `enabled`; whether supla-server refuses is unknown.

### Channel groups (cloud-channel-groups, cloud-scopes-versions)

- `GET /channel-groups?include=location,state,userIcon,…&function=` (`channelgroups_r`); members only via
  `GET /channel-groups/{id}?include=channels` (the list refuses `include=channels` with 400). `hidden` not filtered.
- A group has one function, taken from its members (all must match). HVAC and digiglass groups cannot be created.
- State is a map `channelId -> that channel's state` (offline member `{connected:false}`), one supla-server query
  per member. No aggregate, no bulk call; `/channels/states` has no groups.
- `possibleActions` is the function's static default list, same names as channels. Executors refuse some on groups
  (`UP_OR_STOP`); `COPY` needs a source; group `OPEN` on a valve skips the flooding/manual-close 409 guard.
- `PATCH /channel-groups/{id}` (`channelgroups_ea`): 202 empty at ≥ 2.3; one `ACTION-CG-*` command; no per-member
  result. Refusals are 400 (not 409).

### Schedules (cloud-schedules, cloud-scopes-versions)

- `GET /schedules?include=subject,closestExecutions` (`schedules_r`). Fields: `id`, `caption`, `subjectType`
  (`channel`, `channelGroup`, `scene`), `subjectId`, `mode` (label only), `config` `[{crontab, action{id,param}}]`
  (crontab in four dialects), `dateStart`, `dateEnd`, `enabled`, `retry`. Next runs:
  `closestExecutions.future[*].plannedTimestamp`, up to 4, generated only 2–5 days ahead; empty when disabled.
- Enable: `PATCH /schedules {"enable":[ids]}` → 204, or `PUT /schedules/{id}` with `enabled:true`. Disable: only
  `PUT` with the **whole** schedule (`subjectId`, `subjectType`, `mode`, `config` required; omitted `caption`,
  `dateEnd`, `dateStart`, `retry` reset). All need `schedules_rw`, which also allows create and delete.
- Enable of a channel schedule whose device is disabled: 400 "The device is disabled". Enable of a schedule with no
  future run: success code, `enabled` stays false. Deleting a subject cascades to its schedules.

### Scopes and versions (cloud-scopes-versions)

- 28 known scopes; the relevant new ones: `scenes_r`, `scenes_ea`, `channelgroups_r`, `channelgroups_ea`,
  `schedules_r`, `schedules_rw`. `_rw` implies `_r`; `_ea` implies nothing. No `schedules_ea`.
- A PAT can carry all of them; only a webapp token can create one; no edit route, so scopes are fixed at creation.
  `token-info` returns the scope string with implicit `_r` added.
- Version: scenes need ≥ 2.4 (met by `3`); groups have no gate (202 at ≥ 2.3); schedules have `subject` at ≥ 2.3 and
  `config` at ≥ 2.4. No v3-only behaviour found (Medium).

### Official apps (official-apps)

- Three top-level tabs, Channels, Groups, Scenes, each grouped by location (collapsible, search, reorder).
- Scenes: row with Abort (interrupt) and Execute slide-out buttons; running scene shows a per-second countdown from a
  pushed end time; failures go to a generic handler. Groups: two-fraction bar (online share, "active" share computed
  per function from member values), function buttons, tap opens a detail screen; Android confirms valve and amperage
  errors and re-sends as forced. Create and edit in the cloud web UI only; rename in-app.
- **No cloud-schedule feature in either app.** "Schedule" there means the thermostat weekly programme.
- Everything goes over SRPC push; their REST use is logs, meters, photos and icons only.

### App side (ostoja-reuse)

- Reusable: `sendMapped`, `_read`, the five `DomainError`s, `PollController` (any refresh closure),
  `PendingTracker`'s timeout and generation rule, `ConfirmActionDialog`, `UserIconRepository`, `verify`,
  `_handle` error mapping, the per-visit screen pattern.
- Channel-bound: `ChannelRepository`, `execute` (`PATCH channels/{id}`), sealed `ChannelAction`/`ActionKind`/
  `ChannelState`, `ChannelCard`, `confirmAction`, `PendingTracker` and `_actionErrors` keyed by `int` channel id
  (scene and group ids collide).
- `requiredScopes` drives the sign-in check, the start check (sign-out on a miss) and the e-mail PAT mint together.
- "schedule" already names the thermostat weekly programme (`Channel.schedule`, `saveSchedule`, `SaveSchedule`,
  `ScheduleScreen`).
- `_send`: 401/403 → `Unauthorized` (sign-out); 409 → `Conflict` only for `PUT`; for an action (`isAction`) any 4xx
  → `ActionRejected`.

### Testing and safety (ostoja-test-safety)

- Fake: 7 `/api/3` routes, channel-only state, no scene/group/schedule routes, `_scopeNames` rejects the new scopes
  on mint, `PATCH` actions check no scope. Recorder makes 3 GETs; sanitiser is an allow-list (unknown keys dropped,
  captions replaced, icons cleared, weekly schedule made up). Fixtures: 85 channels (42 hand-made), no
  scene/group/schedule keys.
- Live suite: 10 tests (8 read-only, one `STOP` to the safe shutter, one e-mail PAT test). New list GETs fit the
  read-only precedent. Must never run live: scene execute/interrupt, any group action, any schedule write or
  enable/disable, and everything already forbidden.

## Gaps and uncertainties

- supla-server (C) behaviour: disabled scene, offline group members, scene timing semantics, status of the
  "unable to execute" error.
- Status of a foreign or unknown id (403 vs 404) on all three subjects.
- Exact JSON of `possibleActions` entries and `function` objects on groups and scenes (annotations only).
- Deployed cloud version versus the pinned master SHA (no live request).
- iOS error handling and rename; group detail screens; per-function button strings in the official apps.
