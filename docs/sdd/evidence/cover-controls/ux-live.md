# Evidence — cover-controls T8: `just ux` and `just live`

Date: 2026-11-30. Counts only; no ids, captions or hosts.

## `just ux` (Patrol, emulator-5554, fresh fake cloud)

- Total 11, successful 11, failed 0, skipped 0.
- Includes the new "set a cover's position": opens the hand-made facade blind, moves position and tilt, presses Set,
  `_control/actions` holds one `SHUT_PARTIALLY`, and "pending" clears.

## `just live` (real cloud)

- 7 tests: 6 passed, 1 skipped (no channel of the account has a user icon); all tests passed.
- New read-only test: the safe shutter's actions contain `reveal`, `shut`, `stop` and `shutPartially`. It sends no
  action.
- The STOP test is unchanged and was the only action sent (STOP, to the safe shutter).
