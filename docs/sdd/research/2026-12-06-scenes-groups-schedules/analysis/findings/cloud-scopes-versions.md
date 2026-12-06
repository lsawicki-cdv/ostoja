# Findings: cloud-scopes-versions (RQ4, RQ5)

Category: cloud-scopes-versions (web). Layers: Big Picture, Modeling. Research type: mixed.
Access date: 2026-12-06. Method: raw files read with plain HTTP GET, no authentication, no request to any Supla
Cloud instance, no token.

**Pinned commit**: `SUPLA/supla-cloud` branch `master`, SHA `4e2bfb5b503078f32d36f062f49fec9c7019c7d5`
(commit date 2026-11-23T08:01:45Z). Every `[cloud] path:line` below is
`https://raw.githubusercontent.com/SUPLA/supla-cloud/4e2bfb5b503078f32d36f062f49fec9c7019c7d5/<path>` at that line.
Source is GPL-2.0: behaviour is described, nothing is copied.

## 1. Full scope list (RQ4)

`[cloud] src/Auth/OAuthScope.php:136-165` (`getAllKnownScopes`) builds the list from 8 fixed names plus
`<x>_r` and `<x>_rw` for 10 resources:

| Group | Names |
| --- | --- |
| Fixed | `restapi` (comment: "deprecated, remove in v3"), `offline_access`, `channels_ea`, `channelgroups_ea`, `channels_files`, `state_webhook`, `mqtt_broker`, `scenes_ea` |
| `_r` and `_rw` pairs | `accessids`, `account`, `channels`, `channelgroups`, `clientapps`, `directlinks`, `iodevices`, `locations`, `scenes`, `schedules` |

That is 8 + 20 = 28 known scopes. Notes:

- `getSupportedScopes()` = all known minus `restapi` (`OAuthScope.php:128-130`). A PAT may carry only supported
  scopes (section 3).
- The brief's guess `schedules_rw` is right. There is no `schedules_ea`, `schedules_files`, or any other schedule
  scope. The `_ea` (execute action) scopes are only `channels_ea`, `channelgroups_ea`, `scenes_ea`.
- Implicit scopes: holding `X_rw` implies `X_r` (`OAuthScope.php:72-83`, `addImplicitScopes`, applied to every
  `_rw` name in the supported list). `_ea` does NOT imply `_r` or `_rw`, and `_rw` does NOT imply `_ea`.
- The stored token scope has implicit scopes added: `AccessToken::setScope` ends in `->addImplicitScopes()`
  (`src/Entity/Main/OAuth/AccessToken.php:151-153`) and so does PAT creation (`src/Auth/SuplaOAuth2.php:165`).
  So `token-info` for a PAT created with `channels_rw` lists `channels_r` too.
- Webapp token scope = all supported minus `offline_access`, `state_webhook`, `mqtt_broker`
  (`OAuthScope.php:117-122, 132-134`). It therefore contains every scenes, channel-group and schedule scope.

Confidence: High (the list is one function in one file).

## 2. Scopes per endpoint (RQ4)

Roles come from the token scope: each scope name becomes `ROLE_<UPPERCASE>` when the token is sent in the
`Authorization` header (`src/Auth/SuplaOAuth2Authenticator.php:87-90`). Each endpoint carries a `@Security`
annotation. Table is from the three controllers.

### Scenes (`src/Controller/Api/ScenesController.php`)

| Endpoint | Scope check | Line |
| --- | --- | --- |
| `GET /scenes` (list; default groups `location`, `state`, no `operations`) | `ROLE_SCENES_R` | 149-150, 96-110 |
| `GET /scenes/{scene}` (full, with `subject`, `operations`) | `ROLE_SCENES_R` | 239-240 |
| `GET /channels/{channel}/scenes` | `ROLE_CHANNELS_R` (not scenes) | 179-180 |
| `GET /channel-groups/{group}/scenes` | `ROLE_CHANNELGROUPS_R` | 199-200 |
| `GET /scenes/{scene}/scenes` | `ROLE_SCENES_R` | 219-220 |
| `POST /scenes`, `PUT /scenes/{scene}`, `DELETE /scenes/{scene}` | `ROLE_SCENES_RW` | 271-272, 316-317, 340-341 |
| `PATCH /scenes/{scene}` (execute / stop; body `action`; answers 202) | `ROLE_SCENES_EA` and `accessIdContains` | 382-393 |

### Channel groups (`src/Controller/Api/ChannelGroupController.php`)

| Endpoint | Scope check | Line |
| --- | --- | --- |
| `GET /channel-groups` | `ROLE_CHANNELGROUPS_R` | 117-118 |
| `GET /channel-groups/{group}` | `ROLE_CHANNELGROUPS_R` and `accessIdContains` | 163-164 |
| `GET /channels/{channel}/channel-groups` | `ROLE_CHANNELS_R` | 141-142 |
| `POST`, `PUT`, `DELETE /channel-groups[/{id}]` | `ROLE_CHANNELGROUPS_RW` | 186-187, 236-237, 260-261 |
| `PATCH /channel-groups/{group}` (action; 202 at API >= 2.3, else 204) | `ROLE_CHANNELGROUPS_EA` and `accessIdContains` | 310-319 |

### Schedules (`src/Controller/Api/ScheduleController.php`)

| Endpoint | Scope check | Line |
| --- | --- | --- |
| `GET /schedules`, `GET /schedules/{id}` | `ROLE_SCHEDULES_R` | 120-121, 162-163 |
| `GET /channels/{c}/schedules` | `ROLE_CHANNELS_R` | 128-129 |
| `GET /channel-groups/{g}/schedules` | `ROLE_CHANNELGROUPS_R` | 136-137 |
| `GET /scenes/{s}/schedules` | `ROLE_SCENES_R` | 144-145 |
| `POST /schedules`, `PUT /schedules/{id}`, `DELETE /schedules/{id}` | `ROLE_SCHEDULES_RW` | 170-171, 187-188, 261-262 |
| `PATCH /schedules` (bulk enable; body `enable: [ids]`; answers 204) | `ROLE_SCHEDULES_RW` | 242-257 |
| `POST /schedules/next-schedule-executions` (preview) | `ROLE_SCHEDULES_R` | 286-287 |

Findings that matter for design:

- **Read**: scenes need `scenes_r`, groups need `channelgroups_r`, schedules need `schedules_r`.
- **Execute** a scene or group: `scenes_ea` / `channelgroups_ea`. These are separate names. They do not imply the
  `_r` scope, so an execute-only token can run an action on a known id but cannot list.
- **Schedules have no execute scope**: enable and disable are writes, so they need `schedules_rw` (the highest
  schedule scope), the same scope that creates and deletes schedules. There is no way to hold "enable/disable only".
- **Enabling a schedule**: bulk `PATCH /schedules` handles only `enable` ids; `ScheduleController.php:246-255` has
  no `disable` branch. Disabling goes through `PUT /schedules/{id}` with `enabled: false` (`ScheduleController.php:
  191-210`), which needs the full schedule body (`fillSchedule`, lines 214-238: asserts `subjectId`, `subjectType`,
  `mode`, `config`). To be confirmed by the cloud-schedules gatherer; flagged here only as a scope fact.
- Schedule listing for scene and group subjects, and the subject lookup, cost no extra scope beyond `schedules_r`
  (the per-subject routes under `/scenes/..` and `/channel-groups/..` need the subject's `_r`).
- The existing app list call `GET /channels?include=location,state` needs `channels_r` and `locations_r`; scenes and
  groups lists include `location` by serialization group (`ScenesController.php:96-100`,
  `ChannelGroupController.php:83-90`), with no extra `locations_r` check seen in the controller annotations.
  (Medium: only the controller was read, not the serializer.)
- Per-resource `accessIdContains` (`AccessIdSecurityVoter`) also gates item reads and actions and filters list
  results (`ScenesController.php:112-117`, `ChannelGroupController.php:99-104`). It matters only for tokens made
  for an access identifier, not for ordinary PATs. Not investigated further.

Confidence: High for the annotations; Medium for the effect of voters.

## 3. Personal access tokens (RQ4)

- **Can a PAT carry the new scopes? Yes.** `POST /api/{version}/oauth-personal-tokens` takes `name` and `scope`,
  removes only the non-webapp scopes (`offline_access`, `state_webhook`, `mqtt_broker`), requires at least one
  scope, then `createPersonalAccessToken` calls `ensureThatAllScopesAreSupported()` and `addImplicitScopes()`
  (`[cloud] src/Controller/Api/OAuthController.php:158-175`; `src/Auth/SuplaOAuth2.php:163-170`;
  `OAuthScope.php:117-122`). Supported = known minus `restapi`, so `scenes_r`, `scenes_ea`, `channelgroups_r`,
  `channelgroups_ea`, `schedules_r`, `schedules_rw` are all accepted. An unsupported name makes an `ApiException`.
- **Who may create one**: only a webapp-scoped token (`@Security("is_granted('ROLE_WEBAPP')")`,
  `OAuthController.php:158-160`). That matches ADR-0015's use of the `webapp-auth` token.
- **Are PAT scopes fixed at creation? Yes, no edit route.** The only personal-token routes in the controller are
  `GET /oauth-personal-tokens` (line 149), `POST` (158) and `DELETE /oauth-personal-tokens/{accessToken}`
  (181-183). No `PUT` or `PATCH`. The scope is set in the constructor path and `AccessToken::setScope` only
  validates and adds implicit scopes. So a token missing a scope must be replaced (consistent with ADR-0014).
- **Non-expiring**: a PAT has `expiresAt = 0` and `isPersonal()` is `!getExpiresAt()`
  (`src/Entity/Main/OAuth/AccessToken.php:99, 155-157`).

Confidence: High.

## 4. Does `token-info` return the scopes? (RQ4)

Yes. `GET /token-info` has no `@Security` annotation (so any valid token reads it) and returns
`userShortUniqueId`, `scope` (a single space-separated string, `$accessToken->getScope()`) and `expiresAt` (0 for a
PAT) (`[cloud] src/Controller/Api/TokenController.php:136-158`). The string includes the implicit `_r` scopes
(section 1). The app's parser already handles this form (local `supla_cloud_rest_client.dart:46-50`).

Confidence: High.

## 5. API version gates (RQ5)

Version enum `src/Model/ApiVersions.php:17-24`: `2.1.0`, `2.2.0`, `2.3.0`, `2.4.0`, `3` (`LATEST` = `3`;
`DEFAULT` = `2.1.0`, used when the request names none). The version is the `{version}` URL prefix
(`[cloud] config/routes.yaml:13-25`: `/api/{version}` plus an unversioned `/api` route), parsed by `fromString`
(`ApiVersions.php:42-62`, accepts `v?N.N` and `3`; anything else gives 400 with the supported list).
Gates use `isRequestedEqualOrGreaterThan` (`ApiVersions.php:27-32`), which is a `version_compare`. So `3` counts as
>= `2.4.0`. The server also lists `supportedApiVersions` in `server-info` (`ServerController.php:96-105`), and adds
`serverStatus` at >= 2.4 (line 123).

| Subject | Gate | Evidence |
| --- | --- | --- |
| Scenes, all routes | **Hidden below 2.4**: `ensureApiVersion24` throws `NotFoundHttpException` (404) when the requested version is under 2.4.0. Present in v2.4 and v3 alike. | `ScenesController.php:128-132` and the call at lines 153, 183, 203, 223, 243, 275, 320, 344, 386 |
| Channel groups | **No version gate on existence.** PATCH status differs: 202 at >= 2.3, 204 below. | `ChannelGroupController.php:319` |
| Schedules | Response shape: at >= 2.3 the default groups are `subject`, `closestExecutions`; below it they are `channel`, `iodevice`, `location`, `closestExecutions`. At < 2.3 a write is mapped to `subjectType=channel`. | `ScheduleController.php:102-108, 193-196, 215-218` |
| Schedules, `config` | At >= 2.4 the body carries `config` (a list of `{crontab, action}`); below it the cloud converts `timeExpression`, `actionId`, `actionParam` into `config`. | `ScheduleController.php:219-228, 289-299` |
| Schedules, preview route | `POST /schedules/next-run-dates` is **refused at >= 2.4** (assertion "Endpoint not available in v2.4"); the replacement is `POST /schedules/next-schedule-executions`, which at < 2.4 accepts the old fields. | `ScheduleController.php:271-278, 286-299` |

Answers:

- **Scenes need >= 2.4**: yes, confirmed (the brief's "v2.4" assumption holds). Ostoja pins `/api/3/`, so the gate
  is satisfied.
- **v3-specific differences**: in these three controllers no check is for `V3` itself; v3 behaves as 2.4 and
  later. The only `v3` marker found is the `restapi` scope comment "deprecated, remove in v3"
  (`OAuthScope.php:138`). A full v2.4 versus v3 diff would need the changelog or other controllers; not done here.
  Confidence for "no v3-only behaviour in scenes, groups or schedules at this SHA": Medium (checked only these
  controllers and `ApiVersions`; serialization-group classes also read `version`, which was not checked).
- **Older-version differences**: scenes absent below 2.4 (404); groups answer 204 not 202 below 2.3; schedules lose
  `subject` below 2.3 and `config` below 2.4. The app at `/api/3/` meets none of them.
- The `server-info` route is excluded from authentication in `config/packages/security.yaml:64`
  (`server-info` in the public path list), so version support can be read without a token. Whether the app should
  read it is a design question, not decided here.

## 6. Impact on Ostoja's fixed four-scope PAT (RQ4)

Local facts:

- **ADR-0015** (`docs/adr/0015-email-sign-in-creates-own-pat.md`, "Decision" and "Consequences"): the PAT has
  exactly `channels_r`, `channels_rw`, `channels_ea`, `locations_r`, "all four required", checked through
  `GET /api/3/token-info` at sign-in and every session start; "never the password route's broader set"; the app
  "holds no token that could delete it" after sign-out; a reinstall leaves the earlier PAT until the user revokes
  it. ADR-0014 (superseded by 0015) says a PAT's scopes cannot be edited, "a user who needs a new scope generates a
  new token in the Supla web app and revokes the old one" (`docs/adr/0014-token-requires-channels-rw-checked-each-session.md:12-15`).
  Accepted ADRs are not rewritten (CLAUDE.md "Process and commits"), so adding scopes needs a new ADR that
  supersedes 0015's token clause.
- **Start check**: `requiredScopes` is a `const` set of exactly those four (`apps/mobile/lib/use_cases/save_access_token.dart:5-10`);
  `SaveAccessToken` throws `MissingScopes` for any missing name (lines 36-41). `CheckSavedToken` runs the same
  difference at every session start (`apps/mobile/lib/use_cases/check_saved_token.dart:14-15`), and `app.dart:311`
  and `sign_in_controller.dart:133, 231` turn it into a sign-out with `missingScopesText`
  (`save_access_token.dart:24-27`, which says "Make a new token in Supla Cloud and sign in with it").
- **Mint**: `SignInWithPassword` passes `requiredScopes` straight to `createPersonalToken`
  (`apps/mobile/lib/use_cases/sign_in_with_password.dart:32-36`), and the adapter sends them space-joined as
  `scope` (`apps/mobile/lib/entry/adapters/supla_password_sign_in_client.dart:66-72`). Cleanup deletes earlier PATs
  with the same name `Ostoja · <install id>` (lines 55-61), and the name carries no scope information.
- **Fake cloud**: `static const _scopeNames` allows only `account_r`, `channels_r`, `channels_rw`,
  `channels_ea`, `channels_files`, `locations_r`, `locations_rw`, `iodevices_r`, `iodevices_rw`,
  `offline_access` (`packages/supla_fake_cloud/lib/src/server.dart:54-66`); a mint with any other name gets 400
  (lines 236-243). So a PAT minted with `scenes_r` and the like is rejected by the fake today. `token-info`
  returns the minted scope string (line 278-282). The fake enforces a scope on only one route, `channels_rw` on
  `PUT /channels/{id}` (lines 330-332). It has no route for scenes, groups or schedules (a grep for
  `scenes|channelgroups|schedules|channel-groups` in `server.dart` gives no match), and it mirrors neither implicit
  scopes nor the real cloud's other scope names (`accessids`, `clientapps`, `directlinks`, `state_webhook`,
  `mqtt_broker`, `channelgroups_*`, `scenes_*`, `schedules_*`).

Impact assessment (facts and consequences, not a decision):

1. **Scopes needed for M4, minimum**: read-only lists need `scenes_r`, `channelgroups_r`, `schedules_r` (3 new).
   Executing a scene or group needs `scenes_ea`, `channelgroups_ea` (2 new). Enabling or disabling a schedule needs
   `schedules_rw` (1 new, implies `schedules_r`). So the full set grows from 4 to at most 10 names; with the
   implicit scopes the server lists 11 (`schedules_r` appears after `schedules_rw`). If the app stays read-only
   for schedules, `schedules_r` suffices. `locations_r` is already held.
2. **Existing users' tokens fail an extended start check.** Every PAT made with four scopes lacks the new ones and
   cannot be edited, so extending `requiredScopes` as is would sign everyone out at next start, with the
   `missingScopesText` message that is built for a token a user pastes, not for a PAT the app minted. That is a
   behaviour change to design: for example required scopes per feature (core four required, others optional with the
   feature hidden), or a one-time re-sign-in. Both are open design questions, not decided.
3. **E-mail sign-in re-mint path.** The app cannot add scopes to its own PAT (no edit route), and keeps no
   credential after sign-in (ADR-0015, "Session"), so an upgrade needs a new e-mail sign-in (new PAT, then the
   existing cleanup deletes the earlier same-named PAT, `sign_in_with_password.dart:55-61`). Users who pasted a web-UI
   PAT must make a new one in the web UI. PAT scope selection in the web UI is the user's choice; the web UI is
   not read here.
4. **The fake cloud must change** to support the work: add the six or more scope names to `_scopeNames` (the mint
   rejects them now), and add routes for the three subjects. A reasonable test is that a 403 on the new routes
   when the scope is missing, as for `channels_rw` today. The real cloud returns 403 for a missing role (the app
   treats 401/403 as lost access, `apps/mobile/lib/domain/errors/errors.dart:10`). Whether a missing scope on
   the optional feature should instead be handled as feature-off is a design question.
5. **Least privilege**: `schedules_rw` also allows create and delete of schedules, and `scenes_ea` /
   `channelgroups_ea` allow executing any scene or group, which moves real devices. The ADR-0015 rule "exactly the
   four scopes, never the broad set" suggests keeping the added set to what the feature uses. Not decided here.
6. **Unchanged**: `token-info` already yields the scope string the app parses; the version `3` pin satisfies the
   >= 2.4 scenes gate; `channels_ea` and `channels_rw` are unrelated to the new subjects (scene, group and schedule
   actions use their own `_ea` / `_rw` scopes).

## 7. Gaps and uncertainties

- Not read: PAT creation UI in `frontend/` (how the web UI lists scopes for a PAT); the cloud's public API docs
  (`config/supla-api-docs.yaml:3` points to `https://cloud.supla.org/api/v2.3.0`, an older doc version than
  the code); the access-id voter; serializers.
- Whether the real cloud's behaviour on a deployed instance equals `master` at this SHA is unverified (no live
  request, per rules). The cloud version a user runs may be older than this SHA.
- The disable path for a schedule (PUT with full body) comes from reading only the PUT handler; the schedules
  gatherer should confirm the body.

## Rejected Information

| # | Information | Source | Rejection Reason | Re-include If |
| --- | --- | --- | --- | --- |
| 1 | `state_webhook`, `mqtt_broker`, `channels_files` scope uses | `OAuthScope.php:117-122`, `SuplaOAuth2Authenticator.php:98-108` | Other integrations, not scenes/groups/schedules | Scope grows to webhooks or files |
| 2 | OAuth app/authorization-code endpoints, `ROLE_WEBAPP` routes | `OAuthController.php:67-140` | Different token route, ADR-0015 already chose PAT | Public-client OAuth reconsidered |
| 3 | Scene create/edit and operation request fillers | `ScenesController.php:271-337` | Editing in-app is out of scope (roadmap: execute and list) | Scene editing in the app |
| 4 | Schedule `mode`/`config` format details, next-run preview | `ScheduleController.php:214-309` | Belongs to the schedules findings file | Needed for schedule display |

## Actor Relevance

| Actor | Relevance | Key Takeaway |
| --- | --- | --- |
| Engineer / Tech Lead (Ostoja) | High | Scenes and groups need 4 new scope names, schedules 2; a PAT cannot be edited, so every existing token fails an extended start check; ADR-0015 needs a superseding ADR |
| End user (replaces official app) | High | Upgrade means signing in again (e-mail route) or making a new web-UI token (pasted route) |
| Fake-cloud / test owner | Medium | `_scopeNames` rejects the new names with 400 and there are no routes for the three subjects |
