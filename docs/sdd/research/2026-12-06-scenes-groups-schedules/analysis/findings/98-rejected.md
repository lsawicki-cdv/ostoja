# Rejected Information

Research question: Supla Cloud REST API v3 for scenes, channel groups and schedules, their scopes and versions, the
official apps' presentation, app reuse, and test coverage without side effects (`planning/research-brief.md`).
Scope: list, run and stop scenes; list and act on groups; list and enable/disable schedules (roadmap M4). Editing
any of them, integrations and other surfaces are out (`planning/research-plan.md`).

## Out of Scope (Different Module/Component)

| # | Information | Source | Why Rejected | Re-include If |
| --- | --- | --- | --- | --- |
| 1 | `forIntegration` filter for Google Home / Alexa on scenes | cloud-scenes #2 | Integration-specific | Integrations become in scope |
| 2 | Direct links and Google Home PIN/confirmation params of the action executor | cloud-scenes #3; cloud-channel-groups #4 | Other consumers of the same executor | The app acts as an integration client |
| 3 | `state_webhook`, `mqtt_broker`, `channels_files` scopes | cloud-scopes-versions #1 | Other integrations | Webhooks or files in scope |
| 4 | OAuth app / authorization-code endpoints | cloud-scopes-versions #2 | ADR-0015 already chose PAT | Public-client OAuth reconsidered |
| 5 | Android Auto, widgets and NFC actions on scenes | official-apps #2 | Other surfaces than the in-app list | Widgets or shortcuts in scope (M7) |
| 6 | Thermostat weekly programme editor, `SaveSchedule`, `_schedule` parser, `WeeklySchedule` | official-apps #1; ostoja-reuse #1, #2 | Channel config, not cloud schedules | Thermostat programme work |
| 7 | Thermostat dial, battery level, history store, measurement logs, sign-out | ostoja-reuse #3–#7 | Channel-only features unaffected by the new subjects | Groups aggregate batteries; scene/group history; new on-device cache |
| 8 | Direct-link and scene-operation use of the schedule `ENABLE`/`DISABLE` actions | cloud-schedules #3 | Not a REST schedule route | Scenes that toggle schedules |

## Out of Scope (Solution Not Problem / beyond M4's list-and-act)

| # | Information | Source | Why Rejected | Re-include If |
| --- | --- | --- | --- | --- |
| 9 | Scene create/update/delete bodies, operations, delay recalculation | cloud-scenes #1; cloud-scopes-versions #3 | Editing scenes is out of M4 | Scene editing in-app |
| 10 | Group create/update/delete, limits, request filler | cloud-channel-groups #1 | Editing groups is out of M4 | Group management in-app |
| 11 | `COPY` action and `sourceChannelId` | cloud-channel-groups #3 | Not a one-tap action | Copying state in scope |
| 12 | HVAC group actions | cloud-channel-groups #5 | HVAC groups cannot be created | Older HVAC groups appear in a real account |
| 13 | Schedule create/delete and `next-schedule-executions` preview | cloud-schedules #2 | M4 is list and enable/disable | Schedule editing |
| 14 | Schedule planner internals (cron, interval, sunrise/sunset) | cloud-schedules #1 | Server computation, not the API contract | The app previews or edits schedules offline |
| 15 | Schedule `mode`/`config` format detail in the scopes file | cloud-scopes-versions #4 | Covered by cloud-schedules | — |
| 16 | Relations (`relationsCount`) of scenes and groups to schedules and direct links | cloud-scenes #4; cloud-channel-groups #2 | Cross-subject dependency view | Cross-subject view wanted |
| 17 | Drag-reorder and collapsed-location persistence in the official apps | official-apps #3 | Local ordering, not the data model | Design adds list ordering (M7 location ordering) |

## Notes

- `ostoja-test-safety.md` rejected nothing.
- `ostoja-reuse.md` #8 (fake-cloud scopes) is not a rejection: `ostoja-test-safety.md` covers it.

## Summary

- Findings files: 7; rejected rows in the gatherers' tables: 27 (one of them not a rejection), merged into the 17
  rows above.
- No rejected item bears on a question the brief asks.
