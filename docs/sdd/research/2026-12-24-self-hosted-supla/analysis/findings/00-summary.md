# Summary of findings: self-hosted Supla on AWS (M8)

Research question (from `planning/research-brief.md`): what does it take to run the official Supla server stack on AWS
with a public address, use it from Ostoja with virtual devices, and keep it safe, maintained and affordable?

## Sources per category

Nothing was installed or run in any category.

| Category | File | Sources |
| --- | --- | --- |
| Stack | `stack.md` | supla-docker v26.11 (`master`, `src`), supla-core v26.11.01, supla-cloud v26.11.02, Docker Hub |
| AWS hosting | `aws-hosting.md` | AWS documentation and public price files |
| Registration and later move | `registration-move.md` | supla-cloud, supla-core, app checkouts, supla.org, wiki |
| Network and TLS | `network-tls.md` | supla-docker, supla-core, supla-cloud, supla-device, app checkouts |
| Virtual devices | `virtual-devices.md` | supla-device, lukbek and suplalite repositories, supla-core, supla-cloud |
| Operation | `operation.md` | supla-docker, supla-cloud, supla-core, wiki, issues, MariaDB docs |
| Ostoja's assumptions | `ostoja-assumptions.md` | Ostoja at `f60a5d9`, supla-cloud, supla-core |

## Key findings per category

- **Stack.** Three services: cloud (with cron), MariaDB, server (with the scheduler). No TimescaleDB, MQTT broker or
  mail server. amd64 and arm64 images. The server needs the exact database schema version. No published memory figure.
- **AWS hosting.** One host with Docker fits, on Lightsail, EC2 or ECS on EC2. Fargate fits with limits at a higher
  price. Lightsail containers, App Runner, ECS Express Mode and Lambda do not fit.
- **Registration and later move.** Registration is optional. It adds push to the official apps, public OAuth apps, and
  weather and energy price channels. No account export or import was found.
- **Network and TLS.** 443 and 2016 must be public; 2015 is published by default and is clear text. Two separate
  certificates; a public CA is not accepted by Supla devices on 2016. Several defaults are open.
- **Virtual devices.** The official sd4linux simulates every function Ostoja shows except 960 and 970.
- **Operation.** Backup is a manual dump of the database to the same disk. Migrations are one-way. A fresh install with
  the current default database image is reported to fail.
- **Ostoja.** Sign-in and REST should work through "Other server" with a publicly trusted certificate. Live updates,
  the web build and part of the live suite need changes.

## Gaps and uncertainties

- Memory and CPU use, a first start, a restore, a rollback and arm64 are all untested.
- How to get a certificate signed by Supla's private-cloud authority is unknown.
- `forum.supla.org` answers 403 to automated requests; only search snippets were seen.
- Several findings rest on local checkouts older than the released images (supla-core v26.06, supla-cloud 2026-10-20).
