# 0005. Flutter app structure and hand-written REST client

Date: 2026-11-11
Status: proposed
Feature: mobile-app-foundation

## Context

The Ostoja mobile app will grow through many milestones (sensors, controls, scenes, live protocol, widgets). The
company standard for client-server work is Clean Architecture (approach B). Options were a generated REST client from
the cloud's runtime OpenAPI spec, a hand-written client, and splitting domain, use cases and adapters into separate
Dart packages. Flutter offers several state-management and dependency-injection libraries; the first slice needs
none of them.

## Decision

- One Flutter package, `apps/mobile`, with Clean Architecture layers as directories: `lib/domain/` (entities,
  errors, repository ports), `lib/use_cases/` (verb–noun use cases), `lib/entry/` (adapters, Flutter UI, config).
- Domain and use cases import no Flutter or HTTP packages.
- The Supla Cloud REST client is hand-written over `package:http` and parses only the fields the app uses; each new
  endpoint is added with a fake-cloud fixture and a contract test.
- UI state uses Flutter's `ChangeNotifier`; `main.dart` is the composition root. No DI or state-management library.

## Consequences

- Little code and no codegen; every endpoint the app depends on is visible and tested.
- New endpoints cost hand-written mapping; if the client grows large, a generated client can replace the adapter
  behind the same ports (superseding ADR).
- Moving layers into separate packages later is a mechanical move because the import rules already hold.
- If `ChangeNotifier` stops scaling, adopting a state-management library is a superseding ADR.
