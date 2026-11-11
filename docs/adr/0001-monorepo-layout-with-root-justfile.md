# 0001. Monorepo layout with a root justfile

Date: 2026-11-11
Status: proposed
Feature: mobile-app-foundation

## Context

Ostoja will hold a Flutter app, later a Rust Supla Cloud and Rust devices, in one repository. Each toolchain has its
own build and test commands (flutter, dart, cargo). The engineer wants one efficient, precise feedback loop across
all of them, used the same way locally, by CI and by coding agents.

## Decision

- Top-level directories by kind: `apps/` (Flutter apps; `apps/mobile` first), `packages/` (shared Dart packages),
  `cloud/` (Rust cloud, from M9), `devices/` (Rust devices, from M11).
- Dart packages form one pub workspace declared in the root `pubspec.yaml`.
- A root `justfile` is the single entry point for checks and test suites (`just check`, `just ux`, `just live`, …);
  CI calls the same recipes. Rust recipes are added to it when Rust code arrives.
- The Flutter SDK version is pinned in `.flutter-version`.

## Consequences

- One command set to learn; CI and local runs cannot drift apart.
- `just` becomes a required developer tool (installed alongside Flutter).
- Melos is not used; if Dart packages grow numerous, revisit with a superseding ADR.
