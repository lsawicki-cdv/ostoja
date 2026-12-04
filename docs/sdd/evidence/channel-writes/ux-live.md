# Evidence — channel-writes T9: `just check`, `just ux`, `just live`

Date: 2026-12-04. Counts only; no ids, captions or hosts.

## `just check`

- App: 822 passed, 0 failed. Fake-cloud package: 104 passed, 0 failed.

## `just ux` (Patrol, emulator-5554, fresh fake cloud)

- Total 22, successful 22, failed 0, skipped 0.
- New: "rename a channel" (long press, Rename, type, Save; the card and the cloud show the new caption) and "edit a
  thermostat's schedule" (drag over a Tuesday range and "Set hours…" on Thursday, Save, reopen; the day columns'
  semantics values show both changes). "open a thermostat's schedule" now opens the editor and reads Monday's
  semantics value.

## `just goldens`

- New images: `rename_dialog.png`, `set_hours_dialog.png` and `setpoint_dialog.png` (light and dark). No existing
  image changed; `schedule.png` is not touched.

## `just live`

- Run with the regenerated live token (Channels: Read, Modification, Action execution; Locations: Read).
- 8 passed, 1 skipped, 0 failed. "token-info grants the four required scopes" passed. Skipped: "user icons of the
  account pass validation" (no channel of the account has a user icon). Only `STOP` was sent to the safe shutter; no
  `PUT` was sent.
