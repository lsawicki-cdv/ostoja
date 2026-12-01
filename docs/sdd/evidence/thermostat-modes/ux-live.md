# Evidence — thermostat-modes T8: `just ux` and `just live`

Date: 2026-12-01. Counts only; no ids, captions, hosts or schedule content.

## `just ux` (Patrol, emulator-5554, fresh fake cloud)

- Total 17, successful 17, failed 0, skipped 0.
- New: "switch a thermostat to schedule and back" (one `SWITCH_TO_PROGRAM_MODE`, then one `SWITCH_TO_MANUAL_MODE`,
  pending clears), "set both heat and cool targets" (one `HVAC_SET_TEMPERATURES`, pending clears), "open a
  thermostat's schedule" (Monday's first range shows) and "switch a thermostat off from its card" (one `TURN_OFF`,
  the card reads "off").

## `just live` (real cloud)

- 8 tests: 7 passed, 1 skipped (no channel of the account has a user icon); all tests passed.
- New read-only test: a thermostat's state parses with a mode and `scheduleRunning`, and at least one thermostat has a
  parsed schedule. It sends no request other than reads. The only action sent was STOP, to the safe shutter.

## `just goldens`

- New and changed images: `thermostat.png` (schedule mode and heat-and-cool, light and dark; canvas 900 high) and
  `schedule.png`. Nothing is clipped.
