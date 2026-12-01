# Evidence — lighting-controls T6: `just ux` and `just live`

Date: 2026-11-30. Counts only; no ids, captions or hosts.

## `just ux` (Patrol, emulator-5554, fresh fake cloud)

- Total 13, successful 13, failed 0, skipped 0.
- Includes the new "set a light's brightness": opens the hand-made CCT and RGB light, drags the brightness slider,
  `_control/actions` holds one `SET_RGBW_PARAMETERS` for that channel, and "pending" clears.
- Includes the new "switch a light off from its card": taps the hand-made dimmer's card `Switch`, `_control/actions`
  holds one `TURN_OFF` for it, and the light reports off.

## `just live` (real cloud)

- 7 tests: 6 passed, 1 skipped (no channel of the account has a user icon); all tests passed.
- The suite is unchanged (the account has no light). The only action sent was STOP, to the safe shutter.
