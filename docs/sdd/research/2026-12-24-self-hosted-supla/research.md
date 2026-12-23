# Research — self-hosted Supla on AWS (M8)

Date: 2026-12-24 · Tier: L1 · Type: mixed

## Question

What does it take to run the official Supla server stack on AWS with a public address, use it from Ostoja with virtual
devices, and keep it safe, maintained and affordable, as the first step of an own cloud platform (later replaced by the
Rust cloud, M9)?

## Scope

Included: supla-docker, supla-cloud, supla-core and supla-device; Supla's public documentation; AWS documentation and
public prices for `eu-north-1` and `eu-central-1`; Ostoja's code, ADRs and SDD artifacts.

Excluded: decisions (service, region, domain, order of work), switching the AURATON Box, and M9 to M11. Nothing was
installed, run or registered, no AWS account was accessed, and no request went to the engineer's account or devices.
So "works" below means "the code or documentation says so".

## Sources consulted

- Plan and sources: `planning/research-plan.md`, `planning/sources.md`.
- Findings: [stack](analysis/findings/stack.md), [AWS hosting](analysis/findings/aws-hosting.md),
  [registration and later move](analysis/findings/registration-move.md),
  [network and TLS](analysis/findings/network-tls.md), [virtual devices](analysis/findings/virtual-devices.md),
  [operation](analysis/findings/operation.md), [Ostoja's assumptions](analysis/findings/ostoja-assumptions.md).
- Merge: [summary](analysis/findings/00-summary.md), [verification](analysis/findings/99-verification.md),
  [rejected](analysis/findings/98-rejected.md).

## Key findings

**K1. The official stack is three containers on one host** (high; V1-V4). Cloud, MariaDB and server, for amd64 and
arm64. Scheduler and cron are inside the images. TimescaleDB, MQTT and mail are not included and not required; meter
history goes to MariaDB (V5). Cloud and server share a Unix socket. The server starts only with the exact database
schema version, and the images are not pinned by default.

**K2. One small AWS host fits, for about $14 to $36 a month at 2 or 4 GB** (high for prices, 2026-12-24). On demand,
before tax and domain registration, with 20 GB of snapshots and, on EC2, a 30 GB disk (Lightsail includes 60 to 160 GB):

| Option | 2 GB | 4 GB | 8 GB |
| --- | --- | --- | --- |
| Lightsail | 13.50 | 25.50 | 45.50 |
| EC2 `t4g` (arm64) | 20.16-22.10 | 32.72-36.12 | 57.83-64.15 |
| EC2 `t3` (x86) | 23.38-25.61 | 39.14-43.13 | 70.68-78.17 |
| Fargate x86, stable address | 55.09-59.60 | 78.49-84.06 | 125.28-132.97 |

The first figure is `eu-north-1`, the second `eu-central-1`; Lightsail costs the same in both. Supla publishes no memory
figure, so the size is unknown (G1). AWS lists a `t4g.small` trial until 2027-12-31, about $8 a month if it applies.

**K3. Registration with Supla is not needed to start** (high in code; V6). It adds push to the official apps, public
OAuth apps (so probably voice assistants) and weather and energy price channels. It needs a domain without "supla" in
its last two labels, most likely a publicly trusted certificate, an e-mail address and accepted terms. It does not seem
to give e-mail-only sign-in in the official apps (C2). It can be added later.

**K4. The certificate on port 2016 is the main open problem** (high in code; V8-V10, C3). The stack generates
self-signed certificates for one year and never renews them. On 443 a public certificate works. On 2016:

| Certificate on 2016 | sd4linux and default devices | Ostoja's live updates |
| --- | --- | --- |
| Generated, self-signed | Refused, unless checking is off | Refused |
| Public CA | Refused, unless checking is off | Need a changed trust rule (ADR-0021's, carried by ADR-0024) |
| Own CA | ESP devices with the CA loaded; sd4linux only with checking off | Need the CA in the app |
| Signed by Supla's private-cloud root | Accepted | Need that root in the app |

How to get a certificate from Supla is unknown (G3). Without any change Ostoja polls every 10 s, which works.

**K5. The defaults are not ready for a public address** (high in code). Port 2015 is clear text and published. Account
sign-up is on. Rate limits only log. Device and app registration is open for 7 days (V13). The web sign-in lock does not
cover password checks on 2015 and 2016, which have no lock (read at supla-core v26.06). Docker's published ports bypass
`ufw`, so filtering belongs in the AWS firewall or the compose file.

**K6. sd4linux covers the virtual devices** (high in code, not run). Supla's official device program for Linux simulates
every function Ostoja shows, thermostats included, except the pump (960) and the heat or cold source switch (970), which
Ostoja only reads. One simulated device holds many channels. Its thermometers and meters should get history.

**K7. Operation is left to the owner** (high). `supla.sh backup` dumps only the database to the same disk, by hand;
`.env` and the certificates are not included, and there is no restore command. Migrations are automatic and one-way,
so a rollback most likely means restoring a dump with the older images. A fresh install with the default `mariadb:12.3.3` is
reported to fail and 12.2.2 to work (medium; one report, and the source matches it).

**K8. Ostoja needs little for a first step** (high in code; V6, V7, V11). E-mail and token sign-in and REST should work
through "Other server" on Android with a public certificate on 443. Changes are needed only for live updates (K4), the
web build (proxy allow-list, or CORS and the Content-Security-Policy) and the live suite's sign-in server.

**K9. A later move starts afresh on the new server** (medium). A moved device is a new device there, and no account
export or import was found; history can only be downloaded per channel. A device locked by its manufacturer may need a
registered server to unlock. A stable domain name keeps both registration and the move possible.

## Contradictions

Six, all in [verification](analysis/findings/99-verification.md). C1, C4 and C5 are resolved from code; C2 and C3 are
corrected by code but not run; C6 shows that the released images differ from the local checkouts.

## Open questions

For the engineer:

1. Which domain name is used, and at which registrar?
2. Lightsail (cheapest, fixed bill) or EC2 (more control), and which region?
3. Which certificate on 2016 at the start: checking off for virtual devices only, or ask Supla for a signed one first?
4. Are live updates and the web build part of the first step, or is Android with polling enough?
5. Is mail wanted (password reset, new app and sign-in warnings), and through which relay?
6. How much data may be lost, and where do backup copies go?

For a local spike, before any AWS cost: memory use, the database version, sd4linux with its certificate check, and a
restore (G1, G2, G4, G5).

## Next

The work spans several pieces (local trial, AWS host, backup and updates, virtual devices, Ostoja's trust rules), so it
goes to a work breakdown; the local spike can come first.
