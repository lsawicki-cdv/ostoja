# Stack: what `supla-docker` contains (sub-question 1, needs part of 2)

Date read: 2026-12-24 (all web sources). Category: stack. Nothing was run, installed or pulled.

## Sources and versions

| Short | Source |
| --- | --- |
| DK | https://github.com/SUPLA/supla-docker `master`, commit `a652fe4`, tag `v26.11` |
| DK-src | same repository, branch `src`, commit `e046672` (2026-11-23): Dockerfiles, entrypoints, crontab |
| CORE | https://github.com/SUPLA/supla-core tag `v26.11.01`, commit `18abf34` |
| CLOUD | https://github.com/SUPLA/supla-cloud tag `v26.11.02`, commit `4e2bfb5` |
| Hub | https://hub.docker.com/r/supla/supla-cloud , .../supla/supla-server (tag list API; image manifest and config blobs read anonymously, no layers downloaded) |
| local | `S/supla-cloud` at `099f50f73`, `S/supla-core` at `8cd3bbff3` (v26.06): both older than the released images |

The `src` branch is not named as the build source in any file I read. That the images are built from it is inferred:
the image config history of `supla-cloud:26.11.02` and `supla-server:26.11.01` matches its Dockerfiles step by step
(confidence high).

## 1. Services (answers the lead)

The released compose file has exactly three services and one named volume; there is no TimescaleDB, MQTT broker,
mail server or separate scheduler service (DK `docker-compose.yml:1-63`; high). The lead is confirmed, with one
correction to earlier K9/C6: **the scheduler is included**, inside the `supla-server` image.

| Service | Image (default) | Processes inside | Ports published | Stored data |
| --- | --- | --- | --- | --- |
| `supla-cloud` | `supla/supla-cloud:${SUPLA_CLOUD_VERSION:-latest}`; today 26.11.02 | Apache + PHP 8.4, cron (DK-src `cloud/supervisord.conf:5-19`, `cloud/Dockerfile:1`) | 80 and 443, only with the standalone file (DK `docker-compose.standalone.yml:1-5`) | `./ssl/cloud` (HTTPS certificate), `${VOLUME_DATA}/cloud-local` (`var/local`), `${VOLUME_DATA}/cloud-logs`, socket volume (`docker-compose.yml:10-14`) |
| `supla-db` | `${DATABASE_IMAGE}` = `mariadb:12.3.3` (DK `.env.default:24-25`) | MariaDB, `MARIADB_AUTO_UPGRADE=1` (`:34`) | none | `${VOLUME_DATA}/mysql`: accounts, devices, schedules, measurement logs |
| `supla-server` | `supla/supla-server:${SUPLA_SERVER_VERSION:-latest}`; today 26.11.01 | `supla-server` and `supla-scheduler` under supervisord (DK-src `server/supervisord.conf:4-18`, `server/Dockerfile:25-29`) | 2016 (TLS), 2015 (plain) (`docker-compose.yml:52-54`) | `./ssl/server` (certificate and key), socket volume |

Confidence: high.

Other facts:

- Compose variants: `COMPOSE_FILE` in `.env` picks `standalone` (default, `.env.default:29`) or `proxy`
  (`docker-compose.proxy.yml:1-11`: no published web ports, `SUPLA_PROTOCOL=http`, external network `webproxy`;
  the proxy itself, Nginx Proxy Manager, is installed separately, `README.md:51-79`). 2015/2016 stay published in both.
- `supla.sh` commands: `start|stop|restart|backup|upgrade|console` (`supla.sh:129-146`). First run copies
  `.env.default` to `.env` and generates the database password and app secret (`:29-43`). `start` runs
  `docker compose up --build -d` (`:73`).
- `.env.default` keys: `SUPLA_HOST_ADDRESS`, `MAILER_DSN` (default `null://null`), `SUPLA_MAILER_FROM`,
  `VOLUME_DATA`, `PORT_HTTP`, `PORT_HTTPS`, `DATABASE_PASSWORD`, `APP_SECRET`, `DATABASE_IMAGE`,
  `DATABASE_VERSION`, `DOCKER_NETWORK_NAME`, `COMPOSE_PROJECT_NAME`, `COMPOSE_FILE` (`:1-29`; high).
- More keys, from https://github.com/SUPLA/supla-docker/wiki/Environment-variables (read through a summarising
  fetch; medium): `DATABASE_HOST/PORT/NAME/USER`, `DATABASE_TSDB_URL`, `DATABASE_FOR_LOGS` (`mariadb`|`tsdb`),
  `SUPLA_MQTT_BROKER_*`, `SUPLA_ACCOUNTS_REGISTRATION_ENABLED`, rate-limit, brute-force, reCAPTCHA and log
  retention keys. No hardware requirement on that page.
- Self-signed certificates valid 365 days are generated on first start if absent: cloud (DK-src
  `cloud/cloud-entrypoint.sh:5-7`) and server (`server/server-entrypoint.sh:66-68`; high).
- The cloud entrypoint runs `supla:initialize` (database migrations) on every container start
  (`cloud-entrypoint.sh:85-88`; high).

## 2. What stops working without each part

| Part | Where it is in the released stack | Without it | Confidence |
| --- | --- | --- | --- |
| Scheduler | Inside `supla-server` image | Not absent. If its process dies: cron in `supla-cloud` still creates executions (CLOUD `GenerateSchedulesExecutionsCommand`, every minute) but nothing runs them, so cloud schedules never fire. It runs them over the server's control socket (local `supla-scheduler/src/ipcclient.cpp:123-148`). Scenes and direct actions go to the server itself and are unaffected. Device-held weekly schedules are not the scheduler's job | high for placement and mechanism; the "unaffected" part is inferred |
| Cyclic tasks (cron) | Inside `supla-cloud` image (DK-src `cloud/crontab:1-2`) | Not absent. Needed for schedule generation, queued mail (`messenger:consume`), server-raised notifications, log and token clean-up. Matters only if the cloud is run another way than this image | high |
| TimescaleDB | **Absent** | Nothing stops. Logs go to MariaDB: cloud default `DATABASE_FOR_LOGS=mariadb` (CLOUD `config/packages/doctrine.yaml:7`; DK-src `cloud-entrypoint.sh:61-62`); the server uses TSDB only when its `[TimescaleDB]` section is set and reachable, else MariaDB (CORE `supla-server/src/cyclictasks/agent.cpp:113-135`, `tsdb/tsdb_access_provider.cpp:171-177`); MariaDB has the log procedures (CLOUD `migrations/mariadb/2018/Version20181025171850.php:66`). What is lost is only what a time-series database gives on large histories | high; no functional loss found, not proven exhaustively |
| MQTT broker | **Absent**; disabled by default (`SUPLA_MQTT_BROKER_ENABLED:-false`, DK-src `cloud-entrypoint.sh:71`, `server-entrypoint.sh:52`) | No MQTT state/action topics or Home Assistant discovery. Server is only an MQTT client of an external broker. Native protocol (port 2015/2016) and REST API do not use it | high |
| Mail | No mail server; `MAILER_DSN=null://null` discards mail (DK `.env.default:13`) | See below | high for the default, medium for the list |
| Autodiscover (not a container) | External Supla service | Out of scope here. One stack-relevant point: the cyclic task that updates virtual channel states returns at once unless the instance is registered as a target cloud (CLOUD `src/Command/Cyclic/VirtualChannelsUpdateStateCommand.php:46`, `src/Supla/SuplaAutodiscover.php:84-86`) | high for the code; for `virtual-devices` and `registration-move` |

Mail-dependent functions (CLOUD `src/Model/UserManager.php:121-191`, `Controller/Api/UserController.php:497,583`,
`Auth/UserLoginAttemptListener.php:74`, `Command/Cyclic/SendSuplaServerMessagesCommand.php`,
`src/Message/Emails/`): confirming a self-registered account, password reset, account deletion confirmation,
failed sign-in warning, new device / new client app notices, device unlock confirmation. The documented way to
create the first account, `supla.sh console supla:user:create` (DK `README.md:31-37`), confirms the user directly
and needs no mail (CLOUD `src/Command/User/CreateConfirmedUserCommand.php`, `createConfirmedUser`). Push messages
are a separate path through Supla's services (K10), not mail.

### Adding TimescaleDB later (not part of the release)

- Cloud side is supported by environment: `DATABASE_TSDB_URL`, `DATABASE_FOR_LOGS=tsdb`. A cyclic task then moves
  rows of the last 3 days from MariaDB to TSDB every 5 minutes, in batches (CLOUD
  `Command/Cyclic/MoveNewMeasurementLogsCommand.php:31-72`); this covers a server that keeps writing to MariaDB.
- **Server side has no environment support:** the entrypoint writes `[MySQL]` and `[MQTT-BROKER]` but never
  `[TimescaleDB]` (DK-src `server/server-entrypoint.sh:36-64`, `server/supla.cfg:1-9`). A direct write would need a
  replaced `supla.cfg.initial` (inferred; not tried). Confidence high for the absence.
- Development composes that do have it: local `supla-cloud/docker-compose.yml:16-23` (`timescale/timescaledb:2.20.1-pg17`,
  MariaDB 11.7.2) and local `supla-core/extras/docker/docker-compose.yml:19-49` (`latest-pg17`, MariaDB 10.5).
  These are developer setups, not the release (high).

## 3. Version matching

- Server and scheduler refuse to start unless the newest MariaDB migration equals their built-in `DB_VERSION` on the
  first 14 characters: exact match, not a minimum (CORE `supla-common/dbcommon.cpp:413-438`,
  `supla-server/src/supla-server.cpp:99`, `supla-scheduler/src/supla-scheduler.cpp:61`; high).
- Released pair: `DB_VERSION "20261020202651"` (CORE `supla-common/dbcommon.h:7`) equals the last MariaDB migration
  `Version20261020202651.php` in CLOUD v26.11.02 (high). So cloud and server must be upgraded as the pair a
  `supla-docker` release names (commit "Cloud v26.11.02, Core v26.11.01"). Image tags need not be equal.
- TSDB has its own check: the server expects `20260723155215` (CORE `tsdb_access_provider.cpp` `check_db_version`),
  the last TSDB migration in CLOUD v26.11.02; on mismatch it falls back to MariaDB (high, code).
- Compose defaults to `latest` for both images and `.env.default` does not set the version variables, so a
  `docker compose pull` can move versions without a `git pull` (DK `docker-compose.yml:6,45`, `supla.sh:89-95`; high).
  Pinning `SUPLA_CLOUD_VERSION` and `SUPLA_SERVER_VERSION` is possible.
- `DATABASE_VERSION` must describe the MariaDB image in use (wiki; `.env.default:24-25`).
- Contradiction with local checkouts: local `supla-core` (v26.06) and `supla-cloud` (2026-10-20) are not the released
  code; line numbers from them must not be read as the image's.
- Possible start-up race (inferred, spike candidate): `depends_on` only orders starts. During an upgrade the server
  may start before the cloud has migrated, exit on the version check and be restarted by supervisord; whether
  supervisord ever gives up (FATAL, with the container still "up") was not established.

## 4. Needs, for the AWS host choice

| Image (compressed size) | amd64 | arm64 | arm/v7 |
| --- | --- | --- | --- |
| `supla-cloud:26.11.02` | 294 MB | 286 MB | none (last in 25.12.02) |
| `supla-server:26.11.01` | 233 MB | 227 MB | none (last in 25.09) |
| `mariadb:12.3.3` | 100 MB | 98 MB | not checked |
| `timescaledb:2.20.1-pg17` (optional) | 230 MB | 224 MB | not checked |

Source: Docker Hub tag API, 2026-12-24 (high). So x86_64 and arm64 (Graviton) both have images; arm64 was not run.

- **Memory: no official figure found** (compose sets no limits; README, wiki and the supla.org news item of
  2017-12-21, https://www.supla.org/en/news/supla-cloud-docker , state none). What consumes it: MariaDB, Apache with
  PHP (`opcache.memory_consumption = 192`, DK-src `cloud/php.ini`), two PHP CLI processes started every minute
  (`messenger:consume` capped at 128M, `crontab:1-2`), the log-move task allowing 2G when TSDB is on, and two small
  C++ processes.
- **Disk: no official figure.** Images are under 1 GB compressed; growth comes from measurement logs in MariaDB,
  Docker logs (50 MB cap per container, `docker-compose.yml:15-18`, no file count set) and dumps in
  `var/backups`, which `supla.sh` never prunes (`supla.sh:97-122`). Electricity voltage, current and power logs are
  deleted after 90 days, voltage aberrations after 180 (CLOUD `config/packages/supla.yaml`, wiki); no retention for
  temperature and other logs was found (medium).
- Host requirement: Docker CE 24+ with the compose plugin and Git (DK `README.md:16`).
- Cloud and server share a Unix socket through a volume (`/var/run/supla/supla-server-ctrl.sock`, group `www-data`,
  DK-src `server/supla.cfg:2`), so both must run on one kernel (high for the mechanism; the conclusion is inferred).

## Status of earlier contradictions

- **C6 closed:** supla-docker ships three services; the scheduler is inside the server image; TimescaleDB is not
  shipped and not needed (logs default to MariaDB).
- **C11 closed** (self-hosted MQTT configuration, `99-verification.md:38` of the 2026-11-11 research): the variables
  are `SUPLA_MQTT_BROKER_*`; both entrypoints still accept the old `MQTT_BROKER_*` names with a warning, and the
  server entrypoint turns them into the INI section `[MQTT-BROKER]` (DK-src `server/server-entrypoint.sh:8-34,52-64`,
  `cloud/cloud-entrypoint.sh:26-48,71-77`). They are absent from `.env.default`. One mismatch: unset
  `SUPLA_MQTT_BROKER_TLS` means TLS on for the cloud (`cloud-entrypoint.sh:74`) and off for the server
  (`server-entrypoint.sh:53`), so set it explicitly. Confidence high.

## Rejected Information

| # | Information | Source | Rejection Reason | Re-include If |
| --- | --- | --- | --- | --- |
| 1 | Third-party "hardware requirements" pages (shop.zimaspace.com) | web search | Generated pages, by the search summary they give no figure | An upstream or measured figure appears |
| 2 | RAM threads for Discourse, EspoCRM | web search | Other products | never |
| 3 | arm/v7 images of older tags | Docker Hub | AWS hosts are x86_64 or arm64 | A home Raspberry Pi host returns to scope |
| 4 | `supla-docker` branches `local`, `qnap`, `v2`, `v2026`, CI Dockerfiles, `nightly.sh` | DK | Not the released deployment | Custom image builds enter scope |

## Gaps

1. RAM, CPU and disk needs: unmeasured and unpublished; needs a spike.
2. Nothing was run: first start, the self-signed certificate paths, arm64 behaviour and the upgrade race are unverified.
3. forum.supla.org was not read (refuses automated requests); searches returned nothing usable on memory.
4. The link between branch `src` and the published images is inferred from image history.
5. Image layers were not inspected, so binaries inside are taken from the Dockerfiles.

## Open questions for the design

1. Stay with the released three services (logs in MariaDB), or add TimescaleDB outside the release?
2. Pin both image versions and upgrade only by `supla-docker` release?
3. Configure mail, or create accounts from the console and live without password reset and warnings?
4. Turn off 2015, and how (the compose file publishes it; `tcp_enabled` exists in the server config, CORE
   `svrcfg.c`, but the entrypoint exposes no variable for it)? For `network-tls`.
5. Do virtual channels matter enough that registration with Autodiscover becomes a prerequisite?
