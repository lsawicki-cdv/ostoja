# 0003. Test strategy with a fake Supla Cloud, a live suite and Patrol

Date: 2026-11-11
Status: proposed
Feature: mobile-app-foundation

## Context

The engineer wants unit, cloud-API integration and emulator UX tests from day one, with a fast and precise feedback
loop. The real cloud is the public Supla Cloud with real home devices: slow, networked, and acting on it changes
the house.
Running the official supla-cloud locally needs PHP, MariaDB and TimescaleDB, and has no real devices. Flutter's
`integration_test` cannot drive native UI; Patrol can, in Dart.

## Decision

- Everyday tests (unit, widget, integration) never touch the network: integration tests run the REST adapter against
  `packages/supla_fake_cloud`, a Dart HTTP server replaying sanitised fixtures recorded from the real cloud and
  rejecting actions the real cloud would reject.
- The same contract tests, tagged `live`, run on demand against the real cloud with a token and one designated safe
  channel taken from environment variables.
- Emulator UX tests use Patrol and run against the fake cloud as a standalone process.
- Fixtures are refreshed by a recording command that strips identifiers and secrets; changes are reviewed before
  commit.

## Consequences

- Fast, deterministic, offline default suite; the live suite catches drift between the fake and the real cloud.
- The fake cloud is extra code to maintain and can drift; the live suite and fixture recording are the guards.
- The fixtures and contract tests become the compatibility suite for the Rust cloud (M9).
- Patrol adds `patrol_cli` and a one-time native Android setup.
