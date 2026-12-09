# Findings: cloud-schedules (RQ3, Supla Cloud schedules API)

Gatherer: cloud-schedules (web). Layers: Modeling, Implementation. No live request was made.

## Source and pin

Repository `SUPLA/supla-cloud`, default branch, shallow clone read on 2026-12-06.
Pinned commit SHA: `4e2bfb5b503078f32d36f062f49fec9c7019c7d5` (commit date 2026-11-23).

Base for every citation: `https://github.com/SUPLA/supla-cloud/blob/4e2bfb5b503078f32d36f062f49fec9c7019c7d5/<path>#L<n>`.
Short form below: `<path>:<line>`. Code is GPL-2.0; read for behaviour only, nothing is copied.

## 1. Endpoints

All in `src/Controller/Api/ScheduleController.php` (annotations are the route, the OpenAPI doc and the scope check).

| Method and path | Scope (role) | Lines | Notes |
| --- | --- | --- | --- |
| `GET /schedules` | `schedules_r` | 120-125 | list of the user's schedules; optional `sort=<col>|<dir>` |
| `GET /schedules/{id}` | `schedules_r` | 161-167 | adds extra group `subject.relationsCount` |
| `GET /channels/{id}/schedules` | `channels_r` | 127-133 | filter by channel subject |
| `GET /channel-groups/{id}/schedules` | `channelgroups_r` | 135-141 | filter by group subject |
| `GET /scenes/{id}/schedules` | `scenes_r` | 143-149 | filter by scene subject |
| `POST /schedules` | `schedules_rw` | 169-184 | 201; limit check at :175 |
| `PUT /schedules/{id}` | `schedules_rw` | 186-211 | 200 |
| `PATCH /schedules` | `schedules_rw` | 241-258 | bulk, only `enable` list, 204 |
| `DELETE /schedules/{id}` | `schedules_rw` | 260-268 | 204 |
| `POST /schedules/next-schedule-executions` | `schedules_r` | 285-308 | previews 3 runs in the next 6 months for a draft schedule |
| `POST /schedules/next-run-dates` | `schedules_r` | 270-283 | deprecated, refuses API v2.4+ (:276) |

There is no `PATCH /schedules/{id}`; grep of `src` for `schedules/{` finds only the routes above. The `ENABLE` (200)
and `DISABLE` (210) channel actions exist (`src/Enums/ChannelFunctionAction.php:108-109`) and have executors
(`src/Model/ChannelActionExecutor/ScheduleEnableActionExecutor.php:23-30`), but they are for a subject of type schedule
(scene operations, direct links), not exposed as a schedule route in this controller. Confidence: High for the route list
(whole controller read); Medium that no other controller routes actions to schedules (grep only).

Write routes carry `#[UnavailableInMaintenance]` (:173, :190, :245, :264); the listener answers 503
(`src/EventListener/UnavailableInMaintenanceRequestListener.php`, `HTTP_SERVICE_UNAVAILABLE`).

## 2. Include parameter and defaults

- `include` is a comma-separated list (`src/Controller/Api/RestController.php:48-49`). Allowed for API >= 2.3:
  `subject`, `closestExecutions` (`ScheduleController.php:102-108`); the OpenAPI enum says the same (:116).
- An unsupported include gives HTTP 400, message "The following includes are not supported: ... Available: ..."
  (`RestController.php:51-59`).
- `X-Total-Count` header on lists is the user's whole schedule count, not the filtered count (:157).
- Subject-specific lists also use `serializedView`, so `include` works there too.

## 3. Fields of a schedule

OpenAPI schema `Schedule` (`ScheduleController.php:62-79`) plus serializer extras
(`src/Serialization/ScheduleSerializer.php:47-64`):

| Field | Type | Source and notes |
| --- | --- | --- |
| `id` | int | entity `Schedule.php:47-52` |
| `caption` | string or null | `Schedule.php:116-119`; may be absent/null |
| `subjectType` | `channel` / `channelGroup` / `scene` (also `schedule`, `notification`, `other` in the enum, not used for schedules) | enum `src/Enums/ActionableSubjectType.php:26,42-47`; set in serializer :49 |
| `subjectId` | int | serializer :50 |
| `mode` | `once` / `minutely` / `daily` / `crontab` | `src/Enums/ScheduleMode.php:28-31`; serializer :51 |
| `config` | list of `{crontab, action:{id, param}}` | `Schedule.php:80-84`, stored as JSON, max 2048 chars; `action.id` is a numeric action id, `param` may be null (OpenAPI :44-49) |
| `dateStart` | ISO-8601 date-time | `Schedule.php:92-96`; never null |
| `dateEnd` | ISO-8601 or null | `Schedule.php:98-102` |
| `enabled` | bool | `Schedule.php:104-108`, default false |
| `retry` | bool | `Schedule.php:121-125`; forced, see below |
| `function`, `possibleActions`, `ownSubjectType` | | `Schedule.php:258-275`, in group `basic`; schedule pseudo-function `SCHEDULE` |
| `subject` | full channel/group/scene object | only with `include=subject` |
| `closestExecutions` | `{past: [...], future: [...]}` | only with `include=closestExecutions` |

The next-run time is server-computed: it is not a field on the schedule. Clients read `closestExecutions.future`.

`closestExecutions` (`src/Model/Schedule/ScheduleManager.php:207-227`): up to 3 past rows (planned time before now, newest
three, returned ascending) and up to 4 future rows (planned time at or after now, `contextSize + 1`, ascending). Rows come
from the stored scheduled executions, which are generated only 2 to 5 days ahead (`enable` uses `+2days` :250,
`generateScheduledExecutions` default `+5days` :107; the `next_calculation_date` is last run minus 2 days :115). So `future`
can be empty or short for a schedule that is enabled but sparse, and for a disabled schedule it is empty (disable deletes
unconsumed executions, :229-245).

Execution row (`ScheduleController.php:50-61`, `src/Serialization/ScheduledExecutionSerializer.php:104-106`):
`actionId`, `actionParam`, `plannedTimestamp`, `resultTimestamp`, `failed`, `result{id, caption}`.
Result ids 0-10 (`src/Enums/ScheduleActionExecutionResult.php:37-47`): unknown, success, device unreachable, no sensor,
expired, zombie, server unreachable, failure, cancelled, executed without confirmation, valve closed manually or flooding.

`mode` is a stored label only. Planners choose by the shape of each `crontab` string, not by `mode`:
`CronExpressionSchedulePlanner.php:29-31` (valid cron), `IntervalSchedulePlanner.php:41-44` (interval regex),
`OnceSchedulePlanner.php:38-40` (6 whitespace-separated parts), `SunriseSunsetSchedulePlanner.php:93-95`
(sunrise/sunset spec). Chosen in `CompositeSchedulePlanner.php` (`nextRunDate`, `validateCrontab`). A client can show
`mode` as a hint but not rely on it to parse `crontab`. Confidence: High.

Action params are transformed for the API on output (`ScheduleSerializer.php:55-62`), so `param` is in API form, as for
channel actions.

## 4. Enabling and disabling

There are two ways, both under `schedules_rw`:

### 4.1 Bulk enable: `PATCH /schedules`
- Body: `{"enable": [<ids>]}` (`ScheduleController.php:246-257`). Only enable exists; no `disable` key is read.
- Walks the current user's schedules, enables those listed and not yet enabled. Ids not owned or unknown are silently
  ignored. Runs in one transaction.
- Success: 204 with no body. An error in any enable aborts the transaction.

### 4.2 Single schedule: `PUT /schedules/{id}` with `enabled`
- Body is the whole schedule plus `"enabled": true|false` (:197-210). Request parameter `enable` (query or body, read
  via `$request->get`) also turns it on (:201).
- Logic (:201-205): if the schedule is off and (`enable` param or `data.enabled` truthy) then `enable`; else if it is
  on and (`data.enabled` is explicitly false, or the subject is disabled) then `disable`. If `enabled` is absent: an
  enabled schedule stays enabled and a disabled one stays disabled. After that, if enabled, executions are regenerated
  (:206-208). Success 200, body is the entity (`$this->view($schedule, 200)`, :209, not `serializedView`, so no
  `include` groups are applied to the answer; Medium confidence on the exact body shape).
- Because `PUT` validates the full schedule first, a client cannot send only `{"enabled": false}` (see section 5).

### 4.3 Errors when it cannot be enabled
Error body: `{"status": <code>, "message": "..."}` (`src/EventListener/ApiExceptionHandler.php:62-90`); a
`details.propertyPath` is added for assertion errors with a path.
Mapping (:62-69): `HttpException` keeps its status; `Assert\InvalidArgumentException` becomes 400; anything else is 500
with "Internal server error" outside debug.

| Case | Where | Result |
| --- | --- | --- |
| Subject is a channel whose device is disabled | `ScheduleManager.php:248` `Assertion::true(isSubjectEnabled, 'The device is disabled')`; `Schedule.php:174-176` (only channel subjects are checked; groups and scenes are always "enabled") | 400, message "The device is disabled" |
| No future run can be computed (expired `dateEnd`, one-time date in the past, impossible cron) | `ScheduleManager.php:107-125`: when no executions are produced and none are pending in the future, `disable` is called | no error: the call succeeds (204 on PATCH, 200 on PUT) and `enabled` stays false. A client must re-read `enabled` after the call |
| Config invalid on PUT | `ScheduleManager.php:156-200` | 400 (details in section 5) |
| Schedule not owned or unknown | route security `schedule.belongsToUser(user)` (:161, :186) | 403 or 404 (Symfony param-converter/security; not traced to a line; Medium) |
| Missing scope | `is_granted('ROLE_SCHEDULES_RW')` | 403 (framework default; not traced) |
| Maintenance mode | `UnavailableInMaintenance` | 503 |

A subject that was deleted cannot leave a dangling schedule: the foreign keys are `onDelete="CASCADE"`
(`Schedule.php:62,69,76`), so the schedule is deleted with a channel, group or scene. The brief's example
"cannot be enabled because its subject is gone" therefore does not arise; the real blocker is a disabled device.
A disabled channel's device also causes `disable` on any PUT of an enabled schedule (:203).

Enable also resets: `enable` sets enabled, then `generateScheduledExecutions(+2days)`; `disable` deletes only
unconsumed executions and stamps `next_calculation_date` = now (:229-235).

## 5. PUT: replace, not merge

`putScheduleAction` (:191-211) calls `fillSchedule` (:214-239) which:
1. asserts non-empty keys `subjectId`, `subjectType`, `mode`, `config` (:229-233), so a partial body is refused (400,
   assertion error with a property path);
2. finds the subject for the user (`ActionableSubjectRepository::findForUser`, wrong or foreign subject fails);
3. calls `Schedule::fill` (`Schedule.php:134-145`), which overwrites every field it knows:
   `mode`, `subject`, `dateStart` (default **now** when absent), `dateEnd` (**null** when absent), `caption` (**null**
   when absent), `retry` (default **true** when absent), `config`;
4. runs `validateSchedule` (`ScheduleManager.php:156-200`).

So PUT is a full replace of those fields; omitted optional fields are reset to defaults, and `enabled` is the only
field not reset by omission (4.2). A client that edits one field must send back the whole schedule it read. Also,
every PUT calls `deleteScheduledExecutions` (:199) and regenerates, so a PUT of an enabled schedule rebuilds the
future runs.

Validation (400 on failure, `ScheduleManager.php:156-200`):
- config is a non-empty array, JSON length under 2040 (:159-161), at most `limitActionsPerSchedule` entries (default 20
  for a normal account, 40 in another preset; `src/Entity/Main/User.php:154-156,369-370,387-388`), :162-166;
- each entry has exactly two keys, a string `crontab` and an `action` with numeric valid `id` and optional array `param`
  (:167-177);
- the action must be in the subject's `possibleActions` ("Action X cannot be executed on this channel", :178-184);
- `HVAC_SET_TEMPERATURE` is refused: "This action is not supported in schedules." (:185-189);
- params are validated and transformed by the action executor (:190-194);
- the crontab must be recognised by a planner ("Invalid schedule.", `CompositeSchedulePlanner.php` `validateCrontab`);
- a next run within 5 days must be computable, else "Cannot calculate when to run the schedule - incorrect
  configuration?" (:198-199).
- POST also refuses when `isLimitScheduleExceeded` (default `limitSchedule` 20, 150 in the other preset;
  `User.php:149-151,369,387`): "Schedule limit has been exceeded" (:175).

Retry is forced by `setRetry` (`Schedule.php:246-256`): always true for gate and garage-door channels, always false for
group subjects; a client's value is ignored there.

## 6. Subject types

Schedules can target a channel, a channel group or a scene (columns `channel_id`, `channel_group_id`, `scene_id`,
`Schedule.php:60-78`; list filters in `ScheduleListQuery.php:30-43`, `ScheduleRepository`). A schedule cannot target a
schedule (`Schedule.php:155-159`, "You cannot control schedule with schedule."). Before API 2.3 only channels existed
(`ScheduleController.php:193-196, 215-218`); from 2.3 `subjectType`+`subjectId` are used; before 2.4 a flat
`timeExpression`+`actionId` is mapped to a one-entry `config` (:219-228). Current API version is 3
(`src/Model/ApiVersions.php:22-24`: DEFAULT `2.1.0`, LATEST `3`). The schedule's actions are the subject's own possible
actions, so scene subjects use scene actions and group subjects use group actions.

## 7. Scopes

Role = `ROLE_` + upper-cased scope name (`src/Auth/SuplaOAuth2Authenticator.php:89`). Known scopes include `schedules_r`
and `schedules_rw` (`src/Auth/OAuthScope.php:150-165`: `_r` and `_rw` generated for `schedules`). `*_rw` implies `*_r`
(`removeImplicitScopes`, :46). Summary for the schedule feature:
- list, read, next-run preview: `schedules_r`;
- enable, disable, change, create, delete: `schedules_rw`;
- the by-subject lists need the subject's own read scope (`channels_r`, `channelgroups_r`, `scenes_r`) instead.
Whether a personal token may carry `schedules_*` is RQ4 and belongs to cloud-scopes-versions; this file does not claim it.

## 8. Consequences for a client (facts only)

- Reading schedules needs one call: `GET /schedules?include=subject,closestExecutions` (subject is the full object).
- Next run times are `closestExecutions.future[*].plannedTimestamp`; they exist only 2-5 days ahead.
- Disabling needs `PUT` with the full schedule and `enabled:false`; enabling can use `PATCH /schedules {enable:[id]}` (no
  need to resend the schedule) or `PUT`.
- After any enable, re-read `enabled`: a no-run schedule stays disabled with a success code.
- Config text is not human-readable (crontab strings in four dialects).

## Gaps and uncertainty

- Not verified: exact status of foreign/unknown id (403 vs 404), the body shape of PUT answers, how the cloud-hosted
  production differs from this commit (the repo is the source of production; deployed version unknown, no live call).
- The `docs/` API page (`cloud.supla.org/api-docs`) was not read; the OpenAPI annotations in the controller are the same source.
- `SunriseSunsetSchedulePlanner` regex and `Interval` regex contents were not read.

Overall confidence: High (code read directly at a pinned SHA), Medium on error status for access failures.

## Rejected Information

| # | Information | Source | Rejection Reason | Re-include If |
| --- | --- | --- | --- | --- |
| 1 | Planner internals (sunrise/sunset, cron, interval algorithms) | `src/Model/Schedule/SchedulePlanners/` | Server-side computation, not an API contract | The app must preview or edit schedules offline |
| 2 | Schedule create/delete, `next-schedule-executions` preview | `ScheduleController.php:169-184, 260-308` | Roadmap M4 asks for list and enable/disable only | Scope grows to schedule editing |
| 3 | Direct-link and scene-operation use of the ENABLE/DISABLE action | `ScheduleEnableActionExecutor.php` | Not a REST schedule route | Scenes that toggle schedules are in scope |

## Actor Relevance

No Actors section was given in the dispatch; omitted.
