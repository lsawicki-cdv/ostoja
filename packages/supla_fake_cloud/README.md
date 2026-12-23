# supla_fake_cloud

A small fake of the Supla Cloud REST API v3, used by Ostoja's integration and emulator tests (ADR-0003). It listens
only on `127.0.0.1` and serves channel data from recorded fixtures, with extra endpoints that let a test change what
it answers.

## Use in Dart tests

```dart
final cloud = await FakeSuplaCloud.start(token: 'x.${base64Url.encode(utf8.encode(url))}');
// cloud.url is the base address; requests need `Authorization: Bearer <token>`.
await cloud.close();
```

`start` also takes `scopes` (what `/token-info` reports), `port` (0 picks a free one) and `fixturesDir`.

## Standalone server

```bash
dart run bin/serve.dart --port 8080 --advertise-url http://10.0.2.2:8080
```

It prints `token: <token>`, the only token it accepts, whose last segment encodes the advertise URL, and then
`listening: <url>`. `just ux` starts it this way for the Patrol tests; `10.0.2.2` is the host as seen from the
Android emulator. To try the app by hand, run this from the repository root, then `flutter run` in `apps/mobile` on an
emulator and paste the printed token on the sign-in screen. State changes live only in memory and are lost when the
server stops.

## API

| Request | Answer |
| --- | --- |
| `GET /api/3/token-info` | The configured scopes. A webapp token gets its own list (no `offline_access`) with the same user id |
| `POST /api/3/logout` | 204 for a webapp token, which is then refused; 403 for the start token and personal tokens. Other routes, the personal-token ones aside, give a webapp token 401 |
| `GET /api/3/channels?include=location,state` | The fixture channels with their current state |
| `GET /api/3/channels/states` | Current states and device `connected` flags |
| `GET /api/3/user-icons?ids=1,2&include=images` | The icons with those ids from `user_icons.json`; the images only with `include=images` |
| `GET /api/3/channels/{id}/measurement-logs` | Synthetic history rows (every 10 minutes, 31 days) |
| `GET /api/3/iodevices?include=channels,location,connected,state` | The devices, built from the ids in `channels.json`; `state` adds each channel's state. Needs `iodevices_r` |
| `GET /api/3/locations?include=iodevices,accessids` | The locations of the channels. `include=channels` adds, as the cloud does, only the channels not in their device's location. Needs `locations_r` |
| `GET /api/3/client-apps?include=accessId,connected` | The client apps. Needs `clientapps_r` |
| `GET /api/3/accessids?include=locations,clientApps,activeNow` | The access identifiers. Needs `accessids_r` |
| `GET /api/3/notifications?include=accessIds` | The notifications that have a recipient. Needs no scope |
| `GET /api/3/users/current` | The account, with the calling token's `name` and `scope`. Needs `account_r` |
| `GET /api/3/scenes?include=state` | The scenes; `state` is `{executing, millisecondsToEnd}`. Needs `scenes_r` |
| `GET /api/3/channel-groups?include=state` | The groups; `state` maps each member's id to its current channel state. Needs `channelgroups_r` |
| `PATCH /api/3/scenes/{id}` with `EXECUTE` or `INTERRUPT` | 202; `EXECUTE` marks the scene running for its `estimatedExecutionTime`, or 409 if it is running. Needs `scenes_ea` |
| `PATCH /api/3/channel-groups/{id}` with `{"action": ...}` | 202 and the change applies to every online member; 400 if the action is not in the group's `possibleActions`. No valve 409. Needs `channelgroups_ea` |
| `GET /api/3/schedules` and `/schedules/{id}` | The schedules. With `include=subject,closestExecutions`: `subject` (the target's current channel, group or scene) and `closestExecutions` (`future`: one run an hour ahead for a schedule that is on, else empty; `past` from the fixture); without it, neither key. 404 for an unknown id. Needs `schedules_r` |
| `PATCH /api/3/schedules` with `{"enable": [ids]}` | 204; turns them on. A `_noFutureRun` schedule stays off; a `_deviceDisabled` one gives 400 and nothing changes; unknown ids are ignored. Needs `schedules_rw` |
| `PUT /api/3/schedules/{id}` | 200 with the schedule. 404 for an unknown id; 400 without `subjectType`, `subjectId`, `mode` or a non-empty `config`, or for a `_putRejected` schedule. `caption`, `mode`, `config`, `dateStart`, `dateEnd` and `retry` become the body's (omitted: `caption` and `dateEnd` null, `dateStart` now, `retry` true); `enabled: false` turns it off. Needs `schedules_rw` |
| `PATCH /api/3/channels/{id}` with `{"action": ...}` | 202 if the action is in the channel's `possibleActions` (state is updated), otherwise 400 |

The six management reads (`iodevices` to `users/current`) answer 400 to an `include` other than those above, so also
to `password`. Without an `include` they leave out its keys.

Test controls (no token needed):

| Request | Effect |
| --- | --- |
| `POST /_control/reset` | Restores the fixtures, scenes, groups and schedules and clears every setting below |
| `POST /_control/revoke-token` | Every later API request gets 401 |
| `POST /_control/fail` with `{"status": 500}` or `{"delayMs": 500}` | The next API request fails or is delayed |
| `POST /_control/devices/{id}/offline` | Marks that device as not connected |
| `POST /_control/scenes/{id}/running` with `{"ms": 5000}` | The scene runs for that long; `{"ms": 0}` makes it idle |
| `GET /_control/actions` | The actions accepted since the last reset: `{channelId, action}` for channels, `{subject: 'scene' or 'group', id, action}` for scenes and groups, and `{subject: 'schedule', id, action: 'ENABLE' or 'DISABLE'}` for schedules |

## Fixtures

`fixtures/` holds `token_info.json`, `channels.json` and `states.json`, recorded from a real account with
`just record-fixtures` (it reads `OSTOJA_LIVE_TOKEN`). The recorder sanitises them: captions, e-mails, GUIDs and
tokens become placeholders, and ids are renumbered consistently across the files. Entries marked
`"_handmade": true` add functions the recorded account lacks. Review the diff before committing a new recording.
Tests should find channels by function, never by id.

Of a channel's `extendedState` only the battery and signal keys are kept (`batteryLevel`, `batteryPowered`,
`wifiSignalStrength`, `wifiRSSI`, `bridgeNodeSignalStrength`). The hand-made switch and user-icon switch carry the
Wi-Fi keys, the hand-made door sensor (100) the bridge one.

`scenes.json` and `channel_groups.json` hold recorded entries and hand-made ones (found by their captions, such as
"Hand-made running scene" or "Hand-made valve group"). Fake-only keys: `_members` (a group's channel ids; a recorded
group gets the hand-made channels of its function) and `_runningMs` (the scene runs for that long at start and after
`reset`). The list answers leave out these keys and `_handmade`.

`user_icons.json` is hand-made, not recorded: it holds the icons that `/user-icons` serves, for the channels that
carry a `userIconId`.

`schedules.json` is hand-made (found by captions such as "Hand-made daily schedule"). Fake-only keys, never served:
`_past` (the past runs), `_noFutureRun` (enabling leaves it off), `_deviceDisabled` (enabling gives 400) and
`_putRejected` (a PUT gives 400).

`management.json` is hand-made and all made up (documentation addresses, an `example.org` e-mail): device details (the
other devices of `channels.json` get `deviceDefaults`), location access identifiers, client apps, access identifiers,
notifications and the account. The recorder does not record these routes, but a new recording can renumber ids, so check
`management.json` after one: device and location details whose id is not in `channels.json` are left out, and a device
whose location is gone takes its first channel's. A fixtures directory without the file has none of these items
(`users/current` then gives 404).
