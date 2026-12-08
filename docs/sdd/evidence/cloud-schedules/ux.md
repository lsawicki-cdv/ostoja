# UX evidence — cloud-schedules (T12)

- Command: `just ux` (Patrol on the `ostoja_api34` emulator, API 34, fresh fake cloud)
- Date: 2026-12-08
- Result: pass
- Tests: 26 run, 26 passed, 0 failed
- New test: "turn a schedule on after confirming, then off" ("Hand-made off schedule": switch on, confirm "Turn on",
  the card leaves "Off" and the switch is on, switch off without a dialog, "Off" again)
- The 25 earlier tests pass with four tabs.
