# Findings: gap-filling for HVAC, schedule, rename and tokens (category `gaps-hvac-rename`)

Access date for every source: 2026-11-30. Read through GitHub MCP tools (`get_file_contents`, `search_code`), which return
raw file text, so source reads are verbatim (not summarised). Code is GPL-2.0: behaviour and identifiers only.

Pinned commits (HEAD of the default branch on 2026-11-30):

| Repo | SHA |
| --- | --- |
| SUPLA/supla-cloud (`CLOUD`) | `4e2bfb5b503078f32d36f062f49fec9c7019c7d5` |
| SUPLA/supla-core (`CORE`) | `18abf34ca321b3bdad247dc5a92500791fc07ef5` |
| SUPLA/supla-android (`ANDROID`) | `a206dd38a50d4772a1b45bae2a3793ef90b4695e` |

URL form: `https://github.com/SUPLA/<repo>/blob/<SHA>/<path>`. Line numbers are not available from the tool.

## 1. Weekly schedule

### 1.1 Quarter values: 0 = off, 1..4 = program numbers (RESOLVES the earlier "index base UNVERIFIED")

- CORE `supla-common/proto.h`, device struct `TChannelConfig_WeeklySchedule`: constant `SUPLA_WEEKLY_SCHEDULE_PROGRAMS_MAX_SIZE` is 4;
  `SUPLA_WEEKLY_SCHEDULE_VALUES_SIZE` is 7*24*4 = 672. Comment on `Quarters`: "0 - off, 1 - program 1, 2 - program 2, 3 - program 3,
  4 - program 4"; 4 bits per quarter. Confidence: High.
- CLOUD `src/Model/UserConfigTranslator/HvacThermostatConfigTranslator.php`, OpenAPI schema `ChannelConfigHvacThermostatSchedule`:
  `quarters` is an integer array of exactly 672 items, "`0` is OFF. Starts with Monday."; `programSettings` is typed `object`. Confidence: High.
- CLOUD frontend `frontend/src/channels/hvac/thermostat-programs-configurator.vue`: the UI renders program buttons from the keys of
  `programSettings` (key converted to a number = `programNo`) plus a fixed extra button `programNo` 0 labelled "Turn off". Programs are
  edited and re-emitted as an object keyed by `programNo`. Confidence: High.
- CLOUD `src/DataFixtures/DevicesFixture.php`: fixture `weeklySchedule.programSettings` and `altWeeklySchedule.programSettings` use string keys
  starting at `'1'`. Confidence: High.
- CLOUD `frontend/src/channels/hvac/thermostat-programs-tab.vue`: stylesheet defines program colours for numbers 0 to 4 only (0 grey = off,
  1..4 coloured). Confidence: High.
- Server-side validation quirk (`validateWeeklySchedule`): the set of allowed quarter values is `0` plus the keys of the `programSettings`
  entries whose `mode` is allowed (built with `array_keys` after `array_filter`, i.e. the object keys, not a re-indexed list). So the quarter
  value must equal a `programSettings` key; a program keyed `0` would be indistinguishable from "off". The UI never produces key 0.
  Confidence: High (code read); the effect for a key-0 program is inference.
- Number of programs: device protocol maximum is 4 (`SUPLA_WEEKLY_SCHEDULE_PROGRAMS_MAX_SIZE`). The cloud validator itself does not cap the
  count of `programSettings` keys (no count assertion in the read), but quarters may only reference defined keys and the device struct holds 4.
  The web UI shows keys 1..4 as received. Confidence: High for the device limit, Medium for "cloud does not cap" (absence of an assertion).
- Shape of one program (GET, after `adjustWeeklySchedule`): `{mode, setpointTemperatureHeat, setpointTemperatureCool}` where `mode` is one of the
  names `HEAT`, `COOL`, `HEAT_COOL`, `NOT_SET`; setpoints are in degrees Celsius on the API (stored x100 internally); a setpoint not relevant for
  the mode is returned as `null` (mode HEAT: cool is null; COOL: heat is null). `NOT_SET` programs are stored as 0/0 on write. Confidence: High.

Relation to earlier findings: `supla-source-hvac-rename.md` section 5 said "Quarter value 0 = OFF; any other value = index ... Index base ...
UNVERIFIED". Corrected: values are program numbers 1..4 matching the `programSettings` object keys; 0 = off. The earlier finding that quarters
start on Monday and that 672 items are required is confirmed.

### 1.2 Validation on write (confirms and sharpens earlier section 5)

Source: CLOUD `HvacThermostatConfigTranslator.php` (`setConfig` and `validateWeeklySchedule`). Confidence: High.

- `weeklySchedule` and `altWeeklySchedule` are processed only when the key exists in the submitted config and its value is truthy (null or empty is
  skipped silently). The stored value must already be an array (assertion), so a never-initialised channel cannot get a schedule.
- `programSettings` must be a non-empty array of arrays each having keys `mode`, `setpointTemperatureHeat`, `setpointTemperatureCool` (keys must exist;
  values may be null). `quarters` non-empty, array, exactly 672 items, every item in the allowed set above.
- Allowed program modes: function 422 -> HEAT, COOL, HEAT_COOL; other HVAC functions -> HEAT; `altWeeklySchedule` -> COOL only. `NOT_SET` is
  accepted for a program definition (stored as 0/0) and is not otherwise checked.
- Per mode: HEAT / HEAT_COOL validate `setpointTemperatureHeat`; COOL / HEAT_COOL validate `setpointTemperatureCool` against the default
  temperature constraint (`<defaultTemperatureConstraintName>Min/Max`, fallback `room`). HEAT_COOL: heat <= cool - `autoOffsetMin`; a too large
  difference (> `autoOffsetMax` if set) raises an `ApiExceptionWithDetails` with min/max.
- Internally quarters are rotated so Sunday comes first (device order); the API order is Monday first. Not a concern for REST clients.
- A channel with `masterThermostatChannelId` set inherits programs; the web UI shows an info box and no editor for it
  (`thermostat-programs-tab.vue`). Whether the server rejects a write to such a channel was not verified.

### 1.3 Whole config or only `weeklySchedule`; conflict check

Sources: CLOUD `src/Controller/Api/ChannelController.php` (`putChannelAction`), `src/Utils/ArrayUtils.php` (`mergeConfigs`),
`frontend/src/channels/hvac/thermostat-programs-tab.vue` (`saveWeeklySchedules`). Confidence: High.

- The web UI itself sends only `{"config": {"weeklySchedule": ..., "altWeeklySchedule": ...}, "configBefore": <config as fetched>}` to
  `PUT channels/{id}`; it does not send the full config. A partial `config` is therefore supported and is the normal path.
- Server logic (API v3 and `config` present): `config` must be an array. `currentConfig` = public config now. If the request is "safe"
  (query `safe=true`, API >= 2.4: `changesConfirmed` is false) OR `configBefore` is supplied, then `configBefore` must exist and be an array
  (assertion message "You need to provide a configuration that has been fetched."). Otherwise (default: `safe` absent, no `configBefore`),
  `configBefore` defaults to the current config and no conflict can arise.
- `mergeConfigs(before, new, current)` runs per top-level config key: if the new value equals the before value or the current value, the key is
  dropped (no-op); if it differs from both and `current` differs from `before` for that key, the server answers 409 "Config has been changed
  externally." with details `config` (the current config) and `conflictingField`. Otherwise the key is applied.
- Consequence: the conflict check is optimistic and per top-level key (`weeklySchedule` vs `altWeeklySchedule` are separate keys); it compares whole
  key values (deep equality in PHP `!==` on decoded arrays), not a version number or hash. There is no separate config hash/version field.
- Correction to earlier finding (section 6, "`configBefore` required unless confirmed/safe"): precise rule is "required when `safe=true`, and
  validated whenever supplied; optional on the default path".
- Write needs scope `channels_rw` (annotation `is_granted('ROLE_CHANNELS_RW')` on the PUT; unchanged from earlier finding).

## 2. HVAC modes and state

### 2.1 `mode` values in state

- CLOUD `src/Enums/HvacIpcActionMode.php` (confirms earlier): NOT_SET 0, OFF 1, HEAT 2, COOL 3, HEAT_COOL 4, FAN_ONLY 6, DRY 7, CMD_TURN_ON 8,
  CMD_WEEKLY_SCHEDULE 9, CMD_SWITCH_TO_MANUAL 10. CORE `proto.h` defines the same numbers as `SUPLA_HVAC_MODE_*`. Confidence: High.
- CLOUD `src/Model/ChannelStateGetter/HvacChannelStateGetter.php`: state `mode` is `(new HvacIpcActionMode(intval(modeId)))->getKey()`, i.e. the
  constant name as a string (`"OFF"`, `"HEAT"`, `"COOL"`, `"HEAT_COOL"`, `"NOT_SET"`, ...). This RESOLVES the earlier "Medium (inferred)" about string
  spelling. CORE `supla-server/src/webhook/state_webhook_client.cpp` also maps numeric mode to the same upper-case names. Confidence: High.
  An id not in the enum would throw in the PHP enum constructor (inference; not tested).
- The state's `manual` key is "weekly-schedule flag not set"; `weeklyScheduleTemporalOverride` is flag bit 11 (value 2048). CORE proto.h comment:
  flag `WEEKLY_SCHEDULE` (bit 4) "tells if channel works in Weekly Schedule mode. If set to 0, then it works in manual mode". Confidence: High.
- Flags that exist in CORE proto.h but are NOT returned by the cloud state getter: FAN_ENABLED (bit 6), COOL (bit 10, only for function 420: if not set,
  the thermostat works in heating), ANTIFREEZE_OVERHEAT_ACTIVE (bit 14). Confidence: High. The earlier finding listed the returned flags correctly.
- Heatpol Home+ (410) state: the getter handles 410 via the same HVAC value; in CORE `channel_hp_thermostat_ev_decorator.cpp`, the HVAC mode for the
  Heatpol is derived as HEAT when the device status flag "power on" is set, otherwise OFF. Confidence: High.

### 2.2 TURN_OFF in state

- CORE `supla-server/src/device/value/channel_hvac_value.cpp`: `turn_off()` sets mode to `SUPLA_HVAC_MODE_OFF`; its HA-action mapping returns "off" for mode OFF or
  NOT_SET. A unit test (`ChannelHvacValueTest.cpp`) asserts `turn_off()` yields mode OFF. So after TURN_OFF the state key `mode` is expected to be `"OFF"`
  (server-side prediction; the device's reported value after the command was not read). Confidence: Medium-High.
- CORE `supla-server/src/device/devicechannels.cpp`: for legacy thermostat channels the mode OFF is translated to the old thermostat command
  `SUPLA_THERMOSTAT_CMD_TURNON` with data 0 (off). Confidence: Medium (fragment only).
- Android (`ThermostatGeneralViewModel.kt`, `handleData`): `isOff` is true when the channel is offline, or `mode` is OFF or NOT_SET. Confidence: High.
- Not verified: whether TURN_OFF keeps or clears the WEEKLY_SCHEDULE flag (i.e. whether "off while on a schedule" reports `manual: false` + `mode: OFF`).
  The Android code treats `programmedModeActive && isOff` as a distinct state (see 2.4), which suggests both can hold together.

### 2.3 What the actions do (device semantics)

Source: CORE `supla-common/proto.h` comments next to the `SUPLA_HVAC_MODE_*` defines. Confidence: High (comments, not behaviour test).

- `CMD_TURN_ON` (8): "Device will use it to turn on and then it will restore previous mode which was used before turn off."
- `CMD_WEEKLY_SCHEDULE` (9): "enable weekly schedule mode and then it will set its mode according to schedule." (this is what REST `SWITCH_TO_PROGRAM_MODE` maps to).
- `CMD_SWITCH_TO_MANUAL` (10): "restore previously used manual mode and restore manual mode temperature setpoints when no new setpoints are given in
  value. It can be also used to switch to default manual mode, when no manual mode was used earlier." (this is what `SWITCH_TO_MANUAL_MODE` and a
  `HVAC_SET_PARAMETERS` without `mode` map to; the cloud executor falls back to this command, see earlier section 3).
- `NOT_SET` (0): "if you don't want to modify current mode, but only to alter temperature setpoints."
- So SWITCH_TO_MANUAL_MODE without parameters does not set a new target: the device restores its last manual setpoints (or a default manual mode).
- Not verified at code level: that REST `SWITCH_TO_PROGRAM_MODE` / `SWITCH_TO_MANUAL_MODE` use exactly these two device commands (cloud executors
  were read in the earlier round; the server-side `action_switch_to_*` path was not traced into the device command). Medium.

REST restriction (CLOUD `HvacSetParametersActionExecutor.php`, confirms earlier): `mode` in `HVAC_SET_PARAMETERS` must be a program mode name
(HEAT/COOL/HEAT_COOL depending on function; HEAT only for 426/425/410-type). OFF, CMD_*, FAN_ONLY, DRY, NOT_SET are not accepted via REST.
Off/on/schedule/manual are separate actions (TURN_OFF, TURN_ON, SWITCH_TO_PROGRAM_MODE, SWITCH_TO_MANUAL_MODE). Allowed param keys:
`temperatureHeat`, `temperatureCool`, `durationMs`, `mode`. Confidence: High.

### 2.4 How supla-android presents modes and the schedule

Sources: ANDROID `app/src/main/java/org/supla/android/features/details/thermostatdetail/general/ThermostatGeneralViewModel.kt`,
`.../usecases/client/ExecuteThermostatActionUseCase.kt`, `.../usecases/details/ProvideChannelDetailTypeUseCase.kt`,
`shared-core/.../thermostat/ThermostatValue.kt`. Confidence: High (raw source).

- Channel detail pages for HVAC_THERMOSTAT and HVAC_THERMOSTAT_HEAT_COOL: general (`THERMOSTAT`), master/slave list (only if a master-thermostat child
  exists), `SCHEDULE`, `THERMOSTAT_TIMER`, `THERMOSTAT_HISTORY`. Heatpol Home+ (410): `THERMOSTAT_HEATPOL_GENERAL` and `THERMOSTAT_HEATPOL_HISTORY` only.
- The app uses the device-protocol client (socket), one use case for every thermostat action: `SET_HVAC_PARAMETERS` with optional mode, setpoints,
  duration (timer). It is not REST.
- Buttons on the general page: power toggle, "manual mode", "weekly schedule mode" (view-model methods `turnOnOffClicked`, `manualModeClicked`,
  `weeklyScheduledModeClicked`). Mapping: manual -> mode CMD_SWITCH_TO_MANUAL (no setpoints); schedule -> mode CMD_WEEKLY_SCHEDULE (no setpoints);
  power: when currently off in non-schedule -> CMD_TURN_ON, otherwise (on, or off while in schedule mode) -> OFF.
- UI flags: `manualModeActive` = not off AND WEEKLY_SCHEDULE flag not set; `programmedModeActive` = online AND WEEKLY_SCHEDULE flag set;
  `temporaryChangeActive` = online AND WEEKLY_SCHEDULE_TEMPORAL_OVERRIDE flag. "Off" display text when mode is NOT_SET or OFF.
- Changing a setpoint while in program mode is sent with mode `NOT_SET` plus setpoints (a temporary override of the schedule, flagged by
  `weeklyScheduleTemporalOverride`); in manual mode it is sent with the setpoints and the current mode.
- Heat/cool toggles on a 422 map HEAT_COOL<->COOL, HEAT<->OFF etc. in the UI (`heatingModeChanged`, `coolingModeChanged`): the app treats OFF as one
  of the selectable modes.
- Schedule editor (`.../thermostatdetail/schedule/`: `ScheduleDetailView`, `ProgramSettingsDialog`, `QuartersSelectionDialog`,
  `ScheduleDetailProgramBox`): a program box per program plus a quarters selection dialog. The editor sources were only listed, not read; the
  program count of 4 comes from CORE proto.h. Medium on editor specifics.
- Android's function enum (`SuplaFunction.kt`) contains 410 and 420/422/426/430 but NOT 400 (legacy THERMOSTAT), 423, 424, 425; unknown ids map to `UNKNOWN`.

## 3. Rename (PUT /channels/{id} with only `caption`)

Source: CLOUD `ChannelController.php` `putChannelAction` (full handler read). Confidence: High.

- Accepted. The handler reads each body key independently with `isset` / `array_key_exists`: `functionId`, `config`, `inheritedLocation` /
  `locationId`, `hidden`, `caption`, `altIcon`, `userIconId`. No key is mandatory. OpenAPI marks the request body `required=true` but declares no
  required properties. A body of `{"caption": "..."}` therefore only goes through the caption branch.
- Without `config`, `newConfigToSet` stays `[]` and the config merge step is skipped; the transaction still calls `setConfig($channel, [])` (not
  traced into every translator; for the HVAC translator an empty array has no recognised keys). Medium on "no side effects from the empty setConfig".
- Caption validation: must be a string (`Assertion::string`), max length 100 ("Caption is too long."). An empty string is accepted by `isset` (the empty
  string is set). `null` is ignored (`isset` false).
- Side effect: after save, the handler renames every action trigger channel of the same device: caption becomes `"<caption> AT#<n>"` (trimmed).
- Response: 200 with the channel JSON (handler ends with `getChannelAction`, serialised like GET /channels/{id}) for API >= 2.2; the OpenAPI block
  lists `200` success and `409` (only when `safe=true` finds dependent data on a function/location/hidden change, not on a caption change).
  Confidence: High. Contradiction with expectation "202": none, PATCH action returns 202, PUT returns 200.
- Scope: `ROLE_CHANNELS_RW` plus channel ownership and access-id containment; method is marked unavailable in maintenance mode.
  No `channels_ea`-only path exists. Confirms earlier section 7.
- Body encoding: read via `$request->request->all()` (JSON body decoded by a request listener); not separately verified.

## 4. Personal access tokens in the web frontend

Sources: CLOUD `frontend/src/account/safety/personal-tokens/personal-access-tokens.vue`, `personal-access-token-generate-form.vue`,
`frontend/src/account/integrations/oauth-scopes.js`. Confidence: High.

- Token list columns: name, scope (label component), and one button "Revoke" (DELETE `oauth-personal-tokens/{id}`). No edit button and no PUT/PATCH
  call in either component. The only write calls are POST `oauth-personal-tokens` (generate) and DELETE (revoke). RESOLVES the earlier
  "Low confidence on UI absence": scopes of an existing personal token cannot be edited in the web UI; a new token must be generated.
- The new token's secret is shown once ("you won't be able to see it again"). Tokens have no expiration (page header text).
- Generate form: name text field, plus toggles per scope group. The form hides the groups with prefix `offline`, `mqtt`, `state`.
  Groups and suffixes offered (labels in brackets):
  - account: r, rw
  - channels: r, rw, ea ("Read", "Modification", "Action execution")
  - channelgroups: r, rw, ea
  - scenes: r, rw, ea
  - directlinks: r, rw
  - iodevices: r, rw
  - clientapps: r, rw
  - accessids: r, rw
  - locations: r, rw
  - schedules: r, rw
- UI coupling: switching `*_r` off also switches `*_rw` off; switching `*_rw` on switches `*_r` on. `*_ea` is an independent toggle (it does not
  imply `_r`). So a token carrying the app's current set plus rename/schedule needs `channels_rw` added: toggles Channels Read + Modification +
  Action execution, Locations Read.
- Scope names not offered for personal tokens in the UI: `channels_files`, `restapi`, `offline_access`, `state_webhook`, `mqtt_broker`
  (only the three of these that are in the frontend list are named; `channels_files` and `restapi` do not appear in the frontend scope list at all;
  they exist in the backend per the earlier OAuthScope read). Confidence: High for the frontend list.
- Relation to earlier finding section 8 (no PUT route for personal tokens): confirmed from the UI side.

## 5. Heatpol Home+ (410) and legacy THERMOSTAT (400)

Confidence: Medium (usage evidence is indirect; no usage telemetry available).

- 410 `THERMOSTATHEATPOLHOMEPLUS` is in current code of all three repos: CLOUD ChannelFunction (actions TURN_ON, TURN_OFF, TOGGLE,
  SWITCH_TO_PROGRAM_MODE, SWITCH_TO_MANUAL_MODE, HVAC_SET_TEMPERATURE, per earlier section 1), a dedicated config translator and state support in
  `HvacChannelStateGetter`; CORE `supla-server` has `channel_hp_thermostat_ev_decorator.cpp` and tests; ANDROID has dedicated detail pages
  (`THERMOSTAT_HEATPOL_GENERAL`, `_HISTORY`), a value provider (`HeatpolThermostatValueProvider.kt`) and group provider. CLOUD
  `HvacSetParametersActionExecutor` and `HvacSetTemperatureActionExecutor` list 410 as supported.
  So the actions a 410 offers via REST are as listed in the earlier finding; HVAC_SET_PARAMETERS additionally accepts it (HEAT only).
- CORE `proto.h`: channel type `SUPLA_CHANNELTYPE_THERMOSTAT_HEATPOL_HOMEPLUS` 6010 and function 410 are marked "ver. >= 11" (old protocol), as
  is legacy `SUPLA_CHANNELTYPE_THERMOSTAT` 6000 (function 400), while the HVAC family (420-426) is "ver. >= 21".
- Forum: thread https://forum.supla.org/viewtopic.php?p=170115 ("Heatpol Home+", found by search; page body not read) discusses a Heatpol Home+
  heated towel rail that stopped responding after a power cut; a moderator is quoted in the search digest as saying the Wi-Fi chip running Supla is
  only a communication layer to the heater's own logic and that Supla is working with Heatpol on the next version. This is a search-result digest
  only; Low confidence. Heatpol Home+ manuals (manualshive.com, manuals.online) describe a Home+ system with up to 8 heating zones and 24 radiators
  that needs a free supla.org account, i.e. the product is in circulation.
- Legacy 400: present in CLOUD (actions TURN_ON, TURN_OFF, TOGGLE, HVAC_SET_TEMPERATURE per earlier section 1; not in the HVAC state getter's
  `supportedFunctions` list, and not in the HVAC set-parameters executor list), but absent from the Android app's function enum (`SuplaFunction.kt`)
  and from the Android detail-page switch. No evidence of current use was found; the Android omission is the strongest signal that the app does not
  present it. Medium.
- Not verified: how many accounts still have 400/410 channels; forum search found no active 400 discussion.

## Contradictions and corrections to earlier findings (summary)

1. Quarter index base (earlier: unverified) -> 0 off, 1..4 = program numbers = `programSettings` object keys; device max 4 programs.
2. `configBefore` (earlier: "required unless confirmed/safe") -> required only when `safe=true`; default path does not need it; a supplied `configBefore`
   triggers per-top-level-key 409 conflict detection.
3. Partial config write (earlier: unknown) -> supported; the web UI itself sends only the two schedule keys.
4. `mode` state strings (earlier: inferred) -> confirmed enum key names.
5. Rename with caption only (earlier: unverified) -> accepted from code; 200 + channel JSON; side effect on action-trigger captions.
6. Personal tokens (earlier: low confidence UI) -> UI offers generate and revoke only.
7. Earlier note that `HVAC_SET_PARAMETERS` is absent from possibleActions stands (not re-read). Flags present in device protocol but not
   returned by the cloud state: bits 6, 10, 14.

## Gaps remaining

- Device-level behaviour of TURN_OFF versus the WEEKLY_SCHEDULE flag, and exact server mapping from REST SWITCH_TO_* to device commands (not traced).
- Behaviour of PUT config on a channel with `masterThermostatChannelId` (server rejection not verified).
- Real HTTP status codes for Assertion failures (400 vs 422) not verified in this round.
- Android schedule editor source files were not read.
- No live test; all findings are static source reads.

## Rejected Information

| # | Information | Source | Rejection Reason | Re-include If |
| --- | --- | --- | --- | --- |
| 1 | Android timer (countdown) action details, `durationSec` | `ExecuteThermostatActionUseCase.kt` | Out of M3 gap list; REST equivalent is `durationMs` already covered | Scope includes timed manual mode |
| 2 | Heating-related config fields (pump, master thermostat, local UI lock) | `HvacThermostatConfigTranslator.php` | Configuration editing outside control and rename | Scope covers full config editing |
| 3 | Scope names for MQTT, webhook, offline access | `oauth-scopes.js` | Not offered for personal tokens | Scope covers OAuth app flow |

## Actor Relevance

Skipped: no Actors section confirmed for this category in the research plan.
