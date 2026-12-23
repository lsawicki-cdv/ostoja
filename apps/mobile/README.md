# Ostoja mobile app

The Flutter Android app of Ostoja. It talks to Supla Cloud over REST API v3 with a personal access
token.

## What it does

- **Sign in:** you paste a token. The app decodes the cloud address from it and shows it for confirmation before
  sending any request, then checks that the token has the `channels_r`, `channels_rw`, `channels_ea`,
  `locations_r`, `scenes_r`, `scenes_ea`, `channelgroups_r`, `channelgroups_ea`, `schedules_r`, `schedules_rw`,
  `iodevices_r`, `clientapps_r`, `accessids_r` and `account_r` scopes. The token is stored with
  `flutter_secure_storage` and excluded from Android backups.
- **Channel list:** channels are grouped by location, and their states refresh every 10 s while the screen is
  visible (every 60 s after three errors in a row).
- **Controls** (shown only when the cloud offers the action for that channel):
  - switches and the staircase timer turn on and off;
  - lights: on/off, brightness, white temperature and colour on their own screen;
  - roller shutters and other covers (roof windows, facade and vertical blinds, awnings, projector screens,
    curtains): reveal, shut, stop, a position and, for blinds, a tilt;
  - thermostats: on/off, schedule or manual, the target temperature (heat and cool targets on a heat/cool
    thermostat) and a read-only view of the weekly schedule.
- **Read-only channels:** thermometers, humidity, pressure, wind, rain, weight, depth and distance sensors, opening,
  flood, motion and other binary sensors, tanks, battery levels, and pump and heat-or-cold-source switches.
- **Meters and history:** electricity meters and impulse counters have a detail screen; thermometers, humidity
  sensors and meters show history charts (kept on the phone for 30 days).
- **Manage tab** (read-only): devices (with their Wi-Fi signal), locations, client apps, access identifiers and
  notifications, each as a list with details and links to related items, and the account. Also the two entries below.
- **Settings:** the theme (follow the system, light or dark), kept on the device also after sign-out.
- **About:** version, licence, credit to Supla and the licences of the libraries used.
- **Look:** light and dark theme, following the system by default, cards grouped in room sections, the user's own
  channel icons, and the signal strength of online channels that report one.
- **Feedback:** after an action, the control shows "pending" until the device confirms it, and "Not confirmed by the
  device" after 30 s.

## Running it

First run `flutter pub get` once in the repository root (it resolves the whole workspace). Then, with an emulator or
device connected (`adb devices`), from this folder:

```bash
flutter run                    # debug build
flutter build apk --release    # APK in build/app/outputs/flutter-apk/, signed with the debug key
```

Sign in with a Supla Cloud personal access token (scopes in the [root README](../../README.md#supla-cloud-token)).
Without an account, start the fake cloud from the repository root and paste the token it prints:

```bash
dart run packages/supla_fake_cloud/bin/serve.dart --port 8080 --advertise-url http://10.0.2.2:8080
```

Debug builds also accept `http://` cloud addresses, which the app uses only for the local fake cloud at
`10.0.2.2` (the host as seen from the emulator, so this works on an emulator, not on a phone). Release builds accept
only `https://`.

## Code structure

`lib/` follows Clean Architecture (ADR-0005):

| Folder | Contents |
| --- | --- |
| `domain/` | Entities, channel actions, domain errors and ports; no Flutter or HTTP imports |
| `use_cases/` | One class per use case over the ports |
| `entry/adapters/` | The Supla Cloud REST client and the stores for the token, settings and history |
| `entry/flutter/` | Screens and controllers, polling, the pending tracker, the UI kit (`ui/`, ADR-0010) |
| `entry/config/` | `OstojaApp`, which wires everything together for each signed-in account |

`test/unit/architecture_test.dart` fails the build if the inner layers import Flutter, `package:http` or `entry/`.

## Tests

| Folder | Kind | Runs with |
| --- | --- | --- |
| `test/unit`, `test/widget` | Unit and widget tests with in-memory fakes | `just check` |
| `test/goldens` | Golden images of the screens, made-up data only (ADR-0011) | `just check`; refresh with `just goldens` |
| `test/integration` | The REST client against the fake cloud and `MockClient` | `just check` |
| `patrol_test` | End-to-end tests on an emulator against the fake cloud | `just ux` |
| `test/live` | Contract tests against the real cloud; sends only `STOP` to one designated roller shutter | `just live` |

Run one file with `flutter test <path>` from this folder.
