# Evidence — open-close-controls T6: `just check`, `just ux`, `just live`

Date: 2026-12-03. Counts only; no ids, captions or hosts.

## `just check`

- App: 681 passed, 0 failed. Fake-cloud package: 92 passed, 0 failed.

## `just ux` (Patrol, emulator-5554, fresh fake cloud)

- Total 20, successful 20, failed 0, skipped 0.
- New: "open a gate after confirming" (Cancel sends nothing; confirm sends exactly one `OPEN`; the card reads
  "Open"), "close a valve" (one `CLOSE`, pending clears, `closed` is true) and "flooded valve cannot be opened"
  (Open disabled, "Open it at the valve" shows, no action sent).

## `just live` (real cloud)

- 9 tests: 8 passed, 1 skipped (no channel of the account has a user icon); all tests passed.
- New read-only test: the account's valve 500 parses to a `ValveState` with all four flags as bools and
  `possibleActions` `open`, `close`. It ran (not skipped) and sent nothing. The only action sent was STOP, to the
  safe shutter.

## `just goldens`

- New images: `open_close.png` (gate with and without sensor, lock, normal valve, flooded valve, 950; light and dark)
  and `confirm_dialog.png` (the dialog over the list, light and dark). No existing image changed.
