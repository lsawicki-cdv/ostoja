# Design — own-server-stack

Status: approved
Approved-by: Łukasz Sawicki · 2026-12-24
Reads: docs/sdd/psp.md, docs/roadmap.md, docs/sdd/research/2026-12-24-self-hosted-supla/research.md,
docs/sdd/research/2026-12-24-self-hosted-supla/work-breakdown.md, docs/sdd/spikes/self-hosted-supla-local-trial.md,
docs/adr/0001-monorepo-layout-with-root-justfile.md, docs/adr/0006-github-actions-ci-emulator-suite-local.md,
docs/adr/0024-read-scopes-in-pat-password-unlock-for-management-writes.md

## 1. Problem

The engineer wants an own Supla server (M8). The official package, `supla-docker`, is not ready for a public address
as it comes (research K4, K5, K7; local trial): a fresh install with its default database fails, image versions float,
the clear-text port 2015 is published, anyone can create an account, the website certificate is self-made and never
renewed, and the device server can stop for good while its container looks healthy.

## 2. Goals and non-goals

Goals:

- **G1: one configuration, repeatable.** The repository holds everything needed to start the server except its secrets
  and its domain. Every image is pinned by version and digest, so two starts give the same server.
- **G2: only the needed ports.** Published: 443 and 80 (redirect and certificate checks) for the website, and 2016 for
  devices and apps. Never 2015 or the database.
- **G3: trusted website certificate.** Obtained and renewed without anyone's action.
- **G4: safe defaults.** Sign-up is off. The lock after three wrong passwords counts each visitor's own address, so a
  stranger cannot lock the owner out.
- **G5: starts in any order.** After a cold start or a reboot of the host the device server and the scheduler come up
  whatever the order, and a dead one shows as unhealthy.
- **G6: e-mail.** The server sends its mail through an SMTP service given in the private settings.
- **G7: proved locally.** One command starts the stack on a developer's computer with made-up data, checks G2 to G6 and
  removes everything it started. It does not reach Supla or disturb another Supla installation on the computer.

Non-goals:

- AWS, DNS, administration access, monitoring and alarms (`own-server-aws`); backup and restore (`own-server-backup`).
- The certificate on port 2016: this package keeps the one the server makes itself. `own-server-live-updates` decides.
- Virtual devices, any change to the app, the web build against this server (CORS).
- Registration with Supla, an MQTT broker, TimescaleDB.
- Choosing the mail service; the engineer picks it with the host.

> Superseded by own-server-aws design §11 · 2026-12-24: backup and restore are part of `own-server-aws`; there is no
> package `own-server-backup`.

## 3. Constraints

- The stack is cloud 26.11.02, server 26.11.01 and MariaDB. The two Supla versions change only together: the server
  starts only with the exact database schema (research K1).
- MariaDB 11.8 is the long-term support version that worked in the trial. `DATABASE_VERSION` needs the full number.
- Cloud and server share a Unix socket, so they run on one host.
- About 520 MiB at peak in the trial, on a host with 2 GB.
- The repository is public. No domain, address, e-mail or secret of the real server is committed.
- Supla's cloud knows no trusted proxies. Behind a proxy it takes the proxy's address for every visitor, and the
  sign-in lock counts by e-mail and address. The lock does not count IPv6 visitors at all (`AuditEntryBuilder` stores
  only IPv4).
- Supla's images are used unchanged. No file of `supla-docker` is copied.

## 4. Options considered

Website certificate (the engineer chose A on 2026-12-24):

| Option | For | Against |
| --- | --- | --- |
| **A. Caddy in front (chosen)** | Gets and renews the certificate itself; a few lines of configuration; also redirects port 80 | One more container; needs one Apache setting so that Supla sees the visitor's address |
| B. Supla's Apache with an ACME client | No proxy, real addresses as they are | A second tool, a schedule and an Apache reload; a failure shows only when the certificate expires |
| C. Nginx Proxy Manager, as Supla's guide shows | Documented by Supla | The same address problem; an admin website to protect; settings made by clicking, not in the repository |

Base of the configuration:

| Option | For | Against |
| --- | --- | --- |
| **A. Own compose file with Supla's official images (chosen)** | Holds exactly what is needed; reviewable; pins everything | We follow changes of `supla-docker` ourselves at each upgrade |
| B. `supla-docker` as a submodule with an override file | Follows upstream | Its `supla.sh` and defaults are what fails here (database, backup, floating versions); it hands every setting, the database password included, to every container |

## 5. Chosen design

### 5.1 Files

All under `server/stack/`:

| File | Holds |
| --- | --- |
| `compose.yml` | The four services, networks, volumes, pins, health checks, log limits |
| `Caddyfile` | The one website: the server's domain, forwarded to the cloud |
| `apache-proxy.conf` | Takes the visitor's address and the https flag from Caddy (§5.3) |
| `supervisord-server.conf` | Starts the device server and the scheduler, and keeps retrying |
| `.env.example` | Every setting with a placeholder and one line of explanation |
| `new-env.sh` | Writes `.env` (mode 600) with random secrets; refuses to overwrite one |
| `README.md` | Start, first account, closing the registration windows, upgrade order |
| `test/` | `run.sh`, a compose override and the checks (§8) |

`server/stack/.env` is in `.gitignore`.

### 5.2 Services

| Service | Image | Published | Notes |
| --- | --- | --- | --- |
| `caddy` | `caddy` 2, pinned | 80/tcp, 443/tcp | Certificates in a volume; no HTTP/3, so no UDP port; admin API stays inside the container |
| `supla-cloud` | `supla/supla-cloud:26.11.02` | none | `SUPLA_HOST_ADDRESS`, `DATABASE_VERSION=mariadb-11.8.10` (fixed in `compose.yml`, changed together with the database image), `SUPLA_ACCOUNTS_REGISTRATION_ENABLED=false`, mail settings; `SUPLA_PROTOCOL` and `SUPLA_URL` stay unset, so every address Supla builds is `https://<domain>` |
| `supla-db` | `mariadb:11.8.10` | none | Root password random, in `.env`, given to this container only, and root may sign in from inside it only; the `supla` user has its own |
| `supla-server` | `supla/supla-server:26.11.01` | 2016/tcp | 2015 stays inside; `SUPLA_HOST_ADDRESS` as for the cloud |

- Networks: `web` holds only `caddy` and `supla-cloud`; `data` holds the cloud, the database and the server. The subnet
  of `web` is the setting `WEB_SUBNET`, by default `10.231.40.0/24`, outside the ranges Docker picks from by
  itself. Compose and Apache both read it, so it is written once. If the range is taken, Docker refuses to start and
  names the overlap; the operator sets another one.
- Each service gets only the variables it uses. The mail password goes to the cloud only, the database password to the
  database, the cloud and the server.
- Data in named volumes: database, cloud files, cloud logs, website certificate files, the 2016 certificate, the shared
  socket. Named volumes let `own-server-backup` find them by name.
- Container logs: 10 MB, three files each.

> Superseded by own-server-aws design §11 · 2026-12-24: the snapshots hold all volumes of the data disk; nothing looks
> them up by name.

### 5.3 Website and visitor addresses

Caddy answers for the one domain in `SUPLA_HOST_ADDRESS`, gets its certificate from a public authority, redirects port
80 and forwards to the cloud over `web`. It replaces any `X-Forwarded-For` and `X-Forwarded-Proto` that the visitor sent
with the real values. For a name ending in `.localhost` Caddy uses its own local authority, so the local test needs no
other setting.

`apache-proxy.conf` is mounted into the cloud and does two things:

- `mod_remoteip` with `RemoteIPHeader X-Forwarded-For` and `RemoteIPInternalProxy ${WEB_SUBNET}`: Supla's lock and audit
  entries see the visitor. `RemoteIPInternalProxy` is used because `RemoteIPTrustedProxy` ignores private visitor
  addresses, which the local test has.
- `SetEnvIf X-Forwarded-Proto "^https$" HTTPS=on`: Supla knows that the visitor came over https. So its default
  `SUPLA_PROTOCOL=https` can stay, its sign-in cookie is marked secure, and the links in mail that cron sends start with
  `https://`. Cron does not see the container's variables, so a separate `SUPLA_URL` would not reach it.

Both were tried in the released cloud image on 2026-12-24 with a small test page: address and https flag came through.

The domain gets an IPv4 record only. With IPv6 the sign-in lock would not count (§3).

### 5.4 Start order and health

- `supla-server` waits for a healthy cloud, and the cloud for a healthy database (`depends_on`). Compose applies this
  only when it starts the containers; after a reboot Docker starts them in any order.
- For that case `supervisord-server.conf` replaces the image's file: the same two programs, `autorestart`, and enough
  retries to last about half an hour instead of a few seconds.
- Health checks: the database with the image's own script, the cloud with a request to its website
  that carries `X-Forwarded-Proto: https` and must get 200 (without the header Supla may answer with a redirect), the
  server with a check, in plain `bash`, that both programs run and port 2016 accepts a connection.
- All services restart unless stopped. A container that Docker reports as unhealthy is not restarted by Docker;
  watching it belongs to `own-server-aws`.

### 5.5 Settings and first start

`new-env.sh <domain>` creates `.env` with the required settings: `SUPLA_HOST_ADDRESS`, `DATABASE_PASSWORD`,
`DATABASE_ROOT_PASSWORD` and `APP_SECRET`. The operator adds `MAILER_DSN` (`smtp://`, with the user name and password
URL-encoded) and `SUPLA_MAILER_FROM`, then runs `docker compose up -d`. A missing required setting stops compose
with its name (`${VAR:?}`). `MAILER_DSN` may be left out: it defaults to `null://null`, and no mail is sent. Once it is
set, `SUPLA_MAILER_FROM` is required too.

> Superseded by own-server-aws design §11 · 2026-12-24: `SUPLA_MAILER_FROM` may be left out; the sender is then
> `supla@<the server's domain>`.

The account is created on the host with `supla:user:create`, which asks for the password, so it never lands in the
shell history. After the first devices and apps are connected, the README tells the operator to close both registration
windows on Supla's website. They are open for a week by default, and while one is open, an unknown device or app is
accepted on the account's e-mail address alone.

### 5.6 Commands and CI

- `just server-check`: `docker compose config` with the example settings, and `caddy validate`. Seconds.
- `just server-test`: the full local proof (§8). About two minutes with the images present.
- `.github/workflows/server.yml` runs both on a push that changes `server/`, the workflow or the `justfile`.
  `just check` and `ci.yml` stay as they are, so app work waits for it only when it changes the `justfile`.

### 5.7 Errors

| Case | Behaviour |
| --- | --- |
| Certificate cannot be obtained (DNS, port 80 closed) | Caddy retries by itself; the website stays unreachable over https; port 2016 is not affected |
| Database not ready | Cloud restarts, server and scheduler retry; both recover without help |
| Schema and server version differ | The server keeps failing and shows unhealthy; the upgrade order in the README avoids it |
| Mail service refuses or is slow, password reset | Supla sends this mail inside the web request, so the request itself fails or waits; the user tries again |
| Mail service refuses, warnings (failed sign-in, new device or app) | Supla queues them in its database; cron sends them within a minute, retries a few times and then drops them. Sign-in and devices are not affected |

ADRs: [ADR-0025](../../adr/0025-own-supla-server-from-official-images-behind-caddy.md) (accepted).

Diagrams (sources: the `.puml` files beside them):

![Containers](../diagrams/own-server-stack/containers.svg)

![Sign-in through Caddy](../diagrams/own-server-stack/sign-in.svg)

## 6. Architecture

The project follows approach B (Clean Architecture). This feature adds no application code: `server/stack/` holds
configuration, one shell script and a test script, outside every app layer, so there are no use cases, entities or
ports. Nothing in `apps/` or `packages/` changes, and nothing there depends on `server/`.

## 7. Security-relevant surface

- **Inputs from the internet:** 443 and 80 (Caddy, then Supla's cloud) and 2016 (Supla's server, directly).
- **Trust boundaries:** internet to Caddy; Caddy to the cloud over `web`, clear text inside one host; the `web` subnet
  as the only source of a visitor address; cloud to server over the socket, where control of the cloud means control of
  the server.
- **Secrets:** `.env` holds both database passwords, the application secret and the mail password. The volumes hold the
  private keys and all account data. None is committed; gitleaks runs on every commit.
- **Known gaps of the software that this package does not close:**
  - Password checks on 2016 have no lock (research K5), and the website's lock counts per address, so guesses from many
    addresses are not added up. Defence: a long random account password.
  - While a registration window is open, an unknown device or app is accepted on the account's e-mail alone. Defence:
    close both windows after connecting (§5.5).
  - Supla's request limits only write to the log. They stay that way: blocking would hold the
    whole account to 1000 requests an hour, which Ostoja's refresh every 10 s on a few phones and tabs could reach. A
    higher blocking limit is possible, but is not worth its upkeep for one household.
  - The device server accepts old TLS versions, and its 2016 certificate is self-made for a year and not renewed.
- **Outgoing:** certificate authority, SMTP service, and Supla: an unregistered server asks `autodiscover.supla.org`
  for push tokens every minute, and the cloud asks it for lists. Supla sees the server's address, no account data.
- **PSP:** the PSP's data table is still empty. This feature will hold account data, device identities, measurement
  history and access tokens, and is the project's first service meant for a public address. The Tech Lead records it.

## 8. Testing approach

`just server-test` uses its own project name, volumes and generated secrets, and a `.localhost` name. It publishes no
port at all: its networks have no internet access, and small client containers on an extra test network call Caddy, each
from its own address and with the name mapped to Caddy, since `.localhost` names otherwise mean the client itself. The
test sets its own `WEB_SUBNET`. A local mail catcher (Mailpit, pinned) stands in for the mail service. Everything is
removed on exit, also after a failure. The checks:

| Check | Proves |
| --- | --- |
| Cold start: all services healthy, on empty volumes | G1, G5 |
| The resolved `compose.yml` publishes exactly 80, 443 and 2016 | G2 |
| https with Caddy's local authority works, http redirects | G3 (the part that can be proved without a domain) |
| Sign-up answers 423; a created account signs in; `target_url` and a new token name the https address; the session cookie is marked secure | G4 |
| Three wrong passwords from one address lock that address; the owner at another address still signs in; a made-up `X-Forwarded-For` does not change the result | G4 |
| Cloud, database and server started in the wrong order, with the database held back for 30 s: all recover | G5 |
| A program that cannot start again (its file made not executable, then the process killed): the container turns unhealthy, once for the server and once for the scheduler | G5 |
| A password reset mail (sent in the web request) and an account deletion mail (sent through the queue and cron) arrive in the mail catcher, both with `https://` links | G6 |
| `new-env.sh` writes mode 600, random values, and refuses to overwrite | G1 |

Not provable locally: a certificate from the public authority and its renewal. `own-server-aws` checks the first; the
expiry watch there covers the second.

## 9. Open questions

None that block this package. Which mail service to use is decided in `own-server-aws`.

## 10. Behaviour changes and consequences

- CI: a push that changes `server/`, `.github/workflows/server.yml` or the `justfile` now starts a second workflow,
  which downloads about 2 GB of images. Pull requests with such changes have two results to wait for. Other pushes: no
  change.
- Development machine: `just server-check` and `just server-test` need Docker with the compose plugin, which no recipe
  needed so far. `just check`, `just ci` and the other recipes do not use it. The setup guide gets a section on it.

> Superseded by own-server-aws design §11 · 2026-12-24: such pull requests have more than two results to wait for; the
> server test on arm64 and the Terraform checks are added.

The app, the fake cloud, the web proxy and the live suite behave as before.

## 11. Effect on existing specs

| Artifact | Section | Statement | Kind | What holds now |
| --- | --- | --- | --- | --- |
| docs/sdd/design/mobile-app-foundation.md | 5.1 Repository layout | "ci.yml (push), ux.yml (manual)"; "check, ux, live, record-fixtures, setup-hooks"; the tree has no `server/` | stale | The tree also has `server/stack/`; `server.yml` runs on pushes that change the server's files or the `justfile`; the `justfile` also has `server-check` and `server-test` |
| docs/adr/0001-monorepo-layout-with-root-justfile.md | Decision | "Top-level directories by kind: `apps/` (Flutter apps; `apps/mobile` first), `packages/` (shared Dart packages), `cloud/` (Rust cloud, from M9), `devices/` (Rust devices, from M11)." | stale | `server/` also exists, for the configuration of the own Supla server (ADR, not annotated) |

`docs/roadmap.md` (M8 row, "Official `supla-docker`"), `CLAUDE.md` (commands) and `docs/sdd/pipeline-review.md` (CI
workflows) are living documents; this feature updates them.

## 12. Assumptions

- Cron's commands use the image's default `DATABASE_VERSION`, since cron does not see ours. In the trial they worked
  with MariaDB 11.8 and 12.2.
- Docker keeps the visitor's IPv4 address on published ports on the AWS host. `own-server-aws` verifies it.
- The images run on the host's processor type; only x86_64 was tried.
