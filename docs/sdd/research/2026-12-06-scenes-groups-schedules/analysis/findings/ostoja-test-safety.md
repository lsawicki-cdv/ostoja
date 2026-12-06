# Findings: ostoja-test-safety (local)

Gatherer 2 of research `scenes-groups-schedules` (roadmap M4). Answers RQ8 (`planning/research-brief.md`, "Testing and
safety"). Scope: `packages/supla_fake_cloud` (server, state, sanitiser, history, recorder, serve), its fixtures and tests,
`apps/mobile/test/live`, `justfile`, `dart_test.yaml`, CLAUDE.md, ADR-0003/0013/0014/0015, the threat notes.

- Source: local repository at commit `304853a` (branch `scenes-groups-schedules`), files read 2026-12-06.
- No live request was sent. `~/.config/ostoja.env` was not opened. No token, host, e-mail, password, caption or id is
  written here; fixture facts are counts and key names only.
- Confidence: High for code and file facts (read at the line cited); Medium where a conclusion is an inference (marked).
- No web source is used here. Behaviour of the real cloud for scenes, groups and schedules is for the `cloud-*`
  gatherers; this file only states what the fake and the live suite can and cannot do with them.

## 1. Summary of the current state

- The fake serves exactly seven `/api/3` routes and returns 404 for every other path (`server.dart:280-346`). It has
  no route for scenes, channel groups, schedules or a server version.
- The fake's state is channel-only: `CloudState` holds `channels`, `states`, `devices`, `tokenInfo`, `userIcons`
  (`state.dart:20-30`). `apply` validates and mutates channels only (`state.dart:123-165`).
- The recorder reads three GET endpoints and nothing else (`bin/record.dart:75-83`). The committed fixtures contain no
  scene, group or schedule keys (checked by key name, see section 2.4).
- The live suite has ten tests (`apps/mobile/test/live/supla_cloud_live_test.dart:42,47,56,77,109,127,154,177,196,213`).
  Eight only read. One sends `STOP` to the safe channel (`:196-211`). One signs in with e-mail and creates and deletes
  PATs on the account (`:213-257`).
- No new subject can be tested through the fake or live today without new routes, new state and new sanitiser rules.
  An unknown route on the fake is a 404, which the adapter maps to `ServerError` for a non-action request
  (`apps/mobile/lib/entry/adapters/supla_cloud_rest_client.dart:628-631`). A missing route therefore looks like a
  server fault, not like "not supported"; tests must not rely on it.

## 2. The fake cloud: what scenes, groups and schedules would need

### 2.1 Routes and request handling (`packages/supla_fake_cloud/lib/src/server.dart`)

| Today | Where | Note for M4 |
| --- | --- | --- |
| Router: `/_control/*`, `/api/webapp-auth`, `/api/3/*`, else 404 | `server.dart:113-134` | Any new collection needs a branch in `_api`'s switch (`:279-346`). |
| `GET token-info`, `GET channels` (state only with `include` containing `state`), `GET channels/states`, `GET user-icons`, `GET channels/{id}/measurement-logs` | `server.dart:280-325` | Pattern for list endpoints with `include`; the `include` handling for `state` is at `:285-291`. |
| `PATCH channels/{id}` with `action` → 202 | `server.dart:326-328` | Scenes and groups have their own action paths per the brief; none exist here. |
| `PUT channels/{id}` (caption, or `config` with `weeklySchedule`) | `server.dart:329-344` | This is the thermostat's weekly schedule. It is not the M4 schedules list (see 2.6). |
| Unknown `/api/3` route | `server.dart:345-346` (404) | Adapter maps to `ServerError` (`supla_cloud_rest_client.dart:628-631`). |
| `/_control/*`: `reset`, `account-disabled`, `personal-tokens`, `actions`, `revoke-token`, `fail`, `devices/<id>/offline` | `server.dart:153-184` | No control for scene or group state, running scenes, or schedule enable state. |
| Failure injection (one-shot 4xx/5xx or delay) applies before auth and routing | `server.dart:255-261` | Covers new routes automatically, because it is checked first. |

### 2.2 Scope validation

- Personal-token creation validates scope names against a fixed set of ten names: `account_r`, `channels_r`,
  `channels_rw`, `channels_ea`, `channels_files`, `locations_r`, `locations_rw`, `iodevices_r`, `iodevices_rw`,
  `offline_access` (`server.dart:55-66`). A `POST /oauth-personal-tokens` with any other name returns 400
  (`server.dart:237-242`). Scenes, channel-group and schedule scopes would be rejected by the fake until added here.
- The per-request scope list is `pat?.scope` or the constructor's `scopes` (`server.dart:278`). `token-info` reports
  that list, or the fixture's scope when none is given (`server.dart:280-283`).
- Only `PUT channels/{id}` checks a scope (`channels_rw`, `server.dart:330-332`). `PATCH channels/{id}` (the action
  path, `:326-328`) checks no scope at all. A new action route for scenes or groups would copy the lenient pattern
  unless a decision is made. Inference (Medium): the cloud's `channels_ea` check on actions is not modelled, so the
  fake would accept an action the real cloud refuses with 403 for a token without that scope.
- The fixture `token_info.json` has the fixed four-scope string (`fixtures/token_info.json`; written by
  `sanitiser.dart:100-104`). Tests that need fewer or more scopes pass `scopes:` to `FakeSuplaCloud.start`
  (`server.dart:36-52`), e.g. `packages/supla_fake_cloud/test/server_test.dart:16,862-864,985-987`.
- For the e-mail sign-in PAT, the fake mints a token with whatever scope string is posted, as long as each name is in
  the set above (`server.dart:244-246`).

### 2.3 State model (`packages/supla_fake_cloud/lib/src/state.dart`)

- `reset()` reloads every collection and clears `actions`, the auth counters, webapp and personal tokens
  (`state.dart:59-87`). A new collection (scenes, groups, schedules) must be added here, or `/_control/reset` will
  leak state between tests.
- `channelsWithState()` and `statesReply()` build the channel list and `/channels/states` reply (`state.dart:89-109`).
  Scenes and groups have no equivalent. The `/channels/states` reply shape (`states` + `devices`) is channel-only.
- `apply(id, body)` looks the channel up by id, checks `action` against `possibleActions` (400 if absent,
  `state.dart:126-128`), mutates the state, and appends to `actions` only when the action is accepted
  (`state.dart:164`). A rejected action is not logged, so `/_control/actions` (`server.dart:169-170`) cannot show
  rejected attempts.
- Actions are keyed by the channel id namespace (`state.dart:124`). A group or scene id would need its own lookup,
  or the same numeric id would select a channel. The sanitiser numbers ids per kind (`sanitiser.dart:596-600`), so a
  scene 1 and a channel 1 can both exist in the fixtures; the fake must keep per-kind maps.
- There is no clock-driven transition in `state.dart`. The only time-dependent output is `measurement-logs`, computed
  per request from `DateTime.now()` (`history.dart:10-41`). A scene that "runs for N seconds" or a schedule that
  computes next run times would need either fixed values set by `/_control` or a clock argument. Inference (Medium):
  a fixed-value control, as for `devices/<id>/offline`, is the lighter fit, because the rest of the fake is
  deterministic.
- Group and scene actions would also need an "accepted" log (like `actions`, `state.dart:164`) to be assertable from
  a test, so the same pattern applies to every new write route.

### 2.4 Hand-made entries and the sanitiser (`packages/supla_fake_cloud/lib/src/sanitiser.dart`)

- Sanitiser is allow-list based. Only fields named in the code are copied (`sanitiser.dart:1-4`). Channels:
  `_channel` copies `id`, `caption` (replaced by `Channel <id>`), `iodeviceId`, `locationId`, `location` (caption
  replaced by `Location <id>`), `functionId`, `function`, `type`, `possibleActions`, `config`, `state`
  (`sanitiser.dart:442-474`). Any other key is dropped silently. A recorded scene, group or schedule would be empty
  unless a `_scene`/`_group`/`_schedule` function is added.
- State keys: `_stateKeys` (`sanitiser.dart:10-55`) has no `executing`, `remainingTime` or `initiator`. Those fields
  would be dropped by `_state` (`:495-528`) until they are added.
- Ids: `_id` throws `StateError` when an id is not an int (`sanitiser.dart:596-600`), so a recorded object without an
  integer id stops the recorder (the recorder then fails without detail, `record.dart:100-103`).
- Enum-like values (e.g. `possibleActions` names) must match `^[A-Z_]{1,40}$` (`sanitiser.dart:75`, `:585-593`). A
  scene or group action name in the same style passes; a lower-case or mixed-case name would be dropped.
- Renaming: captions and location captions are replaced by fixed patterns (`sanitiser.dart:135,454`). A scene or group
  caption would need the same kind of placeholder. The recorder never keeps a caption.
- Icons: `userIconId` is set to `null` when present (`sanitiser.dart:471`). User icons are not recorded at all;
  `user_icons.json` is hand-made (`packages/supla_fake_cloud/README.md:58-59`).
- Schedules: the thermostat's `config.weeklySchedule` is replaced by a made-up schedule on every recording
  (`sanitiser.dart:578-580`, `:256-271`, comment `:253-255`). The M4 schedules list would need a made-up replacement
  too, so that a real household's times do not enter the fixtures.
- Hand-made entries: `addHandmade` appends channels with `"_handmade": true` for every function the recording lacks
  (`sanitiser.dart:123-175`), plus one user-icon switch and the cover, light, thermostat and open-close entries. Each
  entry carries a `state` and a matching `states` item and device (`sanitiser.dart:129-159`). There is no equivalent
  for scenes, groups or schedules. A hand-made scene would need the same `_handmade` marker and a fresh negative
  placeholder key (`_fresh`, `sanitiser.dart:603-608`).
- Tests find channels by function, not by id (`fixtures/`-related rule in `README.md:56`; CLAUDE.md "Tests find
  channels by function"). For scenes and groups there is no function to search by; the design needs a lookup rule
  (e.g. by name or by a hand-made fixed id). Open question.

### 2.5 Fixture facts (checked by key names and counts; no values printed)

- `channels.json`: 85 entries, 42 with `"_handmade": true` (so 43 recorded). Functions present: 10, 20, 30, 40, 42, 45,
  80, 90, 100, 110, 115, 130, 140, 180, 185, 190, 200, 205, 210, 235, 236, 240, 250, 260, 270, 280, 290, 300, 310, 320,
  420, 422, 500, 900, 910, 920, 930, 940, 950, 960, 970, 980, 990, 1000, 1010, 1020.
- `states.json`: top-level keys `devices`, `states`; 85 state items, 43 devices.
- `token_info.json`: keys `expiresAt`, `scope`, `userShortUniqueId`.
- `user_icons.json`: one hand-made entry with `_handmade` (not recorded).
- No key named `scene`, `scenes`, `channelGroup`, `channelGroups`, `group`, `schedule`, `schedules`, `executing`,
  `remainingTime`, `initiator`, `subject`, `operations`, `enabled`, `nextRunTimes`, `hidden`, `members` or `flags` occurs
  in any fixture.
- Prior-finding counts differ (see section 6): the control-breadth note counted 64 entries and 45 recorded; the current
  files count 85 and 43.

### 2.6 Name collision to keep apart

- `ScheduleScreen` (`apps/mobile/lib/entry/flutter/thermostat/schedule_screen.dart:22`) and `saveSchedule`
  (`apps/mobile/lib/entry/adapters/supla_cloud_rest_client.dart:131`, `apps/mobile/test/unit/use_cases/save_schedule_test.dart`)
  handle the thermostat's weekly schedule (channel `config.weeklySchedule`, `PUT channels/{id}`,
  `server.dart:329-344`). The M4 "schedules" subject is a separate collection with enable/disable. The fake's
  `setSchedule` (`state.dart:201-207`) only covers the thermostat schedule. The test plan must name the two apart.

### 2.7 What M4 needs in the fake (facts only)

| Subject | Fake needs (routes, state, sanitiser, hand-made) | Reference |
| --- | --- | --- |
| Scenes | List route with `include`; state with running flag, remaining time, initiator (fixed values); execute and stop routes; accepted-action log; sanitiser for scene caption, location, icon, operations; hand-made scene(s) for disabled and running cases; `/_control` to set running or offline; scope names if scene scopes are PAT scopes | `server.dart:113-184`, `state.dart:59-165`, `sanitiser.dart:10-55,442-474` |
| Channel groups | List route; per-member state (or aggregate) reply; group action route; members referencing channel ids (per-kind namespace); a rule for which actions a group accepts; hand-made group with the safe channel as a member would test the STOP rule of section 4 | `server.dart:326-328`, `state.dart:124-128`, `sanitiser.dart:596-600` |
| Schedules | List route; `enabled` and next-run fields (fixed values or a clock argument); enable/disable route; made-up subject, mode and times in the sanitiser; hand-made schedule with a missing subject for the error case | `sanitiser.dart:256-271`, `state.dart:201-207` |
| Scopes | Add the scope names for scenes, channel groups and schedules to `_scopeNames` (`server.dart:55-66`); decide whether action routes check their `*_ea` scope (today PATCH does not, `:326-328`) | `server.dart:237-246,330-332` |
| Version | No version route exists in the fake (grep for `server-info` finds none). If the app gates on a version (brief RQ5), the fake needs one | `packages/supla_fake_cloud/lib/src/server.dart` |

## 3. What `just record-fixtures` records

- Command: `just record-fixtures` runs `dart run bin/record.dart` in the package directory (`justfile:27-28`).
- Token: read from `OSTOJA_LIVE_TOKEN` (`bin/record.dart:70-71`). The base address is decoded from the token's last
  segment and must be `https` (`bin/record.dart:20-42`). The host is never printed (`bin/record.dart:3`,
  `:100-103`).
- Requests (all `GET`, Bearer auth, 200 required; any other status fails with a generic message,
  `bin/record.dart:44-61`):
  1. `/token-info` (`bin/record.dart:75`).
  2. `/channels?include=location,state` (`bin/record.dart:76-82`).
  3. `/channels/states` (`bin/record.dart:83`).
- Written files: `token_info.json`, `channels.json`, `states.json` (`bin/record.dart:93-98`). Not written: `user_icons.json`
  (hand-made), `history` (synthetic), and anything for scenes, groups or schedules.
- `token_info.json` never contains the real scope list. The sanitiser writes a fixed four-scope string instead
  (`sanitiser.dart:100-104`). So a recording cannot show whether the real token carries a scope.
- Hand-made entries are appended on every recording (`bin/record.dart:91`, `sanitiser.dart:123-175`).
- Output is the count of channels only (`bin/record.dart:99`). Errors print a fixed text, no detail
  (`bin/record.dart:100-103`).
- Consequence for M4: a recording of scenes, groups or schedules needs new `GET` calls in the recorder (read-only, same
  pattern), new sanitiser functions (section 2.4), and new files. The recorder's safety (read-only, no detail
  printed) would hold if the new calls are GETs only. Whether the real cloud exposes those list endpoints is for the
  `cloud-*` gatherers; this file assumes nothing about them.
- The recorder does not read `include` values beyond `location,state`, so any group or scene `include` values are
  new code.

## 4. The live suite and its safety rules

### 4.1 What the live suite does today (`apps/mobile/test/live/supla_cloud_live_test.dart`)

| Test (line) | Sends to the cloud | Guard |
| --- | --- | --- |
| token-info grants the four required scopes (`:42-45`) | `GET token-info` | Scope set must contain the required four (`requiredScopes`). |
| channel list and states parse (`:47-54`) | `GET channels`, `GET channels/states` | none |
| every state parses into its function's kind (`:56-75`) | two GETs | none |
| thermostats parse; no action (`:77-107`) | two GETs | Skipped if no thermostat. Comment `:80`: "a thermostat heats a real home, so nothing is sent to one." |
| user icons pass validation (`:109-125`) | GETs including user icons | Skipped if no icon. |
| measurement-logs parse (`:127-152`) | GETs `measurement-logs` for a thermometer and an electricity meter | Skipped if neither exists. Values not printed. |
| safe shutter offers reveal, shut, stop, shutPartially (`:154-175`) | GET only | Skipped if the safe id is unset (`:157-160`). Comment `:161`: "Read-only: no action is sent." |
| a valve parses to a ValveState (`:177-194`) | GET only | Skipped if no valve. "Nothing is sent to the valve" (`:178`). |
| STOP sent to the safe roller shutter is accepted (`:196-211`) | `GET channels`, then `PATCH channels/{safeId}` with `STOP` | Skipped if id unset (`:197-200`). Fails unless the channel's function is `rollerShutter` (`:204-208`). |
| e-mail sign-in mints one PAT per install and replaces it (`:213-257`) | Password sign-in, `POST` and `GET` of personal tokens, `DELETE` of the live-test PAT in teardown (`:225,262-276`) | Skipped unless both e-mail variables are set (`:216-223`). No channel action. |

- Setup: `@Tags(['live'])` on the library (`supla_cloud_live_test.dart:1`) and `live: skip:` in `apps/mobile/dart_test.yaml`.
  `just live` runs `flutter test test/live --run-skipped` after checking the token variable (`justfile:19-24`). The test
  also fails when the token is unset (`supla_cloud_live_test.dart:35-40`).
- Logging rule in the file: "Never print the token, host, captions or ids; failures show status/kind only"
  (`supla_cloud_live_test.dart:21-22`). The e-mail test prints only the exception type (`:236-237,253-254`).
- Read-only GETs are not free of effect on the account, but they do not change devices or settings.

### 4.2 Rules that bind the suite (documents)

- CLAUDE.md "Safety rules" (`CLAUDE.md:161-166`): the safe channel is a real roller shutter and live tests send only
  `STOP` to it, never `SHUT` or `REVEAL` (`:163`); never print or commit the token, host, captions or ids (`:164-165`);
  never print or commit the account's e-mail or password (`:166`).
- CLAUDE.md "Supla Cloud facts": required scopes are exactly four (`CLAUDE.md:140`); the live suite's endpoints list
  (`CLAUDE.md:123-124`) does not yet include the e-mail test's PAT calls.
- ADR-0013 (`docs/adr/0013-confirm-gate-lock-and-valve-actions.md:19-26`): the confirm gate applies to every action on
  10, 20, 30, 90, 500 and 950 except `STOP`. It is a guard in the app, not a rule for the live suite.
- Threat notes: the live suite "still sends no `PUT`" (`docs/sdd/threats/channel-writes.md:44-45,48-49`), and the
  e-mail test "also creates and deletes" live-test PATs (`channel-writes.md:48-49`); the e-mail test's password sits in
  the env file (`docs/sdd/threats/email-sign-in.md:78`, E11).
- Development setup: the safe channel "sends only `STOP` to it, so a roller shutter is fine; never pick heating"
  (`docs/development-setup.md:153-154`).
- Origin of the STOP-only rule: M1 design revision 2 (`docs/sdd/design/mobile-app-foundation.md:308-313`, cited by
  the control-breadth note `safety-and-split.md:19`). The rule text is channel-bound.

### 4.3 What the rules allow for M4 (read-only, live)

- Allowed by the text: new `GET` calls for list endpoints (scenes, channel groups, schedules), with parse tests in
  the same style as `:47-75`. Precedent: the M2 and M3 designs added read-only GETs only
  (`safety-and-split.md:21`, citing `sensors-meters-icons.md:275` and `sensor-history.md:259`). Inference (Medium): a
  list read is an "action-free" test, so it does not need a rule change.
- Allowed with care: a read of a scene's or group's `state` (running, members) once the endpoint is known. The
  state read must not depend on a poll that changes anything.
- Not allowed without a new design revision or ADR: any non-`GET` call to a new collection; any use of a group or a
  scene as a live subject (the rule covers the safe channel only, so a group or scene that contains the safe shutter
  would move it through an indirect path; inference, High that the rule does not say).

## 5. Calls that must never be made live

Derived from CLAUDE.md "Safety rules", the brief's out-of-scope list, ADR-0013 and the threat notes. Each item is a
side effect on a real home or real account.

| # | Call (method and path, shape) | Why | Source |
| --- | --- | --- | --- |
| 1 | Execute, interrupt or stop any scene (any path that starts or stops a scene, including through `PATCH` or `POST`) | A scene moves real devices (shutters, gates, heating, valves). Its operations are unknown to the tests. | brief "Out" (`research-brief.md`, Scope); plan "Out of Scope" |
| 2 | Any action on a channel group, including `STOP` | A group fans out to members; a member may be the safe shutter or any device. The STOP-only rule names one channel. | CLAUDE.md:163; `safety-and-split.md:23` |
| 3 | Create, change, enable or disable a schedule (any `PUT`/`PATCH`/`POST`/`DELETE` on a schedule) | A schedule runs actions on its own; enabling one makes the cloud act later without a test in the loop. | brief Q3 and "Out"; plan "Out of Scope" |
| 4 | `SHUT`, `REVEAL`, `SHUT_PARTIALLY` or any non-`STOP` action on the safe channel | Rule. The safe channel is a real roller shutter. | CLAUDE.md:163 |
| 5 | Any `STOP` or other action on any channel other than the safe channel | The live suite is scoped to one channel. | CLAUDE.md:163; `supla_cloud_live_test.dart:196-211` |
| 6 | Any action on a thermostat (420, 422), gate (20), garage door (30), gateway or door lock (10, 90), valve (500) or roller garage door (950) | Heat, security, water, crush risk; the live suite's own comments refuse thermostat and valve actions. | `supla_cloud_live_test.dart:80,178`; ADR-0013:19-26 |
| 7 | `PUT channels/{id}` (caption, or `config.weeklySchedule`) | Changes account data and a real schedule; the live suite sends no `PUT`. | `docs/sdd/threats/channel-writes.md:44-45,48-49`; `server.dart:329-344` |
| 8 | Calls that create PATs or tokens beyond the e-mail test, or delete a PAT other than the live-test one | Changes account credentials. The e-mail test is the only one that does this, and it deletes only its own named PAT in teardown. | `supla_cloud_live_test.dart:213-257,262-276`; `docs/sdd/threats/email-sign-in.md:78` |
| 9 | Any request that prints a response body, a host, a caption or an id to the test output | Safety rule; the suite relies on status and kind only. | CLAUDE.md:164-166; `supla_cloud_live_test.dart:21-22` |
| 10 | Recording (`just record-fixtures`) with a token that carries more than read scopes, if the recorder ever adds a non-GET call | The recorder is read-only today (`bin/record.dart:75-83`); a write call there would change the account. | `bin/record.dart:1-4` |

Side-effect risks that remain even with item 1-10 respected:

- A read of a scene's or group's state can be called at a time when a real action is in progress. The read does not
  change state, but a poll loop that re-runs a live read on a timer would load the cloud. Inference (Medium).
- The `STOP` test (`supla_cloud_live_test.dart:196-211`) acts on a moving shutter. It cannot tell whether the shutter
  was moving when it sent `STOP`; the test also does not check `possibleActions` before sending (it relies on the
  cloud's 400). Existing risk, recorded in `safety-and-split.md:25` and `docs/sdd/design/mobile-app-foundation.md:312-313`.

## 6. Contradictions and stale statements (to fix before the design relies on them)

| # | Statement | Where | Current fact | Source of current fact |
| --- | --- | --- | --- | --- |
| 1 | "Required token scopes are exactly `channels_r`, `channels_ea`, `locations_r`" | `docs/sdd/research/2026-11-30-control-breadth/analysis/findings/safety-and-split.md:110` | Four scopes, including `channels_rw`, since ADR-0014 | `CLAUDE.md:140`; `docs/adr/0014-*.md` |
| 2 | "Live suite: Six. Five are read-only ... One sends an action" | `safety-and-split.md:12` | Ten tests; eight read-only; one `STOP`; one e-mail sign-in that creates and deletes PATs (a write, not a device action) | `supla_cloud_live_test.dart:42-257` |
| 3 | Fixture counts: 64 entries, 45 recorded | `safety-and-split.md:6` | 85 entries, 42 hand-made, 43 recorded | section 2.5 (fixtures read now) |
| 4 | Line references to `state.dart` (`:91-92`, `:94-110`, `:101-107`) and `supla_cloud_live_test.dart` (`:34-129`) | `safety-and-split.md:33-43` | Lines have moved; the possibleActions check is `state.dart:126-128`; live tests run `:42-257` | this file's citations |
| 5 | "The fake rejects actions the real cloud would reject" (scope and action) | `docs/adr/0003-test-strategy-fake-cloud-live-suite-patrol.md:18-19` | The fake does not check a scope on `PATCH channels/{id}` (`server.dart:326-328`); only `possibleActions` is checked (`state.dart:126-128`) | `server.dart`, `state.dart` |
| 6 | Recorder described as sanitising "captions, e-mails, GUIDs and tokens" | `packages/supla_fake_cloud/README.md:52-55` | The sanitiser is an allow-list: unknown fields are dropped, captions are replaced by fixed patterns, no e-mail or GUID logic exists | `sanitiser.dart:1-4,100-104,442-474` |
| 7 | `ScheduleScreen` and `saveSchedule` read as "schedules" | `apps/mobile/lib/entry/flutter/thermostat/schedule_screen.dart:22` | They are the thermostat's weekly schedule, not the M4 schedules list | section 2.6 |

Items 1-3 are stale facts that another agent may copy; item 5 is a stated design claim that the code does not meet for
scopes on actions.

## 7. Open questions for the design (not decided here)

1. Action scope enforcement in the fake: should `PATCH` action routes (channels, and the new scene and group routes)
   check `channels_ea`, `scenes_ea`, `channelgroups_ea` as the cloud does? Today only `PUT` checks (`server.dart:326-332`).
2. Clock or fixed state: should scene running time and schedule next-run be fixed values set through `/_control`, or
   computed from a clock argument as `measurement-logs` is (`history.dart:10-41`)?
3. Lookup rule for scenes and groups in tests, since "find by function" (CLAUDE.md, `README.md:56`) has no meaning for
   them: by a fixed hand-made id, by name, or by a sanitised pattern?
4. Accepted-action log for scenes, groups and schedules: one shared list or one per collection? Rejected attempts are
   not logged today (`state.dart:164`).
5. Live reads for the new collections: which list calls and `include` values may the live suite make, and does a
   list read need a rule change (section 4.3, Medium)?
6. Safe-channel rule and groups or scenes: the rule covers one channel. A group or scene that contains the safe shutter
   is outside the rule. Does the design need a second guard, or does it keep groups and scenes out of the live suite
   entirely (section 5, item 2)?
7. Sanitiser rules for new collections: the made-up schedule (`sanitiser.dart:256-271`) and placeholder captions
   (`sanitiser.dart:135,454`) need equivalents for scenes, groups and schedules before any recording is committed.
8. Version gating in the fake (section 2.7): a server-version route is absent. Is a version check part of M4, and would
   the fake need `/server-info` or a header?

## Rejected Information

No potentially relevant information was rejected during this gathering phase. Items that concern other gatherers
(cloud endpoint shapes, scope names as the cloud defines them, official-app behaviour) were not gathered here by design;
they are open questions in section 7 for the `cloud-*` and `cloud-scopes-versions` findings.

## Actor Relevance

Skipped: the research plan has no Actors section.
