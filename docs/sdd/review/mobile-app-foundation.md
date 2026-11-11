# Review — mobile-app-foundation

Status: open
Reads: docs/sdd/plan/mobile-app-foundation.md

## Departures

- Prerequisites
  - Planned: "Tokens never go into files or commits."
  - Done: the token and the safe-channel ID are kept in `~/.config/ostoja.env`, mode 600, outside the repository,
    and sourced into the shell; they never go into the repository, commits, chats or shared dotfiles. Documented in
    `docs/development-setup.md` §8 (small change document-development-setup).
  - Why: engineer's decision on 2026-11-11, so the token survives new shells without retyping.
  - Commit: c8b0e9c

## Findings

- T1 code review 1 · Important 1 — design change: thermostat target is `state.temperatureHeat` (measured `state.temperatureMain`), design §5.2/§5.3 say `targetTemperature`; null on 2 of 20 thermostats (live-api-check.md:54-58) — accepted, design revision 2
- T1 code review 1 · Important 2 — design change: cloud reports `X-RateLimit-Limit: 2000`, design §3/§5.3 say 1000/h (live-api-check.md:71-77) — accepted, design revision 2
- T1 code review 1 · Minor 1 — all 20 thermostats report heating and cooling modes available, A2 assumes heating only (live-api-check.md:68-69) — accepted, design revision 2
- T1 code review 1 · Minor 2 — `temperatureHeat` null case not stated as a mapping rule (live-api-check.md:54-55) — accepted, design revision 2

## Summary

—
