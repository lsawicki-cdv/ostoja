# Ostoja mobile app

The Flutter Android app of Ostoja (milestone M1). It talks to Supla Cloud over REST API v3 with a personal access
token.

## What it does

- **Sign in:** you paste a token. The app decodes the cloud address from it and shows it for confirmation before
  sending any request, then checks that the token has the `channels_r`, `channels_ea` and `locations_r` scopes. The
  token is stored with `flutter_secure_storage` and excluded from Android backups.
- **Channel list:** channels are grouped by location, and their states refresh every 10 s while the screen is
  visible (every 60 s after three errors in a row).
- **Controls:**
  - switches turn on and off;
  - roller shutters reveal, shut and stop;
  - a thermostat's target temperature is set on its own screen.
- **Read-only channels:** thermometers, humidity sensors, and pump and heat-or-cold-source switches.
- **Feedback:** after an action, the control shows "pending" until the device confirms it, and "Not confirmed by the
  device" after 30 s.

## Running it

With an emulator or device connected:

```bash
flutter run
```

Debug builds also accept `http://` cloud addresses, which the app uses only for the local fake cloud at
`10.0.2.2`. Release builds accept only `https://`.

## Code structure

`lib/` follows Clean Architecture (ADR-0005):

| Folder | Contents |
| --- | --- |
| `domain/` | Entities, channel actions, domain errors and ports; no Flutter or HTTP imports |
| `use_cases/` | One class per use case over the ports |
| `entry/adapters/` | The Supla Cloud REST client and the secure token store |
| `entry/flutter/` | Screens and controllers, polling, the pending tracker |
| `entry/config/` | `OstojaApp`, which wires everything together for each signed-in account |

`test/unit/architecture_test.dart` fails the build if the inner layers import Flutter, `package:http` or `entry/`.

## Tests

| Folder | Kind | Runs with |
| --- | --- | --- |
| `test/unit`, `test/widget` | Unit and widget tests with in-memory fakes | `just check` |
| `test/integration` | The REST client against the fake cloud and `MockClient` | `just check` |
| `patrol_test` | End-to-end tests on an emulator against the fake cloud | `just ux` |
| `test/live` | Contract tests against the real cloud; sends only `STOP` to one designated roller shutter | `just live` |

Run one file with `flutter test <path>` from this folder.
