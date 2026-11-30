# Findings: ostoja-app (local, app internals)

Category: `ostoja-app` (local). Scope: research plan "Per-gatherer scope" item 1. Method: read-only inspection of
`apps/mobile/lib`, `apps/mobile/test`, `apps/mobile/patrol_test`, `packages/supla_fake_cloud/lib`, `packages/supla_fake_cloud/fixtures`
(names only). No live request, no action sent, no token or host read. Access date: 2026-11-30. All paths are
relative to `/home/lsawicki/Projects/CDV/ostoja`. Line numbers are from the working tree on branch `control-breadth`.

No design recommendation is made here. The "files an added kind would touch" list in section 11 is a factual map only.

---

## 1. Function id to state kind to actions (the dispatch chain)

The chain is: cloud `functionId` -> `ChannelFunction.fromId` -> `ChannelFunction.kind` -> `StateKind` -> adapter
`_state` switch -> sealed `ChannelState` subtype. Controls are chosen separately by `ChannelFunction.isControllable`
and `ChannelFunction.offers`, both hand-written switches; the cloud's `possibleActions` is not read anywhere.

| Step | Where | Evidence |
| --- | --- | --- |
| Id to enum | `lib/domain/entities/channel_function.dart:6-45` (enum with `const ChannelFunction(this.id)`); `fromId` at `:51-54` returns `unsupported` for any id not in the enum (also `-1`) | `channel_function.dart:51-54` |
| Enum to kind | `channel_function.dart:57-93` (`get kind`, exhaustive switch, no default) | `:57-93` |
| Kind to state subtype | adapter `_state` switch `supla_cloud_rest_client.dart:255-315` (exhaustive over `StateKind`) | `:257-314` |
| Controllable set | `channel_function.dart:108-111`: `powerSwitch`, `lightSwitch`, `rollerShutter`, `thermostat` only | `:108-111` |
| Offered actions | `channel_function.dart:114-119`: `powerSwitch`/`lightSwitch` offer `TurnOn`/`TurnOff`; `rollerShutter` offers `Reveal`/`Shut`/`Stop`; `thermostat` offers `SetTemperature`; `_` offers nothing | `:114-119` |
| `possibleActions` | No reference in `lib/` (grep for `possibleActions` returns nothing). Also no reference to `config` other than `temperatureConstraints` (`supla_cloud_rest_client.dart:243-253`) | grep, high |

Current mapping of the function ids that M3 concerns (only ids the enum knows):

| Id | Enum case | Kind | Current behaviour in app | Evidence |
| --- | --- | --- | --- | --- |
| 60 | `gateSensor` | `binary` (read-only) | `hi` label Closed/Open | `channel_function.dart:11`, `:71-85`; `channel_texts.dart:42-55` |
| 70 | `garageDoorSensor` | `binary` | same | `:12`, `:71-85` |
| 100 | `doorSensor` | `binary` | same | `:14`, `:71-85` |
| 120 | `rollerShutterSensor` | `binary` | same | `:16`, `:71-85` |
| 125 | `roofWindowSensor` | `binary` | same | `:17`, `:71-85` |
| 230 | `windowSensor` | `binary` | same | `:22`, `:71-85` |
| 50 | `openingSensorGateway` | `binary` | same | `:10`, `:71-85` |
| 1000 | `floodSensor` | `binary` (alarm-styled) | `Alarm`/`OK`, error container | `channel_texts.dart:45-47`; `channel_card.dart:63-68` |
| 960 | `pumpSwitch` | `switchKind`, not controllable | switch state read; no control | `channel_function.dart:58-60`, `:108-119` |
| 970 | `heatOrColdSourceSwitch` | `switchKind`, not controllable | same | `:61`, `:108-119` |
| 290 | not in enum | `unsupported` | card text "unsupported in this version" | `channel_function.dart:51-54`; `channel_texts.dart:173` |
| 130 / 140 | `powerSwitch` / `lightSwitch` | `switchKind`, controllable | on/off `Switch` on card | `channel_card.dart:195-212` |
| 110 | `rollerShutter` | `shutter` | Reveal/Shut/Stop buttons | `channel_card.dart:214-224` |
| 420 | `thermostat` | `thermostat` | opens thermostat screen | `channel_card.dart:43-50` |

Dimmer (`lightSwitch`-like), RGB/CCT, gate-as-command, lock, valve, other blind/window control, staircase timer,
HVAC mode, and rename functions have no enum case today. The fake cloud, the fixtures and the live account are
other gatherers' scope.

Confidence: **high** (direct reads of the switches; the enum and `kind`/`offers` are exhaustive in the code shown).

---

## 2. Action path and payloads (what the app sends)

`ChannelAction` is a sealed class with six subtypes (`lib/domain/entities/channel_action.dart:1-29`):
`TurnOn`, `TurnOff`, `Reveal`, `Shut`, `Stop` (no fields), and `SetTemperature(double celsius)` (`:25-29`).

Wire mapping, in `SuplaCloudRestClient.execute` (`supla_cloud_rest_client.dart:86-100`):

| Action | Wire `action` | Extra body fields | Evidence |
| --- | --- | --- | --- |
| `TurnOn` | `TURN_ON` | none | `:89-91` |
| `TurnOff` | `TURN_OFF` | none | `:91` |
| `Reveal` | `REVEAL` | none | `:92` |
| `Shut` | `SHUT` | none | `:93` |
| `Stop` | `STOP` | none | `:94` |
| `SetTemperature` | `HVAC_SET_TEMPERATURE` | `temperature` = the double | `:95`, `:97` |

- Sent as `PATCH channels/<id>` with JSON body, `Content-Type: application/json` (`:99`; `_send` `:388-403`).
- The `switch` over `ChannelAction` is exhaustive (no default), so any new subtype fails to compile here (`:89-96`).
- Response handling (`_send` `:418-426`): 401/403 -> `Unauthorized`; 5xx -> `ServerError`; any other 4xx with
  `isAction` -> `ActionRejected` (`:423-424`). Any status below 400 is success; the cloud answers 202 (`CLAUDE.md`
  "Supla Cloud facts"; `test/live/supla_cloud_live_test.dart` STOP test).
- Use-case path: `ExecuteChannelAction.call` (`lib/use_cases/execute_channel_action.dart:181-182`) for everything
  except temperature; `SetThermostatTemperature.call` builds `SetTemperature(celsius)` (`lib/use_cases/set_thermostat_temperature.dart:192-193`).
- `ChannelListController.act` (`lib/entry/flutter/channels/channel_list_controller.dart:125-146`) special-cases
  `SetTemperature` (`:129-130`), routes all others through `_execute` (`:131-132`), clears the action error (`:126`),
  starts pending (`:143`), then `poll.refreshNow()` (`:145`). `ActionRejected` is stored per channel (`:134-137`);
  other domain errors go to the banner (`:138-142`, `_handle` `:148-160`).

Confidence: **high**.

---

## 3. Shutter, end to end (the pattern a new control kind would follow)

- Domain state: `ShutterState { int? shutPercent; batteryLevel }` (`lib/domain/entities/channel_state.dart:93-100`).
- Adapter parse: `StateKind.shutter` -> `ShutterState(shutPercent: (s['shut'] as num?)?.toInt())`
  (`supla_cloud_rest_client.dart:262-265`). No config is read for shutters.
- Actions: `Reveal`, `Shut`, `Stop` (`channel_action.dart:13-23`); offered by `ChannelFunction.offers` (`channel_function.dart:116`).
- Card: `isShutter(channel)` is defined as `channel.function.offers(const Stop())` (`ui/channel_card.dart:14`).
  Buttons `Reveal`, `Shut`, `Stop` are built in `_shutterButtons` (`channel_card.dart:214-224`), shown when
  `isShutter(c)` (`:174`), disabled offline (`:215-216`).
- Card value line: `ShutterState` -> `'Shut <n> %'` or `'unknown'` (`channel_texts.dart:163-164`).
- Layout: a shutter card takes a whole row of its own in the list (`channel_list_screen.dart:139-157`, specifically
  `:143-146`); a short last row is padded only for non-shutters (`:121-126`). The rule keys on `isShutter`, i.e. on
  whether `Stop` is offered, not on the kind.
- Icon: built-in `Icons.blinds` for `StateKind.shutter` (`channel_texts.dart:100`). User-icon image index: shut 100 % is
  image 1, else 0 (`lib/entry/flutter/icons/channel_icon.dart:16`).
- Pending: `Reveal() || Shut() || Stop() => true` (`lib/entry/flutter/pending_tracker.dart:272`): any refresh newer than
  the action clears pending, whatever the state says. See section 5.
- Tests: `test/unit/domain/channel_function_test.dart:106` (offered set), `test/widget/channel_card_test.dart:120`
  ("shutter exposes its buttons"), `test/unit/entry/pending_tracker_test.dart:60` ("shutter pending clears at the first
  refresh after the action"), `test/unit/entry/pending_tracker_test.dart:114` (refresh not newer does not clear),
  `patrol_test/app_test.dart:118` ("stop a shutter"), `test/live/supla_cloud_live_test.dart` STOP test on the safe
  channel (function checked to be `rollerShutter` before sending).

Confidence: **high**.

---

## 4. Thermostat, end to end

- Domain state: `ThermostatState { double? temperature; double? targetTemperature; batteryLevel }`
  (`channel_state.dart:103-115`). It has no mode, no heat/cool, no schedule, no flags field.
- Adapter parse: `temperature` from `temperatureMain` else `temperature`; `targetTemperature` from `temperatureHeat`
  (`supla_cloud_rest_client.dart:266-270`). `-273` or lower is "no reading" (`:318-322`).
- Config read: only `temperatureConstraints` and `defaultTemperatureConstraintName` (default `room`) via `_range`
  (`:243-253`), giving `Channel.temperatureRange` (`lib/domain/entities/channel.dart:42,52`). This is the only `config`
  field the app reads.
- Actions: `SetTemperature(double)` only (`channel_action.dart:25-29`); offered by `thermostat` only (`channel_function.dart:117`).
- Card: `_onTap` opens the thermostat screen when `offers(SetTemperature(0))` (`ui/channel_card.dart:43-50`); primary value
  `'<temp>'`, secondary `'target <t>'` or `'no target set'` (`channel_texts.dart:165-166`, `:177-195`).
  Tint is by the measured temperature (`channel_card.dart:70-76`, `ui/temperature_tint.dart:12`).
- Route: `app.dart:289-294` pushes `ThermostatScreen(controller: _controller, channelId: channel.id)`.
- Screen: `lib/entry/flutter/thermostat/thermostat_screen.dart`.
  - Range: `channel.temperatureRange ?? _defaultRange` (`:66`); `_defaultRange` is 5.0 to 30.0 (`:31`).
  - Current target: from state (`:68`). The user's choice `_chosen` is reset when the cloud's target changes (`:69-73`).
  - Dial: `TemperatureDial` (`ui/temperature_dial.dart`), step `temperatureStep = 0.5` (`:8`), `snapTemperature` (`:16-20`).
  - Stepper buttons `target-down` / `target-up` (`thermostat_screen.dart:123-138`), step 0.5.
  - Confirm button `target-confirm` sends `SetTemperature(target)` via `list.act` (`:147-153`), enabled only when
    `target != current` (`:149`).
  - Shows `pendingText` and the action error (`:154-160`).
- Shared base: `ChannelScreenState` mixin (`ui/channel_screen.dart:233-252`) gives `channel` lookup by id and the
  polling-on-top-route call.
- Pending: `SetTemperature` confirmed when `|target - celsius| <= 0.05` (`pending_tracker.dart:220`, `:267-270`).
- Tests: `test/widget/thermostat_screen_test.dart` (screen, polling at 10 s across push and pop, `:333`),
  `test/widget/temperature_dial_test.dart`, `test/unit/entry/temperature_dial_test.dart`,
  `test/unit/use_cases/set_thermostat_temperature_test.dart`, `test/integration/supla_cloud_rest_client_test.dart:223`
  (sends `HVAC_SET_TEMPERATURE` with temperature), `patrol_test/app_test.dart:139` and `:165`.

Confidence: **high**.

---

## 5. PendingTracker (matching requested to observed state)

- Timeout 30 s (`lib/entry/flutter/pending_tracker.dart:219`); after it, status `notConfirmed` (`:238-240`).
- `start` records the action with `afterGeneration` (`:228-245`). `onRefresh(channels, startedAt)` clears the entry when
  `startedAt > entry.afterGeneration` and `_confirms(action, channel)` is true (`:249-262`).
- Confirmation rules (`:264-278`), the only per-action logic:
  - `TurnOn`/`TurnOff`: `SwitchState.on == expected` (`:265-266`, `:275-278`); any other state is never confirmed.
  - `SetTemperature(celsius)`: `ThermostatState.targetTemperature` within 0.05 (`:267-270`); otherwise false.
  - `Reveal() || Shut() || Stop()`: always true (`:272`), so the state is not checked.
- The switch over `ChannelAction` at `:264-273` is exhaustive (no default): a new action subtype must be given a rule here.
- `pendingText` maps to `'pending'` / `'Not confirmed by the device'` (`channel_texts.dart:81-86`).
- One instance per app, shared by the list and the thermostat screen (`pending_tracker.dart:216-217`; wired in
  `app.dart`).
- Tests: `test/unit/entry/pending_tracker_test.dart:22` (switch), `:35` (thermostat within 0.05), `:60` (shutter),
  `:68` (refresh without channel), `:74` (30 s), `:88` (not confirmed clears), `:100` (new action restarts), `:114`.

Confidence: **high** for the code; **medium** for the consequence that a dimmer or lock would need its own rule (inference
from the exhaustive switch, not from a stated design).

---

## 6. Poll and refresh

- `PollController`: 10 s normal (`lib/entry/flutter/poll_controller.dart:14`), 60 s after 3 consecutive failures
  (`:15-16`).
- `RefreshChannelStates` passes each channel's `function` to `channelStates` and keeps the channel when a state is missing
  (`lib/use_cases/refresh_channel_states.dart:206-225`). So a state's kind always comes from the channel's function.
- `channelStates` returns only ids present in the function map (`supla_cloud_rest_client.dart:72-82`, filter
  `functions[s['id'] as int] case final function?`).
- Online flag: from the `connected` key of the state (`:237`) for the list; from the devices list for the states call
  (`:68-71`, `:80`).

Confidence: **high**.

---

## 7. Texts and icons per kind

Text and icon are chosen by kind or by function in `lib/entry/flutter/channel_texts.dart`:

- `tileValueText` (`:150-174`) is an exhaustive switch over `ChannelState` with no default: a new subtype must be added
  here. Per kind: switch `on`/`off`/`unknown` (`:158-162`); shutter `Shut n %` (`:163-164`); thermostat temp + secondary (`:165-166`);
  scalar (`:167`); binary (`:168`); tank (`:169`); meter (`:170-171`); impulse counter (`:172`); unsupported (`:173`).
- `cardPrimary` (`:177-188`) and `cardSecondary` (`:191-205`) have a `_` default.
- Binary labels per function (`formatBinary`, `:42-56`): default `Closed`/`Open`; alarm-styled `Alarm`/`OK` for
  `noLiquidSensor`, `containerLevelSensor`, `floodSensor`; `Motion`/`No motion`; `Mail`/`Empty`; `Card in`/`No card`;
  `Armed`/`Disarmed`; `On`/`Off` for `binarySensor`. No text exists for gate, garage, lock, valve or window states other
  than the generic `Closed`/`Open`.
- Built-in icons (`builtInIcon`, `:89-108`): per function for some sensors and meters; otherwise per `StateKind`
  (`switchKind` -> `power_settings_new`, `shutter` -> `blinds`, `thermostat`/`climate` -> `thermostat`,
  `binary` -> `sensors`, `unsupported` -> `help_outline`). The inner `StateKind` switch is exhaustive (`:98-107`).
- User icons: image index by state (`lib/entry/flutter/icons/channel_icon.dart:11-28`): `SwitchState`/`BinaryState` on/hi
  -> 1; shutter 100 % -> 1; tank 0/null -> 0, 100 -> 2, else 1; humidity-and-temperature -> 1; `_` -> 0 (`:22-26`).
  Icon bytes are validated as PNG, at most 256 KiB, at most 1024 px (`supla_cloud_rest_client.dart:160-222`).
- Card semantics label: `'${c.caption}, ${tileValueText(c)}'` (`ui/channel_card.dart:138`).

Confidence: **high**.

---

## 8. Card, list and screen wiring

- `ChannelCard` (`lib/entry/flutter/ui/channel_card.dart`):
  - Tap target `_onTap` (`:43-50`): meters -> meter screen; climate -> history; a function offering `SetTemperature` -> thermostat; else none.
  - Attention colour (`:52-68`): alarm for `hi` on flood, no-liquid or container-level sensors, and tank alarm or invalid sensor;
    warning for a tank warning.
  - Control (`_control`, `:195-212`): a `Switch` only when `isControllable` and `offers(TurnOn)`. The switch value is `SwitchState.on ?? false`;
    its `onChanged` sends `TurnOn`/`TurnOff`. Hard-wired to on/off: no slider, no second control.
  - Shutter buttons (`:214-224`) and the `Stop` rule (`:14`).
  - Battery shown when `batteryLevel` is set (`:124-125`, `:183-193`).
  - `offline` text (`:164`) and `pendingText` (`:165`), `actionError` (`:166-173`).
- `ChannelListScreen` (`lib/entry/flutter/channels/channel_list_screen.dart`):
  - Groups by `location.id` (`:92-95`), rows of 2 (or 3 at width 600+) (`:98`, `:139-157`); shutters take a row (`:143-146`).
  - Card callbacks (`:159-170`): `onAction` -> `_c.act`; icons by `userIconId` (`:161`).
- `ThermostatScreen` and `MeterScreen` are opened from `app.dart:289-300`. `MeterScreen` `_lines` is a switch with a `_` default
  (`lib/entry/flutter/meters/meter_screen.dart:72-94`).
- `history_screen.dart:139` switches on `channel?.state` (not read in full; not on the M3 path).

Confidence: **high**.

---

## 9. Auth and scope

- Required scopes: `requiredScopes = {channels_r, channels_ea, locations_r}` (`lib/use_cases/save_access_token.dart:5`).
- `SaveAccessToken` verifies the token's scopes at sign-in and refuses with `MissingScopes` when any is missing
  (`save_access_token.dart:25-30`). Verification calls `GET token-info` (`supla_cloud_rest_client.dart:44-49`).
- Saved sign-in is loaded at app start without calling `verify` again (`lib/entry/config/app.dart:96-116`, `_start`
  loads from the store and goes to the list). So a token saved before a scope was added is not re-checked on launch.
  The app's only path for a scope change is the sign-in check.
- No rename code: no `caption` field is read or written in `lib/` beyond the `Channel.caption` read (`channel.dart:18`,
  `supla_cloud_rest_client.dart:230`). `execute` has no path for `PUT`/`PATCH` with fields other than `action` and
  `temperature` (`:86-100`).
- The 401/403 path maps to `Unauthorized` and signs out (`supla_cloud_rest_client.dart:419-421`; `app.dart:` `_leave`).

Confidence: **high** for code facts. The question "does a rename need `channels_ea` or a new scope" is not answered by app code
(see section 12).

---

## 10. Fake cloud (`packages/supla_fake_cloud`)

- Route: `PATCH channels/<id>` -> `_state.apply(id, body)` then 202 (`lib/src/server.dart:197-200`). The `_api` handler
  checks injected failures and the bearer token before routing (`server.dart`, `_api`, the lines above the route switch).
- Control route `actions` returns the recorded actions list (`server.dart:122-124`); `reset` clears it (`state.dart:29-31`).
- `CloudState.apply` (`lib/src/state.dart:87-111`):
  - Channel missing -> `Rejected(404)` (`:89`).
  - `action` must be a `name` in the fixture's `possibleActions` (`:90-92`), otherwise 400. A PATCH with no `action`
    (e.g. a rename body with `caption`) is therefore 400 (inference from `:90-92`, medium).
  - Switch on `TURN_ON`/`TURN_OFF` sets `state.on` (`:95-96`); `REVEAL` sets `shut` 0 (`:97-98`); `SHUT` sets `shut` 100 (`:99-100`).
  - `HVAC_SET_TEMPERATURE` requires exactly 2 body keys (`action` and `temperature`) and a numeric value within
    `config.temperatureConstraints.roomMin..roomMax` if present; else 400 (`:101-107`). Sets `temperatureHeat` (`:108`).
  - Any other allowed action name (e.g. `STOP`, or any action in a fixture not in this switch) is accepted and recorded
    without a state change (`:94-109` has no case; `:110` records it). So `STOP` is accepted and changes nothing.
  - Every accepted action is appended to `actions` (`:110`).
- `reset()` moves each channel's `state` into `states` (`:39-50`); `channelsWithState` merges them back (`:53-56`).
- Handmade entries (`lib/src/sanitiser.dart:149-...` `_handmade()`; `addHandmade` `:45-88`): created for ids the recording
  lacks. Current handmade functions: 130 and 140 (with `TURN_ON` id 60 and `TURN_OFF` id 70 in `possibleActions`,
  `:153-156`), 42, 45, 210, 250, 260, 270, 280, 100, 80, 235, 236, 240, 990, 1000, 1010, 1020, 980, 310, 320, 290.
  No handmade entry for 110, 420, 960, 970 or any M3 id. A user-icon switch (function 130) is also added (`:87`).
- `addHandmade` gives each handmade channel `possibleActions` taken from the `_Handmade` definition (`:64`), and uses
  `connected: true` devices (`:77-80`).
- `test/server_test.dart`, `test/sanitiser_test.dart`, `test/package_smoke_test.dart` exist; not read in full.

Confidence: **high** for the code; **medium** for the 400 on a missing action (inferred from the membership check).

---

## 11. Tests that enumerate kinds or function ids

| Test file | What it enumerates | Evidence |
| --- | --- | --- |
| `test/unit/domain/channel_function_test.dart` | id-to-function map (`:8-17`); every id with function and kind (`:19-65`); count assertion `values.length == expected.length + 1` (`:64`); controllable set (`:77-90`); offered actions per function (`:92-117`); history kinds (`:119-135`) | cited lines |
| `test/integration/supla_cloud_rest_client_test.dart` | `TurnOn` -> `TURN_ON` etc. (`:177-230`); state per kind (`:500-560`); `every kind is parsed, found by function` from fixtures (`:778-800`); `channelStates` parses the same kinds (`:796-800`) | cited lines |
| `test/unit/entry/channel_texts_test.dart` | function-specific texts (`:20-56`, `:83-106`) | cited lines |
| `test/unit/entry/pending_tracker_test.dart` | per-action confirmation (`:22-114`) | cited lines |
| `test/widget/channel_list_screen_test.dart` | `_emptyState` switch with `_` default (`:52-58`) | cited lines |
| `test/widget/channel_card_test.dart` | shutter buttons (`:120`), switch (`:137`), chevron per kind (`:179-230`), tint (`:276`) | cited lines |
| `test/widget/accessibility_test.dart` | list and thermostat cards at light and dark (`:243`) | cited line |
| `test/goldens/screens_golden_test.dart` | made-up channel lists per screen (`:104-270`), golden groups `list`, `thermostat`, `meter`, `history` (`:349-373`) | cited lines |
| `test/goldens/goldens/ci/*.png` | golden images: `error_banner`, `history_chart`, `history`, `list`, `meter`, `sign_in`, `thermostat` | directory listing |
| `patrol_test/app_test.dart` | sign-in and switch (`:105`), stop shutter (`:118`), thermostat target (`:139`, `:165`), offline (`:214`), revoked token (`:251`), list kinds (`:261`), meter (`:315`) | cited lines |
| `test/live/supla_cloud_live_test.dart` | `_isKind` switch over `StateKind` (`:148`); STOP only, after checking the safe channel is a roller shutter (`:118-140`) | cited lines |
| `test/unit/golden_fixture_guard_test.dart` | goldens may not read the fake cloud or fixtures (`:1-14`) | cited lines |

Exhaustive switches a new kind must satisfy at compile time (no default): `ChannelFunction.kind`
(`channel_function.dart:57-93`), adapter `_state` (`supla_cloud_rest_client.dart:257-314`), adapter `execute`
(`:89-96`), `PendingTracker._confirms` (`pending_tracker.dart:264-273`), `tileValueText` (`channel_texts.dart:150-174`),
`builtInIcon` inner switch (`channel_texts.dart:98-107`), `_isKind` (live test `:148`).

Confidence: **high**.

---

## 12. Architecture constraints

- `test/unit/architecture_test.dart:7-11` forbids `package:flutter/`, `package:http/`, and `entry/` imports in `domain/` and
  `use_cases/`; `:29-37` check `use_cases` imports for the `entry` path; `:40-45` check `domain/` imports no `use_cases`.
- `ChannelFunction.offers` and `isControllable` (`channel_function.dart:108-119`) are UI-policy rules inside `domain/`. They
  pass the architecture test because they import nothing.
- `ChannelState` and `ChannelAction` are in `domain/`; adapters and entry code import them. `ChannelRepository`
  (`lib/domain/repositories/channel_repository.dart:233-238`) has three methods: `listChannels`, `channelStates`, `execute`.
- `ChannelState` equality is per subtype via `_fields` (`channel_state.dart:62-72`).
- `ElectricityMeterState.totalPowerActive` etc. are unrelated to M3 controls.

Confidence: **high**.

---

## 13. Files an added kind would touch (factual map, no design)

Grouped by layer. "Exhaustive" marks a file where the compiler forces a change.

**Domain** (`apps/mobile/lib/domain/`):
- `entities/channel_function.dart`: enum case, `kind` (exhaustive), `historyKind`, `isControllable`, `offers`.
- `entities/state_kind.dart`: only if a new state shape is needed (exhaustive users: section 11 list).
- `entities/channel_state.dart`: new subtype if a new shape (exhaustive: `tileValueText`, adapter `_state`).
- `entities/channel_action.dart`: new action subtype if a new action (exhaustive: `execute`, `_confirms`).
- `entities/channel.dart`: only if a new field from the channel (today: `temperatureRange` from `config`).
- `repositories/channel_repository.dart`: no change needed for new actions (one `execute(channelId, action)` method).

**Adapter** (`apps/mobile/lib/entry/adapters/supla_cloud_rest_client.dart`): `_channel` (`:224-241`), `_state` (`:255-316`),
`execute` (`:86-100`), `_range` for any new config key (`:243-253`), `channelStates` (`:63-84`).

**Use cases** (`apps/mobile/lib/use_cases/`): `execute_channel_action.dart` or a new one if a new payload
(`set_thermostat_temperature.dart` is the model for a payload-carrying action).

**Entry, Flutter** (`apps/mobile/lib/entry/flutter/`):
- `channels/channel_list_controller.dart` (`act`, `:125-146`; only `SetTemperature` is special-cased).
- `pending_tracker.dart` (`_confirms`, `:264-273`; `timeout`, `:219`).
- `channel_texts.dart` (`tileValueText`, `cardPrimary`, `cardSecondary`, `formatBinary`, `builtInIcon`).
- `ui/channel_card.dart` (`_onTap`, `_control`, `_shutterButtons`, `isShutter`, `_attention`, `_tintTemperature`).
- `channels/channel_list_screen.dart` (`_rows` and shutter rule, `:139-157`).
- `icons/channel_icon.dart` (`userIconImageIndex`, `:11-28`).
- New screen directory, as `thermostat/` and `meters/` are (both opened in `config/app.dart:289-300`).
- `ui/temperature_dial.dart` and `ui/temperature_tint.dart` if a dial or tint is added.

**Entry, config** (`apps/mobile/lib/entry/config/app.dart`): navigation callbacks (`:289-300`); `ChannelListScreen` parameters.

**Scope** (`apps/mobile/lib/use_cases/save_access_token.dart:5`): `requiredScopes` if the cloud needs a new scope.

**Tests**: `test/unit/domain/channel_function_test.dart`; `test/integration/supla_cloud_rest_client_test.dart`;
`test/unit/entry/channel_texts_test.dart`; `test/unit/entry/pending_tracker_test.dart`; `test/widget/channel_card_test.dart`;
`test/widget/channel_list_screen_test.dart` (`_emptyState`, `:52-58`); `test/widget/accessibility_test.dart`;
`test/goldens/screens_golden_test.dart` and its `ci/*.png` (regenerate with `just goldens`, CLAUDE.md); `patrol_test/app_test.dart`;
`test/live/supla_cloud_live_test.dart` (STOP-only rule).

**Fake cloud** (`packages/supla_fake_cloud/`): `lib/src/state.dart` (`apply`, `:87-111`); `lib/src/sanitiser.dart`
(`_handmade`, `addHandmade`, `:45-88`, `:149-...`); `lib/src/server.dart` (no route change for `PATCH`, `:197-200`);
fixtures (`fixtures/channels.json`, `fixtures/states.json`, names only); `test/server_test.dart`; `test/sanitiser_test.dart`.

Confidence: **high** for the list of files and the exhaustive switches. Completeness of test files: **medium** (test
directories not read in full).

---

## 14. Contradictions and gaps

- **Contradiction (internal)**: none found between `CLAUDE.md` and the code on the points checked (10 s poll, 60 s
  backoff, `temperatureConstraints`, `hi` for binary sensors, 202 for PATCH, `possibleActions` in fake cloud).
- **Observation**: `possibleActions` is never read by the app (section 1). Controls are hard-coded per function in
  `channel_function.dart:108-119`. The fake cloud enforces `possibleActions` (`state.dart:90-92`). So the app and the fake
  cloud agree only because the fixtures are consistent with the hard-coded map (not verified here; fixtures gatherer scope).
- **Observation**: `STOP` is accepted by the fake cloud without a state change (`state.dart:94-110`); the app's shutter
  pending always confirms on refresh (`pending_tracker.dart:272`). Both are consistent with each other.
- **Gap**: no code for rename, for staircase or valve, for `caption` writes, or for any `possibleActions` use. Those are
  "no evidence in app code" (queries: grep `caption` writes, `possibleActions`, `PUT`, `rename`; grep for `channels_ea`
  returned only `save_access_token.dart:5`).
- **Gap**: `history_screen.dart` and the sign-in controller were not read in full; they are not on the M3 path.
- **Gap**: whether a token saved before a scope change still works for new scopes is outside the app's check (section 9);
  no evidence in app code either way.

---

## 15. Rejected Information

| # | Information | Source | Rejection Reason | Re-include If |
| --- | --- | --- | --- | --- |
| 1 | Electricity meter phase power conversion (kW to W) | `supla_cloud_rest_client.dart:336-364` | Meter, not an M3 control | Scope includes meters |
| 2 | Impulse counter and history charts | `lib/entry/flutter/history/*` | M4/M2 history, not M3 | Scope includes history of new kinds |
| 3 | Meter screen per-phase layout | `lib/entry/flutter/meters/meter_screen.dart` | Read-only meter UI | Scope includes meter UI changes |
| 4 | Sign-in controller error copy | `lib/entry/flutter/sign_in/sign_in_controller.dart:90` | Auth UI, not channel control | Scope includes sign-in or scopes |
| 5 | Sensor `Alarm`/`OK` texts for flood and gas | `channel_texts.dart:42-56` | Existing sensor texts, out of control scope | Scope includes sensor label changes |

---

Confidence overall: **high** for the code map (sections 1 to 11), **medium** for the completeness of the file list (section 13)
and for the inference that a 400 is returned for a PATCH without `action` (section 10).
