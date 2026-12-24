# Research sources: self-hosted Supla on AWS

Roots: `S` = `/home/lsawicki/Projects/CDV/supla/` (read-only), `O` = `/home/lsawicki/Projects/CDV/ostoja/`.
Checkouts on 2026-12-24: supla-cloud `099f50f73` (2026-10-20), supla-core `8cd3bbff3` (2026-06-20, tag v26.06),
supla-android `a206dd38` (2026-11-02), supla-ios `05bd9617` (2026-11-02).

"Reached" means an HTTP 200 (or a page read) on 2026-12-24; the content was not studied. Methodology:
`/home/lsawicki/Projects/WizzDev/wizzdev-claude-plugins/plugins/wizzdev-sdd/skills/wizzdev-research/references/research-methodologies.md`.

## Shared (documentation)
- `O/docs/sdd/research/2026-11-11-mobile-app-foundation/research.md` (K9-K11, C6, C11) and, in its
  `analysis/findings/`, `core-server-components.md`, `core-device-registration-switchover.md`,
  `suplaext-public-docs.md`, `cloudrest-docker-tests.md`, `cloudrest-auth.md`, `core-client-registration.md`
- `O/docs/sdd/psp.md`, `O/docs/roadmap.md`

## 1. stack
Codebase and configuration
- `S/supla-cloud/docker-compose.yml`, `compose.override.yaml` (development stack), `release.Dockerfile`
- `S/supla-cloud/config/packages/supla.yaml` (control socket, settings), `doctrine.yaml`, `messenger.yaml`,
  `mailer.yaml`; `migrations/`
- `S/supla-core/supla-server/src/svrcfg.c` (server configuration keys), `supla-scheduler/`,
  `extras/docker/docker-compose.yml`, `extras/docker/Dockerfile*`

External
- https://github.com/SUPLA/supla-docker (reached); raw `docker-compose.yml` and `.env.default` on `master` (reached);
  `docker-compose.standalone.yml`, `docker-compose.proxy.yml`, `supla.sh`, `docs/`, `ssl/`
- https://github.com/SUPLA/supla-docker/wiki/Environment-variables (named in `.env.default`; not checked)
- Docker Hub `supla/supla-cloud`, `supla/supla-server` (tags, architectures; not checked)

## 2. aws-hosting
Documentation
- `O/docs/sdd/research/2026-11-12-ci-aws-runner/planning/research-brief.md` (brief only, no findings)

External
- https://aws.amazon.com/lightsail/pricing/ (reached; bundle table readable, region of the prices to confirm)
- https://aws.amazon.com/vpc/pricing/ (reached; public IPv4 price)
- https://aws.amazon.com/ec2/pricing/on-demand/ and https://aws.amazon.com/ebs/pricing/ (reached; tables may be
  script-rendered and unreadable)
- Public price list files, no account:
  `https://pricing.us-east-1.amazonaws.com/offers/v1.0/aws/AmazonEC2/current/eu-north-1/index.json` (reached; large),
  `.../AmazonEC2/current/eu-central-1/index.json`, `.../AmazonLightsail/current/index.json` (reached)
- AWS documentation on docs.aws.amazon.com: ECS task volumes and networking, Fargate, Lightsail, Network Load
  Balancer, data transfer, Route 53 pricing, Free Tier (not checked)

## 3. registration-move
Codebase
- `S/supla-cloud/src/Command/Autodiscover/` (register, fetch settings, rotate token)
- `S/supla-cloud/src/Supla/SuplaAutodiscover.php`, `SuplaAutodiscoverReal.php`
- `S/supla-cloud/src/Model/TargetSuplaCloud.php`, `TargetSuplaCloudRequestForwarder.php`, `LocalSuplaCloud.php`
- `S/supla-cloud/src/Controller/OAuth/`, `src/Command/User/`, `config/packages/supla.yaml`
- `S/supla-android/app/src/main/java/`, `S/supla-ios/SUPLA/` (how the apps find a user's server)
- `S/supla-core/supla-server/src/` (registration, `device/`, `client/`)

External
- https://github.com/SUPLA/supla-cloud/wiki (reached)
- https://github.com/SUPLA/supla-cloud/wiki/OAuth-SUPLA-Broker-workflow (reached)
- https://supla.org/get-started/integrate-and-build (seen in search results; says a private instance may lack some
  external services)
- https://forum.supla.org/ (403 to an automated request; lower evidence)

## 4. network-tls
Codebase and configuration
- `S/supla-core/supla-server/src/svrcfg.c`, `accept_loop.cpp`, `conn/`
- `S/supla-cloud/config/packages/security.yaml`, `supla.yaml`, `google_recaptcha.yaml`,
  `src/EventListener/ApiRateLimit/`, `src/Model/Audit/`, `SECURITY.md`
- `S/supla-android/app/src/main/` (certificate checks, bundled CA), `S/supla-ios/SUPLA/`
- `O/apps/mobile/assets/certs/supla_org_ca.crt` (subject and dates only), `O/docs/adr/0021-*.md`

External
- https://github.com/SUPLA/supla-docker (`ssl/`, `supla.sh`, proxy variant)
- https://github.com/SUPLA/supla-device (certificate checking in the device library)
- https://letsencrypt.org/docs/ (not checked); the documentation of whatever tool `supla-docker` or self-hosters use
- https://github.com/SUPLA/supla-cloud/security (advisories; not checked)

## 5. virtual-devices
Codebase and configuration
- `S/supla-core/supla-dev/README.md`, `supla-dev/src/devcfg.c` (channel types), `devconnection.c`, `ipcctrl.cpp`,
  `channel-io.c`; `supla-dev/Release/supla.cfg.sample`
- `S/supla-core/supla-console-client/`
- `S/supla-core/supla-server/src/` (MQTT)
- `S/supla-cloud/src/Model/VirtualChannel/`, `src/Enums/VirtualChannelType.php`, `src/Controller/Api/ChannelController.php`
  (virtual channel creation, about line 750)

External
- https://github.com/SUPLA/supla-device (reached): `docs/quickstart/sd4linux.md`,
  `extras/docker/supla_device_4_linux/`, `extras/examples/linux` (reached)
- `supla-virtual-device`: named in the brief, **not confirmed**. It is not in the local `supla-core` checkout and a
  web search on 2026-12-24 found no such repository. It may live on another branch or in another repository.

## 6. operation
Codebase and configuration
- `S/supla-cloud/migrations/`, `src/Command/Initialization/`, `src/Command/Cyclic/`, `src/Migrations/`,
  `bin/`, `src/EventListener/UnavailableInMaintenance*.php`, `config/packages/doctrine_migrations.yaml`,
  `config/doctrine-migrations-tsdb.php`
- `S/supla-core/extras/`

External
- https://github.com/SUPLA/supla-docker (README, `supla.sh`, issues)
- https://github.com/SUPLA/supla-cloud/releases and issues; https://github.com/SUPLA/supla-core/releases
- https://forum.supla.org/ (403 to an automated request; search result snippets only)
- MariaDB and TimescaleDB backup documentation

## 7. ostoja-assumptions (local only)
Codebase
- `O/apps/mobile/lib/use_cases/decode_cloud_account.dart`, `sign_in_with_password.dart`,
  `register_live_updates.dart`, `unlock_management.dart`
- `O/apps/mobile/lib/entry/config/app.dart`, `main.dart`, `main_web.dart`
- `O/apps/mobile/lib/entry/adapters/srpc/supla_srpc_client.dart`, `supla_cloud_rest_client.dart`,
  `supla_password_sign_in_client.dart`, `web/proxy_routing_client.dart`
- `O/apps/mobile/lib/entry/flutter/sign_in/`
- `O/apps/proxy/lib/domain/cloud_host_rule.dart`, `use_cases/route_request.dart`, `bin/proxy.dart`
- `O/apps/mobile/test/live/`, `O/apps/mobile/test/unit/entry/supla_ca_asset_test.dart`,
  `O/apps/proxy/test/`, `O/packages/supla_fake_cloud/`
- `S/supla-cloud/src/Controller/Api/`, `src/Model/ApiVersions.php` (what a given version serves)

Configuration
- `O/justfile`, `O/apps/mobile/pubspec.yaml`, `O/apps/mobile/android/app/src/`, `O/apps/mobile/web/index.html`

Documentation
- ADRs in `O/docs/adr/`: 0002, 0015, 0021, 0022, 0023, 0024
- `O/docs/sdd/design/email-sign-in.md`, `cloud-proxy.md`, `web-build.md`, `live-updates.md`, `management-token.md`
  and their `threats/` files; `O/docs/development-setup.md`
