# 0004. GitHub Actions as CI

Date: 2026-11-11
Status: superseded by ADR-0006
Feature: mobile-app-foundation

## Context

The repository is hosted on GitHub and had no CI. The WizzDev handbook names Jenkins with a shared pipeline library as
the default; this is a personal project outside the company Jenkins. Tier L1 requires secret scanning and dependency
scanning. Hosted GitHub Linux runners support hardware-accelerated Android emulators.

## Decision

- CI runs on GitHub Actions, calling the root `just` recipes (ADR-0001).
- Every push: `just check`, gitleaks, `trivy fs` (fails on High/Critical).
- Pull requests: additionally `just ux` (Patrol) on an emulator via `android-emulator-runner`.
- The live suite never runs in CI by default; it needs a real token and acts on the engineer's home.
- gitleaks also runs as a local pre-commit hook.

## Consequences

- Deviation from the handbook's Jenkins default, justified by hosting and project ownership; the WizzDev shared
  pipeline library is not available.
- Emulator jobs are slower and may flake; they run only on pull requests.
- Secrets for CI (none needed in M1) would live in GitHub repository secrets.
