# Findings: cloud-rest, docker self-hosting components and test harness (supla-cloud)

Category: `cloud-rest` (local-only), prefix `cloudrest-`. Answers RQ3 (cloud side of self-hosting), RQ6 (cloud
integration-test target).
Layers: Implementation.
Repo: `/home/lsawicki/Projects/CDV/supla/supla-cloud`, git HEAD `099f50f73`. Citations relative to that root.

What was executed: `docker compose -f docker-compose.yml config` (validation only, no containers started), and
`docker compose -f docker-compose.yml -f compose.override.yaml config` (validation only). PHP and composer are not
installed on this machine and `vendor/` is absent, so no PHP test suite was run. Test behaviour below is from reading.

Confidence: High for file contents; Medium for runtime behaviour inferred from code (not executed).

---

## 1. Components in the repo's docker-compose

`docker-compose.yml` (whole file read; 31 lines):

| Service | Image | Published ports | Profile | Evidence |
| --- | --- | --- | --- | --- |
| `mariadb` (container `supla-db`) | `mariadb:11.7.2` | `3306:3306` | none | `docker-compose.yml:3-6` |
| `timescaledb` (container `supla-tsdb`) | `timescale/timescaledb:2.20.1-pg17` | `5432:5432` | none | `docker-compose.yml:17-19` |
| `smtp_server` (container `supla-smtp`) | `gessnerfl/fake-smtp-server:2.4.2` | `2500:8025`, `6245:8080` | `dev` | `docker-compose.yml:25-31` |

Dev credentials are inline: MariaDB root, `MYSQL_USER: supla`, password `php` (`docker-compose.yml:7-12`); TimescaleDB
`POSTGRES_PASSWORD: postgres` (`:20-21`).

Not present in this compose file: the PHP/Symfony application, the web server, the frontend build, `supla-server`
(device server), `supla-scheduler`, an MQTT broker, Autodiscover, OCR. The cloud application itself has no runtime
container definition in this repo (section 2).

### 1.1 Override file is invalid on its own
`compose.override.yaml` defines `database` (`:3-5`, only `ports: ['5432']`) and `mailer` (`:9-16`, `axllent/mailpit`).
- `docker compose -f docker-compose.yml -f compose.override.yaml config` fails with:
  `service "database" has neither an image nor a build context specified: invalid compose project`.
- `docker-compose.yml` alone validates.
- The base file has no `database` or `mailer` service (only `mariadb`, `timescaledb`, `smtp_server`). The override
  therefore cannot merge into the base file as written.

### 1.2 Version drift across files
| Item | Local compose | CI (drone) | `.env` |
| --- | --- | --- | --- |
| MariaDB | `mariadb:11.7.2` (`docker-compose.yml:3`) | `mariadb:12.2.2` (`.drone.yml:177`) | `DATABASE_VERSION=mariadb-11.7.2` (`.env:4`) |
| TimescaleDB | `2.20.1-pg17` (`docker-compose.yml:17`) | `2.20.1-pg17` (`.drone.yml:184`) | - |
| CI PHP image | - | `supla/supla-cloud:ci-php8.4` (`.drone.yml:59`, and 66, 72, 78, 87, 96, 106) | comment in `bin/write-ci-env.sh:5` says `ci-php8.2` |

---

## 2. Production/self-hosting path (cloud side)

- `README.md:38-50`: self-hosting and production point to `supla-docker` ("provides a complete set of SUPLA services").
  That repo is outside this category (external category covers it). This repo does not contain it.
- `release.Dockerfile` builds a release tarball and sha1 files, `FROM scratch` at the end (`release.Dockerfile:22-24`).
  It is not a runtime image: no entrypoint, no process, no server config.
- Build stages: Composer install with `--no-dev` (`release.Dockerfile:8-9`), frontend `npm ci && npm run build && npm run release` (`:18`).

### 2.1 Runtime dependencies the cloud needs (from code)
| Dependency | Config key / default | Evidence |
| --- | --- | --- |
| Relational DB (MariaDB/MySQL) | `DATABASE_HOST`, `DATABASE_NAME`, `DATABASE_USER`, `DATABASE_PASSWORD` | `config/packages/doctrine.yaml:18`, `:31` (`%env(DATABASE_NAME)%`) |
| Time-series DB for measurement logs (TimescaleDB/Postgres) | `DATABASE_TSDB_URL` (default empty string); `DATABASE_FOR_LOGS` | `config/packages/doctrine.yaml:6`, `:40-41`; `.env.test:10` (`DATABASE_FOR_LOGS=mariadb`) |
| Device server control socket | `supla.server_socket` = `/var/run/supla/supla-server-ctrl.sock` | `config/packages/supla.yaml:4`; `src/Supla/SuplaServerReal.php:27-31` (`stream_socket_client('unix://'...)`) |
| Device server TLS and TCP ports probed at startup | `tls://<host>:2016`, `<host>:2015` | `src/Supla/SuplaServerReal.php:60-72` |
| Autodiscover HTTP | `SUPLA_AUTODISCOVER_URL` default `https://autodiscover.supla.org` | `config/packages/supla.yaml:17` |
| Mailer | `MAILER_DSN` (dev default `null://null`) | `.env:36` |
| Messenger | `MESSENGER_TRANSPORT_DSN=doctrine://default?auto_setup=0` | `.env:32` |
| Locks | `LOCK_DSN=flock` | `.env:42` |
| Cyclic jobs | `supla:dispatch-cyclic-tasks` and ~20 `supla:cyclic:*` / `supla:clean:*` commands | `src/Command/Cyclic/DispatchCyclicTasksCommand.php:27`, others listed in `src/Command/Cyclic/` |

Socket and port location: the PHP process must see the socket file, so the cloud and the device server need a shared
path or volume. This is an inference from `SuplaServerReal.php:31` (a filesystem Unix socket). No compose file in
this repo sets that up.

Cyclic jobs: no scheduler, cron file, or container in this repo references `supla:dispatch-cyclic-tasks` (grep of
`src/`, `config/`, `bin/`, `composer.json`, README and Development docs for `scheduler|cron`: only schedule-domain
hits). Who runs them is not determined here; the external category should confirm from `supla-docker`.

### 2.2 Environment variables with defaults (cloud)
| Variable | Default | Evidence |
| --- | --- | --- |
| `SUPLA_HOST_ADDRESS` | none (required) | `config/packages/supla.yaml:9`; `.env:9` = `localhost:8008`; `.env.test:6` = `supla.local` |
| `SUPLA_PROTOCOL` | `https` | `config/packages/supla.yaml:19`; `.env.e2e:9` = `http` |
| `SUPLA_ADMIN_EMAIL` | none | `config/services.yaml:114`; `.env:8` |
| `SUPLA_MAILER_FROM` | none | `config/packages/supla.yaml:10`; `.env:10` |
| `SUPLA_ACT_AS_BROKER_CLOUD` | `false` | `config/packages/supla.yaml:14` |
| `SUPLA_AUTODISCOVER_URL` | `https://autodiscover.supla.org` | `config/packages/supla.yaml:17` |
| `SUPLA_ACCOUNTS_REGISTRATION_ENABLED` | `true` | `config/packages/supla.yaml:22` |
| `SUPLA_TOKEN_LIFETIME_WEBAPP` | `1200` | `config/packages/supla.yaml:23` |
| `SUPLA_API_RATE_LIMIT_*` | user `1000/3600`, global `320/60`, blocking `false` | `config/packages/supla.yaml:25-28` |
| `SUPLA_BRUTE_FORCE_AUTH_PREVENTION_ENABLED` | `true` (3 attempts, 1200 s) | `config/packages/supla.yaml:30`, `:54-57` |
| `SUPLA_STATE_WEBHOOKS_ONLY_FOR_PUBLIC_APPS` | `false` | `config/packages/supla.yaml:31` |
| `SUPLA_MQTT_BROKER_ENABLED` | `false` (host, port 8883, TLS true, integrated auth false) | `config/packages/supla.yaml:33-39` |
| `SUPLA_MEASUREMENT_LOGS_RETENTION_DAYS_*` | 180 (voltage aberrations), 90 (voltage, current, power) | `config/packages/supla.yaml:41-44` |
| `SUPLA_REQUIRE_COOKIE_POLICY_ACCEPTANCE`, `SUPLA_REQUIRE_REGULATIONS_ACCEPTANCE` | `true` | `config/packages/supla.yaml:20-21` |
| `SUPLA_OCR_ENABLED` | `false` (dev/test: enabled, URL `http://localhost:8044`) | `config/packages/supla.yaml:18`, `:106-108`, `:125-126` |
| `GOOGLE_RECAPTCHA_SITE_KEY`, `GOOGLE_RECAPTCHA_SECRET` | empty | `.env:15-16`, `config/services.yaml:7-8` |
| `CORS_ALLOW_ORIGIN` | `^https?://(localhost|127\.0\.0\.1)(:[0-9]+)?$` | `config/services.yaml:9`, `.env:20` |
| `APP_SECRET` | dev value committed in `.env` | `.env:25` |

Note: `.env` and `.env.test`, `.env.e2e`, `.env.dev` are tracked by git (`git ls-files` lists all four). `.env:25`
contains an `APP_SECRET` value in a tracked file.

Forced-by-environment behaviour: `SUPLA_HOST_ADDRESS` is also used to build `supla.url` (`config/packages/supla.yaml:5-7`)
and to replace the host in the served OpenAPI yaml (`src/Controller/DefaultController.php:76-78`).

### 2.3 Service wiring by environment
- Default service bindings: `SuplaServer` and `SuplaAutodiscover` are the MOCKS (`config/services.yaml:175-176`).
- Production: real device server and real Autodiscover (`config/services.yaml:353-356`, `when@prod`).
- `when@adreal` (`:358-360`) rebinds only Autodiscover to the real class.
- Consequence: in dev, test, and e2e environments the device server is not contacted. Connection status is generated
  (section 4.2).

---

## 3. Test harness

### 3.1 Suites (`phpunit.dist.xml`)
- `unit`: `tests/` excluding `tests/Integration` (`phpunit.dist.xml:25-28`).
- `integration`: `tests/Integration` excluding `Controller` and `MeasurementLogs` (`:29-33`).
- `api`: `tests/Integration/Controller` (`:34-36`).
- `measurement_logs`: `tests/Integration/MeasurementLogs` (`:37-39`).
- Excluded group: `AutodiscoverIntegrationTest` (`:41-45`).
- Counts (file count from `find`): `tests/` has 182 PHP files, `tests/Integration/` 108, `tests/Integration/Controller/` 25
  test classes, `tests/Controller/Api/` 1 (`ClientAppControllerTest.php`, mock-based unit test, `:32-60`).

### 3.2 How a test harness spins up the cloud
`tests/Integration/IntegrationTestCase.php` (extends Symfony `WebTestCase`):
- Per PHP process, once (guard constant `INTEGRATION_TESTS_BOOTSTRAPPED`): `doctrine:database:drop --if-exists --force`,
  `doctrine:database:create --if-not-exists`, `messenger:setup-transports` (`:57-62`).
- Per test: `prepareIntegrationTest()` resets `TestTimeProvider`, `TestMailerTransport`, `SuplaServerMock::$executedCommands`,
  `SuplaAutodiscoverMock::clear()` (`:46-52`), creates a client (`:53`), then `clearDatabase()` (`:63`).
- `clearDatabase()` drops and recreates the schema for default and logs connections and runs
  `supla:initialize:create-sql-procedures-and-views` and `supla:initialize:create-webapp-client` (`:71-77`),
  then `initializeDatabaseForTests()` (hook, `:109-110`). Fixture state is cached per test class and restored
  (`:66-89`, `:90-100`).
- Post-test checks: any unused mocked response fails the test (`:154-170`).

Mocks used (default in test):
- `SuplaServerMock` (`services.yaml:175`), records every command in `SuplaServerMock::$executedCommands`
  (`src/Supla/SuplaServerMock.php:68-71`); `GET-STATUS` always returns `OK` (`:105-106`).
- `SuplaAutodiscoverMock` (`services.yaml:176`).
- `TestSuplaHttpClient`, `TestMailerTransport`, `TestTimeProvider` (`IntegrationTestCase.php:24-26`).

Authentication in tests:
- A fixture access token whose string is `base64(username)`, client = webapp client, expiry 2035-01-01
  (`tests/Integration/Traits/UserFixtures.php:55-64`, token at `:62`, expiry at `:61`).
- The helper sends `Authorization: Bearer base64(username)` (`tests/Integration/Traits/SuplaApiHelper.php:41-47`).
  Works only because the fixture token has that string; this is a test shortcut, not a production token path.
- Real token path is available too: `POST /api/webapp-tokens` (`SuplaApiHelper.php:30-39`, helper `authenticate()`).

Client: `tests/Integration/TestClient.php` (extends `KernelBrowser`), with `apiRequest()` setting JSON headers and
`HTTP_X_ACCEPT_VERSION`, plus `apiRequestV22()` ... `apiRequestV3()` (`:8-45`). Responses decoded by `getResponseBody()` (`:47-49`).

Test databases (`config/packages/doctrine.yaml:85-95`): every connection gets suffix `_test` (`default`, `logs_mariadb`,
`logs_tsdb`). e2e environment suffix is `_e2e` (`:96-100`).

### 3.3 CI pipeline (`.drone.yml`, Drone, not GitHub Actions)
Steps in order (line of `- name:`):
- `install-frontend`, `build-frontend`, `lint-frontend`, `audit-frontend`, `test-frontend-unit` (`:22-56`).
- `install-backend` (`:58-63`), `lint-backend` (`:65-69`), `backend-unit-tests` (`:71-75`).
- `api-tests` (`:77-84`): `sh bin/write-ci-env.sh`, wait for MariaDB, `rm -fr var/cache/test`, `phpunit --testsuite api`.
- `measurement-logs-mariadb` (`:86-93`), `measurement-logs-tsdb` (`:95-103`, appends `DATABASE_TSDB_URL` for host `tsdb`).
- `integration-tests` (`:105-112`).
- `test-e2e` (`:114-132`): Cypress base image, PHP 8.4 installed from packages.sury.org, Symfony CLI, `sh bin/write-ci-env.sh .env.e2e.local`, `npm run test:e2e:ci`.
- `test-e2e-nightly` (`:134-144`, cron only), `dump-logs`, `notify` (rocket chat, `:159-174`).
- Services: `database` = `mariadb:12.2.2`, `MYSQL_DATABASE: supla_test`, user `drone`/`drone` (`:176-182`); `tsdb` = `timescale/timescaledb:2.20.1-pg17`, `POSTGRES_DB: supla_test` (`:183-187`).

`bin/write-ci-env.sh` writes `DATABASE_HOST` (default `database`), `DATABASE_PORT=3306`, `DATABASE_NAME=supla_test`,
`DATABASE_USER=root`, `DATABASE_PASSWORD=drone` into `.env.test.local` (`bin/write-ci-env.sh:18-24` heredoc).
`bin/wait-for-service.sh` probes MariaDB or Postgres via PHP PDO, default 60 s timeout (`bin/wait-for-service.sh:1-10`).

Local reproduction per `AGENTS.md:14-27`: `./vendor/bin/phpunit --testsuite unit|integration|api|measurement_logs`, after
clearing `var/cache/test`. CI writes `.env.test.local` first.

### 3.4 Live cloud for e2e and manual testing (reusable as an integration target)
- `frontend/package.json:14-17`: `test:e2e:ci` starts the backend with `symfony server:start --no-tls --port=8008`
  and `APP_ENV=e2e`, waits for `http://localhost:8008/api/server-info`, then runs Cypress specs
  (`tests/e2e/specs/stubbed/*.js`, `tests/e2e/specs/fullstack/*.js`).
- `frontend/cypress.config.js:14`: base URL `http://localhost:25787` for interactive runs.
- `AGENTS.md:17`: frontend dev server on `http://localhost:25787`, proxied to backend on `127.0.0.1:8008`.
- Dev fixtures: `php bin/console supla:dev:dropAndLoadFixtures -e dev` (`src/Command/Dev/InitializeAndLoadFixturesCommand.php:32`,
  documented at `Development.md:82-83`). Accounts: `user@supla.org` / `pass` (`src/DataFixtures/UsersFixture.php:50-55`),
  `supler@supla.org` / `pass` (`:73-78`).
- Dev OAuth client creation: `supla:dev:create-client` (`src/Command/OAuthCreateClientCommand.php:19`, grant type
  auth-code only at `:37`).

What a live e2e/dev cloud gives: real HTTP surface, real DB schema from migrations/Doctrine, real OAuth endpoints and
token storage.

What it does not give:
- Device behaviour. Device server is mocked in dev/test/e2e (`services.yaml:175`, `when@prod` at `:353-356`).
- Connection status: `IS-CHANNEL-CONNECTED` returns `CONNECTED` for 100% of channels in test and e2e, and 99% in dev
  (`src/Supla/SuplaServerMock.php:84-104`; `$isTests` at `:84`). Other responses in dev are random via Faker.
- Action effects: device commands are recorded, not sent (`src/Supla/SuplaServerMock.php:68-71`).
- Push delivery and MQTT broker: not present.

### 3.5 Development instructions in repo (status)
- `Development.md:7-11` says the dev setup installs Cloud only with a mocked device server. Consistent with code.
- `Development.md:61-63` says configuration is in `app/config/parameters.yml`. Directory `app/` does not exist; config
  lives in `config/` (see `ls` of repo root). Stale.
- `Development.md:93` runs `php -S 127.0.0.1:8008 -t web web/router.php`. `web/` does not exist; the public directory is
  `public/` (AGENTS.md:5 says `public/index.php`). Stale.
- `Development.md:105` gives frontend URL `http://localhost:8080`. `AGENTS.md:17` and `frontend/cypress.config.js:14`
  give `25787`. Inconsistent.
- `composer.json:94` runs `phpunit -c app --testdox`. Stale (no `app/`).

---

## 4. Gaps and open items (cloud side)

- The composition that runs the cloud together with the device server, scheduler, MQTT, and Autodiscover is not in this
  repo. It is referenced as `supla-docker` (`README.md:38-50`). External category.
- Who runs `supla:dispatch-cyclic-tasks` in production: not determined here.
- Whether the device server and the cloud share the socket by volume or host: not determined here (`SuplaServerReal.php:31`).
- Test suites were not executed (no PHP, no `vendor/`). Pass/fail status of the existing suites is unknown.
- Frontend e2e fixture seeding for `e2e` environment: not traced beyond `frontend/package.json:16`.

---

## Declarative Conclusions

| # | Claim | Speaker | Timestamp | Supporting Reasons (quoted) | Unsupported? |
| --- | --- | --- | --- | --- | --- |
| 1 | `[DECLARATIVE: Development.md:7-11]` "installs **SUPLA Cloud only**, without the device communication server ... By default, the development environment uses a **mocked supla-server** for local testing." | Repo docs (undated) | not stated | Default bindings `SuplaServer` to `SuplaServerMock` (`config/services.yaml:175`); real only in `when@prod` (`:355`). | No (supported). |
| 2 | `[DECLARATIVE: Development.md:10-11]` "Managing real devices using SUPLA Cloud alone is not possible." | Repo docs | not stated | Device communication is over the device-server socket (`src/Supla/SuplaServerReal.php:27-31`), which is not part of this repo. | No (supported, reasoning from code). |
| 3 | `[DECLARATIVE: Development.md:61-63]` Configuration is in `app/config/parameters.yml` | Repo docs | not stated | Directory `app/` absent; config in `config/` (`config/packages/*.yaml`). | Yes (contradicted). |
| 4 | `[DECLARATIVE: Development.md:93]` `php -S 127.0.0.1:8008 -t web web/router.php` | Repo docs | not stated | No `web/` directory; `public/` holds `index.php` (`AGENTS.md:5`). | Yes (contradicted). |
| 5 | `[DECLARATIVE: composer.json:94]` `phpunit -c app --testdox` runs tests | Repo config | not stated | `app/` directory absent; `phpunit.dist.xml` at root (`phpunit.dist.xml:6` bootstrap `tests/bootstrap.php`). | Yes (contradicted). |
| 6 | `[DECLARATIVE: bin/write-ci-env.sh:4-6]` "Drone's pipeline-level and step-level `environment:` blocks do not propagate reliably ... (verified empirically — both shell `$DATABASE_HOST` and PHP `getenv()` return empty)" in image `ci-php8.2` | Repo script author | not stated | No artifact (log, run ID) cited. The pipeline now uses `ci-php8.4` (`.drone.yml:59`), so the claim refers to an earlier setup. | Stated without justification (empirical claim with no evidence attached; image version drifted). |
| 7 | `[DECLARATIVE: README.md:50]` "This repository is not intended to be used directly for production deployments." | Repo README | not stated | No justification in this repo; `release.Dockerfile` builds only a tarball (`:22-24`), consistent with the claim. | Stated without justification in this repo. |
| 8 | `[DECLARATIVE: README.md:45-48]` `supla-docker` "provides ... a complete set of SUPLA services" | Repo README | not stated | External repository; not checked here. | Unsupported in this repo (external claim, to be checked by external category). |
| 9 | `[DECLARATIVE: AGENTS.md:25-27]` "CI waits for MariaDB/Postgres with `bin/wait-for-service.sh`" | Repo agent notes | not stated | `.drone.yml:82`, `:91`, `:101-102`, `:110` call `bin/wait-for-service.sh`. | No (supported). |

## Rejected Information

| # | Information | Source | Rejection Reason | Re-include If |
| --- | --- | --- | --- | --- |
| 1 | Frontend unit and e2e test internals (Vitest, Cypress specs, lint and format steps) | `.drone.yml:22-56`, `frontend/` | Web UI tests, not API or mobile | Web UI or cross-stack e2e is in scope |
| 2 | Measurement-log TimescaleDB SQL procedures and views, `CreateTsdbSqlProceduresAndViewsInitializationCommand` | `src/Command/Initialization/`, `migrations/` | Storage internals; the REST history contract is in the API findings | Time-series storage design is in scope |
| 3 | Doctrine migrations folders (`migrations/mariadb/`, `migrations/tsdb/`) | `migrations/` | Schema history, not runtime contract | Schema migration plan is in scope |
| 4 | Cyclic maintenance commands (retention, cleanup, energy price, OCR keys, ESP updates) | `src/Command/Cyclic/*.php` | Operator concerns; only the existence of the scheduler dependency matters here | Ops design is in scope |
| 5 | Monolog logging configuration | `config/packages/monolog.yaml` | Not a runtime contract; not read in detail | Observability design is in scope |
| 6 | `.idea/` project settings, `.github/` templates, `opencode.json`, `rector.php`, `phpstan.dist.neon`, `phpcs.xml.dist` | repo root | Tooling, not runtime | Static-analysis gate design |
| 7 | Frontend build artifacts and `public/dist` | `public/`, `frontend/` | Build output, must not be edited (AGENTS.md:33) | Frontend packaging in scope |
| 8 | Dependabot and issue templates | `.github/` | Process only | Contribution process in scope |
| 9 | `docs/agents/domain.md` pointers to non-existent `GLOSSARY.md` and `docs/adr/` | `docs/agents/domain.md` | Not a runtime fact; files absent | ADR or glossary process adopted |

## Actor Relevance

Plan defines actors as Supla ecosystem roles (`planning/research-plan.md`, Actors section): mobile client, Supla Cloud
(REST + server), device/gateway. Operator (the engineer) is named in the plan as author/operator.

| Actor | Relevance | Key Takeaway |
| --- | --- | --- |
| Mobile client | Medium | Only a live cloud or the test harness (`IntegrationTestCase.php`) serves its REST calls; no mobile-side test target is shipped |
| Supla Cloud (REST + server) | High | Runtime needs MariaDB, TimescaleDB, device-server socket, Autodiscover URL; compose in repo covers DBs only |
| Device/gateway | Medium | Device-server is mocked in dev/test/e2e, so integration tests cannot observe real device state; real behaviour needs the device server (core-protocol and external categories) |
| Operator (engineer) | High | Dev compose override is invalid as written (section 1.1); docker-compose versions drift from CI (section 1.2) |
