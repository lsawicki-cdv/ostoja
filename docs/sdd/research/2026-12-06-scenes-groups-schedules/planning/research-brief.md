# Research brief: scenes-groups-schedules

Status: draft
Feature: scenes-groups-schedules (roadmap M4) · Tier: L1 (docs/sdd/psp.md) · Branch: `scenes-groups-schedules` (from
`email-sign-in` at 304853a)
Research type: **mixed**. Internal sources: the Ostoja REST client, channel list, polling, action and pending
handling, the fake cloud and live suite, ADR-0015, the M1 research (K3, K7). External sources: supla-cloud REST API
v3 (scenes, channel groups, schedules, scopes), supla-android and supla-ios source, Supla docs and forum.

Classification self-check: what the app can do depends on an external product's API (Supla Cloud) and on how the
official Supla apps present it. Answering that needs current public sources, so the type is mixed.

## Goal

Gather the evidence to design scenes, channel groups and schedules in the Ostoja app (roadmap M4: "Execute/stop
scenes, channel groups and group actions, schedules list and enable/disable (REST, API ≥ 2.4)").

## Research questions

1. **Scenes.** Endpoints for the list (with location, icon, caption, operations), execute and interrupt/stop
   (`PATCH /scenes/{id}` actions?), state while running (`executing`, remaining time, initiator), and whether
   scene states come in a bulk call like `/channels/states`. Errors (scene disabled, already running, operation
   on an offline device). User icons and alternative icons for scenes.
2. **Channel groups.** Endpoints for the list, the group's function, members, state (aggregated or per member),
   the actions allowed per function (same set as a channel's `possibleActions`?), and how an action on a group is
   answered (202? partial failures?). Location and hidden flags.
3. **Schedules.** Endpoints for the list, the fields a schedule shows (subject, action, mode, next run times,
   enabled, caption), enabling and disabling (`PUT`/`PATCH` with `enabled`), and the errors (e.g. a schedule that
   cannot be enabled because its subject is gone). Whether schedules exist for scenes and groups as subjects.
4. **Scopes and tokens.** The OAuth scopes each endpoint needs (`scenes_r`, `scenes_ea`, `channelgroups_r`,
   `channelgroups_ea`, `schedules_r`, `schedules_rw`, …), whether a PAT can carry them, and the impact on the app's
   fixed four-scope PAT (ADR-0015): the start check, existing users' tokens, the PAT that e-mail sign-in mints, and
   the scope list the fake cloud validates.
5. **API versions.** Which of these exist in v3 and the version gates (≥ 2.4 for scenes?), and differences from
   older versions.
6. **Official apps.** How supla-android and supla-ios present scenes, groups and schedules: list layout (own tabs
   or mixed with channels), what is read-only, what is editable in-app versus a web view, how running scenes and
   group states are shown.
7. **Current app.** What in the Ostoja app (`ChannelRepository`, `SuplaCloudRestClient`, `PollController`,
   `PendingTracker`, channel list sections, `ChannelState`) can be reused and what must be new for each subject.
8. **Testing and safety.** What the fake cloud needs (fixtures via the sanitiser, hand-made entries), what a live
   test could cover read-only, and how to avoid side effects on the real account: executing a scene or a group action
   moves real devices, and the live safe channel is a real roller shutter that takes only `STOP`.

## Scope

- In: the Ostoja repository (`apps/mobile`, `packages/supla_fake_cloud`, `docs/`), the M1 and control-breadth
  research findings, public supla-cloud, supla-android and supla-ios repos (read for behaviour, not copied), Supla
  docs and forum.
- Out: design decisions, code, any live request that executes a scene, acts on a group or changes a schedule,
  copying GPL-2.0 Supla code.

## Constraints

- Every finding cites a URL (with access date and, for source code, a commit SHA) or `file:line`.
- No token, password, e-mail, host, captions or ids in any file.
