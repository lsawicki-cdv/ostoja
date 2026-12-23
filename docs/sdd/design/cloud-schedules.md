# Design — cloud-schedules

Status: approved
Approved-by: Łukasz Sawicki · 2026-12-08
Reads: docs/sdd/psp.md, docs/roadmap.md, docs/sdd/research/2026-12-06-scenes-groups-schedules/research.md,
docs/sdd/research/2026-12-06-scenes-groups-schedules/analysis/findings/cloud-schedules.md,
docs/sdd/research/2026-12-06-scenes-groups-schedules/analysis/findings/99-verification.md,
docs/sdd/research/2026-12-06-scenes-groups-schedules/analysis/findings/ostoja-test-safety.md,
docs/sdd/design/scenes-groups-schedules.md, docs/sdd/threats/scenes-groups-schedules.md,
docs/adr/0003-test-strategy-fake-cloud-live-suite-patrol.md, docs/adr/0005-flutter-app-structure-and-rest-client.md,
docs/adr/0010-ostoja-ui-kit-and-theme.md, docs/adr/0011-golden-tests-with-alchemist.md,
docs/adr/0016-token-requires-scene-and-group-scopes.md, docs/adr/0017-confirm-scene-runs-and-group-actions.md

## 1. Problem

Supla Cloud runs schedules: stored timers that act on a channel, a channel group or a scene at set times. Ostoja
cannot show them, so the user cannot see what the cloud will do next, or switch a schedule off for a while (on
holiday, say) without the web UI. Roadmap M4b asks for the schedules list and enable/disable, moved there from M4 by
the engineer's choice of 2026-12-06.

## 2. Goals and non-goals

Goals:

- **G1: list.** A fourth tab, Schedules, lists the account's cloud schedules, in sections per target (channel, group or
  scene). Each card shows the schedule's caption, its kind ("Daily", "Once" and so on), whether it is on, its next run,
  and whether its last run failed.
- **G2: turn on and off.** Each card has a switch. Turning a schedule on is confirmed, because the cloud then moves
  devices by itself; turning it off is not.
- **G3: no lost edits.** Turning a schedule off sends back a copy read just before, so an edit made in the web UI is
  not undone, and only the on/off state changes.
- **G4: one token.** The token needs ten scopes: today's eight plus `schedules_r` and `schedules_rw`, all required
  (ADR-0018). E-mail sign-in creates the PAT with all ten.
- **G5: safety.** The live suite only reads the schedules list; it never turns a schedule on or off.

> Superseded by management-token design §11 · 2026-12-23: G4 — the token needs the fourteen scopes of ADR-0024, all
> required, and e-mail sign-in creates the PAT with all fourteen.

Non-goals:

- Creating, editing, renaming or deleting schedules, and decoding their times. The `crontab` strings come in four
  dialects (research K6); the web UI edits them.
- Showing a schedule's actions. A card names the target, not what is done to it.
- User icons on schedule cards. Sections use the target's built-in icon.
- Schedules on a channel, group or scene screen. The engineer chose a tab (2026-12-08).
- Run-now and the cloud's run preview (`next-schedule-executions`).
- Optional scopes per feature: every scope is required (ADR-0018).
- The thermostat's weekly schedule (`WeeklySchedule`, `ScheduleScreen`) is a different thing and does not change.

## 3. Constraints

- **API.** Supla Cloud REST v3 (`/api/3/`, ADR-0015/0016), with the facts from research K6–K8 and
  `cloud-schedules.md`:
  - `GET /schedules?include=subject,closestExecutions` lists every schedule; `GET /schedules/{id}` reads one.
  - `closestExecutions.future` holds up to four next runs, generated only 2–5 days ahead, and is empty for a
    disabled schedule. `past` holds up to three, each with `failed`.
  - `PATCH /schedules {"enable":[ids]}` enables (204). There is no disable in it.
  - Disabling needs `PUT /schedules/{id}` with the whole schedule: the PUT is a full replace, and an omitted optional
    field is reset (`caption` and `dateEnd` to null, `dateStart` to now, `retry` to true).
  - Enabling a schedule with no future run succeeds and leaves `enabled` false. Enabling a channel schedule whose
    device is disabled gives 400. A deleted target deletes its schedules.
  - The cloud has no version check on a schedule PUT.
- **Architecture.** Clean Architecture approach B (ADR-0005); UI parts in the UI kit (ADR-0010); goldens with
  alchemist (ADR-0011).
- **Names.** "Schedule" already names the thermostat's weekly programme (`WeeklySchedule`, `SaveSchedule`,
  `ScheduleScreen`, `saveSchedule`). Every new type, file and method says `CloudSchedule`.
- **Tests.** Fake cloud, live suite and Patrol (ADR-0003). The live suite never writes a schedule: enabling one makes
  the cloud act later without a test in the loop (research K12).
- **Secrets.** No token, host, captions or ids are printed or committed.

## 4. Options considered

**Scope** (chosen: list with on and off). The alternatives were:

- **Read-only list.** Needs only `schedules_r`, so the token gains no write power. The user still needs the web UI to
  pause a schedule, which is the main reason to have it in the app.
- **List, on and off, and the run preview.** More requests and screens for little gain.

**Scopes** (chosen: all ten required, ADR-0018). The alternative was an optional `schedules_rw`: the Schedules tab
would appear only for a token that has it. No user is signed out, but the app gains a "feature off" state and a 403
path that must not sign out, and e-mail sign-in would always mint the scope anyway.

> Superseded by management-token design §11 · 2026-12-23: the fourteen scopes of ADR-0024 are required.

**Placement** (chosen: a fourth tab). The alternatives were:

- **Under each target.** A badge on channel, group and scene cards opening the target's schedules. Groups, scenes and
  switches have no screen today, and every list tab would have to load schedules too.
- **A section on detail screens.** Needs new detail screens for groups, scenes and simple channels.

The engineer weighed the per-target option and kept the tab (2026-12-08). The tab still shows schedules per target,
as sections.

**Turning off** (chosen: a fresh read, then the PUT). The alternatives were:

- **PUT the copy from the last poll.** One request fewer, but a web-UI edit made since that poll (up to 10 s, or
  longer after a backoff) would be undone without a word.
- **Fresh read, PUT, then read again and compare.** Catches an edit made in the milliseconds between the read and the
  PUT, for two extra requests; the remaining window is too small to be worth it.

**Confirmation** (chosen: on only). Confirming both directions is safer against stray taps, but turning off only
stops future actions. Confirming by target kind (as ADR-0013 does for actions) would need the schedule's actions,
which the app does not decode.

**Fixtures** (chosen: hand-made schedules only, not recorded). Recording schedules needs a sanitiser for made-up
crontabs, times and targets that match the recorded channels. The hand-made entries cover every case the tests need,
and the live list test checks the real shape.

## 5. Chosen design

![List, turn on and turn off a cloud schedule](../diagrams/cloud-schedules/toggle-schedule.svg)

Diagram source: [toggle-schedule.puml](../diagrams/cloud-schedules/toggle-schedule.puml).

ADRs:

- [0018. The app's token also needs the schedule scopes][adr-0018] (accepted, supersedes ADR-0016).

[adr-0018]: ../../adr/0018-token-requires-schedule-scopes.md

### 5.1 Domain

- **`CloudSchedule`** (`domain/entities/cloud_schedule.dart`), immutable:
  - `id`, `caption` (`String?`; null or blank shows "Untitled schedule");
  - `target` (`ScheduleTarget`);
  - `mode` (`CloudScheduleMode`: `once`, `minutely`, `daily`, `crontab`, `unknown`). It is the cloud's label only;
    the app never parses `crontab`;
  - `enabled`;
  - `nextRun` (`DateTime?`): the first future run, null when there is none;
  - `lastRunFailed` (`bool`): the newest past run has `failed` true.
- **`ScheduleTarget`**: `kind` (`ScheduleTargetKind`: `channel`, `group`, `scene`), `id`, `caption` (`String?`) and
  `function` (`ChannelFunction?`, null for scenes).
- **Port `CloudScheduleRepository`** (`domain/repositories/cloud_schedule_repository.dart`):
  - `listSchedules()` returns `List<CloudSchedule>`;
  - `schedule(int id)` returns one `CloudSchedule`;
  - `enable(int id)`;
  - `disable(int id)`: turns the schedule off and changes nothing else (§5.2).
- **Use cases** (`use_cases/`):
  - `ListCloudSchedules`;
  - `EnableCloudSchedule(CloudSchedule)`: refuses a schedule already on with
    `ActionRejected('The schedule is already on.')`, sending nothing; otherwise calls `enable(id)`, then
    `schedule(id)`. When the answer is still off, it throws `ActionRejected('The cloud left it off: it has no future
    run.')`;
  - `DisableCloudSchedule(CloudSchedule)`: refuses a schedule already off with
    `ActionRejected('The schedule is already off.')`; otherwise calls `disable(id)`.
- **Scopes.** `requiredScopes` becomes the ten names of ADR-0018. `MissingScopes`, `SaveAccessToken`,
  `CheckSavedToken` and `SignInWithPassword` are unchanged in code and take the new set.

> Superseded by management-token design §11 · 2026-12-23: `requiredScopes` is the fourteen names of ADR-0024.

### 5.2 Adapter (`SuplaCloudRestClient`)

It exposes `client.cloudSchedules`, a `CloudScheduleRepository` view like `client.scenes` and `client.groups`.
`CloudClient` (`entry/config/app.dart`) gains a `cloudSchedules` field.

- **`listSchedules()`.** `GET schedules?include=subject,closestExecutions`.
  - `subjectType` `channel`, `channelGroup` or `scene` gives the target kind; any other value drops the entry.
  - `subjectId` is the target id; `subject.caption` its caption; `subject.functionId` its function through
    `ChannelFunction.fromId` (channels and groups only). A missing `subject` leaves the caption and function null.
  - `mode` maps to `CloudScheduleMode`, any other value to `unknown`.
  - `enabled` must be a bool; `id` and `subjectId` must be ints. Otherwise the entry is dropped.
  - `nextRun` is the earliest `closestExecutions.future[*].plannedTimestamp` at or after now, read as an ISO-8601
    date-time or as Unix seconds (§12). A value that is neither is skipped. `lastRunFailed` is true only when the
    past row with the latest `plannedTimestamp` has `failed` true; a null or missing `failed` (a run not yet
    reported) counts as false.
  - A body that is not a JSON list is `ServerError` (ADR-0005).
- **`schedule(id)`.** `GET schedules/{id}?include=subject,closestExecutions`, parsed the same way; a body that is not
  an object, or an entry that would be dropped, is `ServerError`.
- **A schedule that is gone.** A schedule deleted in the web UI, or with its target, after the last poll: `PATCH`
  ignores unknown ids, so the failure shows on the `GET schedules/{id}` of `schedule(id)` or of `disable` step 1. A
  404 there gives `ActionRejected('This schedule no longer exists.')`; the next poll drops it from the list. 403
  stays `Unauthorized`, as on every route; the live suite checks that an unknown id answers 404 (§5.7, §12).
- **`enable(id)`.** `PATCH schedules` with exactly `{"enable":[id]}`.
  - 204 (or any 2xx) returns normally.
  - Any 4xx except 401 and 403 gives `ActionRejected('The cloud refused to turn it on.')`; 400 is the disabled-device
    case. `_send` gains an argument for this message, because its action path today gives "The cloud rejected the
    action."
- **`disable(id)`.** Two requests:
  1. `GET schedules/{id}` (no `include`; the answer has no `subject` or `closestExecutions`). When the answer has
     `enabled` false, nothing more is sent.
  2. `PUT schedules/{id}` with exactly the keys the cloud's PUT reads, copied unchanged from that answer:
     `subjectType`, `subjectId`, `mode`, `config`, `dateStart`, `dateEnd`, `caption` and `retry`, plus
     `"enabled": false`. When `subjectType`, `subjectId`, `mode` or `config` is missing, nothing is sent and the call
     is `ServerError`; a missing optional key is sent as null, as the cloud would read it.

  A 4xx on the PUT gives `ActionRejected('The cloud refused to change this schedule. Turn it off in Supla
  Cloud.')`. The PUT runs the cloud's full validation (research `cloud-schedules.md` §5), so a schedule the cloud
  would no longer accept as it stands (its action no longer offered by the target, or no run computable within 5
  days) cannot be turned off from the app (§7, §12).
- 401 and 403 give `Unauthorized`; 5xx (maintenance is 503) gives `ServerError`; transport errors and the 10 s timeout
  are unchanged (`sendMapped`).

### 5.3 Navigation and polling

- **`HomeScreen`** gains a fourth tab, Schedules (`Icons.schedule`), after Scenes, with its widget and its
  `PollController`. Only the selected tab polls, as today.
- **`CloudScheduleListController`** (`entry/flutter/cloud_schedules/`), built like `SceneListController`:
  - its `PollController` starts with `shown: false`; every poll is a full list load;
  - `banner` on `NotReachable` and `ServerError`; `Unauthorized` calls `onUnauthorized`;
  - `actionError(id)` holds the message of the last rejected change (`ActionRejected`);
  - `busy(id)` is true while a change on that schedule runs;
  - `enable(schedule)` and `disable(schedule)` call the use case, then, when it succeeds, `poll.refreshNow()`, as the
    scene controller does. After a failure the next regular poll updates the list.
  - There is no pending tracker: the cloud answers with the new state synchronously, and the switch shows the
    polled `enabled`, never an optimistic value.
  - No user icons are loaded.
- `_SignedInState` creates it once per session and disposes it with the session.

### 5.4 Schedules tab

- **`CloudScheduleListScreen`.** Sections per target. A section header shows the target's built-in icon (for a
  channel or a group, `builtInIcon` of its function, as `GroupCard` does; for a scene, the scene icon) and its shown
  name: its caption, or "Unnamed channel", "Unnamed group" or "Unnamed scene" when the caption is null or blank.
  Sections are sorted by shown name, then kind and id; within a section, schedules are sorted by shown caption (the
  caption or "Untitled schedule"), then id. It reuses `ErrorBanner` and the list layout of the other tabs.
- **`CloudScheduleCard`** (`entry/flutter/ui/cloud_schedule_card.dart`):
  - the shown caption;
  - a line with the mode label ("Once", "Repeating", "Daily", "Custom", or "Schedule" for `unknown`) and, when on,
    "next `<when>`" or "no run in the next days"; when off, "Off";
  - `<when>` is the phone's local time: "today 07:30", "tomorrow 07:30", or the weekday and date with the time
    ("Tue 15 Dec 07:30");
  - "Last run failed" in the theme's error colour when `lastRunFailed`;
  - a `Switch` with the semantics label "Schedule: `<shown caption>`", disabled while `busy(id)`;
  - the controller's action error under it, with `ActionErrorLine`.
- **Turn on.** `confirmSubject(key: ('schedule', id), needed: true, verb: 'Turn on', caption: <shown caption>,
  message: 'The cloud will then act on <target shown name> by itself.')`. `confirmSubject` and
  `ConfirmActionDialog` gain an optional `message`, shown under the title; existing callers pass none and look the
  same.
- **Turn off.** One tap, no dialog.
- **Empty list.** "No schedules. Create them in Supla Cloud."

### 5.5 Sign-in texts

- **Token hint.** The sign-in hint names the ten scopes by their web-app labels: "Make a token with Channels: Read,
  Modification, Action execution; Locations: Read; Scenes: Read, Action execution; Channel groups: Read, Action
  execution; Schedules: Read, Modification" (§12).
- **E-mail sign-in.** It creates `Ostoja · <install id>` with the ten scopes, because `SignInWithPassword` passes
  `requiredScopes`.
- **Existing users.** A saved eight-scope token fails the start check once; the sign-in screen names
  `schedules_r` and `schedules_rw` as missing.

> Superseded by management-token design §11 · 2026-12-23: the hint names, and e-mail sign-in creates the PAT with, the
> fourteen scopes of ADR-0024 (management-token design §5.1).

### 5.6 Fake cloud

- **Fixture.** New `schedules.json`, hand-made entries only (`"_handmade": true`), written by `addHandmade` and found
  by caption:
  - "Hand-made daily schedule": on, `daily`, target the first hand-made power switch, one action with a null param;
  - "Hand-made shutter schedule": on, `crontab`, target the hand-made shutter group, an action with a non-null param,
    a non-null `dateEnd` and `caption`, `retry` false, and a newest past run that failed;
  - "Hand-made off schedule": off, `once`, target "Hand-made idle scene";
  - "Hand-made expired schedule": off, target the first hand-made power switch; enabling it leaves it off (fake-only
    key `_noFutureRun`);
  - "Hand-made blocked schedule": off, target the first hand-made power switch (the cloud checks a disabled device
    only on channel targets); enabling it gives 400 (fake-only key `_deviceDisabled`);
  - "Hand-made rigid schedule": on, target the first hand-made power switch; a PUT gives 400 (fake-only key
    `_putRejected`), as when the cloud's validation refuses the schedule as it stands.
- **Routes:**
  - `GET /api/3/schedules` and `GET /api/3/schedules/{id}`. With `include=subject,closestExecutions`, `subject` is
    the target's current channel, group or scene object; `future` holds one run an hour from the server's clock for
    a schedule that is on and has a future run, and is empty otherwise; `past` comes from the fixture. Without
    `include`, neither key is in the answer. An unknown id gives 404. Fake-only keys are never served.
  - `PATCH /api/3/schedules` with `{"enable":[ids]}`: 204. Each listed id is turned on, except `_noFutureRun` (stays
    off) and `_deviceDisabled` (400, nothing changes). Unknown ids are ignored, as in the cloud.
  - `PUT /api/3/schedules/{id}`: 404 for an unknown id; 400 when `subjectType`, `subjectId`, `mode` or `config` is
    missing, `config` is not a non-empty list, or the schedule has `_putRejected`; otherwise the stored schedule's
    `caption`, `mode`, `config`, `dateStart`, `dateEnd` and `retry` become the body's (omitted ones reset as the
    cloud does), and `enabled: false` turns it off. 200 with the schedule.
  - Each accepted change adds `{subject: 'schedule', id, action: 'ENABLE' | 'DISABLE'}` to `/_control/actions`.
- **Scope checks.** GET routes need `schedules_r`, PATCH and PUT `schedules_rw` (403 otherwise), for a token whose
  scopes are known, as the scene and group routes do. `_scopeNames` gains `schedules_r` and `schedules_rw`;
  `token_info.json` and the sanitiser's scope list carry the ten.
- **Reset.** `reset` restores the schedules from the fixture.
- **Recorder.** It makes no new request: schedules are not recorded (§4). The sanitiser's scope list, which it
  writes into `token_info.json`, holds the ten names, so a recording needs a token with the ten scopes.

> Superseded by management-token design §11 · 2026-12-23: `token_info.json` and the sanitiser's list carry, and a
> recording needs, the fourteen scopes of ADR-0024.

### 5.7 Live suite

New read-only tests:

- `token-info` grants the ten scopes (replaces the eight-scope test);
- `GET schedules?include=subject,closestExecutions` parses, and every schedule's target kind is known;
- `GET schedules/0` (an id the cloud never assigns) answers 404, which `schedule(id)` maps to "This schedule no
  longer exists." rather than to a sign-out.

No schedule is turned on or off, and nothing about a schedule is printed. The engineer's live token must be
regenerated with the ten scopes before the next `just live`.

> Superseded by management-token design §11 · 2026-12-23: `token-info` grants, and the live token needs, the fourteen
> scopes of ADR-0024; the suite also unlocks management and revokes the token once (management-token design §5.9).

### 5.8 Manual check

Turning on and off are writes that the live suite never sends, and the round trip of the disable PUT (§12) rests on
reading the cloud's code. The engineer checks them once on the real account:

1. In the web UI, make a test schedule that is **off**, on a target whose action is harmless (the engineer's choice;
   never the safe shutter, and never a gate, lock, valve or cover a person relies on), with:
   - a caption, a `dateEnd`, and `retry` off;
   - two entries in its config, one of them an action with a parameter (for example a percentage);
   - run times outside the next half hour, so it does not act during the check.
2. In the app, turn it on (confirm), see it on with a next run, then turn it off.
3. In the web UI, confirm that it is off and that its caption, times, actions, parameters, dates and retry are
   unchanged.
4. Delete the test schedule in the web UI, so nothing is left on.

The result (date, pass or fail, and what differed, without captions or ids) is recorded in
`docs/sdd/evidence/cloud-schedules/manual.md`.

### 5.9 Docs

- **`CLAUDE.md`:** the scopes line (ten); the endpoints used; the Supla Cloud facts for schedules (research K6–K7:
  PUT is a full replace, enable can leave it off, the 400 for a disabled device); the Architecture paragraph (fourth
  tab, port, use cases, controller); the fake cloud's schedule routes and keys; the safety rule that the live suite
  never turns a schedule on or off.
- **`README.md`.** The token section names the ten scopes.
- **`docs/development-setup.md`.** The §8 live token needs the ten scopes.
- **`docs/roadmap.md`.** M4b done on this branch.

> Superseded by management-token design §11 · 2026-12-23: `CLAUDE.md`, `README.md` and development-setup §8 name the
> fourteen scopes of ADR-0024.

## 6. Architecture

Approach B, Clean Architecture (ADR-0005), with no deviation.

| Layer | Directory | New or changed |
| --- | --- | --- |
| Domain / Entities | `lib/domain/entities/` | `cloud_schedule.dart` (`CloudSchedule`, `ScheduleTarget`, `ScheduleTargetKind`, `CloudScheduleMode`) |
| Domain / Repositories (ports) | `lib/domain/repositories/` | `cloud_schedule_repository.dart` (`CloudScheduleRepository`) |
| UseCases | `lib/use_cases/` | `ListCloudSchedules`, `EnableCloudSchedule`, `DisableCloudSchedule`; `requiredScopes` (ten) |
| Entry / Adapters | `lib/entry/adapters/` | `SuplaCloudRestClient.cloudSchedules` |
| Entry / Framework | `lib/entry/flutter/` | `cloud_schedules/` (`CloudScheduleListScreen`, `CloudScheduleListController`); `ui/cloud_schedule_card.dart`; `ui/confirm_action.dart` (optional `message`); `home/home_screen.dart` (fourth tab); sign-in hint |
| Entry / Config | `lib/entry/config/app.dart` | `CloudClient.cloudSchedules`; `_SignedInState` builds the controller and the tab |
| Tests | `test/unit`, `test/widget`, `test/integration`, `test/goldens`, `patrol_test`, `test/live` | see §8 |
| Fake cloud | `packages/supla_fake_cloud` | routes, state, scope names, fixture, `reset` |

> Superseded by management-token design §11 · 2026-12-23: the UseCases row's `requiredScopes` holds fourteen names
> (ADR-0024).

## 7. Security-relevant surface

- **The token's power grows.** With `schedules_rw` the PAT on the phone can create, change and delete any schedule,
  not just turn one on or off (ADR-0018). A leaked token could make the cloud open a gate or a valve at a set time,
  later, with nobody watching. The token is stored, logged and revoked as today.
- **Delayed, unattended effect.** Turning a schedule on is confirmed with a dialog that names the target and says the
  cloud will act by itself. Turning off is not confirmed: it only stops future actions.
- **Data integrity.** The disable PUT replaces the whole schedule. It sends back only the keys the cloud reads, copied
  from a read made just before, so the user's schedule is not changed beyond `enabled`. A web-UI edit in the
  milliseconds between that read and the PUT can still be lost.
- **Cannot always turn off.** The PUT re-validates the whole schedule. A schedule the cloud would no longer accept as
  it stands cannot be turned off from the app; the card says to turn it off in Supla Cloud, and the schedule keeps
  acting until then.
- **Silent failure.** Enabling can succeed and leave the schedule off; the use case reads it back and says so.
- **A vanished schedule** gives a message, not a sign-out (a 404, checked live with an id that never exists).
- **Inputs.** The list is untrusted: captions are shown only through `Text`; unknown target kinds and malformed
  entries are dropped; `crontab` is never parsed; an unreadable body is `ServerError`.
- **Live suite.** It only reads the list. Turning a schedule on live would make the cloud act later, possibly on the
  safe shutter or any other device.
- **Trust boundaries.** Unchanged: the phone and the account's cloud over HTTPS.
- **PSP data.** The token's scopes widen. No new data is stored on the phone, and captions are not logged.
- **Polling load.** One request every 10 s while the Schedules tab is shown.

## 8. Testing approach

| Level | What | Where |
| --- | --- | --- |
| Unit | `CloudSchedule` values; `EnableCloudSchedule` (refuses one already on, nothing sent; reads back; still off gives the no-future-run `ActionRejected`), `DisableCloudSchedule` (refuses one already off), `ListCloudSchedules`; `requiredScopes` is the ten; `SignInWithPassword` mints ten | `test/unit/domain/`, `test/unit/use_cases/` |
| Unit | `CloudScheduleListController`: banner, `onUnauthorized`, `actionError` on `ActionRejected`, `busy`, refresh after a successful change only, `shown: false` start | `test/unit/entry/` |
| Adapter (`MockClient`) | List parsing (target kinds, unknown kind dropped, missing `subject`, `mode` mapping, `nextRun` from ISO and from seconds, `lastRunFailed` with `failed` true, false, null and missing, bad entries dropped, bad body `ServerError`); `enable` body and its 4xx message; `disable` sends nothing for an off schedule, sends exactly the eight copied keys plus `enabled:false` unchanged (including a non-null param and null `dateEnd`), refuses a copy without `config`, maps a PUT 400 to the turn-off-in-Supla-Cloud message; a 404 on `schedule(id)` or on `disable`'s read gives "This schedule no longer exists."; 403 → `Unauthorized`; 503 → `ServerError` | `test/integration/` |
| Integration (fake cloud, `test()`) | List; turn on then off; after off the schedule's other fields equal those before; expired schedule stays off with the message; blocked schedule gives the 400 text; rigid schedule cannot be turned off and says so; turning on or off an unknown id gives "This schedule no longer exists."; a token without the schedule scopes gets `Unauthorized`; a PAT minted with the ten works | `test/integration/` |
| Fake cloud package | Routes, `include` handling, 404 for unknown ids, scope checks, PUT reset rules and `_putRejected`, fake-only keys never served, `reset`, actions log | `packages/supla_fake_cloud/test/` |
| Widget | Sections and sorting; card texts (on with next run, on with none, off, last run failed); switch on asks with the target named, Cancel sends nothing; switch off sends without a dialog; switch disabled while busy; error line; empty list; `HomeScreen` four tabs and per-tab polling; the sign-in hint names ten scopes; existing confirm dialogs unchanged | `test/widget/` |
| Accessibility | Schedules tab, light and dark | `test/widget/accessibility_test.dart` |
| Golden | `CloudScheduleCard` (on with next run, off, last run failed, with error), the Schedules tab, and the `HomeScreen` goldens with four tabs, light and dark | `test/goldens/` |
| Patrol | Schedules tab: turn "Hand-made off schedule" on (confirm), see it on, turn it off | `patrol_test/` |
| Live | `token-info` ten scopes; schedules list parses; `GET schedules/0` answers 404 (read-only) | `test/live/` |
| Manual | §5.8 on-and-off round trip on a test schedule, ending off and deleted | `docs/sdd/evidence/cloud-schedules/manual.md` |

> Superseded by management-token design §11 · 2026-12-23: the Unit, Integration, Widget and Live rows hold for the
> fourteen scopes of ADR-0024.
>
> Superseded by management-read-views design §11 · 2026-12-23: the Widget and Golden rows' `HomeScreen` has five tabs.

## 9. Open questions

None. Settled during the design (2026-12-08): list with on and off; all ten scopes required; a fourth tab, with
sections per target; turning on confirmed, off not; off is a fresh read then the PUT; schedules are not recorded; the
live suite only reads.

> Superseded by management-token design §11 · 2026-12-23: all fourteen scopes of ADR-0024 are required.

## 10. Behaviour changes and consequences

- **Every existing token fails the start check once.**
  - Before: an eight-scope token passed.
  - Now: the start check needs ten scopes, so the user is signed out and the history is cleared.
  - Who relies on it: every signed-in user, the engineer's live token, and the `token-info` live test.
  - Consequence: e-mail users sign in again and today's cleanup replaces their PAT; pasted-token users make a new one;
    the live token is regenerated before the next `just live`; the live test checks ten.
- **E-mail sign-in creates a PAT with ten scopes.**
  - Before: eight.
  - Now: ten, as `requiredScopes`.
  - Who relies on it: ADR-0016, the scenes-groups-schedules design (G4, §5.7) and threats (G1, G7), the fake's
    `_scopeNames`, and the sign-in tests.
  - Consequence: ADR-0018 supersedes ADR-0016, §11 records the design and threats lines, the fake accepts the new
    names, and the tests expect ten.
- **The token can change schedules.**
  - Before: the token could not create, change or delete scenes, groups or schedules.
  - Now: it can create, change and delete schedules (`schedules_rw`).
  - Who relies on it: ADR-0016's consequences, the scenes-groups-schedules design §7 and threats G1.
  - Consequence: §11 records the lines; the threat model of this feature covers it.
- **The signed-in home has four tabs.**
  - Before: Channels, Groups and Scenes.
  - Now: Schedules is added after Scenes.
  - Who relies on it: the `HomeScreen` tests and goldens, the Patrol tests, and the scenes-groups-schedules design G3
    and §5.3.
  - Consequence: the three tabs are unchanged; the `HomeScreen` goldens are regenerated; §11 records the lines.

  > Superseded by management-read-views design §11 · 2026-12-23: the home has five tabs; the fifth is Manage
  > (management-read-views design §5.4).
- **The sign-in hint names ten scopes.**
  - Before: the eight-scope text of scenes-groups-schedules §5.7.
  - Now: the §5.5 text.
  - Who relies on it: the sign-in widget tests and the token-mode sign-in goldens.
  - Consequence: those tests expect the new text, and the goldens are regenerated.
- **The confirm dialog can show a message.**
  - Before: `ConfirmActionDialog` showed only "`<verb>` `<caption>`?".
  - Now: an optional line under it.
  - Who relies on it: every caller of `confirmSubject` and `confirmAction` (ADR-0013, ADR-0017).
  - Consequence: they pass no message and look the same; their goldens do not change.
- **The fake cloud gains schedule routes, two scope names and a fixture.**
  - Before: no schedules; `token_info.json` listed eight scopes.
  - Now: §5.6.
  - Who relies on it: the integration and fake-cloud tests, the e-mail sign-in tests and `just ux`.
  - Consequence: `start(token:)` without `scopes:` reports the ten; `/_control/actions` gains `schedule` entries,
    and channel, scene and group entries are unchanged. `just record-fixtures` needs a ten-scope token, because the
    sanitiser writes the ten into `token_info.json`.
- **The live suite reads schedules.**
  - Before: it read channels, scenes and groups.
  - Now: two more GETs: the schedules list, and `GET schedules/0`, which expects 404.
  - Who relies on it: the engineer's account.
  - Consequence: nothing moves and no schedule changes.
- **Roadmap M4b is done.**
  - Before: planned.
  - Now: done on this branch.
  - Who relies on it: the roadmap (a draft document, edited in place).
  - Consequence: none beyond the row.

> Superseded by management-token design §11 · 2026-12-23: the start check, the e-mail PAT, the hint, the fake cloud and
> a recording use the fourteen scopes of ADR-0024 (management-token design §10).

## 11. Effect on existing specs

| Artifact | Section | Statement | Kind | What holds now |
| --- | --- | --- | --- | --- |
| docs/sdd/design/scenes-groups-schedules.md | 2 Goals and non-goals, G3 | "The signed-in home has three tabs, Channels, Groups and Scenes, as in the official apps." | stale | The home has four tabs: Channels, Groups, Scenes and Schedules (cloud-schedules §5.3) |
| docs/sdd/design/scenes-groups-schedules.md | 2 Goals and non-goals, G4 | "The token needs eight scopes: today's four plus `scenes_r`, `scenes_ea`, `channelgroups_r` and `channelgroups_ea`, all required (ADR-0016). E-mail sign-in creates the PAT with all eight." | stale | The token needs the ten scopes of ADR-0018, and e-mail sign-in creates the PAT with all ten |
| docs/sdd/design/scenes-groups-schedules.md | 2 Goals and non-goals | "**Cloud schedules** (list, enable, disable). They move to a new roadmap milestone, M4b." | stale | cloud-schedules (M4b) lists them and turns them on and off |
| docs/sdd/design/scenes-groups-schedules.md | 5.3 Navigation and polling | "It has a Material 3 `NavigationBar` with Channels, Groups and Scenes, and an `IndexedStack` of the three tab screens." | stale | The bar and the stack also hold Schedules (cloud-schedules §5.3) |
| docs/sdd/design/scenes-groups-schedules.md | 5.7 Sign-in texts and scopes | "The sign-in hint names the eight scopes by their web-app labels" | stale | The hint names the ten scopes (cloud-schedules §5.5) |
| docs/sdd/design/scenes-groups-schedules.md | 5.10 Live suite | "`token-info` grants the eight scopes." | stale | It grants the ten scopes; the live suite also reads the schedules list (cloud-schedules §5.7) |
| docs/sdd/design/scenes-groups-schedules.md | 7 Security-relevant surface | "It cannot create, change or delete scenes, groups or schedules." | stale | It can create, change and delete schedules (`schedules_rw`, ADR-0018); scenes and groups as before |
| docs/sdd/threats/scenes-groups-schedules.md | G1 | "the new scopes are only `_r` and `_ea`, so the token cannot create, change or delete scenes, groups or schedules." | stale | The token also holds `schedules_rw`, so it can create, change and delete schedules (cloud-schedules threats) |
| docs/sdd/threats/scenes-groups-schedules.md | G7 | "the hint names exactly the eight scopes; … e-mail sign-in mints exactly the eight." | stale | The hint names, and e-mail sign-in mints, the ten scopes of ADR-0018 |
| docs/sdd/design/scenes-groups-schedules.md | 5.1 Domain, Scopes | "`requiredScopes` becomes the eight names of ADR-0016." | stale | `requiredScopes` is the ten names of ADR-0018 |
| docs/sdd/design/scenes-groups-schedules.md | 5.3 Navigation and polling | "`IndexedStack` builds all three tabs at once, and all three subscribe to the route." and "The three tabs subscribe to the same route, so a pushed channel screen pauses all of them." | stale | All four tabs are built at once and subscribe to the route, so a pushed channel screen pauses all of them (cloud-schedules §5.3) |
| docs/sdd/design/scenes-groups-schedules.md | 5.7 Sign-in texts and scopes, E-mail sign-in | "It creates `Ostoja · <install id>` with the eight scopes, because `SignInWithPassword` passes `requiredScopes`." | stale | It creates the PAT with the ten scopes of ADR-0018 |
| docs/sdd/design/scenes-groups-schedules.md | 5.8 Fake cloud | "**`token_info.json`.** The fixture, written by the sanitiser, carries the eight scopes." | stale | The fixture carries the ten scopes (cloud-schedules §5.6) |
| docs/sdd/design/scenes-groups-schedules.md | 6 Architecture, UseCases row | "`requiredScopes` (eight)" | stale | `requiredScopes` (ten, ADR-0018) |
| docs/sdd/design/scenes-groups-schedules.md | 8 Testing approach | Unit row "`requiredScopes` is the eight; `SignInWithPassword` mints eight"; Integration row "a PAT minted with the eight scopes works on all routes"; Widget row "the sign-in hint names the eight scopes"; Live row "`token-info` eight scopes" | stale | The rows hold for the ten scopes of ADR-0018 (cloud-schedules §8) |
| docs/sdd/design/scenes-groups-schedules.md | 9 Open questions | "schedules are out", "all eight scopes are required", "the app has three tabs" | stale | Schedules are cloud-schedules (M4b); all ten scopes are required (ADR-0018); the app has four tabs |
| docs/sdd/design/scenes-groups-schedules.md | 10 Behaviour changes, fake cloud entry | "`start(token:)` without `scopes:` reports the fixture's eight scopes" | stale | It reports the ten scopes (cloud-schedules §10) |
| docs/sdd/plan/scenes-groups-schedules.md | Summary | "The signed-in home gets three tabs, Channels, Groups and Scenes." and "The token needs eight scopes (ADR-0016)" | stale | The home has four tabs, with Schedules, and the token needs the ten scopes of ADR-0018 (cloud-schedules) |
| docs/sdd/design/channel-writes.md | 5.1 Scopes and session start, note | "`requiredScopes` is the eight scopes of ADR-0016." | stale | `requiredScopes` is the ten scopes of ADR-0018 |
| docs/sdd/design/channel-writes.md | 5.1 Scopes and session start, note | "the sign-in hint names the eight scopes (scenes-groups-schedules design §5.7)" | stale | The hint names the ten scopes (cloud-schedules §5.5) |
| docs/sdd/design/channel-writes.md | 5.8 Live check, note | "the `token-info` test checks the eight scopes; the live suite also reads scenes and groups, read-only" | stale | It checks the ten scopes; the live suite also reads the schedules list, read-only (cloud-schedules §5.7) |
| docs/sdd/design/channel-writes.md | 8 Testing approach, Live row note | "the Live row's `token-info` test grants the eight scopes." | stale | It grants the ten scopes |
| docs/sdd/threats/channel-writes.md | W6, note | "W6 — the sign-in hint names the eight scopes of ADR-0016; an over-scoped token still works." | stale | W6 — the hint names the ten scopes of ADR-0018; an over-scoped token still works |
| docs/sdd/threats/channel-writes.md | Accepted W6, note | "W6 — a token with more scopes than the eight required is accepted without a warning; the acceptance stands." | stale | W6 — a token with more scopes than the ten required is accepted without a warning; the acceptance stands |
| docs/sdd/design/email-sign-in.md | 2 Goals and non-goals, G3 note | "G3 — the phone keeps only a token with exactly the eight scopes of ADR-0016." | stale | G3 — the phone keeps only a token with exactly the ten scopes of ADR-0018 |
| docs/sdd/design/email-sign-in.md | 4 Options considered, A note | "option A's PAT has the eight scopes of ADR-0016." | stale | Option A's PAT has the ten scopes of ADR-0018 |
| docs/sdd/design/email-sign-in.md | 5.3 step 6 note | "step 6 checks the eight scopes of ADR-0016." | stale | Step 6 checks the ten scopes of ADR-0018 |
| docs/sdd/design/email-sign-in.md | 5.4 Adapter note | "the `POST` scope string holds the eight scopes of ADR-0016." | stale | The scope string holds the ten scopes of ADR-0018 |
| docs/sdd/design/email-sign-in.md | 5.7 Live suite, step 1 note | "step 1 checks the eight scopes with `token-info`." | stale | Step 1 checks the ten scopes |
| docs/sdd/design/email-sign-in.md | 7 Security-relevant surface, notes | "the PAT has exactly eight scopes (ADR-0016) and can also run scenes and act on channel groups." and "the app keeps only the eight-scope PAT." | stale | The PAT has exactly the ten scopes of ADR-0018 and can also change schedules; the app keeps only that PAT |
| docs/sdd/design/email-sign-in.md | 8 Testing approach, Unit row note | "the Unit row checks exactly the eight scopes." | stale | It checks exactly the ten scopes |
| docs/sdd/plan/email-sign-in.md | Summary, note | "the PAT has the eight scopes of ADR-0016." | stale | The PAT has the ten scopes of ADR-0018 |
| docs/sdd/design/mobile-app-foundation.md | 3 Constraints, note | "the token needs the eight scopes of ADR-0016: …" | stale | The token needs the ten scopes of ADR-0018; `schedules_r`/`schedules_rw` list schedules and turn them on and off |
| docs/sdd/design/mobile-app-foundation.md | 5.3 Flows, Sign in, note | "sign-in, and the check at every session start, need the eight scopes of ADR-0016." | stale | They need the ten scopes of ADR-0018 |
| docs/sdd/design/mobile-app-foundation.md | 7 Security-relevant surface, note | "the app requires the eight scopes of ADR-0016." | stale | The app requires the ten scopes of ADR-0018 |
| docs/sdd/design/cover-controls.md | 3 Constraints, note | "the token needs the eight scopes of ADR-0016: …" | stale | The token needs the ten scopes of ADR-0018 |
| docs/sdd/design/lighting-controls.md | 3 Constraints, note | "the token needs the eight scopes of ADR-0016: …" | stale | The token needs the ten scopes of ADR-0018 |
| docs/sdd/design/open-close-controls.md | 3 Constraints, note | "the token needs the eight scopes of ADR-0016: …" | stale | The token needs the ten scopes of ADR-0018 |
| docs/sdd/design/sensors-meters-icons.md | 3 Constraints, note | "the token needs the eight scopes of ADR-0016: …" | stale | The token needs the ten scopes of ADR-0018 |
| docs/sdd/threats/open-close-controls.md | O10, note | "the token now holds the eight scopes of ADR-0016 and, through scenes and channel groups, can also reach locks, gates and valves" | stale | The token holds the ten scopes of ADR-0018; through scenes, groups and schedules it can also reach locks, gates and valves (cloud-schedules threats) |
| docs/sdd/design/ux-refresh.md | 2 Goals and non-goals, note | "the signed-in home has a navigation bar with Channels, Groups and Scenes; the push routes stay" | stale | The bar also holds Schedules (cloud-schedules §5.3); the push routes stay |
| docs/adr/0005-flutter-app-structure-and-rest-client.md | Decision | "each new endpoint is added with a fake-cloud fixture and a contract test" | stale | `PATCH schedules` and `PUT schedules/{id}` have fake-cloud tests and a one-time manual check only, and the schedules fixture is hand-made, not recorded; the live suite never writes a schedule (cloud-schedules §5.6–5.8) (ADR, not annotated) |
| docs/adr/0003-test-strategy-fake-cloud-live-suite-patrol.md | Decision | "The same contract tests, tagged `live`, run on demand against the real cloud" | stale | The schedule enable and disable tests are not run live; only the list read and an unknown-id read are (cloud-schedules §5.7) (ADR, not annotated) |
| docs/adr/0017-confirm-scene-runs-and-group-actions.md | Decision | "Channels, groups and scenes go through the same confirmation helper in the UI kit." | stale | Turning a cloud schedule on also goes through it (cloud-schedules §5.4) (ADR, not annotated) |

Rows that quote a `> Superseded by …` note get a new note under it; the old note stays, as the approved text does.

ADR-0016's token decision changes: ADR-0018 supersedes it (§5). ADR-0013 and ADR-0017 stand.

## 12. Assumptions

- **An unknown schedule id answers 404, not 403.** Research `cloud-schedules.md` leaves it open (Medium). The live
  `GET schedules/0` test confirms it; a 403 would mean a deleted schedule signs the user out, and the design would
  be revised.
- **The disable PUT passes the cloud's validation for an ordinary schedule.** The PUT re-runs every check a new
  schedule gets, including the action being offered by the target and a run computable within 5 days. A schedule
  that fails them cannot be turned off from the app (§5.2). Which real schedules hit this is unknown; the §5.8 check
  covers an ordinary one.
- **The disable round trip is lossless.** Sending back `config` as `GET` returns it (params in API form) is accepted
  by the PUT's validation and stores the same actions; `dateStart` in the past is accepted. Read from the cloud's code
  (`cloud-schedules.md` §3, §5), not tried live; the §5.8 manual check confirms it.
- **`plannedTimestamp` is an ISO-8601 date-time or Unix seconds.** The research names the field, not its format; the
  adapter reads both, and the live list test shows which one the cloud sends when a schedule is on.
- **`token-info` reports both `schedules_r` and `schedules_rw`** for a PAT made with both, as it does for
  `channels_r` and `channels_rw`. The live `token-info` test confirms it.
- **Web-app scope labels.** The web app labels the new scopes "Schedules: Read" and "Schedules: Modification", as for
  channels. Confirmed when the engineer regenerates the live token; the hint changes with it if they differ.
- **The deployed cloud matches supla-cloud `4e2bfb5b`** for the schedule routes (research U8).
