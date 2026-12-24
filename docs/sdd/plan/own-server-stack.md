# Plan — own-server-stack

Status: approved
Approved-by: Łukasz Sawicki · 2026-12-24
Reads: docs/sdd/design/own-server-stack.md, docs/sdd/threats/own-server-stack.md,
docs/adr/0025-own-supla-server-from-official-images-behind-caddy.md, docs/sdd/pipeline-review.md,
docs/sdd/spikes/self-hosted-supla-local-trial.md

## Summary

**Context.** The engineer wants an own Supla server (M8). Supla's own package is not ready for a public address as it
comes. This plan builds our configuration of the official images in `server/stack/` and proves it on a developer's
computer. Nothing is created on AWS, no domain changes, and no real account or device is used.

Eight tasks, each with its failing test first: the configuration (T1), the settings script (T2), the local test with a
cold start (T3), sign-in and the lock (T4), mail (T5), start order and health (T6), the CI workflow (T7) and the
documents (T8). "Threat S<n>" is the threat model's number; S8 to S14 are accepted. The superseded note of design §11
was written when the design was approved.

**Terraform and automatic deployment** (the engineer, 2026-12-24: as much as possible as infrastructure as code in
Terraform; changes deployed automatically, which can come later). This package creates no infrastructure, so its files
stay as designed. T8 records both wishes in the roadmap for the packages that follow.

**Downloads.** `just server-test` needs the images of Caddy and Mailpit (each some tens of MB, from Docker Hub), which
are not on this computer yet. The Supla and MariaDB images are. Accepting the plan includes these two downloads.

**Local checks** (`docs/sdd/pipeline-review.md` §2):

- Every task runs `just lint-ci` and, from T1 on, `just server-check`; from T3 on also `just server-test`.
- `just check` runs once at the end; no Dart file changes in this plan.
- gitleaks runs on every commit.

**Conventions:**

- The project name is fixed in `compose.yml` (`name: ostoja-server`) and in the test (`ostoja-server-test`), because the
  computer runs another Supla installation whose project is called `supla`. No task stops, changes or removes a
  container, volume or network of any other project.
- Images are written `name:version@sha256:…`. The digest comes from `docker buildx imagetools inspect <name:version>`,
  so it is the one of the version named, never of `latest`.
- Only made-up names, accounts and secrets appear in the repository: `supla.example.org` in examples,
  `supla.localhost` and `owner@example.test` in the test.
- No file or text of `supla-docker` is copied; ours are written from the design.
- Commits follow CLAUDE.md: subject starts with `NO_TICKET`, at most 72 characters, no attribution trailers,
  `git commit` in its own shell call. The branch is pushed after each task and the CI result reported.

## Tasks

- [x] **T1: Compose configuration and `just server-check`**
  - Traces: design §5.1 Files; §5.2 Services; §5.3 Website and visitor addresses (Caddyfile); §5.4 Start order and
    health (health checks, `depends_on`, restart); §5.5 Settings and first start (required settings); §5.6 Commands and
    CI; §8 Testing approach (published ports); G1, G2, G3; threats S1, S4, S5, S6
  - Files: `server/stack/compose.yml`, `server/stack/Caddyfile`, `server/stack/.env.example`,
    `server/stack/test/config.sh`, `.gitignore`, `justfile`
  - Test first: `server/stack/test/config.sh` reads `docker compose config --format json` with `jq` and fails unless:
    - exactly 80/tcp, 443/tcp and 2016/tcp are published, by `caddy`, `caddy` and `supla-server`;
    - every image has a version other than `latest` and a digest;
    - the cloud has sign-up off, has `DATABASE_VERSION` equal to `mariadb-` plus the version of the database image, and
      has neither `SUPLA_PROTOCOL` nor `SUPLA_URL`;
    - the mail settings reach only the cloud, and the root password only the database;
    - the named volumes are mounted exactly as in the table below;
    - every service has a log limit, `restart: unless-stopped` and, except `caddy`, a health check;
    - without each required setting compose stops and names it; `MAILER_DSN` alone stops and names
      `SUPLA_MAILER_FROM`; without both, `MAILER_DSN` is `null://null`;
    - `git check-ignore server/stack/.env` succeeds.
  - Steps:
    1. Write the test.
    2. Write `compose.yml`: the four services of §5.2, the networks `web` (subnet `${WEB_SUBNET:-10.231.40.0/24}`) and
       `data`, the named volumes of the table below, and a `tmpfs` on the cloud's `/etc/apache2/ssl`, whose start script
       writes an unused certificate there and fails without the directory. `MARIADB_ROOT_HOST=localhost`.
    3. Health checks: the database with `healthcheck.sh --connect --innodb_initialized`; the cloud with `curl` as §5.4
       says, checking for 200; the server in `bash`: both names in `/proc/*/comm`, and `/dev/tcp/127.0.0.1/2016` opens.
       The cloud's `start_period` covers a first start (180 s).
    4. Write the `Caddyfile`: the site `{$SUPLA_HOST_ADDRESS}`, `protocols h1 h2`, `reverse_proxy supla-cloud:80`.
    5. Write `.env.example`, ignore `server/stack/.env`, and add `just server-check`: `docker compose config` with
       `.env.example`, and `caddy validate` in the pinned image without network.
  - Volumes:

    | Volume | Service | Path |
    | --- | --- | --- |
    | `db-data` | `supla-db` | `/var/lib/mysql` |
    | `cloud-files` | `supla-cloud` | `/var/www/cloud/var/local` |
    | `cloud-logs` | `supla-cloud` | `/var/www/cloud/var/log` |
    | `server-cert` | `supla-server` | `/etc/supla-server/ssl` |
    | `supla-socket` | `supla-cloud` and `supla-server` | `/var/run/supla` |
    | `caddy-data` | `caddy` | `/data` |

  - Done when: `config.sh` and `just server-check` pass and `just lint-ci` is green.

- [x] **T2: `new-env.sh`**
  - Traces: design §5.1 Files; §5.5 Settings and first start; §8 Testing approach (`new-env.sh`); G1; threat S5
  - Files: `server/stack/new-env.sh`, `server/stack/test/new-env.sh`
  - Test first: `test/new-env.sh`, in a temporary directory:
    - the file has mode 600 and holds `SUPLA_HOST_ADDRESS`, `DATABASE_PASSWORD`, `DATABASE_ROOT_PASSWORD` and
      `APP_SECRET`, and compose accepts it;
    - the three secrets differ from each other and between two runs, and have at least 32 characters;
    - an existing file is refused and stays unchanged; a missing domain, and one with a scheme, port, path or space, are
      refused, and no file is left;
    - no secret is printed.
  - Steps: write the test; write the script: `new-env.sh <domain> [file]`, by default `.env` beside the script (the
    second argument lets the test keep away from a real `.env`); `umask 077`, secrets from `openssl rand -hex`, so none
    holds a character that compose or Supla's files would read differently.
  - Done when: the test passes.

- [x] **T3: Local test: cold start, https and redirect**
  - Traces: design §5.3 Website and visitor addresses (https flag); §5.4 Start order and health; §5.6 Commands and CI;
    §8 Testing approach (cold start, https); G1, G3, G5, G7; threats S6, S7
  - Files: `server/stack/test/run.sh`, `server/stack/test/compose.test.yml`, `server/stack/test/checks/10-website.sh`,
    `server/stack/apache-proxy.conf`, `server/stack/compose.yml`, `justfile`
  - Test first: `run.sh` fails because the cloud never turns healthy: Supla redirects every plain request to https.
    Then `10-website.sh`:
    - on empty volumes, the database, the cloud and the server are healthy and Caddy is running;
    - `https://supla.localhost/` answers 200 with Caddy's local authority as the only trusted one, and
      `http://supla.localhost/` redirects to it;
    - every image of the merged test configuration has a digest, Mailpit's and the clients' included;
    - no container of the test project publishes a port, and every network of it is internal.
  - Steps:
    1. Write `compose.test.yml`: `ports: !reset []`; `web`, `data` and a third network `clients` all internal; Caddy on
       `clients` under the name `supla.localhost`; Mailpit on `data`, pinned by version and digest; the containers
       `client-a` and `client-b` on `clients`, from the pinned cloud image with `entrypoint: [sleep, infinity]` (its own
       entrypoint would set up Supla; it has `curl`, so nothing more is downloaded), with Caddy's data
       volume read-only for the authority's certificate; short health check intervals.
    2. Write `run.sh`: runs `config.sh` and `test/new-env.sh`; makes a temporary `.env` with `new-env.sh`, plus the
       mail settings and an own `WEB_SUBNET` (`10.231.41.0/24`); removes leftovers of `ostoja-server-test`; starts with
       `up --wait`; runs `checks/*.sh` in order; prints one line per check; on a failure prints the container logs and
       ends with 1. A trap on exit and on Ctrl-C always runs `down --volumes --remove-orphans` for its own project and
       deletes the temporary directory. The settings' names are unset first, so the caller's shell cannot change them.
       Since `curl` treats `.localhost` names as itself, the clients use `--resolve` with Caddy's address.
    3. Write `apache-proxy.conf` with the `X-Forwarded-Proto` line and mount it read-only in the cloud's
       `conf-enabled`. Add `just server-test`.
  - Done when: `just server-test` passes, and afterwards `docker ps -a`, `docker volume ls` and `docker network ls` show
    nothing of `ostoja-server-test` and the same other entries as before.

- [x] **T4: Sign-in, sign-up and the lock**
  - Traces: design §5.3 Website and visitor addresses (`mod_remoteip`); §8 Testing approach (sign-up, lock); G4;
    threats S1, S2, S3
  - Files: `server/stack/test/checks/20-sign-in.sh`, `server/stack/apache-proxy.conf`, `server/stack/compose.yml`
  - Test first (`20-sign-in.sh`):
    - `POST /api/register` answers 423.
    - An account made with `supla:user:create` signs in at `POST /api/webapp-auth`; `target_url`, and the last part of
      a new personal token decoded from base64, are `https://supla.localhost`.
    - The sign-in page behind `/oauth/v2/auth` sets its session cookie with `Secure`.
    - Three wrong passwords from `client-a` end in 429, and the right one is then refused there too. `client-b` still
      signs in. This fails before the change, because both have Caddy's address.
    - From `client-a`, a made-up `X-Forwarded-For` naming `client-b` still gets 429. From `client-b`, one naming
      `client-a` still signs in.
  - Steps: write the checks; add `LoadModule remoteip_module`, `RemoteIPHeader X-Forwarded-For` and
    `RemoteIPInternalProxy ${WEB_SUBNET}` to `apache-proxy.conf`, and pass `WEB_SUBNET` to the cloud with the same
    default as the network. The https flag is not limited to the `web` network: only our own containers can reach the
    cloud directly, and its health check needs it. A comment in the file says so.
  - Done when: `just server-test` passes.

- [x] **T5: Mail**
  - Traces: design §5.5 Settings and first start; §5.7 Errors (mail); §8 Testing approach (mail); G6
  - Files: `server/stack/test/checks/30-mail.sh`
  - Test first: the check is the deliverable, through Mailpit's API:
    - `POST /api/forgotten-password` for the account: a mail to it arrives, from the set sender, with a link that starts
      with `https://supla.localhost/reset-password/`.
    - `PUT /api/account-deletion` with the right password, sent from `client-b`: a mail arrives within 90 s through the
      queue and cron, with a link that starts with `https://supla.localhost/account-deletion/`. The deletion is never
      confirmed.
    - To see it fail first, run it once with `MAILER_DSN` unset in the test's settings.
  - Steps: write the check and run it. If a mail setting does not reach cron, stop and report it.
  - Done when: `just server-test` passes.

- [x] **T6: Start order and dead programs**
  - Traces: design §5.4 Start order and health; §5.7 Errors (database not ready); §8 Testing approach (wrong order,
    dead program); G5
  - Files: `server/stack/supervisord-server.conf`, `server/stack/compose.yml`,
    `server/stack/test/checks/40-start-order.sh`, `server/stack/test/checks/50-dead-program.sh`
  - Test first:
    - `40-start-order.sh`: stop the server, the cloud and the database; start them with `docker start` in that order, as
      Docker may after a reboot, the database 30 s after the others. All turn healthy within 120 s and the account signs
      in from `client-b`. With the image's own file the server gives up after a few seconds and this fails.
    - `50-dead-program.sh`, for `supla-server` and for `supla-scheduler`: take away the file's execute permission in the
      test container, kill the process, and the container turns unhealthy; give it back, and it turns healthy again.
  - Steps: write the checks; write `supervisord-server.conf` with the same two programs, logs to the container's
    output, `autorestart=true` and `startretries=60` (supervisord waits one second longer before each try, so about half
    an hour); mount it read-only over the image's file.
  - Done when: `just server-test` passes; its run time is reported.

- [x] **T7: CI workflow**
  - Traces: design §5.6 Commands and CI; §10 Behaviour changes and consequences (CI); G7
  - Files: `.github/workflows/server.yml`
  - Test first: there is no run of `server.yml` for the branch before; after the push there is one, and it is green.
  - Steps: write the workflow: on push with `paths` `server/**`, `.github/workflows/server.yml` and `justfile`;
    `permissions: contents: read`; `timeout-minutes: 20`; checkout and `setup-just` with the same SHAs and version as
    `ci.yml`; `just server-check`, then `just server-test`. `ci.yml` is not changed.
  - Done when: `just lint-ci` passes, `server.yml` and `ci.yml` are green on the branch, and the push that records this
    task, which changes only documents, starts `ci.yml` alone.

- [x] **T8: Documents**
  - Traces: design §5.1 Files (`README.md`); §5.5 Settings and first start; §5.7 Errors; §7 Security-relevant surface;
    §10 Behaviour changes and consequences; §11 Effect on existing specs (living documents); threats S8, S9, S11, S13
  - Files: `server/stack/README.md`, `README.md`, `docs/development-setup.md`, `docs/roadmap.md`, `CLAUDE.md`,
    `docs/sdd/pipeline-review.md`
  - Test first: no code changes, so the check is a grep before and after: `server/stack` in `README.md`, and
    `server-check` and `server-test` in `docs/development-setup.md`, `CLAUDE.md` and `docs/sdd/pipeline-review.md`; none
    before.
  - Steps:
    1. `server/stack/README.md`: what runs; the settings and `new-env.sh`; mail, with the user name and password
       URL-encoded; first start; creating the account with `supla:user:create` and a random password of 32 characters,
       and why (S8); closing both registration windows, and why (S9); two-step sign-in for the mailbox and the mail
       service (S13); an IPv4 record only, and why; watching for releases and the upgrade order: both Supla images
       together, the database image with `DATABASE_VERSION`, new digests, `just server-test`, then the server (S11);
       that it is not yet for a public address, which `own-server-aws` prepares; the command that removes leftovers of
       a killed test.
    2. `docs/development-setup.md`: a section on Docker with the compose plugin (2.24 or newer, for `!reset`) and `jq`,
       the two commands, the 2 GB of images and that nothing else needs them.
    3. `README.md`: `server/stack` and `server.yml` in the layout table. `CLAUDE.md`: the two commands, the directory,
       the workflow, and the rule that no real domain, address or secret of the server is committed.
    4. `docs/roadmap.md`: M8 uses the official images with our own configuration, `own-server-stack` implemented. Also
       the engineer's choices of 2026-12-24 for what follows: AWS resources, DNS and alarms in Terraform as far as
       possible (`own-server-aws`), and automatic deployment of changes as a later package.
    5. `docs/sdd/pipeline-review.md`: the workflow, the two local checks, and `Reviewed-at`.
  - Done when: the greps give the results above, and the changed files hold no real host, address or credential.

Feature review: PASS — 9fc38e4abe5e474c7b4cefe01a7feb636c445d04
Consistency review: PASS — 9fc38e4abe5e474c7b4cefe01a7feb636c445d04

## Verification

1. `just check`, `just server-check` and `just server-test` pass on this computer.
2. The other Supla installation on the computer has the same containers, volumes and networks before and after.
3. `ci.yml` and `server.yml` are green after the last push that changes the server's files.
4. `just ux` and `just live` are not needed: nothing in the app, the fake cloud or the proxy changes.
