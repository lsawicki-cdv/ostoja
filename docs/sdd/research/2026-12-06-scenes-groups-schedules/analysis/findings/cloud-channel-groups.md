# Findings: cloud channel groups (RQ2)

Category: cloud-channel-groups (web). Layers: Modeling, Implementation.
Access date: 2026-12-06. Read for behaviour only; supla-cloud is GPL-2.0, nothing is copied.

## Source pin

- Repository: https://github.com/SUPLA/supla-cloud, default branch HEAD at read time.
- Commit SHA: `4e2bfb5b503078f32d36f062f49fec9c7019c7d5` (commit date 2026-11-23).
- Read from a shallow clone of that commit, not through the live API. All citations below are
  `https://github.com/SUPLA/supla-cloud/blob/4e2bfb5b503078f32d36f062f49fec9c7019c7d5/<path>#L<n>`; `<path>` is
  abbreviated as `P/` = `src/`. Line numbers are of that SHA.
- No request was sent to any Supla Cloud instance.
- Not read: `config/supla-api-docs.yaml` (the generated OpenAPI file; the controller's `@OA` annotations were read
  instead, they are its source) and the C server (SUPLA Server, a separate repo), which does the real fan-out of a
  group command to devices. See Gaps.

## 1. Endpoints (API v3)

All in `P/Controller/Api/ChannelGroupController.php` (CGC). Route prefix `/api/` (the REST base is `<url>/api/3/`
in the app; the version is selected by request, `P/Model/ApiVersions.php:18-24`, V3 is `LATEST`).

| Method and path | Scope (role) | Notes | CGC line |
| --- | --- | --- | --- |
| `GET /channel-groups` | `channelgroups_r` | `?function=` and `?include=` | 106-128 |
| `GET /channel-groups/{id}` | `channelgroups_r` | adds `include=channels`; also checks access-id | 152-168 |
| `GET /channels/{id}/channel-groups` | `channels_r` | groups a channel belongs to | 130-150 |
| `PATCH /channel-groups/{id}` | `channelgroups_ea` | execute action; 202 | 289-321 |
| `POST /channel-groups` | `channelgroups_rw` | create; 201 | 170-217 |
| `PUT /channel-groups/{id}` | `channelgroups_rw` | update members, caption, location, hidden, icon | 219-252 |
| `DELETE /channel-groups/{id}` | `channelgroups_rw` | 204; with `?safe=1` and dependencies, 409 | 254-287 |

Also exist, read-only and out of M4 scope: `GET /channel-groups/{id}/direct-links`
(`P/Controller/Api/DirectLinkController.php:143-155`), `.../schedules`
(`P/Controller/Api/ScheduleController.php:136-139`), `.../scenes`
(`P/Controller/Api/ScenesController.php:190-202`), all gated by `channelgroups_r`.

There is **no bulk group states endpoint**. `GET /channels/states` (`P/Controller/Api/ChannelController.php:222-258`)
lists only channels and devices (`states` and `devices` keys); groups are not in it. A group's state comes only from
`include=state` on the group endpoints (section 3).

Confidence: High (controller source, annotations match the code, plus integration tests, section 7).

## 2. List, includes, filter, location, hidden, function

- `include` (comma-separated, `explode=false`) on the list: `iodevice`, `location`, `state`, `relationsCount`,
  `userIcon` (CGC:110-114). On the single get, also `channels` (CGC:156-160). `getDefaultAllowedSerializationGroups`
  (CGC:83-96) adds `channels` only when the route is not the list, so `GET /channel-groups?include=channels`
  answers 400 (test: `tests/Integration/Controller/ChannelGroupControllerIntegrationTest.php:203-208`, API 2.4).
  Consequence: the list never carries members; to see members one needs `GET /channel-groups/{id}?include=channels`
  (one request per group) or the group's `state` map keys (section 3).
- `function` filter (CGC:109, 121-126): comma-separated function names (enum names such as the ones used for
  channels), turned into function ids and applied as `function IN (...)`.
- `hidden`: a plain boolean column, `basic` serialization group (always present), default false
  (`P/Entity/Main/IODeviceChannelGroup.php:76-80`). The list does **not** filter hidden groups
  (`returnChannelGroups`, CGC:99-104, filters only by user and access-id voter). Hiding is a client concern: the
  field says "whether this channel group is shown on client apps or not" (CGC:50).
- `location`: `locationId` is always serialized; the `location` object only with `include=location`
  (`P/Serialization/IODeviceChannelGroupSerializer.php:46-49`; entity group `channelGroup.location`, entity
  :58-64). Every group has exactly one location (non-null join column).
- `function`: `functionId` is always serialized (serializer:48); the `function` object (id, name, caption,
  possible visual states, max alt icon index) is a `basic` field (CGC:52-53, `P/Entity/Main/IODeviceChannelGroup.php:88-92`).
  A group's function is **taken from its members**: all members must have the same function, else the request
  fails (`setChannels`, entity:220-234, message "All channels of this group must have function equal to ...").
  The function cannot differ per member and is not set by the client.
- Icons: `userIconId` always present (serializer:49, null when none), `altIcon` integer in `basic`
  (`maxAlternativeIconIndex` comes from the function); `include=userIcon` embeds the icon (CGC:113).
- Access-id filter: the list keeps only groups whose location is in the token's access identifier, if the token has
  one (`P/Auth/Voter/AccessIdSecurityVoter.php:34-45`; used at CGC:102 and CGC:164). A token with no access id sees
  all.
- `relationsCount` (channels, directLinks, schedules, scenes, sceneOperations) only with `include=relationsCount`
  (CGC:60-66; serializer:56-63).
- API 2.4 gate: below 2.4 each group also has a `channelsIds` array (serializer:53-55); from 2.4 it does not, and
  members are only through `include=channels` (single get). The app uses v3, so `channelsIds` never appears.

## 3. Members and state

- Members: many-to-many to channels (`P/Entity/Main/IODeviceChannelGroup.php:66-74`). Serialized under the
  `channels` key, as full `Channel` objects, only on `GET /channel-groups/{id}?include=channels` (CGC:56, 156-160,
  :167).
- **State is per member, not aggregated.** `getStateForChannelGroup` (`P/Model/ChannelStateGetter/ChannelStateGetter.php:91-97`)
  loops the members and builds a map `channelId -> channel state`, where each value is the same state array a single
  channel would give (via `getState`, same file:63-89). The group endpoint serializes it as `state`
  (serializer:50-52, wrapped in a `JsonArrayObject`, so an empty group is `{}` not `[]`). The OpenAPI example is
  `{2: {connected: true}, 45: {connected: true, on: false}}` (CGC:59). There is no "group is on" field; a client has
  to fold the map itself (all on, all off, mixed, some offline).
- Offline member: that member's value is `{connected: false}` (from `getState`, lines 63-89: the loop stops
  merging when `connected` is false; a Supla Server outage gives `{'connected': false}` for each member). Treat a
  missing key and `connected: false` as unknown, not as off.
- Cost: `include=state` triggers one Supla Server query per member (integration test asserts
  `GET-RELAY-VALUE` for each of two members: test:210-224). A list with `include=state` is therefore N x members
  server round trips per poll. Medium confidence on cost beyond the test (inferred; the test shows the per-member
  command, not a timing).
- Single get: `state` only if requested in `include`; the test uses `?include=state` (test:210-224).

## 4. Possible actions per function

- A group's `possibleActions` is just its function's default list (`getPossibleActions`,
  `P/Entity/Main/IODeviceChannelGroup.php:158-164`, via `ChannelFunction::getDefaultPossibleActions`,
  `P/Enums/ChannelFunction.php:225-228`). It is a static table `ChannelFunction::actions()`
  (`P/Enums/ChannelFunction.php:260-455`), not read from members. For a channel the same table is the default, so
  a group lists the same actions as a channel of that function would by default. This is the same set the app's
  `possibleActions` shows for channels **unless** the channel's list was narrowed by device flags (not checked here;
  see Gaps).
- The list can claim an action the executor then refuses. The authoritative check is the executor
  (section 5), not `possibleActions`. Known mismatches for groups:

| Function (ids as in app) | Listed action | Executor result on a group |
| --- | --- | --- |
| roller shutter family | `COPY` | needs `sourceChannelId`, so not a one-tap action (`P/Model/ChannelActionExecutor/CopyActionExecutor.php:53-80`) |
| gate 20 / garage door 30 | `OPEN`, `CLOSE`, `OPEN_CLOSE`, `COPY` | `OPEN` and `CLOSE` have function-keyed executors that do not reject groups (`OpenGateActionExecutor.php:10-22`, `CloseGateActionExecutor.php:10-22`); `OPEN_CLOSE` executor lists the same two functions (`OpenCloseActionExecutor.php:10-16`) |
| valve 500 | `OPEN`, `CLOSE` | `CLOSE` on a group: allowed (the guard rejects non-channel only when the function is not the valve, `CloseActionExecutor.php:21-28`). `OPEN` on a group **skips** the "manually closed or flooding" 409 check, because it runs only for `IODeviceChannel` (`OpenActionExecutor.php:51-`). So a group `OPEN` can open a flooded valve that a single-channel `OPEN` would refuse. |
| roller shutter family (step-by-step) | `UP_OR_STOP`, `DOWN_OR_STOP` executors exist | rejected for groups: "Cannot execute the requested action on channel group." (`UpOrStopActionExecutor.php:34-39`); not in the default list anyway |
| HVAC family | `HVAC_SET_TEMPERATURE(S)`, `TURN_ON/OFF`, modes | listed (`ChannelFunction.php:383-424`) but **groups of these functions cannot be created** (section 6) |

- Per-function lists (from `P/Enums/ChannelFunction.php`, groups inherit them):
  gateway lock 10 and door lock 90: `OPEN` (262-263); gate 20 and garage door 30: `OPEN`, `CLOSE`, `OPEN_CLOSE`,
  `COPY` (264-275); roller shutter 110, roof window 115, facade blind 120 and the derived curtain, vertical blind:
  `REVEAL`, `SHUT`, `REVEAL_PARTIALLY`, `SHUT_PARTIALLY`, `STOP`, `COPY` (276-315, 454-455); terrace awning,
  projector screen, roller garage door 950: same with function captions (292-307); power switch 60, light switch
  70, staircase timer 300: `TURN_ON`, `TURN_OFF`, `TOGGLE`, `COPY` (316-333); dimmer, CCT, RGB, dimmer+RGB (180,
  185, 190, 200, 205): `SET_RGBW_PARAMETERS`, `TURN_ON`, `TURN_OFF`, `TOGGLE`, `COPY` (334-368); valve 500: `OPEN`,
  `CLOSE` (425-428).
  (Numeric ids are from the Ostoja CLAUDE.md function list; the cited file uses constant names.)
- Params are validated by the same per-action executors as channels: e.g. shut-partially takes 1 or 2 of
  `percentage`/`percent`/`tilt` (`ShutPartiallyActionExecutor.php:41-43`); the HVAC temperature executors read
  `temperatureConstraints` only if the subject has user config (`HvacSetTemperatureActionExecutor.php:41-48`), and
  groups do not, so the limits are -1000..1000 for a group (not reachable, since no HVAC groups).

## 5. How an action on a group runs and is answered

Same path as a channel, with the group as the subject.

1. `PATCH /channel-groups/{id}` with JSON body `{"action": "<NAME>", ...params}` (CGC:313-318). Missing `action`:
   400 "Missing action." (`Assertion::keyExists`, CGC:315). Unknown name: `ChannelFunctionAction::fromString`
   fails (400, via the assertion handler below).
2. `ChannelActionExecutor::executeAction` (`P/Model/ChannelActionExecutor/ChannelActionExecutor.php:43-50`): pick the
   executor by action name and the **group's** function id (lines 72-84). No executor for the name: 400 "Cannot
   execute requested action through API."; none for the function: 400 "Cannot execute the requested action X on
   function Y." Then validate/transform params, then execute.
3. Executors build a Supla Server command with the group as the subject. For a group the command is
   `<COMMAND>:<userId>,<groupId>,<params>` with the first `ACTION-` or `SET-` prefix rewritten to `ACTION-CG-` /
   `SET-CG-` (`P/Entity/Main/IODeviceChannelGroup.php:236-241`; a channel uses `userId,deviceId,channelId`,
   `IODeviceChannel.php:502-506`). The integration test confirms the shapes: `turn-on` on a light group gives
   `ACTION-CG-TURN-ON:<user>,<group>`; `open` on a door-lock group gives `SET-CG-CHAR-VALUE:<user>,<group>,1`
   (test:70-90). The server (not the cloud) then fans out to the members.
4. `SuplaServer::executeCommand` (`P/Supla/SuplaServer.php:445-453`) treats the call as a success if the server
   replied with a non-empty line matching `^[A-Z-]+:`; otherwise it throws `ApiExceptionWithDetails` "SUPLA Server
   was unable to execute the action." with `details: {error: "suplaServerError", response: ...}`. A server that is
   down yields `SuplaServerIsDownException` earlier (SuplaServer.php:90-101).
5. Success answer: `ApiVersions::V2_3` or newer gives **202 Accepted** with an empty body, older gives 204
   (CGC:319-320). For v3 it is always 202. This is the same code as `PATCH /channels/{id}`, which also answers 202
   from 2.3 up (ChannelController.php:536-540). **Comparison:** the group path is identical for the client; no
   difference in status code, body or params format. One code-path difference: the group's v2.2-vs-v2.3
   rule differs by one line (channel: 200/204/202 ladder; group: 204/202).
6. **No partial-failure report.** The cloud sends a single command for the whole group and returns 202 as soon as
   Supla Server acks it. There is no per-member result in the response and no code for "some members failed".
   Whether a member was offline or rejected is visible only afterwards, by reading the group's `state`. 202 means
   "committed", as the OpenAPI text says ("Action has been committed.", CGC:304). Confidence: High for the cloud
   side; Medium for what the C server does with offline members (not read).
7. `FlushSuplaServerCommandsOnResponseListener` exists for postponed commands (`P/EventListener/`), not used here:
   the action runs synchronously inside the request.

## 6. Errors and scopes

Errors (handler: `P/EventListener/ApiExceptionHandler.php:62-84`). Body is
`{"status": <int>, "message": "<text>"}`, plus `details` for `ApiExceptionWithDetails`, plus
`details.propertyPath` for assertion failures with a path:

| Status | When (group) |
| --- | --- |
| 400 | `Assert` failure (`InvalidArgumentException`): missing action, unknown action, action not allowed for the function, bad params, forbidden include, "Cannot execute the requested action on channel group" |
| 401 | missing or invalid token (framework; not group-specific) |
| 403 | token lacks the role, or `belongsToUser`/access-id check fails (Symfony `@Security`, CGC:311) |
| 404 | group id unknown or of another user (param converter; Symfony default) |
| 409 | only on `DELETE ?safe=1` with dependencies (body `conflictOn: deletion`, CGC:271-275); and `OpenActionExecutor` valve 409, which does not apply to groups |
| 500 | any other exception, message hidden unless debug (ApiExceptionHandler.php:62-70) |
| 5xx/other | Supla Server unreachable or refusing: `ApiExceptionWithDetails` "unable to execute the action"; its status comes from the exception class (not read; see Gaps) |

Note: an action the executor refuses is a **400** (Assertion), not 403/409, and the same text as for a channel.

Group creation limits (relevant only if the app ever creates groups; M4 is read and act): `POST` fails (400) when
the user's group limit is reached (CGC:192-196) or the function is one of digiglass vertical/horizontal, HVAC
thermostat, HVAC domestic hot water, HVAC thermostat differential, HVAC thermostat heat-cool, or the legacy
thermostat (CGC:198-210). So the cloud can only hold groups of relay, cover, light, dimmer, valve, lock and gate
functions created through API/web; groups of other functions created earlier (e.g. by older versions) are not
excluded from the list and would show their function's action list.

Scopes (names as found):
- OAuth scope names: `channelgroups_r`, `channelgroups_rw`, `channelgroups_ea`
  (`P/Controller/DefaultController.php:116-118`; `P/Auth/OAuthScope.php:136-166`: `channelgroups_ea` plus the
  `_r`/`_rw` pair generated for `channelgroups`).
- Roles: `ROLE_CHANNELGROUPS_R`, `ROLE_CHANNELGROUPS_RW` (implies R), `ROLE_CHANNELGROUPS_EA`
  (`config/packages/security.yaml:78-100`: RW implies R at line 83; the legacy `ROLE_RESTAPI` expands to all
  three at 88-99). `EA` does **not** imply `R`, and `R` is not implied by `EA`.
- Needed per call: list and get: `channelgroups_r`; act: `channelgroups_ea` (PATCH at CGC:311); a group's
  membership list from a channel: `channels_r` (CGC:141). Reading a group's `state` needs only `channelgroups_r`,
  although the state is read from the member channels (no extra scope check, CGC:164). Whether a PAT can carry
  these scopes is RQ4/RQ5 (cloud-scopes-versions), not covered here.
- Access-id gating (`accessIdContains`) applies on get, patch, put and delete, and on list results.

## 7. Response shape

Group object (OpenAPI `ChannelGroup`, CGC:45-67; serializer:46-64). Keys and when present:

| Key | Type | Present |
| --- | --- | --- |
| `id` | int | always |
| `caption` | string, may be empty/null | always (`basic`) |
| `altIcon` | int | always |
| `hidden` | bool | always |
| `ownSubjectType` | `"channelGroup"` | always (entity:153-156) |
| `functionId` | int | always |
| `function` | object (id, name, caption, possibleVisualStates, maxAlternativeIconIndex) | always |
| `locationId` | int | always |
| `location` | Location | `include=location` |
| `userIconId` | int or null | always |
| `userIcon` | object | `include=userIcon` |
| `possibleActions` | array of `{id, name, caption, ...}` | always (entity:158-164) |
| `state` | map `channelId -> state` | `include=state` |
| `channels` | array of Channel | single get, `include=channels` |
| `relationsCount` | object | `include=relationsCount` |
| `channelsIds` | int array | API below 2.4 only |

Same convention as a channel on `possibleActions` (objects with `name`, not bare strings; the shape of
`ChannelFunctionAction` is in `P/Enums/ChannelFunctionAction.php:30-34`). Medium confidence on exact `function`
sub-keys (read from annotations, not from a recorded response).

Create/update request body keys (for reference): `channelsIds`, `locationId`, `userIconId`, `caption`, `altIcon`,
`hidden` (`P/Serialization/RequestFiller/ChannelGroupRequestFiller.php:102-139`). Caption is limited to 100
characters on write (line 132); the column holds 255.

Tests used as evidence: `tests/Integration/Controller/ChannelGroupControllerIntegrationTest.php:70-90` (action to
command), `:180-190` (list v2.4), `:203-208` (include=channels forbidden on list), `:210-224` (state per member),
`:226-260` (location and channels includes).

## 8. Implications for the Ostoja design (observations, not decisions)

- A group fits the existing channel mold: same action names, params and 202. The `PATCH` URL differs
  (`/channel-groups/{id}`) and the scope differs (`channelgroups_ea`), so the current four-scope PAT cannot call it
  (RQ4).
- No bulk state call and no aggregate: a group card needs either per-group `GET ...?include=state` (N requests,
  server fan-out per member) or the list with `include=state` once per poll. The members are identified by
  channel id, and the app already polls `GET /channels/states`, so the app could compute a group's display from the
  channel states it already has, if it knows the membership (one `GET /channel-groups/{id}?include=channels` per
  group, or a single list per group).
- PendingTracker: after a group action nothing confirms completion per member; "pending until the state matches"
  has to be derived from member states.
- Hidden groups are returned; the app must filter them itself (as it should for channels' hidden state, to be
  checked by the Ostoja-side gatherers).
- Group `OPEN` on a valve skips the server-side flooding/manual-close guard (section 4); the app's confirm gate
  (ADR-0013) would be the only protection.

## Gaps and uncertainties

- SUPLA Server (C) behaviour for `ACTION-CG-*`: how it treats offline members, whether it reports partial failure
  in the reply line. Not in supla-cloud; the cloud turns any `^[A-Z-]+:` reply into success. Needs the supla-core
  repo (not in this gatherer's source list).
- The HTTP status for the "SUPLA Server was unable to execute" error comes from `ApiExceptionWithDetails`'s
  constructor default (`P/Exception/ApiExceptionWithDetails.php`), not read. Probably 500 or 400; unverified.
- Whether a channel's `possibleActions` is narrowed from the function default by device flags or channel config
  (and a group's is not): the group value is the static function list (verified); the channel side was not read here.
- `function` object sub-keys and the exact JSON of `possibleActions` entries were not seen in a recorded response
  (annotations only). A live GET would settle both; reading is allowed by the plan, but this gatherer sent none.
- `config/supla-api-docs.yaml` and `https://cloud.supla.org/api-docs/` not compared with the annotations.
- The Ostoja-side channel path (control-breadth findings `supla-api-spec.md`, `supla-source-control.md`) was not
  re-read; the comparison in section 5 is against supla-cloud's `PATCH /channels/{id}` source directly.

## Rejected Information

| # | Information | Source | Rejection Reason | Re-include If |
| --- | --- | --- | --- | --- |
| 1 | Group create/update/delete endpoints, limits, request-filler rules | `ChannelGroupController.php:170-287`, `ChannelGroupRequestFiller.php` | M4 is list and act; group editing is out of scope (web UI) | Scope includes managing groups in-app |
| 2 | Direct links, schedules and scenes that reference a group | `DirectLinkController.php:143`, `ScheduleController.php:136`, `ScenesController.php:190` | Belongs to the schedules and scenes subjects | Cross-subject dependency work is added |
| 3 | `COPY` action and `sourceChannelId` rules | `CopyActionExecutor.php` | Needs a source channel; not a one-tap action | Copying a channel's state is in scope |
| 4 | Google Home / Alexa action params and 409 for disabled integrations | `ChannelActionExecutor.php:93-139` | Third-party integration params, not used by the app | App starts acting as an integration client |
| 5 | HVAC group actions | `ChannelFunction.php:383-424` | HVAC groups cannot be created (CGC:198-210) | Older HVAC groups appear in a real account |

## Actor Relevance

No actors identified in the research plan (actor-agnostic). Section omitted by plan.
