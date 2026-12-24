# Threats — own-server-stack

Status: approved
Approved-by: Łukasz Sawicki · 2026-12-24
Risk-accepted-by: Łukasz Sawicki · 2026-12-24
Reads: docs/sdd/design/own-server-stack.md, docs/adr/0025-own-supla-server-from-official-images-behind-caddy.md,
docs/sdd/psp.md, docs/sdd/research/2026-12-24-self-hosted-supla/research.md

Tier L1 threat discussion, 2026-12-24, between the engineer (Łukasz Sawicki, Tech Lead) and Claude.

The feature adds a server meant for a public address, with these boundaries:

- the internet to Caddy (443, 80) and to Supla's device server (2016);
- Caddy to the cloud over the `web` network, the only source of a visitor's address;
- the cloud to the device server over a Unix socket, so control of the cloud is control of the devices;
- outgoing connections to the certificate authority, the mail service and Supla's Autodiscover;
- the container images, and `.env` and the volumes on the host.

This package runs only on a developer's computer. The server becomes public in `own-server-aws`, whose threat model
looks at S8 to S14 again for the real host.

Threats named:

- (S1) **A stranger creates an account.** Covered by `SUPLA_ACCOUNTS_REGISTRATION_ENABLED=false`; tested (423).
- (S2) **A stranger locks the owner out** with wrong passwords. Covered by counting the visitor's own address
  (`mod_remoteip`); tested from two addresses.
- (S3) **A visitor fakes an address** to get around the lock. Covered by:
  - Caddy replacing `X-Forwarded-For` and `X-Forwarded-Proto`;
  - Apache accepting them from the `web` subnet only;
  - a test with a made-up header.
- (S4) **Device traffic read in clear text, or the database reached.** Covered by publishing only 80, 443 and 2016;
  tested on the resolved configuration.
- (S5) **Secrets or the domain in the public repository.** Covered by `.env` outside git with mode 600, placeholders in
  `.env.example`, and gitleaks for secrets. No scan knows the domain; review has to catch it.
- (S6) **An image replaced by a harmful one.** Covered by digests on every image, the test's included. A digest does not
  help if the image was already harmful when it was pinned.
- (S7) **The local test harms another Supla installation** on the computer. Covered by its own project name, volumes,
  networks and secrets, no published ports, and removal of its own project only.
- Accepted: (S8) **Password guessing.** Port 2016 has no lock, and the website's lock does not add up guesses from many
  addresses. Limited by a long random account password, which the README asks for.
- Accepted: (S9) **An unknown device or app joins** on the account's e-mail alone while a registration window is open,
  a week by default. Limited by closing both windows after connecting, which the README tells the operator to do.
- Accepted: (S10) **A flaw in Supla or Caddy** gives an attacker the server, its data and control of its devices.
  Limited by few open ports, virtual devices only at first, and upgrades.
- Accepted: (S11) **Pinned versions get no security fixes by themselves.** Someone has to watch for releases and
  upgrade; the README gives the order.
- Accepted: (S12) **Port 2016 accepts old TLS versions and has a self-made certificate**, so someone on the network path
  can pose as the server to a device that does not check it. Limited by virtual devices only at first;
  `own-server-live-updates` decides the certificate.
- Accepted: (S13) **Whoever reads the owner's mailbox, or runs the mail service, can reset the password.** Limited by
  two-step sign-in on both, which the README recommends.
- Accepted: (S14) **Overload.** Nothing in this package stops a flood of requests; the server would be unavailable.

The engineer added no threats. The design does not change. Three points go into the plan: the README asks for a long
random password (S8) and recommends two-step sign-in for the mailbox and the mail service (S13), and the test's images
are pinned by digest too (S6).
