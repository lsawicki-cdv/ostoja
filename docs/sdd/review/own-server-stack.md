# Review — own-server-stack

Status: done
Reads: docs/sdd/plan/own-server-stack.md

## Departures

- T1
  - Planned: "Files: `server/stack/compose.yml`, `server/stack/Caddyfile`, `server/stack/.env.example`,
             `server/stack/test/config.sh`, `.gitignore`, `justfile`"
  - Done: the task touched exactly these files; the three on the second line are listed here as well.
  - Why: plan-sync reads only the first line of a `Files:` entry and denied the commit for the other three.
  - Files: `server/stack/test/config.sh`, `.gitignore`, `justfile`
- T3
  - Planned: "Test first: `run.sh` fails because the cloud never turns healthy: Supla redirects every plain request to
             https."
  - Done: this holds because the cloud's health check now asks `/api/server-info`, not `/`. Only `/api/` paths redirect
          to https; `/` answers 200 without `apache-proxy.conf`. `10-website.sh` also asks
          `https://supla.localhost/api/server-info` through Caddy for 200.
  - Why: with a check of `/` the cloud turned healthy while its whole API redirected to itself behind Caddy.
- T3
  - Planned: "Files: `server/stack/test/run.sh`, `server/stack/test/compose.test.yml`,
             `server/stack/test/checks/10-website.sh`, `server/stack/apache-proxy.conf`, `server/stack/compose.yml`,
             `justfile`"
  - Done: the task also adds `server/stack/test/unset-settings.sh`, which holds the setting names to unset, and sources
          it in `run.sh`, `justfile`, `config.sh` and `test/new-env.sh`.
  - Why: a review found the same list in four places.
  - Files: `server/stack/test/unset-settings.sh`, `server/stack/test/config.sh`, `server/stack/test/new-env.sh`
- T5
  - Planned: "Files: `server/stack/test/checks/30-mail.sh`"
  - Done: the task also changes `compose.yml`, where the sender defaults to `supla@<SUPLA_HOST_ADDRESS>` and an `x-`
          field keeps `SUPLA_MAILER_FROM` required with `MAILER_DSN`, and `config.sh`, which checks the default.
  - Why: with an empty sender a password reset without the mail settings answered 500, against design §5.5.
  - Files: `server/stack/compose.yml`, `server/stack/test/config.sh`
- T6
  - Planned: "With the image's own file the server gives up after a few seconds and this fails."
  - Done: with a database that is only late, the image's file recovers too: each try waits 60 s before it exits, so
          supervisord restarts it without limit. `40-start-order.sh` therefore also starts the server against a database
          without its `migration_versions` table (renamed until `supla-server` has exited four times), which fails with the
          image's file in most runs only (5 of 8): supervisord sometimes notices an exit after more than a second,
          counts the try as started and begins its retries again. `50-dead-program.sh` does not depend on this timing: a
          program that cannot be spawned is never counted as started. It waits 10 s more before it gives the permission
          back, else it passes with that file too.
  - Why: supervisord gives up only when a program exits within a second, so the planned steps did not fail first.
- T6
  - Planned: "Files: `server/stack/supervisord-server.conf`, `server/stack/compose.yml`,
             `server/stack/test/checks/40-start-order.sh`, `server/stack/test/checks/50-dead-program.sh`"
  - Done: the task touched exactly these files; the two on the second line are listed here as well.
  - Why: plan-sync reads only the first line of a `Files:` entry.
  - Files: `server/stack/test/checks/40-start-order.sh`, `server/stack/test/checks/50-dead-program.sh`
- T6
  - Planned: "Files: `server/stack/supervisord-server.conf`, `server/stack/compose.yml`,
             `server/stack/test/checks/40-start-order.sh`, `server/stack/test/checks/50-dead-program.sh`"
  - Done: a review fix also changes the run time in the comment of the `server-test` recipe.
  - Why: a run takes about three minutes, not two.
  - Files: `justfile`

- T8
  - Planned: "Files: `server/stack/README.md`, `README.md`, `docs/development-setup.md`, `docs/roadmap.md`, `CLAUDE.md`,
             `docs/sdd/pipeline-review.md`"
  - Done: the task touched exactly these files; the one on the second line is listed here as well.
  - Why: plan-sync reads only the first line of a `Files:` entry.
  - Files: `docs/sdd/pipeline-review.md`

## Findings

- T1 code review 1 · Minor 1 — `config.sh` accepts a health check of `["NONE"]` (server/stack/test/config.sh:73) — noted, not fixed: a removed or disabled check does fail, and the cold start in T3 needs the real ones
- T1 code review 1 · Minor 2 — `just server-check` does not unset the settings' names, so the caller's shell can override `.env.example` (justfile:26) — fixed in T3
- T1 code review 1 · Minor 3 — without `MAILER_DSN` the sender is empty, so a request that sends mail may fail instead of sending nothing (server/stack/compose.yml:44) — fixed in T5
- T2 code review 1 · Minor 1 — a kill at the wrong moment leaves a temporary file with secrets that git does not ignore (server/stack/new-env.sh:21) — fixed in T2
- T2 code review 1 · Minor 2 — the domain check accepts `--help`, `-`, `.` and `a..b` (server/stack/new-env.sh:9) — fixed in T2
- T2 code review 2 · Minor 1 — a target that is a symlink to a device is followed instead of refused (server/stack/new-env.sh:19) — noted, not fixed: needs a deliberately odd target and loses no data
- T3 code review 1 · Important 1 — a Ctrl-C while the cleanup runs cancels it and leaves the test stack up (server/stack/test/run.sh:44) — fixed in T3
- T3 code review 1 · Minor 1 — the list of setting names to unset exists in four places (justfile:30) — fixed in T3
- T3 code review 2 · Minor 1 — the fix commit also moves the unset list, which its subject does not say — noted, not fixed: both are review fixes
- T4 code review 1 · Minor 1 — Caddy passes a visitor's `X-Real-IP` on, and Supla trusts it from the broker addresses that Autodiscover lists (server/stack/Caddyfile:9) — noted, not fixed: an ordinary visitor cannot use it, and Supla's broker is trusted by the software itself
- T4 code review 1 · Minor 2 — no check fails when only one of the two layers against a made-up address is lost (server/stack/test/checks/20-sign-in.sh:82) — noted, not fixed: the check covers the outcome, which needs both layers to fail
- T4 code review 1 · Minor 3 — the commit subject describes a state instead of using the imperative — noted, not fixed: wording only
- T5 code review 1 · Minor 1 — `config.sh` tests `MAILER_DSN` with an unset sender, not with an empty one (server/stack/test/config.sh:82) — noted, not fixed: the reviewer ran all nine combinations, and an empty sender stops compose
- T5 code review 1 · Minor 2 — no lasting check asks for a password reset without the mail settings (server/stack/test/run.sh:53) — noted, not fixed: tried by hand, and `config.sh` guards the sender that caused the error
- T6 code review 1 · Important 1 — the comment names the wrong case for the image's three retries (server/stack/supervisord-server.conf:1) — fixed in T6
- T6 code review 1 · Important 2 — the recipe comment gives an outdated run time (justfile:36) — fixed in T6
- T6 code review 1 · Minor 1 — nothing asserts that the server failed while the table was renamed (server/stack/test/checks/40-start-order.sh:31) — fixed in T6
- T7 code review 1 · Minor 1 — a tag push also starts the workflow, because GitHub does not apply path filters to tags (.github/workflows/server.yml:3) — noted, not fixed: the repository has no tags, and an extra test run does no harm
- T8 code review 1 · Important 1 — the upgrade check's `grep -r` skips the symlinks of Apache's enabled files (server/stack/README.md:108) — fixed in T8
- T8 code review 1 · Important 2 — the upgrade steps do not say that a migration cannot be undone and needs a backup first (server/stack/README.md:83) — fixed in T8
- T8 code review 1 · Minor 1 — nothing says to stay on the MariaDB 11.8 series (server/stack/README.md:86) — fixed in T8
- T8 code review 1 · Minor 2 — the update step does not reload a changed mounted file (server/stack/README.md:113) — fixed in T8
- T8 code review 1 · Minor 3 — the prerequisites miss the buildx plugin (server/stack/README.md:8) — fixed in T8
- feature review 1 · Minor 1 — the README does not say that the certificate on port 2016 is self-made, lasts one year and is never renewed (server/stack/README.md:18) — noted, not fixed: accepted as S12, and `own-server-live-updates` decides on that certificate
- feature review 1 · Minor 2 — the checks repeat the JSON request, the credentials and `fail` (server/stack/test/checks/20-sign-in.sh:11) — noted, not fixed: a few lines each, and every check reads on its own
- feature review 1 · Minor 3 — `10-website.sh` is executable, the other checks are not (server/stack/test/checks/10-website.sh) — noted, not fixed: `run.sh` starts them all with `bash`
- branch check 1 · Minor 1 — design §10 names only Docker with the compose plugin as needed; compose 2.24, `jq`, `openssl` and `setsid` are too — noted, not fixed: `docs/development-setup.md` §10 lists them
- branch check 1 · Minor 2 — design §5.6 says `just server-test` takes about two minutes; it takes about three — noted, not fixed: the living documents say three
- branch check 1 · Minor 3 — design §10 says other pushes do not change, but a tag push starts `server.yml` — noted, not fixed: see T7 code review 1, Minor 1
- branch check 1 · Minor 4 — ADR-0003's context says a local supla-cloud needs TimescaleDB — noted, not fixed: background of a decision that still stands

## Summary

`server/stack/` runs an own Supla server from Supla's official images, pinned by version and digest, with Caddy in front
for https. Sign-up is off, the sign-in lock counts each visitor's own address, and only ports 80, 443 and 2016 are
published. `just server-test` proves this on a developer's computer with made-up data, and `server.yml` runs the same on
GitHub. Nothing is on AWS yet, and no real account, device or domain was used.

Look first at:

1. `server/stack/compose.yml` and `Caddyfile`: what is published, which service gets which secret, and the health checks.
2. `server/stack/apache-proxy.conf` with `test/checks/20-sign-in.sh`: how the visitor's address reaches Supla, and why a
   made-up header does not get around the lock.
3. `server/stack/README.md`, Upgrades: a server whose data matters is not upgraded before `own-server-backup` exists.

Checks on 2026-12-24, with the code of T8: `just check`, `just server-check` and `just server-test` passed, and the
computer's other containers, volumes and networks were the same before and after.
