# Findings: cloud-scenes (RQ1)

Source: SUPLA/supla-cloud, shallow clone of the default branch, pinned commit
`4e2bfb5b503078f32d36f062f49fec9c7019c7d5` (commit date 2026-11-23). Accessed 2026-12-06. No live request was made.
Citation form: `<path>:<line>` under
`https://github.com/SUPLA/supla-cloud/blob/4e2bfb5b503078f32d36f062f49fec9c7019c7d5/<path>`.
Code was read for behaviour; nothing is copied beyond identifiers. The GitHub wiki page "Channel-Actions" (linked from
`src/Controller/Api/ScenesController.php:369`) and `cloud.supla.org/api-docs/` were not fetched; all claims below come
from the code at the pinned SHA.

## 1. Version gate and base path

- Routes are mounted under `/api/{version}` (`config/routes.yaml:13-19`); the app's `/api/3/` fits `{version}`.
  The version is parsed from the request `version` param, which here is the path segment (`src/Model/ApiVersions.php`,
  `fromRequest`; accepts `v3`, `3`, `2.4`). Default when absent is 2.1.0 (`ApiVersions.php`, `DEFAULT`).
- Every scene route calls `ensureApiVersion24`, which throws 404 when the requested version is below 2.4
  (`src/Controller/Api/ScenesController.php:128-132`; used at `:153`, `:183`, `:243`, `:386`). Version `3` passes.
  Confidence: High.
- K3 claim "scenes need >= 2.4, 404 below" is confirmed. K3's line cites (`:149`, `:239`, `:382-383`, `:128-131`) still
  match this SHA.

## 2. Endpoints

| Purpose | Method and path | Scope | Source |
| --- | --- | --- | --- |
| List | `GET /scenes` | `scenes_r` | `ScenesController.php:149-166` |
| One scene | `GET /scenes/{id}` | `scenes_r` | `:239-245` |
| Execute / interrupt | `PATCH /scenes/{id}` | `scenes_ea` | `:382-393` |
| Scenes that use a channel | `GET /channels/{id}/scenes` | `channels_r` | `:180-186` |
| Scenes that use a group | `GET /channel-groups/{id}/scenes` | `channelgroups_r` | `:200-206` |
| Scenes that use a scene | `GET /scenes/{id}/scenes` | `scenes_r` | `:220-226` |
| Create / update / delete | `POST /scenes`, `PUT` and `DELETE /scenes/{id}` | `scenes_rw` | `:271`, `:316`, `:340` |

All are in the single `ScenesController`. There is no `/scenes/states` route: `grep` of `src/Controller` for a states
route finds only `GET /channels/states` (`src/Controller/Api/ChannelController.php:226`). Confidence: High.

### List query

- `include` (comma-separated, `explode=false`): for the list only `location` and `state` are allowed
  (`ScenesController.php:96-110`: `subject` and `operations` are added only when the route is not `scenes_list`;
  docs enum `:140`). On the single-scene route `location`, `state`, `subject`, `operations` are allowed (`:235`).
- `forIntegration` = `google-home` or `alexa` filters out scenes disabled for that integration (`:155-163`). Not needed
  by the app.
- The list returns every scene of the user filtered by `accessIdContains` (access-ID location check)
  (`:112-117`; voter `src/Auth/Voter/AccessIdSecurityVoter.php:27-39`). It does not filter on `enabled` or `hidden`; the
  client must apply them. The list is not paginated in this controller (no limit/offset params).
- Single scene adds `relationsCount` and `location.relationsCount` (`:244`).

## 3. Response shape (Scene)

OpenAPI schema `Scene` at `ScenesController.php:59-84`, entity groups at `src/Entity/Main/Scene.php`, extra fields at
`src/Serialization/SceneSerializer.php:49-61`.

| Field | Type | Notes | Source |
| --- | --- | --- | --- |
| `id` | int | | `Scene.php:57-59` |
| `caption` | string | `''` when null | `Scene.php:75-79`, `:202-204` |
| `enabled` | bool | default true | `Scene.php:81-85` |
| `hidden` | bool | default false; "shown on client apps or not" | `Scene.php:87-91`, schema `:65` |
| `estimatedExecutionTime` | int ms | | `Scene.php:96-100` |
| `altIcon` | int | 0..`function.maxAlternativeIconIndex` | `Scene.php:102-106`, `:264-267` |
| `ownSubjectType` | string | always `"scene"` | `Scene.php:189-192` |
| `possibleActions` | array | default actions of function 2000: `EXECUTE`, `INTERRUPT`, `INTERRUPT_AND_EXECUTE` | `Scene.php:194-200`; `src/Enums/ChannelFunction.php:432-436` |
| `function` | object | `ChannelFunction.SCENE` (id 2000) | `Scene.php:294-297` |
| `functionId` | int | 2000 | `SceneSerializer.php:52`; schema `ScenesController.php:73` |
| `locationId` | int | always present | `SceneSerializer.php:51` |
| `location` | object | only with `include=location` | `Scene.php:67-73` (group `scene.location`) |
| `userIconId` | int or null | | `SceneSerializer.php:53` |
| `userId` | int | | `SceneSerializer.php:50` |
| `config` | object | public user config from the config translator | `SceneSerializer.php:54` |
| `state` | object | only with `include=state` | `SceneSerializer.php:58-60` |
| `activeFrom`, `activeTo`, `activeHours`, `activityConditions` | nullable | in the `basic` group, so always present; they define when the scene is allowed to run | `Scene.php:147-169` |
| `operations` | array | single-scene route only, `include=operations` | `Scene.php:114-120` |

Not seen in the schema or entity: any `executing` flag directly on the scene object. It lives only under `state`.
`ownSubjectType`/`possibleActions` follow the same pattern as channels and groups.

### Scene operation (single-scene route only)

Fields `actionId`, `actionParam`, `delayMs`, `waitForCompletion`, `subjectType`, `subjectId`, `owningSceneId`, and
`subject` when requested (schema `ScenesController.php:49-58`; serializer
`src/Serialization/SceneOperationSerializer.php:26-37`). Not needed for a list-and-run feature; useful only for a detail
view. Confidence: High.

## 4. Execute and interrupt

- `PATCH /scenes/{id}` with JSON `{"action": "<NAME>"}`; answer is 202 with an empty body on success
  (`ScenesController.php:385-393`; documented `:376`).
- Action names are the `ChannelFunctionAction` names: `EXECUTE` (3000), `INTERRUPT` (3001),
  `INTERRUPT_AND_EXECUTE` (3002) (`src/Enums/ChannelFunctionAction.php:74-76`, `:208-210`; `fromString` at
  `ScenesController.php:389`). The executors register exactly these three for function SCENE
  (`src/Model/ChannelActionExecutor/ExecuteSceneActionExecutor.php:9-15`, `InterruptActionExecutor.php:9-15`,
  `InterruptAndExecuteActionExecutor.php`). Other action names fail with 400
  ("Cannot execute the requested action ... on function ...",
  `src/Model/ChannelActionExecutor/ChannelActionExecutor.php:72-84`); an unknown name fails in
  `fromString` (message not read).
- Behaviour:
  - `EXECUTE` sends `EXECUTE-SCENE` to supla-server and fails with 409 when the scene is already running
    (`src/Supla/SuplaServer.php:412-424`).
  - `INTERRUPT` sends `INTERRUPT-SCENE` via `executeCommand` (`InterruptActionExecutor.php:17-20`); it does not use the
    409 mapping.
  - `INTERRUPT_AND_EXECUTE` sends `INTERRUPT-AND-EXECUTE-SCENE` through the same `executeScene` path
    (`InterruptAndExecuteActionExecutor.php:17-19`).
- Optional integration params (`alexaCorrelationToken`, `googleRequestId`, ...) are stripped and processed apart
  (`ChannelActionExecutor.php:31`, `:86-91`); not relevant to the app.
- The body is `json_decode`d without a content-type check; a missing `action` key gives 400 "Missing action."
  (`ScenesController.php:387-388`).
- 202 only means the command was accepted by supla-server; the scene runs asynchronously. Whether a scene's
  operations later fail on an offline device is not reported by this endpoint (no code path returns it). Confidence:
  High for the API surface; Medium for the "no later error report" claim (absence in this repo; supla-server is
  closed to this research).

## 5. State while running

Single source: `src/Model/ChannelStateGetter/SceneStateGetter.php` (schema `:9-21`, logic `:25-40`).

| Field | Type | When |
| --- | --- | --- |
| `executing` | bool | always |
| `initiatorTypeId` | int 0..8 | only when executing |
| `initiatorType` | string | only when executing; one of `UNKNOWN, DEVICE, CLIENT, IPC, MQTT, AMAZON_ALEXA, GOOGLE_HOME, ACTION_TRIGGER, SCENE` |
| `initiatorId` | int (nullable per schema) | only when executing |
| `initiatorName` | string (base64-decoded; nullable per schema) | only when executing |
| `millisecondsFromStart` | int | only when executing |
| `millisecondsToEnd` | int | only when executing |

- Idle scene: `{"executing": false}` and nothing else (`SceneStateGetter.php:37-39`).
- "Executing" is decided by `millisecondsFromStart || millisecondsToEnd` being non-zero (`:27`). `millisecondsToEnd` is
  time left; it is a server-side estimate, so it may be 0 while still running if `millisecondsFromStart` is non-zero.
  Confidence: Medium (semantics of the two numbers come from supla-server's summary reply, not in this repo).
- Initiator enum values: `src/Enums/SceneInitiatiorType.php:22-32` (class name is spelled so in the source).
- The state is read live from supla-server with `GET-SCENE-SUMMARY` per scene (`SuplaServer.php:431-444`); a failure
  raises `ApiExceptionWithDetails` "SUPLA Server was unable to query for the scene state." (status default, see
  section 7).
- **No bulk state call for scenes.** The only way to get states is `GET /scenes?include=state` (one supla-server
  query per scene inside the serializer, `SceneSerializer.php:58-60`) or `GET /scenes/{id}?include=state`. Compare
  channels, which have `GET /channels/states` (`ChannelController.php:222-250`). To poll running scenes the app must
  re-request the whole list with `include=state` (or per-scene). The cost is one server round trip per scene per poll;
  a household with many scenes should poll less often or only while a scene is known to run.

## 6. Location, icons, hidden

- Location: `locationId` always, `location` object with `include=location` (`Scene.php:67-73`, groups
  `ScenesController.php:98-100`). A scene always has a location (`nullable=false`, `Scene.php:67-70`).
- Icons: a scene has `userIconId` (nullable) and `altIcon`. Built-in icon is picked by function 2000 with `altIcon`
  index up to `maxAlternativeIconIndex` = 19 (`src/Enums/ChannelFunction.php:552`, value for `SCENE`; method name not
  read, treat the table position as Medium confidence). A user icon is a `UserIcon` linked in `scenes` (`Scene.php:108-112`,
  `src/Entity/Main/UserIcon.php:58-60`). Scene visual states: one image (`possibleVisualStates` SCENE => `['default']`,
  `ChannelFunction.php:572`), so a scene user icon carries exactly one image (the user-icon create endpoint requires
  images matching `possibleVisualStates`, `src/Controller/Api/UserIconController.php:71`). `GET /user-icons` is the
  same endpoint the app already uses for channels (scope `channels_r`/`channels_files` pairing not verified here; see
  the scopes finding).
- Hidden: `hidden` is only a flag for client apps ("whether this scene is shown on client apps or not",
  `ScenesController.php:65`). The API does not filter hidden scenes out of the list (`:112-117`), so a client that
  wants to follow the web UI must filter it.

## 7. Errors

Mapping is in `src/EventListener/ApiExceptionHandler.php:64-69` (`HttpException` keeps its status; assertion
`InvalidArgumentException` becomes 400; anything else 500 "Internal server error"). Body shape:
`{"status": <int>, "message": <string>}` plus `details` for `ApiExceptionWithDetails` (`:82-96`).

| Situation | Status | Source |
| --- | --- | --- |
| Version below 2.4 | 404 | `ScenesController.php:128-132` |
| Scene not found or of another user | 404 or 403 (framework param converter and `belongsToUser` in `@Security`) | `:383` |
| Token lacks the scope | 403 (Symfony security) | `:150`, `:240`, `:383` |
| Scene outside the token's access ID locations | 403 (`accessIdContains` in the PATCH security expression); on the list such scenes are silently omitted | `:383`, `:114-116` |
| Missing `action` | 400 "Missing action." | `:388` |
| Action not valid for a scene | 400 | `ChannelActionExecutor.php:73`, `:80-83` |
| Scene already running (`EXECUTE`, `INTERRUPT_AND_EXECUTE` path) | 409 "Scene ID{id} is being executed right now." with details id | `SuplaServer.php:415-416`; `src/Exception/SceneDuringExecutionException.php:23-30` |
| Scene in its inactive period (outside `activeFrom/activeTo/activeHours/activityConditions`) | 409 "Scene ID{id} is inactive right now." | `SuplaServer.php:417-418`; `src/Exception/SceneDuringInactivePeriodException.php:23-30` |
| supla-server refuses or is unreachable | `ApiExceptionWithDetails` "SUPLA Server was unable to execute the scene." with `details.error = suplaServerError`; the status is the class default, not read (assumed 500) | `SuplaServer.php:419-423` |
| State query fails | same style, "unable to query for the scene state." | `SuplaServer.php:437-441` |
| Interrupt when the scene is not running | not distinguished by the cloud; the cloud passes the `INTERRUPT-SCENE` command and only checks that the reply has a `^[A-Z-]+:` prefix (`SuplaServer.php:446-454`) | Medium confidence |

- A disabled scene (`enabled=false`): no check on `enabled` in the controller, executors or `SuplaServer::executeScene`
  (`grep isEnabled` over the controller, repository and executors finds no use). Whether supla-server refuses it is
  not visible here. Treat as unknown; the client should not offer Run for `enabled=false` (matches the web UI
  intent) and the design should decide. Confidence: Medium (absence of evidence).
- "Operation on an offline device" is not an API error of the scene call; it happens inside supla-server after the 202.
  Confidence: Medium.

## 8. Required scopes (as annotated)

| Call | `@Security` expression | Scope |
| --- | --- | --- |
| `GET /scenes` | `is_granted('ROLE_SCENES_R')` (`ScenesController.php:150`) | `scenes_r` |
| `GET /scenes/{id}` | `ROLE_SCENES_R` (`:240`) | `scenes_r` |
| `PATCH /scenes/{id}` | `ROLE_SCENES_EA` and `accessIdContains` (`:383`) | `scenes_ea` |
| `POST/PUT/DELETE /scenes` | `ROLE_SCENES_RW` (`:272`, `:317`, `:341`) | `scenes_rw` |
| `GET /channels/{id}/scenes` | `ROLE_CHANNELS_R` (`:179`) | `channels_r` |
| `GET /channel-groups/{id}/scenes` | `ROLE_CHANNELGROUPS_R` (`:199`) | `channelgroups_r` |

Scope names are listed in `src/Controller/DefaultController.php:127-129` (`scenes_r`, `scenes_rw`, `scenes_ea`) and
generated in `src/Auth/OAuthScope.php:136-166` (`scenes_ea` as an extra, `scenes_r`/`scenes_rw` from the
`scenes` loop). Note the current app's fixed set is `channels_r`, `channels_rw`, `channels_ea`, `locations_r`; a scene
feature needs `scenes_r` and `scenes_ea` added (impact analysis belongs to the scopes finding, RQ4). Whether a PAT can
carry them is not answered here.

## 9. Gaps and uncertainties

- supla-server behaviour (scene summary semantics, disabled scene, offline devices) is outside this repo.
- The HTTP status of `ApiExceptionWithDetails` without an explicit code was not read.
- Docs (OpenAPI site, wiki) were not fetched; the pinned code is treated as the authority.
- Running-scene display in the official apps is RQ6, not here.

## Rejected Information

| # | Information | Source | Rejection Reason | Re-include If |
| --- | --- | --- | --- | --- |
| 1 | Scene create/update/delete bodies, operation entity and delay recalculation | `ScenesController.php:247-359` | Authoring scenes is outside M4 ("execute/stop") | Scope includes editing scenes |
| 2 | `forIntegration` filter for Google Home / Alexa | `ScenesController.php:155-163` | Integration-specific, not needed by the app | Integrations become in scope |
| 3 | Direct links and Google Home PIN/confirmation params | `ChannelActionExecutor.php:93-130` | Other consumers of the same executor | Voice integrations in scope |
| 4 | Schedule and direct-link relations of a scene (`relationsCount`) | `Scene.php:129-138` | Belongs to RQ3 | Cross-subject view of schedules |

## Actor Relevance

No actors identified in the research plan; section not applicable.
