# 0006. GitHub Actions as CI, emulator UX suite local-only

Date: 2026-11-12
Status: proposed, supersedes ADR-0004
Feature: mobile-app-foundation

## Context

The repository is hosted on GitHub; this is a personal project outside the company Jenkins, and tier L1 requires
secret scanning and dependency scanning. ADR-0004 chose GitHub Actions as CI and ran the Patrol UX suite on an Android emulator on every pull request. Plan
task T17 showed that GitHub's standard hosted runner for private repositories (2 cores, about 7 GB RAM) cannot run
it: the emulator first lacked disk for its data partition, and after that was fixed the runner was shut down during
the first Gradle build with the emulator running. The suite passes locally with `just ux`. The engineer wants an
on-demand self-hosted runner on AWS for it, as a separate feature (ci-aws-runner).

## Decision

- CI runs on GitHub Actions, calling the root `just` recipes (ADR-0001).
- Every push: `just check`, gitleaks, `trivy fs` (fails on High/Critical).
- The Patrol UX suite runs locally with `just ux` before a pull request is merged. `.github/workflows/ux.yml` is kept
  with a manual trigger (`workflow_dispatch`) only, until a self-hosted runner can run it on pull requests.
- The live suite never runs in CI by default; it needs a real token and acts on the engineer's home.
- gitleaks also runs as a local pre-commit hook.

## Consequences

- Deviation from the handbook's Jenkins default, justified by hosting and project ownership; the WizzDev shared
  pipeline library is not available (as in ADR-0004).
- Pull requests have no automatic UX gate; the engineer runs `just ux` and writes the result (pass or fail, date) in
  the pull request description.
- Feature ci-aws-runner is expected to restore the pull-request trigger with a superseding ADR.
- Secrets for CI (none needed in M1) would live in GitHub repository secrets.
