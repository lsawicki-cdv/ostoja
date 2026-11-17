# Ostoja

Ostoja is an own implementation of the [SUPLA](https://www.supla.org) home-automation system, kept in one
monorepo. Milestone M1 is an Android app (Flutter) that signs in to Supla Cloud with a personal access token and
shows and controls channels: switches, roller shutters, thermostats and read-only sensors. Later milestones add an
own cloud and devices in Rust and a Mill integration; see [docs/roadmap.md](docs/roadmap.md).

## Repository layout

| Path | What it is |
| --- | --- |
| [apps/mobile](apps/mobile/README.md) | The Flutter Android app |
| [packages/supla_fake_cloud](packages/supla_fake_cloud/README.md) | A local fake Supla Cloud used by the tests |
| `justfile` | Every build, test and check command |
| `docs/` | Roadmap, development setup, ADRs (`docs/adr/`) and feature specs (`docs/sdd/`) |
| `.github/workflows/` | CI on every push (`ci.yml`); manual emulator suite (`ux.yml`) |

## Getting started

Install the toolchain as described in [docs/development-setup.md](docs/development-setup.md): Flutter (version in
`.flutter-version`), the Android SDK and an emulator, `just`, pre-commit, gitleaks and Trivy. Then:

```bash
flutter pub get        # resolves the whole Dart workspace
just setup-hooks       # gitleaks pre-commit hook
just check             # format, analyze, unit, widget and integration tests
```

## Checks

| Command | What it runs | Where |
| --- | --- | --- |
| `just check` | Format, `flutter analyze`, action-pin lint, unit, widget, integration and fake-cloud tests | Locally and in CI |
| `just ux` | Patrol tests on a running emulator against the fake cloud (`just setup-patrol` once) | Locally, before merging; put the result in the pull request |
| `just live` | Contract tests against the real Supla Cloud (needs `OSTOJA_LIVE_TOKEN`) | Locally, by hand |

CI also runs gitleaks and Trivy (HIGH/CRITICAL) on every push. Every GitHub Action is pinned to a commit SHA, and
`just lint-ci` enforces it.

## Supla Cloud token

Create a personal access token in the Supla Cloud web UI under **Security → Personal access tokens** with exactly
these scopes: Channels: Read (`channels_r`), Channels: Action execution (`channels_ea`) and Locations: Read
(`locations_r`). Paste it on the app's sign-in screen. For `just live`, keep it in `~/.config/ostoja.env` (mode 600),
never in the repository; see [docs/development-setup.md](docs/development-setup.md) §8.

## How the work is organised

Features follow a spec-driven process: a design, a threat model and a plan under `docs/sdd/` are approved before
code, and decisions are recorded as ADRs in `docs/adr/`.

## License

See [LICENSE](LICENSE).
