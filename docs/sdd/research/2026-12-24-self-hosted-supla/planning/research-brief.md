# Research brief: self-hosted Supla on AWS (M8)

Date: 2026-12-24 · Tier: L1 · Type: mixed

## Question

What does it take to run the official Supla server stack on AWS with a public address, use it from Ostoja with virtual
devices, and keep it safe, maintained and affordable, as the first step of an own cloud platform (roadmap M8, later
replaced by the Rust cloud, M9)?

Engineer's answers (2026-12-24), which set the scope:

- The server runs on AWS, not at home as first said.
- It is reached at a public address.
- Test first, move real devices later. The AURATON Box is not switched yet; virtual devices are used at the beginning.

Classification self-check: the question names external products (supla-docker, Supla Autodiscover, AURATON Box), so the
type is mixed and needs web research.

Sub-questions:

1. **Stack.** What does `supla-docker` contain today: images, versions, ports, volumes, configuration? Does it include
   the scheduler, the measurement-log database (TimescaleDB), MQTT and mail? How do cloud, server and database versions
   have to match? (Open since research 2026-11-11, C6 and C11.)
2. **AWS host.** Which processor architectures, memory and disk does the stack need? Which AWS options can run it (one
   EC2 instance, Lightsail, ECS and others), given that the cloud and the server share a Unix control socket and that
   devices connect with raw TCP and TLS? What does each cost a month, storage, public IPv4 address and traffic
   included, in a European region? What do the earlier findings on AWS (`docs/sdd/research/2026-11-12-ci-aws-runner/`)
   already answer?
3. **Registration.** What does registering a private cloud with Supla's Autodiscover give (app sign-in by e-mail, push,
   voice assistants), what does it require (public address, certificate, approval), and what works without it?
4. **Network and TLS.** Which ports must be public, and which must not? How are the certificates for HTTPS and for
   2015/2016 made, and which certificate authority do the server, the devices and the official apps accept? What does a
   domain name need? How do self-hosters protect a public Supla server: registration switches, sign-in limits, firewall
   rules, administration access, secrets?
5. **Virtual devices.** How can devices without hardware be connected to the server: tools in `supla-core`
   (`supla-virtual-device` and others), `supla-device` on Linux, the cloud's own virtual channels or subdevices, MQTT
   or HTTP bridges? Which channel functions can each simulate (thermostat, shutter, switch, light, sensors, meters),
   does it answer actions and send value changes, and how is it built and run? What does each device need to register?
6. **Later move.** Only what the first step must not block: how a real device moves to another server and back, and
   whether account data can move from `cloud.supla.org`. What the AURATON Box needs is not researched now.
7. **Operation.** How are backup, restore, updates and database migrations done, and what do self-hosters report as
   problems?
8. **Ostoja.** What in the app, the web proxy, the fake cloud and the live suite assumes `*.supla.org` or Supla's own
   certificate authority, and what do ADRs and designs say about other servers?

## Scope

Included: the `supla-cloud` and `supla-core` checkouts under `/home/lsawicki/Projects/CDV/supla/` (read-only); Ostoja's
code, ADRs and SDD artifacts; the public `supla-docker` repository, Supla's documentation and forum; AWS
documentation and price pages; documentation of the certificate tools that Supla self-hosters use.

Excluded: decisions (AWS service, region, domain, order of work); switching the AURATON Box; the Rust cloud (M9),
Mill (M10) and firmware (M11), beyond what M8 must keep open for them.

Constraints:

- Nothing is installed, started, registered or changed, and no AWS account is accessed or AWS command run. No request
  goes to the engineer's cloud account, home network or devices, and `~/.config/ostoja.env` is not read.
- Web research is reading only: no account, form, post or registration.
- No host, address, e-mail, id or other detail of the engineer's account or home is recorded or sent in a query.
- No GPL code is copied; findings cite file and line, or a URL and its date.

## Success criteria

- A list of the stack's services with versions, ports and stored data, and a source for each.
- AWS options with their limits for this stack and a monthly cost each, with the price source and its date.
- The ways to run virtual devices, with the channel functions each covers.
- The registration and certificate options, with what each needs and exposes, and the protections of a public server.
- The places in Ostoja that need to change, with file and line.
- The open questions for the design.
