# Review — channel-writes

Status: open
Reads: docs/sdd/plan/channel-writes.md

## Departures

- T1 (hook)
  - Planned: the T1 `Files:` line, wrapped over several lines, lists these files
  - Done: all of them are changed as planned; none is outside the plan
  - Why: the plan-sync hook reads only the first path of a wrapped `Files:` line
  - Files: `apps/mobile/lib/domain/entities/weekly_schedule.dart`, `apps/mobile/lib/domain/errors/errors.dart`, `apps/mobile/lib/entry/adapters/supla_cloud_rest_client.dart`, `apps/mobile/lib/entry/flutter/channels/channel_list_controller.dart`, `apps/mobile/lib/entry/flutter/history/history_controller.dart`, `apps/mobile/test/integration/supla_cloud_rest_client_test.dart`, `apps/mobile/test/unit/domain/weekly_schedule_test.dart`, `apps/mobile/test/unit/entry/channel_list_controller_test.dart`, `apps/mobile/test/unit/entry/history_controller_test.dart`, `apps/mobile/test/unit/use_cases/fake_channel_repository.dart`, `apps/mobile/test/widget/accessibility_test.dart`, `apps/mobile/test/widget/app_test.dart`, `apps/mobile/test/widget/channel_list_screen_test.dart`, `apps/mobile/test/widget/channel_screen_test.dart`, `apps/mobile/test/widget/cover_screen_test.dart`, `apps/mobile/test/widget/history_screen_test.dart`, `apps/mobile/test/widget/light_screen_test.dart`, `apps/mobile/test/widget/meter_screen_test.dart`, `apps/mobile/test/widget/thermostat_screen_test.dart`

- T2 (hook)
  - Planned: the T2 `Files:` line, wrapped over several lines, lists these files
  - Done: all of them are changed as planned, except `fake_channel_repository.dart`, which T1 already extended; none is outside the plan
  - Why: the plan-sync hook reads only the first path of a wrapped `Files:` line
  - Files: `apps/mobile/lib/use_cases/rename_channel.dart`, `apps/mobile/lib/use_cases/save_schedule.dart`, `apps/mobile/test/unit/use_cases/rename_channel_test.dart`, `apps/mobile/test/unit/use_cases/save_schedule_test.dart`

## Findings

- T1 code review 1 · Minor 1 — `supla_cloud_rest_client.dart` `saveSchedule` casts `source['programSettings']` and
  each program to maps and would throw `TypeError` on a wrong shape — noted, not fixed: `source` always comes from a
  schedule `_schedule` parsed
- T1 code review 1 · Minor 2 — `_send` treats a 3xx answer to a `PUT` as success, since only status 400 and above is
  mapped — noted, not fixed: the design names 2xx only; the HTTP client follows redirects
- T2 code review 1 · Minor 1 — `save_schedule.dart:27` throws `InvalidSchedule('no loaded schedule')` when the loaded
  channel has no schedule, which design §5.2 does not name and no test covers — noted, not fixed: a safe guard; the
  editor is never opened without a schedule
- T2 code review 1 · Minor 2 — `save_schedule.dart:38-60` checks quarters before program keys, so either can report a
  key change — noted, not fixed: both refuse before any request

## Summary

—
