# Pipeline review — Ostoja

Reviewed-at: fe6d2e063a8bb995e9b12fca7954c604c87b7040
Pipeline files: justfile, .github/workflows/ci.yml, .github/workflows/ux.yml, .pre-commit-config.yaml,
.git/hooks/pre-commit (installed), apps/mobile/dart_test.yaml, apps/mobile/test/unit/architecture_test.dart,
.flutter-version, docs/adr/0006-github-actions-ci-emulator-suite-local.md, docs/adr/0011-golden-tests-with-alchemist.md,
docs/sdd/psp.md (searched and absent: Jenkinsfile*, .gitlab-ci.yml, bitbucket-pipelines.yml, Makefile, .wizzdev/,
.claude/settings.json; only .claude/settings.local.json exists)
Tier: L1

## 1. Where the gates run

- CI system: GitHub Actions (ADR-0006, which supersedes ADR-0004). No WizzDev Jenkins shared pipeline library; the
  project is personal and outside the company Jenkins.
  - `.github/workflows/ci.yml`: on every push — `just ci` (format, analyze, lint-ci, tests, JUnit), then gitleaks and
    Trivy, which run even when `just ci` fails (`if: ${{ !cancelled() }}`) and still fail the job.
  - `.github/workflows/ux.yml`: manual trigger (`workflow_dispatch`) only. The Patrol emulator suite runs locally
    with `just ux` before merging, its result written in the pull request, until a self-hosted runner exists
    (feature ci-aws-runner).
- Pre-commit: `.pre-commit-config.yaml` runs gitleaks v8.30.1; the hook is installed (`.git/hooks/pre-commit`).
- Entry points: root `justfile` (ADR-0001). Every action in the workflows is pinned to a commit SHA, enforced by
  `just lint-ci`.

## 2. Local checks

| Check | Command | Source |
| --- | --- | --- |
| Tests (unit, widget, integration, golden, fake cloud) | `just check` (goldens with `TZ=Europe/Warsaw`) | justfile:2-6 |
| Goldens (regenerate) | `just goldens`; commit the images with the change (ADR-0011) | justfile:8-10 |
| Tests (emulator UX, Patrol) | `just ux` (needs a running emulator; `just setup-patrol` once; passes the fake cloud's token, e-mail and password as `--dart-define`s) | justfile:37-63 |
| Tests (live cloud, manual) | `just live`, run as `(source ~/.config/ostoja.env; just live)` (needs `OSTOJA_LIVE_TOKEN`; skipped by default via the `live` tag) | justfile:19-24; apps/mobile/dart_test.yaml:1-3 |
| Lint | `just check` (`dart format --set-exit-if-changed` on the Dart files tracked in git, `flutter analyze`, `just lint-ci`) | justfile:2-4, 12-17 |
| Static analysis | `flutter analyze` inside `just check` | justfile:4 |
| Architecture check | `just check` runs the project's own `architecture_test.dart` (forbidden imports in `lib/domain`, `lib/use_cases`); the plugin's `arch-check.py` is not vendored | apps/mobile/test/unit/architecture_test.dart |
| Secret scan | gitleaks pre-commit hook (runs on `git commit`; `just setup-hooks` installs it) | .pre-commit-config.yaml:1-5; justfile:60-62 |
| Dependency scan | none locally — Trivy runs only in CI | .github/workflows/ci.yml:37-43 |
| SBOM | none locally | — |

## 3. Handbook §12 gates for the tier

| Gate | Tier | In pipeline | Blocking | Where |
| --- | --- | --- | --- | --- |
| Secret scanning (gitleaks, pre-commit + CI) | L1+ | yes | yes — fails the commit and the CI job, also after failing tests | .pre-commit-config.yaml; ci.yml:32-36 |
| Dependency scanning / SCA (Trivy) | L1+ | yes | yes — `exit-code: 1` on HIGH/CRITICAL, also after failing tests | ci.yml:37-43 |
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
| Architecture check | Optional, since `architecture_test.dart` already enforces the layer rule: copy the plugin's `scripts/arch-check.py` to `tools/arch-check.py`, add a `repo: local` pre-commit hook for it and a CI step that runs it | .pre-commit-config.yaml; ci.yml | approach B |
| After-edit hook | The engineer adds the CLAUDE.md setting `wizzdev-sdd-after-edit: pre-commit run --files {file}` | CLAUDE.md | plugin setting |
| Protected branch (optional at L1) | Require the `ci` check on `main` before merging | GitHub repository settings | handbook §12 (L2+) |
| Commit attribution | `.claude/settings.json` does not exist, so nothing sets `attribution`; add `"attribution": { "commit": "", "pr": "" }` there so Claude Code adds no trailers the commit hook rejects (managed settings may already set it) | .claude/settings.json | plugin `references/commits.md` |
