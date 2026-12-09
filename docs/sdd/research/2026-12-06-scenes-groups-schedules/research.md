# Research: scenes-groups-schedules

Status: draft
Feature: scenes-groups-schedules (roadmap M4) · Tier: L1 (`docs/sdd/psp.md`) · Type: mixed · Date: 2026-12-06
Reads: `planning/research-brief.md`, `planning/research-plan.md`, `planning/sources.md`, `analysis/findings/*`

## Question

What does Supla Cloud REST API v3 offer for:

- **scenes:** list, execute, interrupt, state while running;
- **channel groups:** list, state, actions per function;
- **schedules:** list, enable and disable, what a schedule shows?

For each: endpoints, request and response shapes, OAuth scopes and whether a PAT can carry them, version gates and
errors. Also: how the official Android and iOS apps present them; the impact on the app's fixed four-scope PAT
(ADR-0015) and on e-mail sign-in; what the current app can reuse; and how the fake cloud and live suite can cover
them without side effects on the real account.

## Scope

- **In:**
  - The Ostoja repository at `304853a` (branch `scenes-groups-schedules`).
  - The M1 research (K3, K7) and the control-breadth research.
  - SUPLA/supla-cloud `4e2bfb5b` (2026-11-23), supla-android `a206dd38` and supla-ios `05bd9617`, read at those SHAs.
  - Access date for all of these: 2026-12-06.
- **Out:**
  - Design decisions and code.
  - Any request to a Supla cloud, including read-only ones (ruled out by the orchestrator).
  - Copying GPL-2.0 code.

## Sources consulted

Seven findings files in `analysis/findings/` (five web, two local), one per gatherer. `00-summary.md` merges them by
subject. `98-rejected.md` lists 17 merged rejected items, none bearing on a question asked. `99-verification.md`
holds 6 local checks, 11 agreements, 9 contradictions and 10 unverified claims.

## Key findings

| # | Finding | Confidence | Evidence |
| --- | --- | --- | --- |
| K1 | **Scenes: list and run.** `GET /scenes?include=location,state` (`scenes_r`) returns every scene, hidden and disabled included, unpaginated, with `enabled`, `hidden`, `locationId`, `userIconId`, `altIcon`, `estimatedExecutionTime` and the activity window. `PATCH /scenes/{id}` `{"action": "EXECUTE" \| "INTERRUPT" \| "INTERRUPT_AND_EXECUTE"}` (`scenes_ea`) answers 202 with an empty body. Scene routes 404 below API 2.4; the app's `/api/3/` passes. | High | cloud-scenes §1–4; 99 G1–G2 |
| K2 | **Scene errors.** 400 for a missing or wrong action. 409 when the scene is already running ("being executed") or outside its activity window ("inactive"). A supla-server failure gives `details.error = suplaServerError`, with an unconfirmed status. An `INTERRUPT` of an idle scene is not distinguished. A device that is offline during a run is not reported, because the call has already answered 202. Whether a disabled scene runs is unknown: the cloud never checks `enabled`. | High (codes) / Unknown (disabled, offline) | cloud-scenes §7; 99 U1, U3 |
| K3 | **Scene state while running.** Idle is `{executing:false}`. Running adds `millisecondsFromStart`, `millisecondsToEnd` and the initiator (type, id, name). There is **no bulk states call**: each `include=state` list costs one supla-server query per scene. | High / Medium (timing semantics) | cloud-scenes §5; 99 G3, U5 |
| K4 | **Channel groups: list and state.** `GET /channel-groups?include=location,state` (`channelgroups_r`). A group has one function, taken from its members. Its `state` is a map of member channel id to that channel's state, with `{connected:false}` for an offline member. The cloud gives **no aggregate**, and it has no bulk call: `/channels/states` excludes groups. Members are listed only by `GET /channel-groups/{id}?include=channels`. Hidden groups are not filtered out. HVAC and digiglass groups cannot be created. | High | cloud-channel-groups §1–3; 99 G3–G4, G11 |
| K5 | **Group actions.** A group lists its function's default action names, the same as channels, sent through `PATCH /channel-groups/{id}` (`channelgroups_ea`). The answer is 202 with an empty body and no per-member result; a partial failure shows only in a later state read. Refusals are 400. Some listed actions fail on a group (`UP_OR_STOP`; `COPY` needs a source). **Group `OPEN` on a valve skips the cloud's flooding and manual-close 409 guard** that a single valve gets. | High (cloud) / Unknown (server fan-out) | cloud-channel-groups §4–6; 99 G5, U2 |
| K6 | **Schedules: list.** `GET /schedules?include=subject,closestExecutions` (`schedules_r`) gives `caption`, `subjectType` (channel, channelGroup, scene), `subjectId`, `subject`, `mode`, `config` (`[{crontab, action{id,param}}]`), `dateStart`, `dateEnd`, `enabled` and `retry`. `mode` is only a label, and `crontab` has four dialects that are not human-readable. Next runs are in `closestExecutions.future`: up to 4, generated only 2–5 days ahead, and empty when the schedule is disabled. | High | cloud-schedules §2–3, §6 |
| K7 | **Schedules: enable and disable.** Enabling can use `PATCH /schedules {"enable":[ids]}` (204) or `PUT /schedules/{id}`. **Disabling is only possible through `PUT` with the whole schedule**, because the PUT is a full replace and omitted fields reset. Both need `schedules_rw`, which also allows creating and deleting schedules. Enabling a channel schedule whose device is disabled gives 400. Enabling a schedule with no future run returns success while `enabled` stays false, so the client must read it back. A deleted subject takes its schedules with it. | High | cloud-schedules §4–5; 99 G7, C1 |
| K8 | **Scopes and PATs.** Scenes need `scenes_r` and `scenes_ea`, groups `channelgroups_r` and `channelgroups_ea`, schedules `schedules_r` and `schedules_rw`; there is no `schedules_ea`. `_rw` implies `_r`, but `_ea` implies nothing. A PAT can carry all six, and `token-info` reports them. A PAT's scopes are **fixed at creation**, because there is no edit route. | High | cloud-scopes-versions §1–4; 99 G6, G8 |
| K9 | **Impact on the four-scope token.** `requiredScopes` drives the sign-in check, the start check (a miss signs the user out) and the e-mail PAT mint. Adding names to it signs out every existing user at next start: an e-mail user must sign in again, and a user who pasted a PAT must make a new one. ADR-0015's "exactly the four scopes" needs a superseding ADR. **A call without its scope gets 403, which the app maps to `Unauthorized` and so to a sign-out**, unless the design adds a path for it. | High | cloud-scopes-versions §6; ostoja-reuse (Scopes); 99 G9, V1, V3 |
| K10 | **Official apps.** Both apps have three tabs, Channels, Groups and Scenes, each grouped by location. Scenes have Abort and Execute and a per-second countdown to the pushed end time. Groups show an online share and an "active" share computed per function from member values, with function buttons and a detail screen. Android asks for confirmation on valve and amperage errors and re-sends the action as forced. Creation and editing happen only in the cloud web UI. **Neither app has cloud schedules.** Both use SRPC push, not REST polling. | High / Medium (flags) | official-apps; 99 G10, C4, U10 |
| K11 | **App reuse.** Reusable as they are: the transport and error mapping, `PollController`, `PendingTracker`'s timeout and generation rule, `ConfirmActionDialog` and the user-icon path. Channel-bound: the repository port, `execute`, the sealed `ChannelAction`/`ActionKind`/`ChannelState`, `ChannelCard`, `confirmAction`, and the pending and action-error maps keyed by `int` channel id, which scene and group ids would collide with. "schedule" already names the thermostat weekly programme. A scene 409 sent as an action arrives as `ActionRejected`, not `Conflict`. | High | ostoja-reuse; 99 V3–V5 |
| K12 | **Testing and safety.** The fake cloud has no scene, group or schedule routes or state. Its `_scopeNames` rejects the new scopes on mint, and its `PATCH` checks no scope. The sanitiser is an allow-list, so new collections need their own functions, including a made-up replacement for schedule times. The recorder makes 3 GETs. Read-only GETs of the new lists fit the live suite's precedent. **Never live:** scene execute or interrupt, any group action (a group may contain the safe shutter), and any schedule write or enable/disable, plus every existing rule. | High | ostoja-test-safety; 99 V2, C3, C6 |

## Contradictions

Detail in `analysis/findings/99-verification.md`.

- **C1–C3.** The brief expected a "subject gone" schedule error and an "offline device" scene error. Neither exists
  in the cloud: subjects cascade-delete their schedules, and offline effects happen after the 202. A fake-cloud
  error case should use a disabled-device schedule and a no-future-run schedule instead.
- **C4.** Roadmap M4 lists schedules, but no official app has them. This is not a factual conflict; it is a scope
  question for the design.
- **C5.** ADR-0015 and CLAUDE.md say "exactly the four scopes", but the code checks a subset.
- **C6.** ADR-0003 says the fake rejects what the cloud rejects, but the fake checks no scope on actions.
- **C7–C9.** Stale counts in the control-breadth findings, a fake-cloud README sanitiser claim, and the
  `PendingTracker` "app-wide" wording.

## Open questions for the design

1. **Scopes.** Choose one:
   - require the new scopes from everyone (a one-time re-sign-in, as ADR-0014 did);
   - make them optional per feature, shown only when `token-info` has them;
   - mix the two.

   Also decide which scopes M4 takes at all: is schedules `schedules_rw`, which also allows create and delete, or
   read-only `schedules_r`? Either way a new ADR supersedes ADR-0015's scope clause. With optional scopes, how is a
   403 on a new route kept from signing the user out (K9)?
2. **Schedules in M4.** Keep them (list only, or list and enable/disable), defer them, or drop them? No official app
   has them (K10). Disabling needs a full-body `PUT`, and enabling can silently fail (K7).
3. **Placement.** Three tabs like the official apps, or scenes and groups inside the channel list's location
   sections?
4. **Group state.** Fold the per-member map from `include=state` each poll (one server query per member), or derive
   it from the `/channels/states` the app already polls plus a membership read? What do the card and the pending
   tracker confirm against?
5. **Scene state polling.** There is no bulk call. Poll the scene list with `include=state` on the same 10 s cadence,
   less often, or only while a scene is known to run? Count down locally from `millisecondsToEnd`, like the official
   apps?
6. **Confirmation (ADR-0013).** A scene may move gates, locks or valves, but has no function to test. A group of a
   confirm-needing function inherits the rule, and group `OPEN` on a valve bypasses the cloud's flooding guard (K5).
   What is confirmed?
7. **Ids and names.** Which key type do the pending and error maps use for scenes and groups? What name does the
   Supla schedules port get, next to the thermostat's `saveSchedule`?
8. **Hidden and disabled.** Does the app filter `hidden` scenes and groups, and offer Run for a scene with
   `enabled:false`?
9. **Errors.** Should scene 409 "already running" or "inactive" get its own message (today it would be the generic
   `ActionRejected`)?
10. **Testing.** Settle each of these:
    - the fake's new routes and controls, with fixed values for running scenes and next runs;
    - the lookup rule for scenes and groups in tests (no function to search by);
    - whether new `PATCH` routes check their `_ea` scope;
    - which list GETs the live suite and the recorder may add, and the sanitiser rules that come with them.

## Next

This research covers one feature. Hand over to `wizzdev-sdd:wizzdev-brainstorming` for the
`scenes-groups-schedules` design, which reads this file.
