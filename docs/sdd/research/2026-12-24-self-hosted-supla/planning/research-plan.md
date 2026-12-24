# Research plan: self-hosted Supla on AWS (M8)

Date: 2026-12-24 · Tier: L1 · Type: mixed (internal + external) · Brief: `planning/research-brief.md`

## Research overview

What it takes to run the official Supla server stack on AWS with a public address, use it from Ostoja with virtual
devices, and keep it safe, maintained and affordable. The output is evidence and options for the M8 design, not
decisions. `docs/roadmap.md` rows M8 and M9 still say "home server"; the brief replaces that.

## Scope

### In Scope
- The `supla-docker` stack: services, images, versions, ports, volumes, configuration, version matching.
- AWS options that can run it, their limits for this stack and monthly cost in a European region.
- Autodiscover registration: what it gives, what it needs, what works without it.
- Public ports, certificates, certificate trust, domain name, protections of a public server.
- Virtual devices per channel function.
- Only what the first step must not block for a later move of real devices and account data.
- Backup, restore, updates, database migrations and reported problems.
- Places in Ostoja (app, web proxy, fake cloud, live suite, ADRs, designs) that assume `*.supla.org` or Supla's CA.

### Out of Scope
- Decisions: AWS service, region, domain, order of work.
- Switching the AURATON Box, and what the Box needs.
- M9 (Rust cloud), M10 (Mill), M11 (firmware), beyond what M8 must keep open for them.

### Constraints (every gatherer must follow them)
- Nothing is installed, started, registered or changed. No `docker pull`, `docker run`, package install or build.
- No AWS command and no AWS account access: no `aws` CLI, no AWS MCP server or other signed call, no console.
  AWS facts come from public pages and public price files only.
- No request to the engineer's Supla account, cloud, home network or devices.
- Never read `~/.config/ostoja.env`, `~/.config/ostoja-live-srpc.json` or `~/.aws`. Do not run `just live` or
  `just record-fixtures`.
- No personal or project detail (name, e-mail, host, address, id, project or repository name) in any web query, URL
  or header. Search with generic product terms only.
- Web research is reading only: no account, form, post or registration. Fetch anonymously (not with the engineer's
  GitHub token).
- Local checkouts under `/home/lsawicki/Projects/CDV/supla/` are read-only. No GPL code is copied: describe it and
  cite file and line. This also covers code and configuration read on the web.
- Every finding cites `file:line` or a URL with the access date. Local Supla findings name the checkout's commit;
  web findings on repositories name the branch or tag.
- A downloaded file goes into its own new directory in the scratchpad and is read as data (`python3 -I` for scripts
  kept elsewhere).
- No secrets, including sample passwords and keys found in development configuration, are quoted.
- Each gatherer writes only its own findings file. No commits.

### Source Restrictions
- Prefer official sources: SUPLA repositories and wiki, supla.org, AWS documentation and price pages, the certificate
  tool's own documentation.
- Supla forum posts and third-party guides are lower evidence: mark them and give the post date. The forum answered
  403 to an automated request on 2026-12-24; do not work around it. Use what search results show, say so, and mark
  the claim unverified.
- Do not repeat settled facts. Cite research 2026-11-11 (`docs/sdd/research/2026-11-11-mobile-app-foundation/`):
  K9 (stack parts in code, control socket, schema version), K10 (push needs Autodiscover tokens), K11 (a device
  moves only by changing its own server setting). C6 and C11 are open and must be closed or restated here.

## Success Criteria

### Concrete Deliverables
- [ ] Table of the stack's services: image, version, ports, stored data, source (`stack`).
- [ ] AWS options with limits for this stack and a monthly cost each, split into compute, storage, public IPv4,
      traffic and backup, with price source, region and date (`aws-hosting`).
- [ ] Virtual-device options, with the channel functions each covers, whether it answers actions and sends value
      changes, and what it needs to register (`virtual-devices`).
- [ ] Registration and certificate options: what each needs and exposes (`registration-move`, `network-tls`).
- [ ] Protections of a public Supla server, each with the setting or rule that provides it (`network-tls`).
- [ ] Backup, restore, update and migration steps, and reported problems (`operation`).
- [ ] Places in Ostoja that need to change, with `file:line` (`ostoja-assumptions`).
- [ ] Open questions for the design (every findings file ends with its own).

### Information Quality Requirements
- One authoritative source per fact; a claim from one forum or blog post is marked low confidence.
- Code and documentation that disagree are both recorded as a contradiction.
- Each finding has a confidence: high, medium or low. What could not be verified is listed, not inferred.

## Actors

No actors identified beyond the engineer, who operates the server and designs M8. The research is actor-agnostic:
no per-actor sections.

## Information Layers

### Big Picture
- What an own instance gives and loses against `cloud.supla.org` (app sign-in by e-mail, push, voice assistants).
- What it costs a month and what work it takes to keep.

### Modeling
- Services, their trust boundaries and stored data; which ports face the internet.
- Certificate trust: who accepts which authority (server, devices, official apps, Ostoja).
- Identities: user, device (GUID, AuthKey), client app, instance registration.

### Implementation
- Images, configuration keys, commands for backup and migration, virtual-device configuration, Ostoja code sites.

## Methodology

Primary: read the local `supla-cloud` and `supla-core` checkouts and Ostoja, then the public `supla-docker`,
`supla-device`, Supla wiki, AWS and certificate documentation. Code outranks documentation for behaviour; for what
the released images contain, the released `supla-docker` files outrank the local checkouts, which may be newer.
Fallback: a source that cannot be read becomes a stated gap. Nothing is verified by running it; claims that only a
run could settle are listed as spike candidates.
Analysis: service and port tables, one evidence table per claim set, option comparisons without a recommendation.

## Gathering Strategy

### Instances: 7 (all can run at the same time)

| # | Category id | Sub-questions | Mode | Output file |
| --- | --- | --- | --- | --- |
| 1 | stack | 1, and the needs part of 2 | local + web | `analysis/findings/stack.md` |
| 2 | aws-hosting | 2 | web (one local read) | `analysis/findings/aws-hosting.md` |
| 3 | registration-move | 3, 6 | local + web | `analysis/findings/registration-move.md` |
| 4 | network-tls | 4 | local + web | `analysis/findings/network-tls.md` |
| 5 | virtual-devices | 5 | local + web | `analysis/findings/virtual-devices.md` |
| 6 | operation | 7 | local + web | `analysis/findings/operation.md` |
| 7 | ostoja-assumptions | 8 | local only | `analysis/findings/ostoja-assumptions.md` |

Sources per category are in `planning/sources.md`, under the same ids.

### 1. stack
- What `supla-docker` contains: services, images and tags, ports, volumes, compose variants (standalone, proxy),
  `supla.sh`, environment variables.
- Whether the scheduler, TimescaleDB, MQTT and mail are inside an image, a separate service or absent; what stops
  working without each. Closes C6 and C11.
- How cloud, server and database versions must match.
- Image processor architectures (x86_64, arm64), memory and disk needs, for `aws-hosting` to be judged against.
- Lead, to verify: on 2026-12-24 the `master` compose file showed three services and `.env.default` a MariaDB image,
  with no TimescaleDB service, while `supla-cloud/docker-compose.yml` has one.
- Not here: exposure of ports (`network-tls`), update and backup procedures (`operation`).

### 2. aws-hosting
- Options: one EC2 instance, Lightsail, ECS (EC2 and Fargate launch types), others that fit.
- For each: can it keep two containers on one Unix socket, accept raw TCP and TLS on 2015/2016 and give a stable
  public address; persistent storage; processor architectures; managed database fit (MariaDB, TimescaleDB).
- Monthly cost each in a European region: instance in two or three sizes (at least 2, 4 and 8 GB, so that synthesis
  can apply the `stack` needs), disk, snapshots, public IPv4, traffic, load balancer if the option needs one, DNS.
  Price `eu-north-1` (used for the earlier CI work) and `eu-central-1`. State on-demand and commitment prices apart,
  and what Free Tier or credits would cover, without assuming the account qualifies.
- The earlier AWS task `docs/sdd/research/2026-11-12-ci-aws-runner/` holds only a brief: it stopped before planning
  and has no findings on limits or prices. Record that; take from it only the region.

### 3. registration-move
- Autodiscover: what registering a private cloud gives (e-mail sign-in in the apps, push, Alexa, Google Home, OAuth
  broker), what it requires (public address, certificate, approval, token, data sent to Supla), how it is renewed
  and undone, and what works without it.
- Which features need keys or agreements beyond registration.
- Later move, only what M8 must not block: how a real device changes server and returns (cite K11, add only what
  affects the server side: registration windows, limits, GUID), and whether account data can be exported from
  `cloud.supla.org` and imported. Nothing on the AURATON Box.
- Not here: certificate issue and trust (`network-tls`).

### 4. network-tls
- Ports: which must be public (443, 80 for certificate issue, 2015, 2016), which must not (database, control
  socket, others), and whether 2015 can be turned off.
- Certificates for HTTPS and for 2016: how `supla-docker` makes them; which authorities the server image, device
  firmware (`supla-device`), `supla-virtual-device` candidates and the official Android and iOS apps accept, and
  whether each checks the certificate at all; public CA (ACME) against Supla's CA or a self-signed one; what the
  domain name needs (A record, stable address).
- Protections: registration switches and time windows, sign-in limits and API rate limits, reCAPTCHA, firewall
  rules, administration access to the host, secrets (default passwords, keys), reported attacks and advisories.
- Not here: AWS prices and service choice (`aws-hosting`), registration with Autodiscover (`registration-move`).

### 5. virtual-devices
- Tools: `supla-core/supla-dev`, `supla-console-client` (a client, to be confirmed), `supla-device` on Linux
  (`sd4linux`), any `supla-virtual-device` project, the cloud's virtual channels and subdevices, MQTT or HTTP bridges.
- A matrix: tool by channel function (thermostat 420/422 and HVAC, shutter and other covers, gate and lock, switch,
  dimmer and RGBW, thermometer and humidity, binary sensors, electricity meter and impulse counter, valve), with
  "answers actions", "sends value changes" and "keeps measurement history".
- Build and run needs, maintenance state, licence, and what each device needs to register (e-mail and AuthKey, or
  location id and password; TLS and certificate checking).
- Which functions Ostoja supports that no tool can simulate.

### 6. operation
- Backup and restore: MariaDB, TimescaleDB if present, volumes, certificates, application secrets; what a restore
  needs so that devices and clients reconnect.
- Updates and database migrations: `supla.sh`, image tags, automatic or manual migrations, rollback.
- Running tasks: cron and cyclic commands, mail, logs, disk growth.
- Problems self-hosters report, from GitHub issues and the forum (dated, marked as lower evidence).
- Not here: AWS snapshot prices (`aws-hosting`).

### 7. ostoja-assumptions
- Every place in the app, web proxy, fake cloud, live suite, `justfile`, Android and web configuration that assumes
  `*.supla.org`, `cloud.supla.org`, port 443 or 2016, or `SUPLA.ORG CA`, with `file:line`, what it does today and
  what an own server would meet. Include tests that enforce the rule.
- What differs by the instance's version or content that the app relies on: endpoints, API version, the fourteen
  scopes, `POST /api/webapp-auth`, icons, measurement logs, SRPC protocol version (read `supla-cloud` routes and
  `supla_srpc_client.dart`).
- What ADR-0002, 0015, 0021, 0022, 0023, 0024 and the designs say about other servers.
- Changes are listed, not designed.

### Rationale
The split follows the brief's sub-questions, one owner each, so that no two gatherers write the same fact.
Sub-question 6 is narrow and depends on the same registration sources as 3, so they share a category. The AWS
category is web-only and separate from the stack, and synthesis joins needs with options. Seven of the eight allowed.

## Expected Outputs
- Seven findings files under `analysis/findings/`, each with findings, sources, confidence, gaps and open questions.
- `research.md` (synthesis): service table, AWS option and cost table, virtual-device matrix, registration and
  certificate options with protections, Ostoja change list, open design questions and spike candidates.
- No per-actor sections and no decisions.
