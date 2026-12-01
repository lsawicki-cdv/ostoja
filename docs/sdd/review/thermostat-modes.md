# Review — thermostat-modes

Status: done
Reads: docs/sdd/plan/thermostat-modes.md

## Departures

- T1 (hook)
  - Planned: the T1 `Files:` line, wrapped over several lines, lists these files
  - Done: all of them are changed as planned; none is outside the plan
  - Why: the plan-sync hook reads only the first path of a wrapped `Files:` line
  - Files: `apps/mobile/lib/domain/entities/channel_state.dart`, `apps/mobile/lib/entry/adapters/supla_cloud_rest_client.dart`, `apps/mobile/lib/entry/flutter/channel_texts.dart`, `apps/mobile/lib/entry/flutter/pending_tracker.dart`, `apps/mobile/lib/entry/flutter/ui/channel_card.dart`, `apps/mobile/test/integration/supla_cloud_rest_client_test.dart`, `apps/mobile/test/unit/domain/channel_function_test.dart`, `apps/mobile/test/unit/domain/channel_state_test.dart`, `apps/mobile/test/unit/entry/channel_texts_test.dart`, `apps/mobile/test/unit/entry/pending_tracker_test.dart`, `apps/mobile/test/widget/channel_card_test.dart`
- T1
  - Planned: the `Files:` line, which does not list `apps/mobile/test/unit/use_cases/refresh_channel_states_test.dart`
  - Done: that test's expectation of the thermostat's actions changed from `{setTemperature}` to
    `actionsFor(ChannelFunction.thermostat)`
  - Why: 420 now supports five actions (design §5.1), so the old expectation failed
  - Files: `apps/mobile/test/unit/use_cases/refresh_channel_states_test.dart`

- T3 (hook)
  - Planned: the T3 `Files:` line, wrapped over several lines, lists these files
  - Done: all of them are changed as planned; none is outside the plan
  - Why: the plan-sync hook reads only the first path of a wrapped `Files:` line
  - Files: `apps/mobile/lib/use_cases/refresh_channel_states.dart`, `apps/mobile/test/unit/domain/weekly_schedule_test.dart`

- T4 (hook)
  - Planned: the T4 `Files:` line, wrapped over several lines, lists these files
  - Done: all of them are changed as planned; none is outside the plan
  - Why: the plan-sync hook reads only the first path of a wrapped `Files:` line
  - Files: `packages/supla_fake_cloud/fixtures/channels.json`, `packages/supla_fake_cloud/fixtures/states.json`, `packages/supla_fake_cloud/test/sanitiser_test.dart`, `packages/supla_fake_cloud/test/server_test.dart`, `apps/mobile/test/integration/supla_cloud_rest_client_test.dart`

- T4 fix
  - Planned: the T4 `Files:` line, which does not list `apps/mobile/patrol_test/app_test.dart`
  - Done: the test "list shows sensor, tank and meter; meter opens its screen" reveals its three finders with `_reveal`
    instead of `scrollTo`
  - Why: `scrollTo` times out on the longer list (the fake cloud's new thermostats), so `just ux` failed
  - Files: `apps/mobile/patrol_test/app_test.dart`

- T5 (hook)
  - Planned: the T5 `Files:` line, wrapped over several lines, lists these files
  - Done: all of them are changed as planned; none is outside the plan
  - Why: the plan-sync hook reads only the first path of a wrapped `Files:` line
  - Files: `apps/mobile/test/widget/thermostat_screen_test.dart`, `apps/mobile/test/widget/accessibility_test.dart`

- T7 (hook)
  - Planned: the T7 `Files:` line, wrapped over several lines, lists these files
  - Done: all of them are changed as planned; none is outside the plan
  - Why: the plan-sync hook reads only the first path of a wrapped `Files:` line
  - Files: `apps/mobile/lib/entry/flutter/thermostat/schedule_screen.dart`, `apps/mobile/lib/entry/flutter/thermostat/thermostat_screen.dart`, `apps/mobile/lib/entry/flutter/channel_texts.dart`, `apps/mobile/test/widget/schedule_screen_test.dart`, `apps/mobile/test/widget/thermostat_screen_test.dart`, `apps/mobile/test/unit/entry/channel_texts_test.dart`

- T8 (hook)
  - Planned: the T8 `Files:` line, wrapped over several lines, lists these files
  - Done: all of them are changed as planned; none is outside the plan
  - Why: the plan-sync hook reads only the first path of a wrapped `Files:` line
  - Files: `CLAUDE.md`, `apps/mobile/test/live/supla_cloud_live_test.dart`
- T8
  - Planned: Patrol "set both heat/cool targets" on the hand-made 422
  - Done: the test is named "set both heat and cool targets"
  - Why: a `/` in a Patrol test name crashes the Android test orchestrator, so the tests after it never ran

## Findings

- T1 code review 1 · Minor 1 — `channel_function.dart` `supports` nests `this == thermostat ? setTemperature : setTemperatures` in a shared arm — noted, not fixed: style only
- T1 code review 1 · Minor 2 — `channel_texts.dart` builds the 422 targets with a list-join inside a ternary chain — noted, not fixed: style only, behaviour matches §5.3
- T2 code review 1 · Minor 1 — `pending_tracker_test.dart` has no case for a `SetTemperatures` with both values when the thermostat reports a null target — noted, not fixed: `_within` handles it; small test gap
- T3 code review 1 · Minor 1 — `refresh_channel_states_test.dart` imports are not in alphabetical order — noted, not fixed: style only
- T3 code review 1 · Minor 2 — `weekly_schedule.dart` `Program` has no `toString`, unlike `ScheduleRange` — noted, not fixed: only affects test failure output
- T4 code review 1 · Important 1 — Patrol "list shows sensor, tank and meter; meter opens its screen" used `scrollTo` and timed out on the longer list, so `just ux` failed — fixed in T4
- T4 code review 1 · Minor 1 — `server_test.dart` skipped the `HVAC_SET_TEMPERATURE` case for the 422 — fixed in T4
- T4 code review 1 · Minor 2 — `sanitiser.dart` `_madeUpSchedule` is an instance method that uses no state — noted, not fixed: style only
- T4 code review 2 · Minor 2 — `patrol_test/app_test.dart` shutter tests still use `scrollTo` and could time out as the list grows — noted, not fixed: they pass today
- T5 code review 1 · Important 1 — `thermostat_screen.dart` tapping the already selected `SegmentedButton` segment threw a `StateError` (`v.single` on an empty set) — fixed in T5
- T5 code review 1 · Minor 1 — `thermostat_screen.dart` class doc still said "Target temperature dial and stepper" — fixed in T5
- T5 code review 1 · Minor 2 — the screen `Switch` uses the channel caption as its semantics label — noted, not fixed: same labelling as the card
- T5 code review 2 · Minor 1 — `thermostat_screen.dart` class doc wraps with a short line — added as T9
- T6 code review 1 · Minor 1 — `thermostat_screen.dart` counts an untouched 422 row as changed when the cloud reports an off-grid target (20.3 snaps to 20.5) — noted, not fixed: same as the 420 dial today; targets are set in 0.5 steps
- T6 code review 1 · Minor 2 — `thermostat_screen_test.dart` has no explicit 422 test for Confirm disabled when unchanged or while off — noted, not fixed: "off shows both rows disabled" covers the off case; the unchanged rule is shared with the 420 path
- T6 code review 1 · Minor 3 — `thermostat_screen.dart` the gap text can show while the 422 is off — noted, not fixed: harmless, Confirm is disabled anyway
- T7 code review 1 · Minor 1 — `thermostat_screen_test.dart` new imports break the alphabetical order — noted, not fixed: cosmetic
- T7 code review 1 · Minor 2 — `schedule_screen.dart` range lines are plain `Text` without keys, so Patrol can find them only by text — noted, not fixed: read-only text; T8 finds them by text
- T8 code review 1 · Minor 1 — `CLAUDE.md` gives the heat/cool gap key as `config.heatCoolOffsetMin`; the adapter reads `config.temperatureConstraints.heatCoolOffsetMin` — added as T9
- T8 code review 1 · Minor 2 — the Patrol rename was not yet a departure — fixed in T8
- T8 code review 1 · Minor 3 — `patrol_test/app_test.dart` "switch a thermostat off from its card" matches `textContaining('off')`, which "offline" would also match — noted, not fixed: the chosen 420 is online
- T8 code review 1 · Minor 4 — the live thermostat test skips when the account has no thermostat — noted, not fixed: right for a live suite
- feature review 1 · Important 1 — `thermostat_screen.dart:16-18` class doc names a dial and no schedule button; a 422 has rows instead — added as T9
- feature review 1 · Minor 1 — `CLAUDE.md` thermostat line: offset key path, `HVAC_SET_TEMPERATURES` body keys, sanitiser schedule replacement — added as T9
- feature review 1 · Minor 2 — `thermostat_screen.dart` `_content` mixes the 420 and 422 paths and `_TargetRow` repeats the step-and-clamp logic — noted, not fixed: a refactor beyond the plan; behaviour is tested
- feature review 1 · Minor 3 — `channel_texts.dart` builds "heat X, cool Y" twice — noted, not fixed: small duplication, both formats tested
- feature review 1 · Minor 4 — Patrol "set both heat and cool targets" does not check that both targets reached the fake — noted, not fixed: widget and integration tests cover the body
- feature review 1 · Minor 5 — Patrol "switch a thermostat to schedule and back" finds "Schedule" by text, which the schedule button will also match once recorded 420s have a schedule — noted, not fixed: holds with today's fixtures
- feature review 1 · Minor 6 — `state.dart` `_setTemperatures` throws (500) when `roomMin`/`roomMax` are missing — noted, not fixed: only the hand-made 422 reaches it and it has both
- feature review 1 · Minor 7 — five departures in review.md had their `Files:` line at list level — fixed in the record commit that adds T9
- branch check 1 · Important 1 — sensors-meters-icons design §5.2 says a missing temperature shows "Current —" on the thermostat screen; a 422 screen has no dial and shows no measured temperature — added as T10
- branch check 1 · Minor 1 — ADR-0012 "Every control in the UI asks `Channel.offers`": the 422 Confirm (as the 420 dial before it) relies on the screen opening only from a card that offers the action — noted, not fixed: the ADR holds in practice; accepted ADRs are not annotated
- branch check 2 · Minor 1 — ADR-0012 "Every control in the UI asks `Channel.offers`": the 422 rows and Confirm, as the 420 dial, rely on the screen opening only from a card that offers the action (branch check 1 Minor 1, still open) — noted, not fixed: holds in practice; accepted ADRs are not annotated

## Summary

Built thermostat modes: on/off for the thermostat (420) and the heat/cool thermostat (422) from the card `Switch` and
the screen, a Schedule | Manual selector, a state line (Off, Schedule, Schedule with a temporary change, Manual, and
the 422 mode), the 422 with heat and cool rows and one Confirm under the heat/cool gap rule, and a read-only weekly
schedule screen. `ThermostatState` gained the mode, schedule-running, temporary-change and cool-target fields; the
schedule and gap come from the channel config. Target controls and the selector are disabled while a thermostat is off
or its state is unknown. The fake cloud models the thermostat actions, a hand-made 422 was added, and the sanitiser
replaces any recorded schedule with a made-up one. Patrol gained four thermostat tests (17/17); the live suite gained a
read-only thermostat check and still sends only STOP to the safe shutter. Fix rounds: T4 (a Patrol test that timed out
on the longer list), T5 (tapping the selected selector segment threw), T9 (stale doc and CLAUDE.md lines), T10 (a
missed annotation). A reviewer should look first at `thermostat/thermostat_screen.dart` (the 420 and 422 branches and
their disabled rules), the adapter's thermostat and schedule parsing in `supla_cloud_rest_client.dart`, and the fake's
thermostat rules in `state.dart`, which rest on research only (threat M5). Note: the 422 screen shows no measured
temperature (the card does).
