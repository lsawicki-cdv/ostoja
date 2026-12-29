# Ostoja

Ostoja is an own implementation of the [SUPLA](https://www.supla.org) home-automation system, kept in one
monorepo. Today it is an Android app (Flutter) that signs in to Supla Cloud with a personal access token and shows
and controls your channels: switches, lights (dimmers, colour and white temperature), roller shutters and other
covers, thermostats (on/off, schedule or manual, targets, weekly schedule view), sensors and meters with history
charts. Its Manage tab shows, read-only, the account's devices, locations, client apps, access identifiers,
notifications and details, and holds the theme setting (system, light or dark) and the about page. Later milestones add an own cloud and devices in Rust and a Mill integration; see
[docs/roadmap.md](docs/roadmap.md).

## Repository layout

| Path | What it is |
| --- | --- |
| [apps/mobile](apps/mobile/README.md) | The Flutter Android app |
| [packages/supla_fake_cloud](packages/supla_fake_cloud/README.md) | A local fake Supla Cloud used by the tests |
| [server/stack](server/stack/README.md) | Configuration of an own Supla server |
| [server/aws](server/aws/README.md) | Terraform and host programs that run that server on AWS |
| `justfile` | Every build, test and check command |
| `docs/` | Roadmap, development setup, ADRs (`docs/adr/`) and feature specs (`docs/sdd/`) |
| `.github/workflows/` | CI on every push (`ci.yml`); the server's tests (`server.yml`); manual emulator suite (`ux.yml`) |

## Getting started

The steps below take you from a fresh clone to the app running on an emulator or phone. They were checked on Ubuntu
24.04; on macOS or Windows install Flutter and the Android SDK as [flutter.dev](https://docs.flutter.dev/get-started)
describes and the rest is the same.

### 1. Install the tools

To build and launch the app you need:

- git;
- Flutter at the version in [`.flutter-version`](.flutter-version) (3.47.9);
- JDK 21;
- the Android SDK, plus either an emulator (AVD) or an Android phone with USB debugging on.

[docs/development-setup.md](docs/development-setup.md) §1–§6 gives every command for Linux, without Android Studio,
including the `ostoja_api34` emulator the tests use. Check with:

```bash
flutter doctor          # Flutter and Android toolchain must be ✓
```

To work on the code you also need `just`, pre-commit, gitleaks and Trivy (§7 of the same file).

### 2. Get the code and its dependencies

```bash
git clone https://github.com/lsawicki-cdv/ostoja.git
cd ostoja
flutter pub get         # resolves the whole Dart workspace (app and fake cloud) from the committed pubspec.lock
```

### 3. Start an emulator or connect a phone

```bash
emulator -avd ostoja_api34 -gpu swiftshader &    # see development-setup §6 for GPU options
adb devices                                       # the emulator or phone must be listed as "device"
```

### 4. Launch the app

You can sign in to your own Supla Cloud account, or try the app without one against the local fake cloud.

**With your Supla account.** Create a token as described under [Supla Cloud token](#supla-cloud-token) below, then:

```bash
cd apps/mobile
flutter run             # debug build on the connected emulator or phone
```

Paste the token on the sign-in screen. The app shows the cloud address it decoded from the token; confirm it to load
your channels.

**Without an account (emulator only).** The fake cloud serves recorded, anonymised channels on your computer. In one
terminal:

```bash
dart run packages/supla_fake_cloud/bin/serve.dart --port 8080 --advertise-url http://10.0.2.2:8080
```

It prints `token: <token>`; copy it. In a second terminal run `cd apps/mobile && flutter run` and paste that token on
the sign-in screen. `10.0.2.2` is your computer as seen from the emulator; only debug builds accept this `http://`
address, and a phone cannot reach it. The fake cloud forgets every change when it stops.

### 5. Install it on a phone

```bash
cd apps/mobile
flutter build apk --release      # build/app/outputs/flutter-apk/app-release.apk
adb install build/app/outputs/flutter-apk/app-release.apk
```

The release build is signed with the debug key, so it is for your own devices only, and it accepts only `https://`
cloud addresses.

### 6. Before you change code

```bash
just setup-hooks        # gitleaks pre-commit hook
just check              # format, analyze, unit, widget, golden and integration tests
```

## Checks

| Command | What it runs | Where |
| --- | --- | --- |
| `just check` | Format, `flutter analyze`, action-pin lint, unit, widget, golden, integration and fake-cloud tests | Locally and in CI |
| `just goldens` | Regenerates the golden images after a deliberate UI change | Locally |
| `just ux` | Patrol tests on a running emulator against the fake cloud (`just setup-patrol` once) | Locally, before merging; put the result in the pull request |
| `just live` | Contract tests against the real Supla Cloud (needs `OSTOJA_LIVE_TOKEN`) | Locally, by hand |
| `just server-check`, `just server-test` | The own server's compose file and Caddyfile; its stack with made-up data | Locally after a change in `server/`, and in CI |
| `just server-aws-check` | The AWS setup's format, validation, tests and source check; no AWS account | Locally after a change in `server/aws/`, and in CI |

CI also runs gitleaks and Trivy (HIGH/CRITICAL) on every push. Every GitHub Action is pinned to a commit SHA, and
`just lint-ci` enforces it.

## Supla Cloud token

Create a personal access token in the Supla Cloud web UI under **Security → Personal access tokens** with exactly
these scopes: Channels: Read (`channels_r`), Channels: Modification (`channels_rw`), Channels: Action execution
(`channels_ea`), Locations: Read (`locations_r`), Scenes: Read (`scenes_r`), Scenes: Action execution
(`scenes_ea`), Channel groups: Read (`channelgroups_r`), Channel groups: Action execution (`channelgroups_ea`),
Schedules: Read (`schedules_r`), Schedules: Modification (`schedules_rw`), I/O Devices: Read (`iodevices_r`),
Client’s Apps: Read (`clientapps_r`), Access Identifiers: Read (`accessids_r`) and Account: Read (`account_r`).
Paste it on the app's sign-in screen. For `just live`, keep it in `~/.config/ostoja.env` (mode 600), never in the
repository; see [docs/development-setup.md](docs/development-setup.md) §8.

## How the work is organised

Features follow a spec-driven process: a design, a threat model and a plan under `docs/sdd/` are approved before
code, and decisions are recorded as ADRs in `docs/adr/`.

## License

Ostoja is licensed under the GNU General Public License, version 3 or (at your option) any later version
(GPL-3.0-or-later); the full text is in [LICENSE](LICENSE). The reasoning is in
[ADR-0019](docs/adr/0019-gpl-3-licence-and-ported-supla-protocol.md).

Credits to Supla (AC SOFTWARE SP. Z O.O.):

- the protocol definitions ported for the live-updates codec come from `supla-core` (GPL-2.0-or-later), used here
  under GPL-3.0-or-later;
- `assets/certs/supla_org_ca.crt`, Supla's CA certificate, comes from `supla-android` (GPL-2.0-or-later).

Fonts in `apps/mobile/assets/fonts/`, each with its licence text:

- Inter (regular, medium), by The Inter Project Authors (<https://github.com/rsms/inter>), under the SIL Open Font
  License 1.1;
- Space Grotesk (medium, bold), by The Space Grotesk Project Authors
  (<https://github.com/floriankarsten/space-grotesk>), under the SIL Open Font License 1.1;
- Roboto (regular), credited to Google, under Apache-2.0, compatible with GPL-3.0-or-later.

Dependencies (direct and transitive, checked in the pub cache) are under BSD-3-Clause, MIT or Apache-2.0 licences,
and the Flutter SDK is BSD-3-Clause. All dependencies are under licences compatible with GPL-3.0.
