# Pipeline review — Ostoja

Reviewed-at: e8e2555669822180002c8fc19b5c1268c5f9d5c3
Pipeline files: justfile, .github/workflows/ci.yml, .github/workflows/ux.yml, .pre-commit-config.yaml,
.git/hooks/pre-commit (installed), apps/mobile/dart_test.yaml, .flutter-version,
docs/adr/0006-github-actions-ci-emulator-suite-local.md, docs/sdd/psp.md (searched and absent: Jenkinsfile*,
.gitlab-ci.yml, bitbucket-pipelines.yml, Makefile)
Tier: L1

## 1. Where the gates run

- CI system: GitHub Actions (ADR-0006, which supersedes ADR-0004). No WizzDev Jenkins shared pipeline library; the
  project is personal and outside the company Jenkins.
  - `.github/workflows/ci.yml`: on every push — `just ci` (format, analyze, lint-ci, tests, JUnit), gitleaks, Trivy.
  - `.github/workflows/ux.yml`: manual trigger (`workflow_dispatch`) only. The Patrol emulator suite runs locally
    with `just ux` until a self-hosted runner exists (feature ci-aws-runner).
- Pre-commit: `.pre-commit-config.yaml` runs gitleaks v8.30.1; the hook is installed (`.git/hooks/pre-commit`).
- Entry points: root `justfile` (ADR-0001). Every action in the workflows is pinned to a commit SHA, enforced by
  `just lint-ci`.

## 2. Local checks

| Check | Command | Source |
| --- | --- | --- |
| Tests (unit, widget, integration, fake cloud) | `just check` | justfile:2-6 |
| Tests (emulator UX, Patrol) | `just ux` (needs a running emulator; `just setup-patrol` once) | justfile:35-54 |
| Tests (live cloud, manual) | `just live` (needs `OSTOJA_LIVE_TOKEN`; skipped by default via the `live` tag) | justfile:16-20; apps/mobile/dart_test.yaml:1-3 |
| Lint | `just check` (`dart format --set-exit-if-changed`, `flutter analyze`, `just lint-ci`) | justfile:2-4, 9-13 |
| Static analysis | `flutter analyze` inside `just check` | justfile:4 |
| Secret scan | gitleaks pre-commit hook (runs on `git commit`; `just setup-hooks` installs it) | .pre-commit-config.yaml:1-5; justfile:57-58 |
| Dependency scan | none locally — Trivy runs only in CI | .github/workflows/ci.yml:36-41 |
| SBOM | none locally | — |

## 3. Handbook §12 gates for the tier

| Gate | Tier | In pipeline | Blocking | Where |
| --- | --- | --- | --- | --- |
| Secret scanning (gitleaks, pre-commit + CI) | L1+ | yes | yes — fails the commit and the CI job | .pre-commit-config.yaml; ci.yml:32-35 |
| Dependency scanning / SCA (Trivy) | L1+ | yes | yes — `exit-code: 1` on HIGH/CRITICAL | ci.yml:36-41 |
| SBOM generation (CycloneDX) | L2+ | not required at L1 | — | — |
| SBOM monitoring (Dependency-Track) | L2+ | not required at L1 | — | — |
| Release signing | L2+ | not required at L1 | — | — |
| SAST — C/C++ (clang-tidy) | L2+ | not required at L1 | — | — |
| SAST — Python/TS/cloud (Opengrep) | L2+ | not required at L1 | — | — |
| Build reproducibility & protected branches | L2+ | not required at L1 | — | Workflows are code; action pins enforced by `just lint-ci` |
| Automatic package updates | L2+ | not required at L1 | — | — |

## 4. Recommendations for the Tech Lead

| Gate | What to add | Where | Reference |
| --- | --- | --- | --- |
| Dependency scanning (local) | A `just scan` recipe running `trivy fs --severity HIGH,CRITICAL --exit-code 1 .` so the CI gate can be reproduced before pushing | justfile | handbook §12 |
| Emulator UX suite in CI | Run `ux.yml` on pull requests again once a self-hosted runner with KVM exists (supersede ADR-0006) | ci-aws-runner feature | ADR-0006 |
| Protected branch (optional at L1) | Require the `ci` check on `main` before merging | GitHub repository settings | handbook §12 (L2+) |
