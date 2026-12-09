# Live evidence — cloud-schedules (T13)

- Command: `(source ~/.config/ostoja.env; just live)`, with the live token regenerated with the ten scopes (ADR-0018)
- Date: 2026-12-09
- Result: pass
- Tests: 14 run, 12 passed, 2 skipped (no user icons on the account; `OSTOJA_LIVE_EMAIL` / `OSTOJA_LIVE_PASSWORD`
  not set), 0 failed
- New and changed tests: "token-info grants the ten required scopes", "schedules parse, every target kind is known",
  "an unknown schedule id is a gone schedule, not a sign-out" (`GET schedules/0` answers 404, so it gives
  `ActionRejected('This schedule no longer exists.')`, not `Unauthorized`; threats S6 holds)
- Scope labels: the web UI names the two new scopes "Schedules: Read" and "Schedules: Modification", matching the
  sign-in hint (design §5.5); no change to the hint
- Timestamp format seen: `closestExecutions` `plannedTimestamp` is an ISO-8601 string with a UTC offset
  (`YYYY-MM-DDThh:mm:ss+hh:mm`) in both `future` and `past`; the account has enabled schedules with a future run, so
  the `nextRun` check ran and passed
- No schedule was turned on or off; the safe shutter got only `STOP`; nothing about the account is recorded here.

## T16 re-run

- Date: 2026-12-09
- Result: pass; 14 run, 12 passed, 2 skipped (same two as above), 0 failed
- "schedules parse, every target kind is known" now compares the parsed list with the raw list: every raw
  `subjectType` is `channel`, `channelGroup` or `scene`, and the raw and parsed ids match, so no real schedule is
  dropped by the adapter.
