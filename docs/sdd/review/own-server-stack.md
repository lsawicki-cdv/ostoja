# Review — own-server-stack

Status: open
Reads: docs/sdd/plan/own-server-stack.md

## Departures

- T1
  - Planned: "Files: `server/stack/compose.yml`, `server/stack/Caddyfile`, `server/stack/.env.example`,
             `server/stack/test/config.sh`, `.gitignore`, `justfile`"
  - Done: the task touched exactly these files; the three on the second line are listed here as well.
  - Why: plan-sync reads only the first line of a `Files:` entry and denied the commit for the other three.
  - Files: `server/stack/test/config.sh`, `.gitignore`, `justfile`

## Findings

- T1 code review 1 · Minor 1 — `config.sh` accepts a health check of `["NONE"]` (server/stack/test/config.sh:73) — noted, not fixed: a removed or disabled check does fail, and the cold start in T3 needs the real ones
- T1 code review 1 · Minor 2 — `just server-check` does not unset the settings' names, so the caller's shell can override `.env.example` (justfile:26) — noted, not fixed: carried to T3, which changes the justfile
- T1 code review 1 · Minor 3 — without `MAILER_DSN` the sender is empty, so a request that sends mail may fail instead of sending nothing (server/stack/compose.yml:44) — noted, not fixed: carried to T5, which runs without the mail settings once
- T2 code review 1 · Minor 1 — a kill at the wrong moment leaves a temporary file with secrets that git does not ignore (server/stack/new-env.sh:21) — fixed in T2
- T2 code review 1 · Minor 2 — the domain check accepts `--help`, `-`, `.` and `a..b` (server/stack/new-env.sh:9) — fixed in T2
- T2 code review 2 · Minor 1 — a target that is a symlink to a device is followed instead of refused (server/stack/new-env.sh:19) — noted, not fixed: needs a deliberately odd target and loses no data

## Summary

—
