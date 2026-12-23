# Design — sensors-meters-icons

Status: approved
Approved-by: Łukasz Sawicki · 2026-11-18
Revision: 2 (revision 1 approved 2026-11-17; revision 2 widens the no-reading text from the branch check)
Reads: docs/sdd/psp.md, docs/sdd/research/2026-11-17-sensors-and-history/research.md,
docs/sdd/design/mobile-app-foundation.md, docs/adr/0002-mobile-app-uses-supla-cloud-rest-with-pat.md,
docs/adr/0003-test-strategy-fake-cloud-live-suite-patrol.md, docs/adr/0005-flutter-app-structure-and-rest-client.md

## 1. Problem

After M1 the app shows thermometers, humidity-and-temperature sensors, switches, roller shutters and thermostats. Every
other channel on the account is listed as "unsupported in this version": humidity, wind, pressure and rain sensors,
door/window/flood/motion and other binary sensors, tanks, the electricity meters and impulse counters. Tiles have no
icon at all, so channels the user gave their own icon in the Supla web app look like any other. Milestone M2 of
`docs/roadmap.md` closes this gap. By the engineer's choice (2026-11-17) M2 is split: this feature covers the current
values of sensors and meters, battery level and user icons; history charts become a separate feature, `sensor-history`
(GitHub #9).

## 2. Goals and non-goals

Goals:

- G1 Show the current value of every read-only sensor function whose state the cloud reports (research K1, K3):
  humidity (42); wind (250), pressure (260), rain (270), weight (280), depth (210), distance (220); the binary
  sensors: opening sensors gateway (50), gate (60), garage door (70), door (100), roller shutter (120), roof
  window (125), window (230), no-liquid (80), hotel card (235), alarm armament (236), mail (240), container level
  (990), flood (1000), motion (1010), binary (1020); tanks container (980), septic tank (981), water tank (982).
- G2 Meters: on the tile, the electricity meter (310) shows total forward active energy and total active power, and
  the impulse counters (315, 320, 330, 340) show their calculated value and unit. Tapping a meter opens a detail
  screen with per-phase values (electricity) or counter details, and the price and total cost.
- G3 Show the battery level on any tile whose channel reports one.
- G4 Give every tile an icon: the user's own icon for any channel that has one, otherwise a built-in icon per kind.
- G5 Fixtures, fake cloud, live suite and Patrol cover each new state kind, the meter screen and icons.

Non-goals:

- History charts and `measurement-logs` (feature `sensor-history`).
- Weather station (290: the cloud reports no state keys), smoke/CO/gas sensors (not in the cloud's function list,
  research K2) and general-purpose measurement/meter: they stay "unsupported in this version".
- Sensor configuration (inverted logic, thresholds, adjustments) and any write to the cloud; the app shows what
  the cloud reports.
- Built-in icon variants chosen by `altIcon`, and dark icon variants (the app has no dark theme).
- Electricity meter reactive/apparent power, power factor, phase angle and reverse/reactive energy counters.
- A disk cache for icons; icons changed in the cloud show after the next app start.

> Superseded by ux-refresh design §11 · 2026-11-22: the app has a dark theme; dark icon variants are still not used:
> built-in icons follow the theme and user icons are drawn on a light backdrop in dark mode (ux-refresh design §5.1).

## 3. Constraints

- Supla Cloud REST API v3 only (ADR-0002). The token scopes stay `channels_r`, `channels_ea`, `locations_r`:
  `channels_r` covers channel state and the user-icon routes (research K12).
- Rate limit about 2000 requests per window (M1 design §3). Polling stays at 10 s; icons add one request per 50
  icon ids after the first load of a session, and at most one more round if that fails (§5.3).
- Clean Architecture approach B as in ADR-0005: domain and use cases import no Flutter or HTTP package; the REST
  client is hand-written and parses only the fields the app uses.
- Fixtures go through the sanitiser; no token, host, caption or channel/device/location id is committed. The
  engineer's own icon images are user content and are never recorded.
- Supla code is GPL-2.0; this feature copies none of it (research K17 of the M1 research).
- Tier L1.

> Superseded by channel-writes design §11 · 2026-12-03: the token also needs `channels_rw` since channel-writes
> (ADR-0014).
>
> Superseded by scenes-groups-schedules design §11 · 2026-12-06: the icon rule holds per tab: the channel list, the
> Scenes tab and the Groups tab each load their own icons (scenes-groups-schedules design §5.3).
>
> Superseded by scenes-groups-schedules plan T17 · 2026-12-08: the token needs the eight scopes of ADR-0016:
> `channels_r`, `channels_rw`, `channels_ea`, `locations_r`, `scenes_r`, `scenes_ea`, `channelgroups_r`,
> `channelgroups_ea`.
>
> Superseded by cloud-schedules design §11 · 2026-12-08: the token needs the ten scopes of ADR-0018.
>
> Superseded by management-token design §11 · 2026-12-23: the token needs the fourteen scopes of ADR-0024.
>
> Superseded by live-updates design §11 · 2026-12-10: REST v3 plus SRPC live values; the channel list polls every
> 10 s, or 60 s while SRPC is connected and every listed channel is covered (live-updates design §5.5).

## 4. Options considered

**Scope.** (a) All of M2 in one design; (b) split off history charts into `sensor-history` (chosen); (c) sensors and
meters only, icons later. History needs a new port, a chart library choice and handling of cumulative meter counters
(research K10, K13, K20), which is as much work as the rest together; splitting lets this part ship and keeps the
library decision in its own design.

**State model.**

| Option | For | Against |
| --- | --- | --- |
| A. Extend the flat `ChannelState` with nullable fields and two nested meter objects | Least change to M1 code | A wide class whose fields mostly do not apply; nothing ties a field to the functions that use it |
| **B. Sealed `ChannelState`, one subtype per state kind (chosen by the engineer)** | Each function maps to exactly one kind; the compiler checks that tiles, pending matching and parsing handle every kind | Rewrites M1's state parsing, tiles and pending matching |
| C. Flat state for sensors; meter screen fetches `GET /channels/{id}` itself | Polled state stays small | A second read path with its own refresh and errors |

Option A is the simplest. The engineer chose B: the number of state shapes grows from three to nine, and with A each
tile would have to know which of fifteen nullable fields apply to its function.

**Icons.** (a) `GET /user-icons?ids=…&include=images` once after the first channel load of a session, decoded images
kept in memory for the session (chosen); (b) one `GET /user-icons/{id}/{index}` per image with a disk HTTP cache (more
requests, a cache package); (c) as (a) plus a disk copy (storage and invalidation work). Both official apps download
each icon once and never refresh it (research K17); (a) refreshes on every app start.

**Battery.** Show it when present (chosen) or leave it to SRPC (M5). It costs one optional field.

## 5. Chosen design

Diagrams in [docs/sdd/diagrams/sensors-meters-icons/][diagrams] (`.puml` source beside each SVG):

- Components: ![components][d-components] ([source][s-components])
- Channel list load and poll with icons: ![load][d-load] ([source][s-load])

Actions are unchanged from M1 (its `poll-and-act` diagram).

ADRs:

- [ADR-0007][adr7] Channel state as a sealed type per state kind. Later milestones (M3 controls, M5
  live values) build on this shape, so the decision is recorded beyond this feature.

### 5.1 State kinds

`ChannelFunction` gains the ids in G1 and G2 and a `kind` that picks the state subtype. The adapter chooses the
subtype from the channel's function, never from the keys present, so a channel that is offline or reports nothing
still gets its kind with null values. Every subtype carries `batteryLevel` (int 0–100 or null).

| Kind | Functions | Fields (cloud `state` key) |
| --- | --- | --- |
| `SwitchState` | 130, 140, 960, 970 | `on` (`on`) |
| `ShutterState` | 110 | `shutPercent` (`shut`) |
| `ThermostatState` | 420 | `temperature` (`temperatureMain`), `targetTemperature` (`temperatureHeat`) |
| `ClimateState` | 40, 42, 45 | `temperature` (`temperature`), `humidity` (`humidity`) |
| `ScalarState` | 210, 220, 250, 260, 270, 280 | `value` (`value`; `depth` for 210, `distance` for 220) |
| `BinaryState` | the 15 binary sensors in G1 | `hi` (`hi`) |
| `TankState` | 980, 981, 982 | `fillLevel` (`fillLevel`, 0–100), `warning` (`warningLevel`), `alarm` (`alarmLevel`), `invalidSensor` (`invalidSensorState`) |
| `ElectricityMeterState` | 310 | `phases` (of `number`, `voltage`, `current`, `powerActive`, `totalForwardActiveEnergy`), `totalCost`, `pricePerUnit`, `currency` |
| `ImpulseCounterState` | 315, 320, 330, 340 | `calculatedValue`, `unit`, `counter`, `totalCost`, `pricePerUnit`, `currency` |
| `UnsupportedState` | every other function | none |

> Superseded by cover-controls design §11 · 2026-11-30: `ShutterState` serves 110, 115, 900, 910, 920, 930, 940 with
> `shutPercent`, `tiltPercent` (900/940) and `notCalibrated` (cover-controls design §5.1).
>
> Superseded by lighting-controls design §11 · 2026-11-30: `SwitchState` also serves the staircase timer 300, and a
> new `LightState` serves 180, 185, 190, 200, 205 with `on`, `brightness`, `whiteTemperature`, `hue`,
> `colorBrightness` (lighting-controls design §5.1).
>
> Superseded by thermostat-modes design §11 · 2026-11-30: `ThermostatState` serves 420 and 422 and also carries
> `mode`, `scheduleRunning` (`manual`), `temporaryChange` (`weeklyScheduleTemporalOverride`) and `targetCool`
> (`temperatureCool`) (thermostat-modes design §5.1).
>
> Superseded by open-close-controls design §11 · 2026-12-03: `BinaryState` also serves 10, 20, 30, 90 with the paired
> sensor's `hi`; a new `ValveState` serves 500 (`closed`, `manuallyClosed`, `flooding`, `motorProblem`);
> `ShutterState` also serves 950 (open-close-controls design §5.1).
>
> Superseded by thermostat-refinements design §11 · 2026-12-13: `ThermostatState` also carries `heating` (`heating`)
> and `cooling` (`cooling`), parsed under the same strict rule, and the derived `activity` (thermostat-refinements
> design §5.1, §5.2).

Parsing rules:

- A missing key gives null for that field. A key that is present with the wrong type, or a wrongly shaped `state`
  (not an object, `phases` not a list), makes the reply a `ServerError`, as M1 does today for unparseable 2xx answers
  (M1 design §5.3 Errors); polling backs off on it as before.
- As in M1, the measured temperature is read from `temperatureMain` or else `temperature`, and humidity from
  `humidityMain` or else `humidity`, for `ClimateState` and `ThermostatState` alike.
- Temperature ≤ −273 and humidity < 0 are the devices' "no reading" values, which the cloud passes through (research
  K3, X7); they become null. This applies to M1's thermometers, humidity-and-temperature sensors and thermostats too
  (§10). For wind, pressure, weight, depth and distance the cloud already turns the devices' −1 into null (research
  `cloudstate-functions-and-states.md` §3).
- `batteryLevel` comes from `state.extendedState.batteryLevel` when it is an integer 0–100; otherwise null. This is
  the one exception to the wrong-type rule above: `extendedState` is the device's last-known state as stored by the
  cloud, with no schema in the API, so an odd value there must not fail the channel list.
- `BinaryState.hi` is used as reported: the server applies the sensor's `invertedLogic` setting before the cloud
  reads the value (research `core-values.md` §2, binary sensors).
- Electricity meter: the cloud always sends three phases; keys of unsupported measures are absent, and supported
  measures of a phase the meter does not use read as 0 (research `cloudstate-meters-and-config.md` §1.2). `phases` keeps
  a phase only when at least one of its four values is non-zero, so the unused phases of a one-phase meter are not
  shown. When the `support` bit `POWER_ACTIVE_KW` (`0x100000`) is set, `powerActive` is in kW and is multiplied by 1000;
  otherwise it is in W. Energy is in kWh. The tile's totals are the sums over the kept phases of
  `totalForwardActiveEnergy` and `powerActive`; a total is null when no kept phase reports it.
- An empty `currency` string and a null one both mean "no price set"; cost and price are then not shown.

> Superseded by management-read-views design §11 · 2026-12-23: `batteryLevel` is no longer the one exception; the signal
> keys of `extendedState` are read the same way (management-read-views design §5.3).

### 5.2 Display

- **Leading icon.** M1 tiles have no icon. Every tile gains a leading icon: the user icon (§5.3), or else a built-in
  Material icon per kind, defined once in `channel_texts.dart`: switch `power_settings_new`, shutter `blinds`,
  thermostat `thermostat`, climate `thermostat`/`water_drop` (humidity-only), scalar `air` (wind), `speed`
  (pressure), `umbrella` (rain), `scale` (weight), `straighten` (depth, distance), binary `sensors`, tank
  `propane_tank`, meters `bolt` (electricity), `local_fire_department` (gas, heat), `water` (water), unsupported
  `help_outline`.
- Tiles otherwise keep M1's layout: caption, value, offline greying. Values and units by kind:
  - `ClimateState` and `ThermostatState`: as in M1, except that a missing temperature or humidity shows "—" (tile)
    and "Current —" (thermostat screen) (§10); humidity-only sensors show only humidity, `%`.

    > Superseded by thermostat-modes plan T10 · 2026-12-01: the tile still shows "—" for a missing temperature on
    > any thermostat; the thermostat screen shows "Current T" or "Current —" only for a 420, in the dial; a 422
    > screen shows the state line and the heat and cool rows, with no measured temperature (thermostat-modes design
    > §5.4).

  - `ScalarState`: wind `m/s` (1 decimal), pressure `hPa` (0), rain `mm` (2, see A2), weight `g` (0; `kg` with 2
    decimals from 2000 g), depth and distance `m` (2).
  - `BinaryState`: a label per function for `hi` true / false, defined once in `channel_texts.dart`: opening
    sensors "Closed" / "Open"; flood, no-liquid, container level "Alarm" / "OK"; motion "Motion" / "No motion"; mail
    "Mail" / "Empty"; hotel card "Card in" / "No card"; alarm armament "Armed" / "Disarmed"; binary "On" / "Off".
  - `TankState`: `fillLevel` %, plus "Warning" or "Alarm" when set, or "Sensor error" when `invalidSensor` is set.
  - Electricity meter: total forward active energy in kWh (2 decimals) and total active power in W (0); impulse
    counter: calculated value (3 decimals) and its unit (no unit shown when null).
  - A null value of a new kind shows "—"; M1's texts stay ("unknown" for a switch without `on`, "no target set" for
    a thermostat without a target). A tile with a `batteryLevel` adds the percentage with a battery glyph.

    > Superseded by thermostat-modes design §11 · 2026-11-30: a thermostat that is off shows "off" instead
    > (thermostat-modes design §5.3).

- Tapping an electricity meter or impulse counter tile opens `MeterScreen` (an `onOpenMeter` callback beside M1's
  `onOpenThermostat`), which shows the same channel from the list controller, so polling keeps it current as for the
  thermostat screen: per kept phase voltage (V), current (A), active power (W) and forward active energy (kWh); or the
  counter's calculated value, unit and raw counter; and, when a price is set, price per unit and total cost with the
  currency. `MeterScreen` counts as a channel screen for `PollController` and shows the shared `ErrorBanner`.

> Superseded by ux-refresh design §11 · 2026-11-22: every card shows its icon at the top left (ux-refresh design §5.3).
>
> Superseded by ux-refresh design §11 · 2026-11-22: channels are cards in a grid per location with a primary and a
> secondary value; offline cards use a muted style and the "offline" text (ux-refresh design §5.3).
>
> Superseded by ux-refresh plan T20 · 2026-11-22: offline cards with no attention state use a muted style; an offline
> alarm or sensor-error card keeps `errorContainer` and an offline tank warning keeps `tertiaryContainer`, each with
> the "offline" line and the value in `onSurfaceVariant` (ux-refresh design §5.3, revision 2).
>
> Superseded by open-close-controls design §11 · 2026-12-03: 10 and 90 use `lock`, 20 `fence`, 30 and 950 `garage`,
> 500 `plumbing`, chosen per function before the per-kind icon (open-close-controls design §5.4).

### 5.3 User icons

- `Channel` gains `userIconId` (int or null, from the channel's `userIconId`).
- New port `UserIconRepository.userIcons(Set<int> ids) -> Map<int, UserIcon>`, where `UserIcon` is
  `{id, images: List<Uint8List>}` (light images only, in the cloud's order). `SuplaCloudRestClient` implements it with
  `GET /api/3/user-icons?ids=<ids>&include=images`, at most 50 ids per request.
- Validation in the adapter: an icon is kept only if `images` is a list of 1–4 base64 strings, each decoding to at
  most 256 KiB that start with the PNG signature and whose PNG header (IHDR) declares at most 1024 × 1024 pixels. An
  invalid icon is dropped, not an error; a wrongly shaped body is a `ServerError`. `ChannelIcon` also decodes the image
  at the tile's display size (`ResizeImage`), so a large image is never decoded at full size.
- New use case `LoadUserIcons(channels)` asks the repository for every distinct non-null `userIconId` of the channels
  and returns the icons (nothing, without a request, when no channel has one). Splitting the ids into requests of up to
  50 is the adapter's job; if any of those requests fails, `userIcons` fails as a whole with the domain error, and an
  icon the adapter dropped as invalid is simply absent from the result, not a failure. The channel list controller calls
  `LoadUserIcons` once after the first successful load and keeps the result for the signed-in session; a new session
  (sign-in or app start) loads again. If the call failed, the controller calls it once more, for all channels, after the
  next successful poll; after that the session keeps what it has. So one session sends at most two rounds of icon
  requests. Errors from it are never shown, `Unauthorized` included: tiles keep built-in icons, and the polls report a
  real problem through M1's error handling (banner, or back to sign-in).
- `ChannelIcon` (Flutter widget) shows image `index` of the user icon, else the built-in icon. The index follows the
  cloud's visual-state order (research `cloudhist-user-icons.md` F2a): 1 when a `SwitchState` is on, a `BinaryState` is
  hi, or a `ShutterState` is fully shut; for tanks 0 when `fillLevel` is 0 or null, 2 when it is 100, 1 otherwise; for
  humidity-and-temperature 1 (temperature); 0 for every other kind, thermostats included (their off/on images are not
  chosen by state in this feature). An index beyond the icon's images uses image 0. If Flutter cannot decode an image,
  the built-in icon is shown.

> Superseded by lighting-controls design §11 · 2026-11-30: the index is also 1 when a `LightState` is on; the four
> visual states of 200 and 205 are not distinguished (lighting-controls design §5.3).
>
> Superseded by open-close-controls design §11 · 2026-12-03: a `ValveState` also uses image 1 when `closed` is true
> (open-close-controls design §5.4).
>
> Superseded by scenes-groups-schedules design §11 · 2026-12-06: `LoadUserIcons` takes icon ids; the channel list,
> the Scenes tab and the Groups tab each call it with their own ids, under the same once-plus-one-retry rule, so a
> session sends at most two rounds of icon requests per tab (scenes-groups-schedules design §5.3).

### 5.4 Pending, polling and actions

- `/channels/states` items carry no function id, so the state kind cannot come from the poll reply. The port changes
  to `ChannelRepository.channelStates(Map<int, ChannelFunction> functions)`: `RefreshChannelStates` passes the
  function of every loaded channel, the adapter parses each state with its channel's function, and states of ids not
  in the map are ignored (as M1 already ignores unknown ids).
- `RefreshChannelStates` rebuilds each channel with the new state and online flag and keeps every other field,
  `userIconId` included.
- `PendingTracker` matches on the state kind (`SwitchState.on`, `ThermostatState.targetTemperature`); its rules and
  timings are M1's. Polling never requests icons except for the retry in §5.3. No action is added.

> Superseded by cover-controls design §11 · 2026-11-30: `PendingTracker` also matches `ShutterState.shutPercent`
> within 2 points for a `ShutPartially` with a position; timings stay M1's (cover-controls design §5.5).
>
> Superseded by lighting-controls design §11 · 2026-11-30: it also matches `LightState.on` for `TurnOn`/`TurnOff`,
> and every value of a `SetLight` within 2 points (hue within 2 degrees across 359–0); timings stay M1's
> (lighting-controls design §5.5).
>
> Superseded by thermostat-modes design §11 · 2026-11-30: it also matches thermostat on/off, `scheduleRunning` and
> both targets of `SetTemperatures`; timings stay M1's (thermostat-modes design §5.6).
>
> Superseded by open-close-controls design §11 · 2026-12-03: it also matches `ValveState.closed` for a valve's
> Open/Close; timings stay M1's (open-close-controls design §5.5).

### 5.5 Fixtures, fake cloud and live checks

- **Live check first (plan task 1, read-only).** One `GET /channels?include=state` and one `GET /channels/states`
  against the engineer's account, written up as evidence with counts per function, state key names per function,
  whether `extendedState.batteryLevel` appears in each reply, the electricity meters' `support` bits and number of
  non-zero phases, how many channels have a `userIconId`, and the order of magnitude of any rain value. No values with
  ids or captions. It confirms or corrects A1–A3 before the parsers are written.
- **Sanitiser.** The state allow-list adds `hi`, `value`, `depth`, `distance`, `fillLevel`, `warningLevel`,
  `alarmLevel`, `invalidSensorState`, `soundAlarmOn`, `support`, `phases` (each phase limited to the keys of §5.1 plus
  `frequency`), `totalCost`, `pricePerUnit`, `currency`, `counter`, `calculatedValue`, `impulsesPerUnit`, `unit`, and
  `extendedState` limited to `batteryLevel` and `batteryPowered`. It removes `flooded`, which the cloud never sends
  (research X3). Channels keep `userIconId` only as null: recorded icon references are cleared. Free-text values
  follow the sanitiser's fixed patterns: `currency` is kept only when it is three capital letters, and `unit` only when
  it is one of the cloud's defaults (`kWh`, `m³`, `GJ`) or matches `^[A-Za-z0-9³²/ ]{1,8}$`; otherwise it is replaced
  by `unit`.
- **Hand-made entries** for each kind and function group the account lacks, plus one channel with a hand-made user
  icon. `fixtures/user_icons.json` holds hand-made icons whose images are small generated PNGs; real icons are never
  recorded.
- **Fake cloud** serves `GET /user-icons` (`ids`, `include=images`) from that file.
- Fixtures are re-recorded with `just record-fixtures` and the diff reviewed before commit, as in M1.

> Superseded by cover-controls design §11 · 2026-11-30: the cover entries are added to the fixture files by hand in
> cover-controls, then regenerated by recording (cover-controls design §5.6).
>
> Superseded by lighting-controls design §11 · 2026-11-30: the lighting-controls light entries are added to the
> fixture files by hand, marked `"_handmade": true`, then regenerated by recording (lighting-controls design §5.6).
>
> Superseded by thermostat-modes design §11 · 2026-11-30: the hand-made 422 is added to the fixture files by hand,
> then regenerated by recording; the sanitiser replaces recorded schedules with a made-up one (thermostat-modes
> design §5.7).
>
> Superseded by open-close-controls design §11 · 2026-12-03: the open-close-controls entries are added by hand, then
> regenerated by recording (open-close-controls design §5.7).
>
> Superseded by scenes-groups-schedules plan T17 · 2026-12-08: `scenes.json` and `channel_groups.json`, and the
> hand-made group-member channels in `channels.json` and `states.json`, were written by hand once to equal
> `addHandmade` (scenes-groups-schedules T5); the next `just record-fixtures` regenerates them.
>
> Superseded by management-read-views design §11 · 2026-12-23: the sanitiser also keeps `wifiSignalStrength`, `wifiRSSI`
> and `bridgeNodeSignalStrength` in `extendedState` (management-read-views design §5.9).

## 6. Architecture

Approach B (Clean Architecture), as in M1 and ADR-0005. New or changed elements:

| Layer | Directory | Elements |
| --- | --- | --- |
| Domain / Entities | `lib/domain/entities/` | `ChannelState` becomes sealed with the subtypes of §5.1 and `ElectricityMeterPhase`; `ChannelFunction` new ids and `kind`; `Channel.userIconId`; new `UserIcon` |
| Domain / Repositories (ports) | `lib/domain/repositories/` | new `UserIconRepository`; `ChannelRepository.channelStates` takes the channel functions (§5.4) |
| UseCases | `lib/use_cases/` | new `LoadUserIcons`; `RefreshChannelStates` passes the functions and keeps `userIconId` |
| Entry / Adapters | `lib/entry/adapters/` | `SuplaCloudRestClient`: state parsing per kind, `userIconId`, implements `UserIconRepository` |
| Entry / Framework | `lib/entry/flutter/` | `channels/channel_tile.dart` per kind, leading icon, `onOpenMeter`; `channels/channel_list_screen.dart` passes `onOpenMeter`; `channel_texts.dart` units, labels and built-in icons; new `icons/channel_icon.dart`; new `meters/meter_screen.dart`; `channels/channel_list_controller.dart` icon cache and retry; `pending_tracker.dart` matches by kind; `thermostat/thermostat_screen.dart` reads `ThermostatState` |
| Entry / Config | `lib/entry/config/app.dart` | the per-account client also provides `UserIconRepository`; wires `LoadUserIcons`; `MeterScreen` route |
| Test support | `packages/supla_fake_cloud/` | sanitiser allow-lists, hand-made entries, `user_icons.json`, `/user-icons` route |

`test/unit/architecture_test.dart` keeps enforcing the import rules; `UserIcon` uses `dart:typed_data`, not Flutter.

## 7. Security-relevant surface

- **Inputs:** more fields of the cloud's channel and state replies, parsed defensively (§5.1); icon images from the
  cloud (base64 PNG, user-supplied content): size, count and signature checked in the adapter, decoded by Flutter's
  image codec, never written to disk.
- **Trust boundaries:** unchanged from M1 (phone ↔ Supla Cloud over HTTPS; emulator ↔ fake cloud on `10.0.2.2`, debug
  only).
- **Secrets and scopes:** unchanged; no new scope (research K12).
- **Network exposure:** one more GET endpoint called by the app; the fake cloud gains one route on `127.0.0.1`.
- **PSP §3 data:** adds energy use, costs and sensor states of the engineer's home (personal data, confidential) to
  the data shown and to the fixtures; user icons are held in memory only and never committed. PSP §2 context
  unchanged.

## 8. Testing approach

| Level | What | Where |
| --- | --- | --- |
| Unit | `ChannelFunction.fromId` and `kind` for every id in G1/G2 and an unknown id; `LoadUserIcons` asks for distinct ids, makes no request when no channel has an icon, propagates a failure; the list controller retries the whole call once after the next successful poll and never again in that session, and shows no banner or sign-in for icon errors; `RefreshChannelStates` passes functions and keeps `userIconId`; icon index rule per kind; `PollController` keeps polling while `MeterScreen` is on top | `test/unit/` |
| Widget | A tile per kind with values and units, null values as "—", binary labels, tank warning/alarm/sensor error, battery shown only when present, offline greying, built-in icon per kind on every tile; meter screen (phases, counter, cost hidden without price); user icon shown, fallback when absent or undecodable; pending still clears for switches and thermostats | `test/widget/` |
| Integration | Adapter against the fake cloud: every kind parsed from the fixtures, `userIconId`, `/user-icons`, `/channels/states` parsed by the given functions; with `MockClient`: missing keys → null fields, a wrongly typed key or `state` not an object → `ServerError`, the `temperatureMain`/`humidityMain` fallbacks, −273 / −1 → null, empty currency, `phases` with zero phases dropped, `POWER_ACTIVE_KW` scaling; icon validation (too many images, oversize, not PNG, IHDR over 1024 × 1024, bad base64 → icon dropped; body not a list → `ServerError`); more than 50 icon ids split into several requests, and one failed request among them fails `userIcons` as a whole with no partial result | `test/integration/` |
| Live | Read-only: every channel's state parses into its kind with no `ServerError`; `/user-icons` for the account's icon ids returns icons that pass validation. GET only; the safe-channel `STOP` test is unchanged | `test/live/` |
| UX | Patrol: list shows a binary sensor, a tank and a meter value; tapping the meter opens its screen; the hand-made user icon is shown | `patrol_test/` |
| Sanitiser | Allow-lists keep the new keys, drop `flooded`, clear `userIconId`, limit `extendedState` | `packages/supla_fake_cloud/test/` |

## 9. Open questions

- Rain unit (A2): settled by plan task 1 if the account has a rain sensor; otherwise A2 stands.
- Whether the engineer's cloud serves smoke/CO/gas functions (research K2): if task 1 finds them, they are added in
  a later change; until then they show as unsupported.

## 10. Behaviour changes and consequences

- **Newly supported functions.** Channels of the functions in G1 and G2 showed "unsupported in this version"; they
  now show their values. Relied on by the widget test for the unsupported label and the integration test that
  expects `unsupported` for some fixture channels (research `ostoja-fixtures.md` §4); consequence: those tests, and
  `test/unit/domain/channel_function_test.dart`, whose "any other id maps to unsupported" case uses id 100 (now the
  door sensor), move to a function that stays unsupported (for example 290).
- **Meter tiles open a screen.** Tapping an electricity meter or impulse counter did nothing; it now opens
  `MeterScreen`, and polling runs while it is on top. Relied on by `PollController`'s rule "a channel screen is the
  top route"; consequence: the meter screen registers as one, like the thermostat screen.
- **User icons on all channels.** Every channel with a `userIconId`, M1 functions included, shows the user's image
  instead of the built-in one; consequence: per session one request per 50 icon ids after the first load, plus at
  most one retry round. M1 design §5.3's 360 polling requests an hour still holds; icons add at most 2 × ⌈ids/50⌉
  requests per session. Errors of the icon call are never shown and never send the user to sign-in, unlike M1's rule
  for other calls (M1 design §5.3 Errors); the next poll reports the same problem through that rule.

  > Superseded by scenes-groups-schedules plan T17 · 2026-12-08: the rule holds per tab; the channel list, the Groups
  > tab and the Scenes tab each send at most two rounds after their own first load.
- **Wrongly typed keys of other kinds.** M1 parsed `on`, `shut`, `temperature*`, `humidity*` and `temperatureHeat` on
  every channel, so a wrongly typed one of these keys on any channel, even an unsupported one, failed the whole reply.
  Now only the keys of the channel's own kind are checked, and `UnsupportedState` checks none. Relied on by no spec or
  test; consequence: fewer failed replies.
- **Battery.** Tiles of channels that report a battery level show it; no M1 tile changes otherwise.
- **"No reading" temperatures and humidity.** M1 showed a thermometer, humidity-and-temperature sensor or thermostat
  reporting −273 °C or −1 % as that number, and a temperature or humidity the cloud did not send as "unknown" ("Current
  unknown" on the thermostat screen). Both are now null and show "—" (thermostat screen: "Current —") (revision 2;
  engineer's choice 2026-11-17 in plan T10, confirmed 2026-11-18). "unknown" stays for a switch without `on` and a
  shutter without a position. Relied on by no M1 spec (M1 states "unknown" only for 960/970 `state.on`); consequence:
  `channel_list_screen_test.dart` and `thermostat_screen_test.dart` cover the "—" text.
- **`ChannelState` is sealed.** M1 code that read `channel.state.on`, `.temperature` or `.targetTemperature`
  (tiles, thermostat screen, `PendingTracker`, adapter) switches to the subtypes; behaviour for M1 functions is
  unchanged. Relied on by M1's unit, widget and integration tests; consequence: those tests are updated to build
  subtype states.
- **Sanitiser output.** Fixtures gain state keys and hand-made entries; `flooded` is no longer kept, `userIconId` is
  cleared. Relied on by every fake-cloud test and the Patrol suite (they find channels by function); consequence:
  fixtures are re-recorded and reviewed once.
- **Leading icon on every tile.** M1 tiles had no icon; every tile now has a leading user or built-in icon. Relied on
  by M1's widget tests that find tiles by text (unaffected) and the Patrol suite (finds by text); consequence: a
  narrower text column on each tile.
- **State refresh needs the functions.** `ChannelRepository.channelStates()` took no argument; it now takes the
  loaded channels' functions. Relied on by `RefreshChannelStates`, its unit tests and the adapter's integration
  tests; consequence: those tests pass the functions.

> Superseded by cover-controls design §11 · 2026-11-30: "unknown" still shows for a shutter without a position,
> except a cover the cloud marks not calibrated, which shows "Not calibrated" (cover-controls design §5.3).

## 11. Effect on existing specs

| Artifact | Section | Statement | Kind | What holds now |
| --- | --- | --- | --- | --- |
| docs/sdd/design/mobile-app-foundation.md | 5.2 Ports and domain types | "ChannelState { on?, shutPercent?, temperature?, humidity?, targetTemperature? }" (code block, alignment spaces collapsed) | stale | `ChannelState` is sealed with one subtype per kind and a `batteryLevel` (sensors-meters-icons design §5.1) |
| docs/sdd/design/mobile-app-foundation.md | 5.3 Flows, Supported functions | "Every other function shows its caption and an "unsupported in this version" label" | stale | The functions in sensors-meters-icons §2 G1/G2 are also supported, read-only; every remaining function shows the label (sensors-meters-icons design §5.1) |
| docs/sdd/design/mobile-app-foundation.md | 5.2 Ports and domain types | "channelStates() -> Map<channelId, (ChannelState, online)>" (code block, alignment spaces collapsed) | stale | `channelStates(functions)` takes the function of each loaded channel (sensors-meters-icons design §5.4) |
| docs/sdd/design/mobile-app-foundation.md | 5.3 Flows, Errors | "`Unauthorized` (401/403 → back to sign-in with the reason)" | stale | Errors of the user-icon call are never shown and never send the user to sign-in; the next poll reports the problem by M1's rule (sensors-meters-icons design §5.3) |
| docs/sdd/design/mobile-app-foundation.md | 5.4 Fake Supla Cloud | "It serves `/token-info`, `/channels`, `/channels/states` and `PATCH /channels/{id}` from JSON fixtures" | stale | It also serves `GET /user-icons` from hand-made icons (sensors-meters-icons design §5.5) |
| docs/sdd/plan/mobile-app-foundation.md | T4 Test first | "ids 40, 45, 110, 130, 140, 420 map to their functions, any other id maps to `unsupported`" | stale | The ids of sensors-meters-icons design §2 G1 and G2 also map to their functions, read-only; the "any other id" case includes 290 now that 100 is supported (sensors-meters-icons design §10 Newly supported functions) |
| docs/sdd/plan/mobile-app-foundation.md | T7 Steps 3 | "Append hand-made entries, marked `"_handmade": true`, only for supported functions the account lacks (for example a roller shutter) and one unsupported function" | stale | `addHandmade` adds one entry per state kind and function group the recording lacks, one unsupported function (290), and a hand-made `POWERSWITCH` with `userIconId` 1 (sensors-meters-icons design §5.5, §10 Sanitiser output) |

## 12. Assumptions

- A1: `GET /channels/states` carries the same state keys per function as `GET /channels?include=state`, including
  `extendedState` and the meter `phases` (both use the cloud's one state getter, research K3). Checked by plan task 1.
- A2: The rain sensor's REST `value` is in millimetres. The cloud multiplies the server's value by 1000 and the
  Android app divides the raw device value by 1000 to show mm, so the REST unit is not settled (research X4). Checked
  by plan task 1 when the account has a rain sensor.
- A3: The battery keys are `extendedState.batteryLevel` (0–100) as named in the cloud's code and mocks (research K4).
  Checked by plan task 1.
- A4: The cloud stores user icon images as PNGs normalised to 210×156 px (research K16), well under the 256 KiB limit.

[diagrams]: ../diagrams/sensors-meters-icons/
[d-components]: ../diagrams/sensors-meters-icons/components.svg
[d-load]: ../diagrams/sensors-meters-icons/load-with-icons.svg
[s-components]: ../diagrams/sensors-meters-icons/components.puml
[s-load]: ../diagrams/sensors-meters-icons/load-with-icons.puml
[adr7]: ../../adr/0007-channel-state-sealed-per-kind.md
