# UX evidence — scenes-groups-schedules (T14)

- Command: `just ux` (Patrol on the `ostoja_api34` emulator, fresh fake cloud)
- Date: 2026-12-06
- Result: pass
- Tests: 25 run, 25 passed, 0 failed
- New tests: "run a scene after confirming, then stop it" ("Hand-made idle scene": Run, confirm, Running, Stop, Run
  again) and "turn on a switch group" ("Hand-made switch group": Turn on, "3 of 3 on")
- The 23 earlier tests pass with the tab bar.
