# Research — thermostat-refinements

Date: 2026-12-13 · Tier: L1 · Type: mixed · Issues: #25, #26

## Question

What does Supla expose, for HVAC thermostats (functions 420 and 422), to show that the device is heating or cooling now
(#25: tint the tile while heating)? What target temperature step and resolution do the cloud and devices accept (#26:
0.1 °C steps instead of 0.5 °C)?

## Scope

Included:

- the REST API v3 behaviour for 420 and 422;
- the local read-only checkouts of supla-cloud (099f50f7), supla-core, supla-android and supla-ios;
- Ostoja's code, fixtures, designs and ADRs;
- public Supla docs and issues.

Excluded: design decisions, SRPC thermostat coverage, other HVAC functions and schedules. No live request was made.

## Sources consulted

There are five categories, one findings file each, in `analysis/findings/`:

- `cloud-rest-hvac.md`
- `core-proto-hvac.md`
- `official-apps-thermostat.md`
- `ostoja-today-thermostat.md`
- `public-docs-web.md`

The merged view is in `00-summary.md`, cross-checks in `99-verification.md`, and excluded material in `98-rejected.md`.
The plan and sources are in `planning/`.

## Key findings

- **K1 — "Heating now" is in the REST state (High).**
  - The cloud's state for 420 and 422 has the booleans `state.heating` and `state.cooling`.
  - They are the HVAC value flags HEATING (bit 2) and COOLING (bit 3), which mean the output is on now. They are not
    the mode, and they are not the COOL mode bit (bit 10).
  - Sources: `HvacChannelStateGetter.php:17-18, 47-48, 76-77`; `proto.h:869, 871`.
- **K2 — Offline gives no flag (High).** An offline or unreadable channel's state is `{connected: false}`, with
  neither key (`ChannelStateGetter.php:70-78`). The state is read live from the Supla server on every request, with
  no cache.
- **K3 — The flag is not tied to the mode (Medium).**
  - The cloud passes the flag through unchanged. Its own test data has `heating: true` with mode OFF.
  - supla-server's `is_heating()` also requires `IsOn`. Android's detail screen also checks `isOn`. The list icons of
    both apps do not.
  - Whether a real device ever reports heating while off is unknown (`99-verification.md` C1).
- **K4 — Supla's own apps show the flag (High).**
  - Android and iOS take "heating now" and "cooling now" from the same two flags.
  - When both are set, iOS detail prefers heating and Android's list prefers cooling.
  - Sources: Android `ThermostatGeneralViewModel.kt:376-377`, iOS `ThermostatGeneralVM.swift:426-433`.
- **K5 — Ostoja ignores the flags today (High).**
  - The adapter's `_thermostat` (`supla_cloud_rest_client.dart:775-792`) does not read `heating` or `cooling`, and
    `ThermostatState` has no field for them.
  - The tint uses only the measured temperature (`channel_card.dart:124-128`).
  - The 420 fixtures carry both keys, always `false`. The hand-made 422 fixture has neither key.
- **K6 — No step is advertised or enforced (High).**
  - No thermostat config or value field gives a step, precision or resolution. `temperatureConstraints` gives only
    limits.
  - `HVAC_SET_TEMPERATURE` and `HVAC_SET_TEMPERATURES` check the range (for 422, also heat ≤ cool − `autoOffsetMin`),
    then round to 0.01 °C.
  - The value goes to the device as integer hundredths. supla-core passes it on unchanged.
  - Sources: `HvacSetTemperatureActionExecutor.php:43-50`, `HvacSetTemperaturesActionExecutor.php:51-71`,
    `devicechannels.cpp:1415-1440`.
- **K7 — Supla's clients use 0.1 °C (High).**
  - The cloud web UI, Android and iOS all step by 0.1 °C and round to tenths before sending. Each uses a fixed
    constant, not the config.
  - Sources: `hvac-setpoints-setter.vue:11-13`, `TemperatureCorrection.kt:20-33`, `TemperatureChangeStep.swift:19-22`.
- **K8 — Ostoja has one 0.5 °C constant (High).**
  - `temperatureStep = 0.5` (`temperature_dial.dart:8`) drives `snapTemperature`, the dial, the 420 stepper, the 422
    rows and the schedule steppers (`schedule_screen.dart:317, 430, 445`).
  - The fake cloud has no step check. The pending tolerance is 0.05 °C (`pending_tracker.dart:17`).
- **K9 — Approved statements this feature would change (High):**
  - mobile-app-foundation design lines 238-239 (0.5 °C steps);
  - ux-refresh design line 26 (G3), line 39 (heating state left out), line 91 and lines 139-140 (tint by measured
    temperature only), lines 222-227 (dial in 0.5 steps);
  - thermostat-modes design lines 189-190 (422 rows in 0.5 steps).

  No ADR fixes the step or rules out a heating field. Tests pin both behaviours:
  - `temperature_dial_test.dart` (unit and widget);
  - `thermostat_screen_test.dart`;
  - `schedule_screen_test.dart:421`;
  - `temperature_tint_test.dart`;
  - the thermostat goldens.

## Contradictions

- **C1 — "Heating while off".** The sources disagree on whether "heating" depends on `isOn`. The design has to decide
  whether to trust the flag alone or also need the mode to be on.
- **C2 — Both flags set.** The apps order the two flags differently, so this is a design choice too.
- **C3 — Units in issue #739.** The issue's units are inconsistent. The code is authoritative.
- **C4 — `HVAC_SET_TEMPERATURE` on 422.** The cloud accepts it on 422 without listing it there. Ostoja already uses
  `HVAC_SET_TEMPERATURES` for 422.

## Open questions for the design

1. Does the tint show heating only, or heating and cooling? Does it replace the temperature tint while active, or
   come on top of it? What shows when both flags are set (C2)?
2. Should "heating" need the mode not to be OFF (C1)? How should an online thermostat with no flag key behave, for
   example a device that never sets it?
3. Is heating also shown on the thermostat screen, or only on the tile?
4. Does the 0.1 °C step apply to the 420 stepper, the 422 rows, the dial drag and the schedule program steppers? Do
   the dial's snapping and accessibility labels change?
5. How is a stepped value kept to one decimal, given the possible floating-point noise (`99-verification.md`)?
6. Fixtures: the fake cloud has no `heating: true` and no flags on the 422. They would need a hand-made heating
   state and a control to set it.
7. Would a read-only live check confirm `heating: true` on the real account's thermostat while it heats? That would
   be the live suite's first non-false reading.
8. Should thermostats join live updates later? The SRPC HVAC value carries the same flags, but coverage is out of
   scope here.

## Confidence

The REST keys, flag bits, wire units and the absence of a step check are High: code and headers agree across three
repositories. Device behaviour, meaning whether each device sets the flags and rounds setpoints, is unknown. Mode
independence is Medium.
