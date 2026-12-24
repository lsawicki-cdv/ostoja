# Review — own-server-aws

Status: open
Reads: docs/sdd/plan/own-server-aws.md

## Departures

- T1
  - Planned: "Files: `.github/workflows/server.yml`" and "If an image does not run on arm64, stop and report".
  - Done: the arm64 job failed in `just server-check`, not on an image: Compose 2.40.3 applies the mail sender check
          without `MAILER_DSN`. The check is dropped (design revision 3), and `server/stack/test/config.sh`, written
          first, now expects a mail service without a sender to resolve to `supla@<domain>`. `just server-check` and
          `just server-test` were also run once with Compose 2.40.3 on the development computer.
  - Why: Ubuntu 24.04, which the server gets, has Compose 2.40.3, so the stack would not start without a sender.
  - Files: `server/stack/compose.yml`, `server/stack/test/config.sh`, `server/stack/.env.example`, `server/stack/README.md`

## Findings

none

## Summary

—
