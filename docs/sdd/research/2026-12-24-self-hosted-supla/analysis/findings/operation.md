# Operation: backup, restore, updates, migrations, running tasks, reported problems

Category `operation` (sub-question 7). All web pages read on 2026-12-24. Nothing was run: behaviour claims come from
reading code, and "inferred" marks a conclusion no source states.

Versions read:
- `DK` = SUPLA/supla-docker: branch `master` `a652fe4` (2026-11-22, what a user clones; same commit as tag `v26.11`)
  and branch `src` `e046672` (2026-11-23, what the published images are built from; "Cloud v26.11.02, Core v26.11.01").
  https://github.com/SUPLA/supla-docker
- `SC` = local `supla-cloud` `099f50f73` (2026-10-20); upstream tag `v26.11.02` = `4e2bfb5` (2026-11-23) where named.
- `SR` = local `supla-core` `8cd3bbff3` (tag v26.06, older than the released v26.11.01).

## 1. What holds state

| Data | Where | In `supla.sh backup` | Confidence |
| --- | --- | --- | --- |
| Accounts, devices, channels, client apps, OAuth tokens, settings, mail queue, measurement logs | MariaDB, `${VOLUME_DATA}/mysql` (`DK master docker-compose.yml:35-36`) | Yes, database `supla` only | High |
| `.env` (database password, `APP_SECRET`, host name, mail DSN) | clone directory (`DK master supla.sh:31-47`) | No | High |
| HTTPS certificate and key | `ssl/cloud` (`DK master docker-compose.yml:11`) | No | High |
| Server (2016) certificate and key | `ssl/server` (`DK master docker-compose.yml:50`) | No | High |
| Autodiscover caches `public-clients`, `broker-clouds` | `${VOLUME_DATA}/cloud-local` (`SC src/Supla/SuplaAutodiscover.php:38-39`) | No | High for the path, medium that nothing else matters there |
| Application logs | `${VOLUME_DATA}/cloud-logs` | No | High |
| Control socket | named volume `supla-server-socket` | Nothing to keep | High |
| TimescaleDB | not in supla-docker: no service in either compose branch; `DATABASE_FOR_LOGS` defaults to `mariadb` (`DK src cloud/cloud-entrypoint.sh`, `SC config/packages/doctrine.yaml:6-7`) | n/a | High |

- The Autodiscover target-cloud token is rotated by a cron command (`SC src/Command/Autodiscover/
  RotateTargetCloudTokenCommand.php:13-25`) and `SettingsString` is a database table (`supla_settings_string`), so it
  is inferred that the registration token travels with the database dump. Medium. It follows that restoring an old dump
  may bring back a token that Autodiscover no longer accepts (inferred, low; spike).
- `APP_SECRET` is only Symfony's framework secret (`SC config/packages/framework.yaml:3`); passwords are bcrypt
  (`SC config/packages/security.yaml:31-36`). Inferred: a new secret does not make the database unreadable. Medium.

## 2. Backup

- `./supla.sh backup` runs `mariadb-dump --user=supla ... supla` in the database container, writes
  `${VOLUME_DATA}/backups/supla<timestamp>.sql` and gzips it (`DK master supla.sh`, functions `backup`). High.
- It is not scheduled: it runs by hand or at the start of `supla.sh upgrade`. There is no rotation, off-host copy,
  encryption or `restore` command (same file). Dumps sit on the same disk as the database. High.
- The MariaDB branch omits `--routines`; the MySQL branch has it. `mariadb-dump` does not dump procedures and
  functions by default (https://mariadb.com/docs/server/clients-and-utilities/backup-restore-and-import-clients/mariadb-dump).
  High.
- Mitigation: the cloud recreates its procedures and views from files (`SC src/Command/Initialization/
  CreateSqlProceduresAndViewsInitializationCommand.php:33-57`; 37 procedure and 3 view files locally), run by
  `supla:initialize` at every container start (`DK src cloud/cloud-entrypoint.sh`, `SC src/Command/Initialization/
  InitializeCommand.php:24-37`). Inferred: after a restore into an empty database, restarting `supla-cloud` before
  `supla-server` brings the routines back. Medium; spike.
- The dump uses no `--single-transaction`; the default `--lock-tables` gives consistency by blocking writes for the
  duration (same MariaDB page). Small for one household (inferred).
- Passing the password as `--password=` puts it on the process command line (`supla.sh`). High.
- TimescaleDB, only if added by the operator: `pg_dump -Fc`, then on restore `timescaledb_pre_restore()`,
  `pg_restore` without `-j`, `timescaledb_post_restore()`
  (https://www.tigerdata.com/docs/self-hosted/latest/backup-and-restore/logical-backup). `supla.sh` does not cover it.
  High.

## 3. Restore

- The only Supla-written procedure found is the 2025 upgrade page: clone afresh, generate a new `.env`, start the
  stack, then pipe the unzipped dump into `mariadb` in `supla-db` and restart
  (https://github.com/SUPLA/supla-docker/wiki/Docker-stack-upgrade-2025). It restores into a freshly initialised
  database of the same application version. Its commands use the old variable name `DB_PASSWORD`; the current name is
  `DATABASE_PASSWORD` (release v26.05). That is a contradiction between wiki and code. High.
- What a restore on a new host needs for devices and clients to reconnect (inferred from section 1, medium, spike):
  the dump (identities), the same public host name as `SUPLA_HOST_ADDRESS`, `ssl/server` and `ssl/cloud` (whether a
  changed certificate matters is `network-tls`), and `.env`. The entrypoints silently generate a new self-signed
  certificate when the file is missing (`DK src server/server-entrypoint.sh`, `cloud/cloud-entrypoint.sh`), so a
  restore that forgets `ssl/` still starts.
- `supla-server` starts only when the newest row of `migration_versions` equals its compiled `DB_VERSION`
  (`SR supla-common/dbcommon.cpp:389-465`, `supla-server/src/supla-server.cpp:99`; the scheduler does the same,
  `supla-scheduler/src/supla-scheduler.cpp:61`). So a dump restored under a newer image needs the cloud to migrate it
  first; under an older image it cannot run. High for the check, inferred for the consequence.

## 4. Updates and migrations

- Documented update: read the release notes, `git pull`, `./supla.sh upgrade` (`DK master README.md:39-49`).
  `upgrade` = backup, `docker compose pull`, `up -d --remove-orphans` (`supla.sh`). Nothing updates by itself; no
  auto-updater in the compose files. High.
- Image tags: `supla/supla-cloud:${SUPLA_CLOUD_VERSION:-latest}` and `supla/supla-server:${SUPLA_SERVER_VERSION:-latest}`
  (`DK master docker-compose.yml:6,45`). Unpinned by default, and pinned independently. Docker Hub has `26.11.01` for
  the server and `26.11.02` for the cloud, both equal to `latest`, amd64 and arm64
  (https://hub.docker.com/r/supla/supla-server/tags, https://hub.docker.com/r/supla/supla-cloud/tags). High.
- Version matching (schema): server v26.11.01 expects `DB_VERSION` `20261020202651` and TSDB `20260723155215`
  (`https://github.com/SUPLA/supla-core/blob/v26.11.01/supla-common/dbcommon.h` line 7,
  `supla-server/src/tsdb/tsdb_access_provider.cpp` line 193); these are the newest migrations in cloud v26.11.02. High.
  Version numbers of cloud and server need not be equal; the schema version must.
- Migrations are automatic at every start of the cloud container (`doctrine:migrations:migrate --no-interaction`,
  `InitializeCommand.php:29-31`). There is no dry run or confirmation. High.
- No way back: `NoWayBackMigration::down` aborts (`SC src/Migrations/NoWayBackMigration.php:40-42`; 148 references in
  `migrations/`). Rollback therefore means: restore the pre-upgrade dump into an empty database and start the previous
  image tags, and the previous `DATABASE_IMAGE` if it changed. No Supla page describes a rollback. Inferred, medium.
- `all_or_nothing: true` (`SC config/packages/doctrine_migrations.yaml:5`), but MariaDB commits DDL implicitly, so a
  failed migration can leave a half-changed schema (inferred from general MariaDB behaviour, medium).
- The database image moves too: `master` now defaults to `mariadb:12.3.3` with `MARIADB_AUTO_UPGRADE: "1"`
  (`DK master .env.default:24-25`, `docker-compose.yml:34`). `.env` is generated once, so an existing install keeps its
  old `DATABASE_IMAGE` until edited (`supla.sh ensure_env_file`); `DATABASE_VERSION` must match it
  (https://github.com/SUPLA/supla-docker/wiki/Environment-variables; the wiki still names 12.2.2 as default). High.
- Manual steps come with some releases (https://github.com/SUPLA/supla-docker/releases, first page only): v25.02
  changed the mail variables; v26.05 renamed `DB_PASSWORD`, `DB_IMAGE`, `CLOUD_DOMAIN`, `SECRET`, added
  `DATABASE_VERSION` and removed the first-user variables; v25.05 asked for a re-install by August 2025. ARMv6/v7
  images ended (2025 upgrade page). High.
- Cadence seen: about 8 releases in the 12 months to November 2026 (tags `v25.12` to `v26.11`, Docker Hub tags). Medium.
- Maintenance mode exists (`supla.maintenance_mode`, blocks modifying API calls with 503;
  `SC src/EventListener/UnavailableInMaintenanceRequestListener.php`; steps in `DK src RELEASING.md`). It is a config
  file setting, not an environment variable. High.

### 4a. A fresh install with today's defaults is reported to fail

- https://github.com/SUPLA/supla-cloud/issues/1103 (opened 2026-11-28, closed): on an empty `mariadb:12.3.3`, cloud
  26.11.01 stops in migration `Version20171208222022` (`SET path = @path`) and restarts in a loop. The reporter says
  12.2.2 works, and that upgrading an existing database is not affected.
- Checked in source: tags `v26.11.01` and `v26.11.02` still have the unquoted line 94; `master` has
  ``SET `path` = @path;``. No image newer than `26.11.02` was on Docker Hub.
- Confidence: high for the source state, medium for the failure (one report, not reproduced). Inferred workaround:
  start with `DATABASE_IMAGE=mariadb:12.2.2` and the matching `DATABASE_VERSION`. Spike candidate.

## 5. Recurring tasks

Cron inside the cloud container, every minute: `supla:dispatch-cyclic-tasks` and `messenger:consume`
(`DK src cloud/crontab`, `cloud/supervisord.conf`). The server container runs `supla-server` and `supla-scheduler`
under supervisord (`DK src server/supervisord.conf`). No host cron is needed for these. High.

| Command (`SC src/Command/Cyclic/`) | When | Does |
| --- | --- | --- |
| `generate-schedules-executions`, `send-server-messages`, `clean:passed-io-client-registration-dates` | 1 min | schedules, server messages, closes registration windows |
| `move-new-measurement-logs`, virtual channel states, energy price forecast | 5 min | MariaDB to TSDB only with TSDB; external fetches |
| `synchronize-ocr-authkeys` | 10 min | OCR keys |
| `clean:obsolete-oauth-tokens` | 1 h | tokens expired over 7 days |
| `esp:synchronize-updates` | 2 h | firmware update list |
| `clean:broker-clouds-cache` | 6 h | Autodiscover cache |
| `clean:audit-entries`, `clean:not-confirmed-users` | 12 h | audit 60 days (direct links 2), unconfirmed users 24 h |
| `clean:orphaned-measurement-logs` / `clean:old-measurement-logs` | daily 01:20 / 02:20 | logs of deleted channels / meter retention |

What the operator has to do (none of it is automated by supla-docker; inferred list, medium):
backups and their copies off the host; restore tests; `git pull` and upgrade; host OS and Docker patches; disk space;
pruning old dumps and images; certificate renewal. The default certificates are self-signed for 365 days and are
generated only when the file is absent (entrypoints), so they are never renewed automatically (high).

**Settings that cron may not see (inferred, medium, spike).** Cron does not pass the container environment to its
jobs. The entrypoint writes a fixed list of variables to `.env.local`, and that list has no
`SUPLA_MEASUREMENT_LOGS_RETENTION_DAYS_*`, `SUPLA_URL` or `DATABASE_VERSION` (`DK src cloud/cloud-entrypoint.sh`,
`cloud/crontab`). The retention clean-up would then use the code defaults whatever `.env` says.
https://github.com/SUPLA/supla-docker/issues/35 (2026-05-24, open) reports that retention and MQTT settings in `.env`
were not applied.

## 6. Mail

- Default `MAILER_DSN=null://null`: every mail is discarded (`DK master .env.default:13`). High.
- Mail is queued in the database table `supla_email_notifications` and sent by the minute cron
  (`SC config/packages/messenger.yaml`, `DK src cloud/crontab`). High.
- Uses: account confirmation, password reset, account and target-cloud deletion confirmation, device unlock, and
  notices of new client app, new device and failed sign-ins (`SC src/Message/Emails/`, `src/Message/Common/`). Without
  SMTP, create the account with `./supla.sh console supla:user:create` (`DK master README.md:31-37`); password reset by
  mail will not work (inferred, medium).
- On AWS, EC2 blocks outbound port 25 by default; 587 and 465 are not restricted the same way (search result text of
  https://repost.aws/knowledge-center/smtp-connectivity-timeout-issues-ses and related AWS pages; medium).
- The `gmail://` form named in `.env.default` fails because the bridge is not installed
  (https://github.com/SUPLA/supla-docker/issues/37, 2026-11-13, open). Medium (one report). Use `smtp://`;
  user name and password must be URL-encoded (release v25.02 notes).

## 7. Logs and disk growth

- Container logs: `json-file` with `max-size: 50m` on all three services (`DK master docker-compose.yml`). High.
- Application logs: rotating files, 14 days for the main, API limit, Autodiscover, direct link and server channels,
  5 files for others (`SC config/packages/monolog.yaml:14-105`). High.
- Database: only four electricity meter tables have retention (voltage, current, active power 90 days; aberrations 180)
  (`SC src/Command/Cyclic/DeleteOldMeasurementLogsCommand.php:47-52`, `config/packages/supla.yaml:41-44,71-75`).
  Temperature, humidity, thermostat, impulse counter, energy total, general purpose and energy price logs have no age
  limit (table list: `SC src/Command/CopyMeasurementLogsCommand.php:16-29`); they go only when the channel is deleted.
  High for what was read.
- Write rates: temperature, impulse counter and heat pump thermostat every 600 s; voltage, current and active power
  every 180 s (`SR supla-server/src/datalogger/*_logger.cpp`, `task_interval_sec`). Inferred: at most about 52 600
  rows a year per thermometer channel, a few MB with indexes; small for a household. Low for the size.
- Other growth (inferred, medium): dumps in `var/backups`, old images after each upgrade, `audit` entries within
  60 days. The default MariaDB image keeps no binary log unless configured (general knowledge, low).

## 8. Problems self-hosters report (lower evidence)

The forum answered 403; forum rows are search-result summaries, not the posts.

| Problem | Source, date | Confidence |
| --- | --- | --- |
| Fresh install loops on MariaDB 12.3 | supla-cloud #1103, 2026-11-28 | Medium |
| After update to 26.11: `Incorrect database version` (expected 20261020202651, found 20260901155422), cloud restarting, devices offline | https://forum.supla.org/viewtopic.php?p=246155, about late November 2026 | Low. The numbers match the code, so it means the last migration did not apply |
| Same thread: `supla.sh backup` does not save stored procedures on MariaDB | as above | Low for the post; high from `supla.sh` |
| Cloud unreachable on HTTPS after upgrade to 26.03; cause: first-user variables left in `.env` | https://github.com/SUPLA/supla-docker/issues/33, 2026-04-19 | Medium |
| Startup loop after v25.02 with `@` in the mail password; downgrade to 24.12 used | https://forum.supla.org/viewtopic.php?p=199330, 2025 | Low |
| Database will not start on Docker older than 20.10 after v25.05 | https://forum.supla.org/viewtopic.php?t=17144, 2025 | Low |
| `git pull` refuses because `supla.sh` was edited | forum, v25.x threads | Low |
| `gmail://` mail stops the cloud container | supla-docker #37, 2026-11-13 | Medium |
| MQTT and retention variables not applied | supla-docker #35, 2026-05-24 | Medium |
| Local certificate expired | https://forum.supla.org/viewtopic.php?t=10081, date unknown | Low |
| Errors every 2 h from the firmware update sync | https://github.com/SUPLA/supla-cloud/issues/741, 2023-08-29, open | Low relevance now |

## 9. Contradictions

- Upgrade wiki uses `DB_PASSWORD` / `SECRET`; current files use `DATABASE_PASSWORD` / `APP_SECRET`.
- Environment-variables wiki gives `mariadb:12.2.2` as default; `master` has `12.3.3`.
- `supla-cloud/docker-compose.yml` (development) has TimescaleDB and MariaDB 11.7.2; supla-docker has no TimescaleDB.

## Rejected Information

| # | Information | Source | Rejection Reason | Re-include If |
| --- | --- | --- | --- | --- |
| 1 | TSDB failover needs improvement | supla-core #632, #584 | TimescaleDB is not part of the released stack | The design adds TimescaleDB |
| 2 | Generic Docker/MariaDB backup blog posts and images | web search | Third-party, not Supla-specific | Design looks for a backup tool |
| 3 | Intermediate certificate file, TLS 1.1 | supla-docker #24, #23 | Belongs to `network-tls` | - |
| 4 | ARM64 support request (old) | supla-docker #22 | Superseded: images are amd64 and arm64; `stack` owns it | - |
| 5 | Re-install path from MySQL 5 | 2025 upgrade wiki | No existing install to migrate | An old instance is reused |
| 6 | Building containers yourself from `src`, nightly preview | `DK src RELEASING.md` | Not the planned way to run | An own build is chosen |

## Gaps

1. Nothing was run. Spikes: restore into an empty stack and reconnect a virtual device; rollback after an upgrade;
   fresh install with `mariadb:12.3.3` against `12.2.2`; whether cron sees retention settings.
2. Forum posts could not be read (403); no post on moving a server to another host was found.
3. Release notes older than v24.08 (pages 2 and 3) were not read; GitHub issue search was limited to the newest 100
   issues and pull requests per repository, and most comment threads were not read (API rate limit).
4. No measured disk or database size for any real installation; the growth figure is an estimate.
5. No official Supla document on restore, rollback or a backup schedule was found.
6. Whether Autodiscover registration survives a restore or a host change (`registration-move`).
7. `SR` is v26.06, older than the released server; logger intervals were not rechecked at v26.11.01.

## Open questions for the design

- Pin `SUPLA_CLOUD_VERSION`, `SUPLA_SERVER_VERSION` and `DATABASE_IMAGE`, and upgrade on a schedule?
- Backup: own job around `mariadb-dump --routines --single-transaction` plus `.env` and `ssl/`, disk snapshots, or
  both? Where do copies go, how long are they kept, are they encrypted (they hold secrets), how often is a restore
  tried?
- Upgrade safety: take a disk snapshot before `supla.sh upgrade` as the rollback path?
- Is mail needed (password reset, new client app notices), and through which SMTP relay?
- Is MariaDB alone enough for logs (no TimescaleDB)?
- Who watches disk space, container restart loops and certificate expiry, and how is the operator told?
