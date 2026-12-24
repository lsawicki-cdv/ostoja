# Work breakdown — M8 self-hosted Supla on AWS

Status: approved
Approved-by: Łukasz Sawicki · 2026-12-24
Reads: docs/sdd/research/2026-12-24-self-hosted-supla/research.md, docs/sdd/spikes/self-hosted-supla-local-trial.md

M8 splits into six features, each run through the SDD phases on its own. The engineer's choices of 2026-12-24: AWS with
2 GB of memory, a public address under the engineer's own domain, virtual devices first, and the AURATON Box not
switched yet. Proposed on that basis: Lightsail, and Android before the web build. There is no Jira, so the Jira column
is empty.

This repository is public. The server's domain, address, account e-mail and every secret stay out of it; the committed
files hold placeholders and the documents say "the server's domain".

| Feature | Title | Jira | Touches | Depends on |
| --- | --- | --- | --- | --- |
| own-server-stack | Our configuration of the official stack: pinned images with MariaDB 11.8, no port 2015, sign-up off, certificate for 443 with renewal, start order; proved locally | — | server/stack/, justfile, .github/workflows/, docs/development-setup.md | — |
| own-server-backup | Backup that restores: full database dump with routines, settings and certificates, copies off the host, restore and rollback procedure; proved locally | — | server/backup/, justfile, docs/development-setup.md | own-server-stack |
| own-server-aws | The host: Lightsail with a static address, firewall, DNS, administration access without open SSH, first start, account, cost alarm, watch on the server process, disk and certificate expiry | — | server/aws/, docs/development-setup.md | own-server-backup |
| own-server-virtual-devices | Virtual devices with sd4linux: a set of channels for the functions Ostoja shows, where they run, and their certificate check | — | server/virtual-devices/, justfile, docs/development-setup.md | own-server-aws |
| own-server-live-updates | Live updates from the own server: which authority signs the certificate on 2016 and how the app trusts it; new ADR for the trust rule | — | apps/mobile/lib/main.dart, apps/mobile/lib/entry/adapters/srpc/, apps/mobile/lib/use_cases/register_live_updates.dart, apps/mobile/assets/certs/, apps/mobile/pubspec.yaml, server/stack/, docs/adr/, CLAUDE.md | own-server-virtual-devices |
| own-server-live-suite | `just live` against the own server: configurable sign-in server and authority, and actions on virtual devices only | — | apps/mobile/test/live/, justfile, CLAUDE.md | own-server-live-updates |

Dependency order:

- own-server-stack: first; new files only, needs no AWS.
- own-server-backup: after own-server-stack, whose files and volumes it saves. It comes before the host, so the server
  is never public without a tested restore.
- own-server-aws: after own-server-backup. The first package that costs money and is public. Every AWS resource, DNS
  record and account needs the engineer's yes before it is created.
- own-server-virtual-devices: after own-server-aws, since they register on the running server while its registration
  window is open. After it, Ostoja on Android shows and controls the virtual devices, refreshing every 10 s.
- own-server-live-updates: after own-server-virtual-devices, which give it values to show. It changes the certificate
  that the virtual devices meet.
- own-server-live-suite: after own-server-live-updates (shared trust setting).

> Superseded by own-server-aws design §11 · 2026-12-24: five packages, not six. The backup is part of `own-server-aws`,
> as daily EC2 snapshots kept 30 days, and its restore is proved on AWS before the ports open. The host is EC2, not
> Lightsail, and `own-server-aws` follows `own-server-stack` directly.

> Superseded by own-server-aws design §11 · 2026-12-24: the engineer says yes to each `apply` and adds the DNS entries.
> Replacement servers with their system disks and the nightly snapshots follow without a further yes.

Not in this breakdown: the web build against the own server, registration with Supla (push, voice assistants), moving
real devices and the AURATON Box, and the Rust cloud (M9).
