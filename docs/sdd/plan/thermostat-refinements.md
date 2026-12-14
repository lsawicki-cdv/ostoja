# Plan — thermostat-refinements

Status: approved
Approved-by: Łukasz Sawicki · 2026-12-13
Reads: docs/sdd/design/thermostat-refinements.md, docs/sdd/threats/thermostat-refinements.md,
docs/sdd/research/2026-12-13-thermostat-refinements/research.md, docs/sdd/pipeline-review.md,
docs/adr/0010-ostoja-ui-kit-and-theme.md, docs/adr/0011-golden-tests-with-alchemist.md

## Summary

This plan builds GitHub issues #25 and #26 in nine tasks, each with its own failing test; the details follow.

- **#25:** a thermostat card shows a flame icon and a red border while the device is heating, or a snowflake and a
  blue border while cooling. The thermostat screen's state line says " · heating" or " · cooling".
  - The state comes from the cloud's `state.heating` and `state.cooling`.
  - It shows only while the thermostat is on and online, and heating wins when both are set.
- **#26:** the − and + buttons, the dial's screen-reader actions and the schedule program steppers step by 0.1 °C.
  Dragging the dial still snaps to 0.5 °C. Every step rounds to one decimal.

The design has no ADR. The threat model accepts R1 and R2, which a manual device check covers (T9).

**Local checks** (`docs/sdd/pipeline-review.md` §2):

- Every task runs `just check` before its commit: format, analyze, lint-ci, the unit, widget, golden and integration
  tests, and the fake-cloud tests.
- T7 runs `just goldens` and commits the images (ADR-0011).
- T8 runs `just ux` on the emulator, and `(source ~/.config/ostoja.env; just live)` read-only.
- gitleaks runs on every commit.

**Order:**

1. The domain, the adapter and the fake (T1–T3).
2. Step helpers with no behaviour change (T4), then the 0.1 °C switch (T5).
3. The state line (T6), then the card and goldens (T7).
4. Patrol and the live check (T8).
5. Docs and the device check (T9).

**Conventions:**

- Widget tests and goldens use in-memory fakes with made-up data. Tests that open sockets use `test()`.
- No test sends anything to a real thermostat.
- Commits follow CLAUDE.md: the subject starts with `NO_TICKET`, at most 72 characters, and `git commit` runs in its
  own shell call.

## Tasks

- [x] **T1: Domain: `heating`, `cooling` and `activity`**
  - Traces: design §5.1 Domain; G3; §10 (`ThermostatState` equality)
  - Files: `apps/mobile/lib/domain/entities/channel_state.dart`;
    `apps/mobile/test/unit/domain/channel_state_test.dart`.
  - Test first:
    - **`activity` rule.**
      - It is `heating` for `heating: true` with mode HEAT, with `scheduleRunning` true and false.
      - It is `cooling` for `cooling: true` with mode COOL.
      - It is `heating` when both are true (heating wins).
      - It is null when a flag is true but the mode is OFF, NOT_SET or null.
      - It is null when both flags are null or false.
    - **Equality.** Two states that differ only in `heating`, or only in `cooling`, are not equal.
  - Steps:
    1. Add `enum ThermostatActivity { heating, cooling }`.
    2. Add `final bool? heating` and `final bool? cooling` to `ThermostatState` (defaults null) and to `_fields`.
    3. Add the getter `activity`, built on `isOn == true`.
  - Done when: the tests pass, and `just check` is green with every existing test unchanged.

- [x] **T2: Adapter: parse `heating` and `cooling` strictly**
  - Traces: design §5.2 Adapter; §7; threats R5
  - Files: `apps/mobile/lib/entry/adapters/supla_cloud_rest_client.dart` (`_thermostat`);
    `apps/mobile/test/integration/supla_cloud_rest_client_test.dart` (the MockClient cases next to the existing
    `weeklyScheduleTemporalOverride` ones). Design §8 names `test/unit/adapters/`, but the thermostat adapter cases
    already live in this file, so the new ones go next to them.
  - Test first:
    - `true` and `false` are kept for both 420 and 422.
    - A missing key and JSON `null` give null.
    - A string (`"true"`) or a number (`1`) for either key gives `ServerError`.
    - An offline state `{connected: false}` gives nulls.
  - Steps: read both keys with `as bool?` in `_thermostat`, like `manual`.
  - Done when: the tests pass.

- [x] **T3: Fake cloud: flags on the hand-made 422**
  - Traces: design §5.6 Fake cloud and fixtures; §10 (hand-made 422 fixture)
  - Files:
    - `packages/supla_fake_cloud/lib/src/sanitiser.dart` (`_thermostats()` state);
    - `packages/supla_fake_cloud/fixtures/channels.json` and `packages/supla_fake_cloud/fixtures/states.json`: the
      hand-made 422's state is edited by hand in both, since `addHandmade` writes it into both;
    - `packages/supla_fake_cloud/test/server_test.dart`, `test/sanitiser_test.dart`.
  - Test first:
    - **Server.** `GET /channels/states` gives the 422 `heating: false, cooling: true`. After `PATCH` `TURN_OFF` on
      it, `mode` is `OFF` and `cooling` is still `true`.
    - **Sanitiser.** `addHandmade` emits the same keys.
  - Steps:
    1. Add both keys to the 422's state function.
    2. Edit the fixture files to match.
    3. Leave `CloudState.apply` unchanged.
  - Done when: the tests pass, and `just check` is green (the app's integration tests use these fixtures).

- [x] **T4: Step helpers, no behaviour change**
  - Traces: design §5.5 Step (Constants, Snapping, Buttons: `stepTemperature`)
  - Files: `apps/mobile/lib/entry/flutter/ui/temperature_dial.dart`;
    `apps/mobile/test/unit/entry/temperature_dial_test.dart`.
  - Test first:
    - **`snapTemperature(x, range, step: 0.1)`.** It rounds to tenths and clamps. A sweep from `range.min` to
      `range.max` in 0.01 steps gives values whose `toString()` has at most one decimal, so there is no binary noise.
    - **`snapTemperature` with 0.5** works as today.
    - **`stepTemperature(value, delta, lo, hi)`.**
      - 21.0 + 0.1 gives 21.1.
      - 21.37 + 0.1 gives 21.5 (from off the grid onto it).
      - 35.0 − 0.1 with hi 30 gives 30 (out of bound to the bound).
      - Results are clamped to `lo`–`hi`.
    - **`dialTemperature`** still snaps to 0.5 (a regression guard; it passes today).
  - Steps:
    1. Add `const dialSnapStep = 0.5`, a `step` parameter on `snapTemperature` (default `temperatureStep`) with the
       one-decimal rounding, and `stepTemperature`.
    2. Make `dialTemperature` use `dialSnapStep`.
    3. Keep `temperatureStep` at 0.5 in this task.
  - Done when: the tests pass, and every widget test is unchanged and green.

- [x] **T5: 0.1 °C steps for buttons, dial semantics and schedule steppers**
  - Traces: design §5.5 Step; G4, G5; §10 (target buttons, reported target, dial screen-reader actions, dial drag);
    threats R3, R4
  - Files:
    - `apps/mobile/lib/entry/flutter/ui/temperature_dial.dart` (`temperatureStep = 0.1`);
    - `apps/mobile/lib/entry/flutter/thermostat/thermostat_screen.dart` (`stepBy`, `_TargetRow`);
    - `apps/mobile/lib/entry/flutter/thermostat/schedule_screen.dart` (`_Stepper._step`);
    - tests: `apps/mobile/test/widget/thermostat_screen_test.dart`,
      `apps/mobile/test/widget/schedule_screen_test.dart`, `apps/mobile/test/widget/temperature_dial_test.dart`, `apps/mobile/test/unit/entry/temperature_dial_test.dart`;
    - `apps/mobile/patrol_test/app_test.dart` (the test "change a thermostat target").
  - Test first (change the expected 0.5 steps to 0.1, and add):
    - **420.** `target-up` from 21.0 shows 21.1, and Confirm sends 21.1.
    - **422.** `heat-up` and `cool-down` move by 0.1.
    - **Dial semantics.** The increased value is 0.1 above, and `onIncrease` moves by 0.1.
    - **Dial drag** still lands on a 0.5 multiple (a regression guard).
    - **Patrol.** "change a thermostat target" expects the difference `closeTo(0.1, 1e-9)`: the fake's targets are
      doubles, and 21.1 − 21.0 is not exactly 0.1.
    - **Reported targets.** A reported 21.3 shows "21.3 °C" with `target-confirm` disabled. A reported 21.37 shows
      21.4 with Confirm enabled.
    - **Schedule steppers.** A program setpoint stepper moves by 0.1. A setpoint loaded outside the range moves to
      the bound on its first press. The heat bound stays cool minus the offset.
  - Steps:
    1. Set `temperatureStep = 0.1`.
    2. Route `stepBy`, `_TargetRow`'s − and + and `_Stepper._step` through `stepTemperature`, with the bounds they use
       today.
    3. Keep the dial's `_nudge` on `snapTemperature` with the default step.
    4. Run `just ux` on the emulator.
  - Done when: the tests pass, `just check` is green and `just ux` passes. The goldens are unchanged, since no golden
    shows a stepped value; if one changes, regenerate it in this task.

- [x] **T6: State line: " · heating" / " · cooling"**
  - Traces: design §5.4 Thermostat screen; G2
  - Files:
    - `apps/mobile/lib/entry/flutter/channel_texts.dart` (`thermostatStateLine`);
    - `apps/mobile/lib/entry/flutter/thermostat/thermostat_screen.dart` (online only);
    - `apps/mobile/test/unit/entry/channel_texts_test.dart`, `apps/mobile/test/widget/thermostat_screen_test.dart`.
  - Test first:
    - **Unit.** "Manual · heating", "Schedule · cooling", 422 "Manual, heat and cool · heating", and "unknown ·
      heating" (mode on, `scheduleRunning` null). It stays "Off" with a flag set and the mode OFF. With
      `online: false` no word is appended.
    - **Widget.** An online heating thermostat shows "Manual · heating". The same thermostat offline shows "Manual"
      only.
  - Steps:
    1. Append the word in `thermostatStateLine` from `s.activity`, with an `online` parameter.
    2. The screen passes `channel.online`.
  - Done when: the tests pass.

- [x] **T7: Card: icon, border, label; goldens**
  - Traces: design §5.3 Card; G1; §10 (card colour, card semantics label); threats R6, R7
  - Files:
    - `apps/mobile/lib/entry/flutter/ui/temperature_tint.dart` (`heatingAccent`, `coolingAccent`);
    - `apps/mobile/lib/entry/flutter/ui/channel_card.dart`;
    - `apps/mobile/test/widget/channel_card_test.dart`, `apps/mobile/test/unit/entry/temperature_tint_test.dart`;
    - `apps/mobile/test/goldens/screens_golden_test.dart` and its images.
  - Test first:
    - **Heating card.** An online thermostat card with activity heating has `Icons.local_fire_department` after the
      primary value, a 2 dp border in `heatingAccent`, and the label "<caption>, <value line>, heating".
    - **Cooling card.** The same with `Icons.ac_unit`, `coolingAccent` and ", cooling".
    - **No icon or border:** when offline, when off with `heating: true`, and with the mode unknown.
    - **Tint.** The surface colour equals today's `tintedSurface` for the same temperature.
    - **Goldens.** New variants: a heating and a cooling thermostat card, in light and dark, and the thermostat screen
      with "Manual · heating".
  - Steps:
    1. Add the two colour constants.
    2. Turn the primary `Text` into a `Row` with the icon in `valueColor`.
    3. Add the border to the card shape.
    4. Append the word to the `Semantics` label in the card; `tileValueText` is unchanged.
    5. Run `just goldens`, inspect the new images, and commit them.
  - Done when: the tests pass, the goldens show the icon and the border in both themes, and `just check` is green.

- [x] **T8: Patrol and live checks**
  - Traces: design §8 (Patrol, Live rows); §5.7 Live check; G6; threats R8
  - Files: `apps/mobile/patrol_test/app_test.dart`; `apps/mobile/test/live/supla_cloud_live_test.dart`.
  - Test first:
    - **Patrol, new test.** Right after sign-in, before any 422 action, the hand-made 422 card (found by its
      semantics label ending ", cooling") contains an `Icons.ac_unit` icon.
    - **Live.** The existing read-only thermostat test, which reads `channelStates` for every thermostat, now runs
      with the strict `heating` and `cooling` parse of T2. So the check is that the account's real values parse with
      no `ServerError`. It also counts how many thermostats report `heating` as a bool, and fails if none of the
      account's thermostats carries the key, which would mean the cloud does not send it. It prints only that count,
      no value, caption or id, and it sends nothing.
      This presence check goes beyond design §5.7 and the §8 Live row, which accept null on every thermostat. It
      checks research K1 on the real account, it never fails on whether the house is heating, and it overlaps the
      §12 device check. Like the existing mode check, it needs an online thermostat.
  - Steps:
    1. Write both changes.
    2. Run `just ux` on the emulator.
    3. Run `(source ~/.config/ostoja.env; just live)`.
  - Done when: `just ux` passes and `just live` passes (the thermostat test is not skipped on the account). The
    results go in the task's review.md entry.

- [x] **T9: Docs and the device check**
  - Traces: design §8 Device row, §12 Assumptions; threats R1, R2
  - Files: `CLAUDE.md`, `docs/roadmap.md`.
  - Test first: none, because these are docs.
  - Steps:
    1. **CLAUDE.md, Supla Cloud facts:** thermostat state keys `heating` and `cooling` (HVAC flags, raw, absent
       offline); the cloud rounds setpoints to 0.01 °C with no step check; the app steps 0.1 °C and drags 0.5 °C.
    2. **CLAUDE.md, Architecture:** `ThermostatState.activity`.
    3. **Roadmap:** in the Backlog, mark #25 and #26 done on branch `thermostat-refinements`.
    4. **Device check, by the engineer:**
       - The app runs on the emulator against the real cloud.
       - Step the real thermostat's target by +0.1 °C, and confirm it reports back with pending cleared within 30 s.
       - With the boiler heating, confirm the flame shows on the tile and " · heating" on the screen.
       - Then set the target back.
    5. Write the result into review.md and the PR description.
  - Done when: `just check` is green; the docs name no host, caption or id; and the engineer reports the device check.
    If it fails, stop: R1 or R2 has happened, and it goes back to the design.

- [x] **T10: Feature review fixes: Patrol comment, card label word, small test gaps**
  - Traces: feature review
  - Files: `apps/mobile/patrol_test/app_test.dart`; `apps/mobile/lib/entry/flutter/ui/channel_card.dart`;
    `apps/mobile/lib/entry/flutter/channel_texts.dart`; `apps/mobile/lib/entry/flutter/ui/temperature_dial.dart`;
    `apps/mobile/test/widget/channel_card_test.dart`.
  - Test first: the "thermostat without activity" card cases (offline, off with `heating: true`, unknown mode) also
    assert the semantics label has no ", heating" or ", cooling".
  - Steps:
    1. `patrol_test/app_test.dart:526`: replace the false comment with the real reason in one line (`patrolSetUp`
       resets the fake before every test, so the 422 is unchanged here). Drop the `cooling` finder and its final
       `findsWidgets` expect.
    2. The card label's word comes from one shared helper in `channel_texts.dart` with explicit strings, used by both
       the card and `thermostatStateLine`, instead of `activity.name`.
    3. `temperature_dial.dart`: the `temperatureStep` comment says it is the step of the − and + buttons and the
       screen-reader actions; dragging uses `dialSnapStep`.
  - Done when: the tests pass, `just check` is green and `just ux` passes.

Feature review: PASS — eda30e0
Consistency review: PASS — b14ecff
