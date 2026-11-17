# Research brief — mobile-app-foundation

Status: draft
Feature: mobile-app-foundation · Tier: L1 (docs/sdd/psp.md)
Research type: **mixed** (internal: downloaded Supla repositories; external: Supla docs, Auraton, Mill Norway,
Flutter testing tooling)

Classification self-check: the question names external products (Auraton Smart, Mill Norway), asks for feature
parity with the official Supla apps and for current Flutter testing practice → requires web research → type set to
mixed.

## Goal

Ostoja is a personal Supla-compatible stack in one monorepo: a Flutter mobile app first (simple, talking to the
engineer's own Supla Cloud), later a Supla Cloud reimplementation in Rust, later Rust devices. The research gathers
the evidence needed to design the first feature (monorepo skeleton + minimal Flutter client + test pyramid) and to
write a roadmap that ends in feature parity with the official Supla apps.

## Research questions

1. **Feature inventory of the official apps** (supla-android, supla-ios): channel types and functions supported,
   screens and navigation, settings, account/profile management, authentication, notifications (push), widgets,
   Android Auto / watch / shortcuts, scenes, schedules, charts/measurement history, localisation. Enough to cut a
   parity roadmap into milestones.
2. **How the apps talk to the backend**: what goes over the Supla Cloud REST API (versions, OAuth2 / personal access
   tokens, authorisation of mobile clients, endpoints for channels, state, actions, history) and what goes over the
   native supla-core client protocol (SRPC over TLS, port 2016; registration, access IDs, e-mail-based
   registration, live channel value updates). Which app features depend on which channel. Can a client work on REST
   alone, and what does it lose (realtime updates, latency)? Is there a websocket / MQTT / push path?
3. **Self-hosted Supla Cloud**: components (supla-cloud PHP/Symfony + frontend, supla-server, supla-scheduler,
   database, MQTT broker, push), the supported docker deployment, and what a gateway/device needs to switch to
   another server (server address, e-mail/location auth, certificates). This is the basis for the later Rust cloud:
   which interfaces a reimplementation must match.
4. **Auraton Smart devices in Supla**: which Auraton gateways and devices integrate with Supla, how (Zigbee/
   Auraton radio via a Supla-firmware gateway?), which Supla channel types/functions they expose (thermostats,
   valves, sensors, relays), and whether they can point to a self-hosted server.
5. **Mill Norway devices** (a Wi-Fi socket and an air purifier): public cloud API (auth, endpoints, rate limits),
   local API on Gen3 devices, existing open-source integrations (e.g. Home Assistant) as reference, capabilities
   exposed (power, schedules, air-quality readings, fan modes).
6. **Flutter test strategy from day one**: unit/widget tests, integration tests against the Supla Cloud API (live
   self-hosted instance in docker vs recorded fixtures vs contract tests from the cloud's API spec), UX tests on an
   Android emulator (integration_test, Patrol, Maestro, golden tests), how to run them headless/locally with a fast
   and precise feedback loop, and what the official apps test today.

## Scope

- Included: the four repositories in `/home/lsawicki/Projects/CDV/supla` (supla-android, supla-ios, supla-cloud,
  supla-core); public Supla documentation and forums; Auraton and Mill public documentation and open-source
  integrations; Flutter/Dart testing tools.
- Excluded: designing the Ostoja architecture or choosing tools (that is the design phase); Rust device firmware
  internals beyond the protocol surface; licensing analysis beyond noting the licences of the Supla repos.
- Constraints: evidence must cite file paths (with line numbers) or URLs. Statements from memory/training data are
  not findings.

## Success criteria

- A feature inventory table that can be grouped into roadmap milestones, each feature tagged with the backend
  channel it needs (REST / SRPC / push / other).
- A clear statement, with evidence, of the minimum backend surface a first Flutter client needs.
- A component list and switch-over procedure for a self-hosted Supla Cloud.
- Concrete integration facts for Auraton and Mill, or explicit gaps where no evidence exists.
- A comparison of Flutter testing options against the "efficient and precise feedback loop" requirement.
