# Pipeline review — Ostoja

Reviewed-at: a175c05c30c155289871e83b931cebc9c67021df
Pipeline files: none found (searched: Jenkinsfile*, .gitlab-ci.yml, .github/workflows/*, bitbucket-pipelines.yml,
.pre-commit-config.yaml, Makefile, CMakeLists.txt, build/run_tests.sh, build/run_static_analysis.sh, tox.ini,
pyproject.toml, pubspec.yaml, Cargo.toml, .git/hooks); docs/sdd/psp.md read for the tier
Tier: L1

## 1. Where the gates run

- CI system: none. The repository holds only `LICENSE` and `docs/sdd/psp.md`.
- Shared pipeline library: not used (no Jenkinsfile).
- Pre-commit: no `.pre-commit-config.yaml`; `.git/hooks` holds only the git samples, so no hooks are installed.
- Build and test entry points: none yet. The Flutter app (`pubspec.yaml`) and the Rust cloud (`Cargo.toml`) do not
  exist yet.

## 2. Local checks

| Check | Command | Source |
| --- | --- | --- |
| Tests | none locally | — |
| Lint | none locally | — |
| Static analysis | none locally | — |
| Secret scan | none locally | — |
| Dependency scan | none locally | — |
| SBOM | none locally | — |

Later phases have no project command to run before committing. Until there is one, each plan must name the check
it adds, and this file is refreshed when that pipeline file lands.

## 3. Handbook §12 gates for the tier

| Gate | Tier | In pipeline | Blocking | Where |
| --- | --- | --- | --- | --- |
| Secret scanning (gitleaks, pre-commit + CI) | L1+ | no | — | — |
| Dependency scanning / SCA (Trivy) | L1+ | no | — | — |
| SBOM generation (CycloneDX) | L2+ | not required at L1 | — | — |
| SBOM monitoring (Dependency-Track) | L2+ | not required at L1 | — | — |
| Release signing | L2+ | not required at L1 | — | — |
| SAST — C/C++ (clang-tidy) | L2+ | not required at L1 | — | — |
| SAST — Python/TS/cloud (Opengrep) | L2+ | not required at L1 | — | — |
| Build reproducibility & protected branches | L2+ | not required at L1 | — | — |
| Automatic package updates | L2+ | not required at L1 | — | — |

## 4. Recommendations for the Tech Lead

| Gate | What to add | Where | Reference |
| --- | --- | --- | --- |
| Secret scanning | gitleaks hook in `.pre-commit-config.yaml` (install with `pre-commit install`) and a blocking gitleaks CI step | pre-commit + CI | handbook §12 |
| Dependency scanning | `trivy fs --exit-code 1 .` covering `pubspec.lock` and `Cargo.lock`, blocking on High/Critical | CI (+ local script) | handbook §12 |
| CI system | Choose a CI for this repo. The handbook default is Jenkins with the shared pipeline library; this repo has a GitHub origin account (`lsawicki-cdv`), so GitHub Actions may fit better — record the choice in an ADR | repo root | handbook §12 |
| Tests and lint | Per-component entry points from day one: `flutter analyze` + `flutter test` for the app, `cargo fmt --check` + `cargo clippy -D warnings` + `cargo test` for Rust, ideally behind one root task runner (e.g. `Makefile` or `justfile`) so later phases have one command to run | repo root + CI | handbook §12; mobile-app-foundation design |
