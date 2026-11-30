# Findings: Supla Cloud API v3 spec and official docs (category `supla-api-spec`)

Access date for every URL: 2026-11-30. Evidence only, no design recommendations. Behaviour is described in own words;
only identifiers (function, action, field names) are quoted. The files were downloaded to the session scratchpad and
read there; nothing was sent to the live cloud.

## 1. Where the specs and docs are (corrections to the plan)

| Item | URL | Notes | Confidence |
| --- | --- | --- | --- |
| **API v3 OpenAPI spec (the real one)** | https://cloud.supla.org/api-docs/supla-api-docs-v3.yaml | 4998 lines, `info.version: 26.11.01`, `servers: https://svr107.supla.org/api/v3`. Has `/channels`, `/channels/states`, `/channels/{id}` (GET, PUT, DELETE, PATCH), `/channels/{id}/settings`, `/enum/functions`, `/enum/actions`, `/server-info`, `/token-info`, `/user-icons`, `/channels/{channel}/measurement-logs`. | High |
| API v2.3.0 spec (stale for M3) | https://cloud.supla.org/api-docs/supla-api-docs.yaml and https://raw.githubusercontent.com/SUPLA/supla-cloud/master/config/supla-api-docs.yaml | `info.version: 2.3.0`, base `/api/v2.3.0`. Zero mentions of HVAC; function enum stops at `STAIRCASETIMER`; action enum has no HVAC, no `SHUT_PARTIALLY`, no `TURN_ON_WITH_DURATION`. Do not use for M3. | High |
| Spec location in the repo | `config/supla-api-docs.yaml` on `master` and `develop` holds only the v2.3.0 file (identical, 2458 lines). The v3 spec is not in the repo as a static file: `templates/default/api_docs.html.twig` loads `{{ supla_url }}/api-docs/supla-api-docs{{ yaml_suffix }}.yaml`, and the v3 file is generated (the PHP sources carry `@OA\Schema` annotations). | https://github.com/SUPLA/supla-cloud/blob/master/templates/default/api_docs.html.twig ; https://github.com/SUPLA/supla-cloud/tree/master/config | High |
| The doc UI path `https://cloud.supla.org/api-docs/` | HTTP 404 (and `/api-docs/v3`, `/api-docs/index.html`). The page is per instance (`/api-docs` is described in the Integrations wiki page). | High |
| Wiki: Channel-Actions | https://github.com/SUPLA/supla-cloud/wiki/Channel-Actions (raw: https://raw.githubusercontent.com/wiki/SUPLA/supla-cloud/Channel-Actions.md) | Stale: function table ends at `DIGIGLASS_VERTICAL` (810); no HVAC actions, no facade blind (900) and later functions, no `DIMMER_CCT`. Wiki is referenced from the v3 spec as the place for action params. | High |
| Wiki: Channel-Functions-states | https://github.com/SUPLA/supla-cloud/wiki/Channel-Functions-states | Stale: `THERMOSTAT` listed as `{}`; no HVAC, valve, facade blind states. v3 spec schemas supersede it. | High |
| Wiki: Channel-Functions-parameters | https://github.com/SUPLA/supla-cloud/wiki/Channel-Functions-parameters | 123 bytes, only a link to a Google spreadsheet (`param1..3` meaning). Not needed with v3 `config`. | High |
| Wiki: RGB-Channels-color-formats | https://github.com/SUPLA/supla-cloud/wiki/RGB-Channels-color-formats | Colour formats for `SET_RGBW_PARAMETERS`. | High |
| Wiki: OAuth-scopes | https://github.com/SUPLA/supla-cloud/wiki/OAuth-scopes | Scope to endpoint table (section 6). | High |
| Wiki: Integrations | https://github.com/SUPLA/supla-cloud/wiki/Integrations | Personal Access Tokens "might be an easier choice" for personal use; OAuth access tokens last about 1 hour, refresh tokens about 30 days. | High |
| Source enum used to fill gaps | https://github.com/SUPLA/supla-cloud/blob/master/src/Enums/ChannelFunction.php and `ChannelFunctionAction.php` (read on `master`, 2026-11-30) | Authoritative id lists and the function to possibleActions map. Single code source, listed where the spec is silent. | Medium-High |

Version facts:
- `info.version` of the v3 spec is `26.11.01` (calendar-style), the URL prefix is `/api/v3`. Ostoja already uses `<url>/api/3/` (CLAUDE.md).
- `GET /server-info` (v3 spec lines 2364-2390) exposes `apiVersion`, `cloudVersion`, `cloudVersionFull`, `supportedApiVersions` (example `[2.1.0, 2.2.0, 2.3.0]`). There is no per-function or per-field "since version" annotation anywhere in the v3 spec. **The spec is silent on the minimum API version per function.** The only version statement in the spec is for `PATCH /channels/{id}/settings`: "actionResult is included for API v3 and later". Confidence: High that none is documented; per-function minimum version is therefore not available from the spec (a version fact needs a source-code or release-note source).
- The v3 spec only declares `BearerAuth` (personal access token) and `OAuth2` security; the scope list is in section 6.

## 2. Request and response shapes (v3 spec)

Source for this section: https://cloud.supla.org/api-docs/supla-api-docs-v3.yaml (lines cited are in that file). Confidence High unless stated.

- `GET /channels` (l.154): query `function` (comma list of function names), `io`, `hasFunction`, `skipIds`, `deviceIds`, `type`, `include`. Channel schema (l.2770) carries `id`, `caption`, `functionId`, `function` (`id`, `name`, `caption`, `maxAlternativeIconIndex`, `possibleVisualStates`, `output`), **`possibleActions`** (array of `{id, name, caption}`), `state`, `config`, `userIconId`, `connected`, `hidden`, `locationId`, `altIcon`.
- `GET /channels/states` (l.272): response schema is only "array of object": **the per-channel shape is not described** (silent). CLAUDE.md records what the app observes.
- `PATCH /channels/{id}` (l.405, `executeAction`): body is `action` (action name, enum shape only an example) plus params from `ChannelActionParams`. Response `202` "Action has been committed", `400` with `{status, message}`. Docs pointer: the Channel-Actions wiki page.
- `PUT /channels/{id}` (l.327, `updateChannel`): body fields `functionId`, `caption`, `altIcon`, `hidden`, `locationId`, `inheritedLocation`, `userIconId`, `config` (object `ChannelConfig`), `configBefore`; query `safe` (boolean); responses `200` (channel), `409` (data loss and `safe=true`). The same endpoint carries the weekly schedule via `config` (section 5).
- `PATCH /channels/{id}/settings` (l.445, `configureChannel`): `action` enum `resetCounters`, `recalibrate`, `ocr:takePhoto`. Recalibrate of shutters/blinds only; not a control action.

## 3. Function table: ids, possibleActions, action params, state, config

Function ids: https://github.com/SUPLA/supla-cloud/blob/master/src/Enums/ChannelFunction.php (the v3 spec describes `ChannelFunctionEnumNames` only as a string with an example; the list is exposed at runtime by `GET /enum/functions`, spec l.1198, not described in the spec). Action ids: `ChannelFunctionAction.php` (and the wiki table for the older ones). `possibleActions` per function: the `actions()` map in `ChannelFunction.php` (read 2026-11-30). Actions "listed" in a function's `possibleActions` are what the server returns for that channel. The spec text itself never lists them per function: **the spec is silent on the function to action map**; the wiki holds a stale version.

### Action ids (source `ChannelFunctionAction.php`; wiki agrees for ids up to 160)
`OPEN` 10, `CLOSE` 20, `SHUT` 30, `REVEAL` 40, `REVEAL_PARTIALLY` 50, `SHUT_PARTIALLY` 51, `TURN_ON` 60, `TURN_ON_WITH_DURATION` 61, `TURN_OFF` 70, `TURN_OFF_WITH_DURATION` 71, `SET_RGBW_PARAMETERS` 80, `OPEN_CLOSE` 90, `STOP` 100, `TOGGLE` 110, `OPEN_PARTIALLY` 120, `CLOSE_PARTIALLY` 130, `UP_OR_STOP` 140, `DOWN_OR_STOP` 150, `STEP_BY_STEP` 160, `ENABLE` 200, `DISABLE` 210, `SEND` 220, `HVAC_SET_PARAMETERS` 230, `SWITCH_TO_PROGRAM_MODE` 231, `SWITCH_TO_MANUAL_MODE` 232, `HVAC_SET_TEMPERATURES` 233, `HVAC_SET_TEMPERATURE` 234, `COPY` 10100 (also `READ` 1000, `SET` 2000, `EXECUTE` 3000-3002, `AT_*` 10000+). Note the HVAC action names for mode switching are `SWITCH_TO_PROGRAM_MODE` and `SWITCH_TO_MANUAL_MODE` (no `HVAC_` prefix), unlike the names in the research plan. Confidence: Medium-High (one code source; names not in any spec or wiki).

### Action parameters (v3 spec `ChannelActionParams*`, l.3562-3702, plus executors for what the spec omits)

| Action(s) | Payload fields and ranges | Source | Confidence |
| --- | --- | --- | --- |
| `SHUT`, `REVEAL`, `SHUT_PARTIALLY`, `REVEAL_PARTIALLY` | `percentage` integer 0-100 (spec `ChannelActionParamsPercentage`). Wiki: `percentage` optional, default 100 for SHUT/REVEAL. Executor (source, not spec): also accepts a signed delta string (leading `+`/`-`, range -100..100) and the alias `percent`. | spec l.3675; wiki Channel-Actions; `ShutPartiallyActionExecutor.php` | High (range), Medium (delta, alias) |
| tilt | `tilt` integer 0-100 (spec `ChannelActionParamsPercentageAndTilt`, l.3683). Source: tilt is honoured only for `CONTROLLINGTHEFACADEBLIND` and `VERTICAL_BLIND`; at least one of `percentage`/`tilt` is required; max 2 keys. The spec does not say which functions take tilt. | spec; `ShutPartiallyActionExecutor.php` | High / Medium |
| `SET_RGBW_PARAMETERS` on `DIMMER` | `brightness` integer 0-100 (spec l.3597). | spec | High |
| `SET_RGBW_PARAMETERS` colour | One of: `color` (integer, or hex string pattern `#RRGGBB` in the spec; the wiki and the source also accept `0xRRGGBB`; integer must be 1..0xFFFFFF; or `random`), `hue` 0-359, `hsv {hue 0-359, saturation 0-100, value 0-100}`, `rgb {red,green,blue 0-255}`. `color_brightness` 0-100 is marked `deprecated: true` in the spec and combines only with `color` or `hue`. Combining two colour formats is an API error (wiki RGB-Channels-color-formats). | spec l.3605-3674; wiki | High |
| `SET_RGBW_PARAMETERS` extra keys (source only) | `brightness` 0-100 (also valid with colour), `white_temperature` 0-100, `turnOnOff`, `rgbw_command`; 1 to 6 keys per request. The spec's `ChannelActionParamsRgbw` does not list `brightness`, `white_temperature` or `turnOnOff`: **spec silent; documented only in the Channel-Actions wiki (brightness) and source**. The executor supports `DIMMER`, `RGBLIGHTING`, `DIMMERANDRGBLIGHTING`, `DIMMER_CCT`, `DIMMER_CCT_AND_RGB`. | `SetRgbwParametersActionExecutor.php`; wiki | Medium |
| `TURN_ON`, `TURN_OFF`, `TOGGLE`, `OPEN`, `CLOSE`, `OPEN_CLOSE`, `STOP` | No parameters. The spec has `ChannelActionParamsDuration` (`durationMs` integer 0 to 31536000000) "for actions with duration"; source ties it to `TURN_ON_WITH_DURATION` / `TURN_OFF_WITH_DURATION` (not in the wiki or in any function's `possibleActions` map I read). | spec l.3695; `ChannelFunctionAction.php` | Medium |
| `HVAC_SET_TEMPERATURE` | Exactly one key `temperature` (number, degrees C), validated against `config.temperatureConstraints` (min/max named by `defaultTemperatureConstraintName`, default `room`: `roomMin`/`roomMax`); fallback bounds -1000..1000 when the channel has no constraints. **Not in the v3 spec** (`ChannelActionParams` has no HVAC schema). | `HvacSetTemperatureActionExecutor.php` | Medium (single code source; matches CLAUDE.md) |
| `HVAC_SET_TEMPERATURES` | Keys `temperatureHeat`, `temperatureCool` (at least one); both within `roomMin..roomMax`; if both given, heat must be at most cool minus `autoOffsetMin`. Only `HVAC_THERMOSTAT_HEAT_COOL`. **Not in spec.** | `HvacSetTemperaturesActionExecutor.php` | Medium |
| `HVAC_SET_PARAMETERS` | Keys among `temperatureHeat`, `temperatureCool`, `durationMs` (integer 0 to 31536000000, "maximum one year"), `mode` (string). Allowed `mode` values per function: `HVAC_THERMOSTAT_HEAT_COOL` HEAT, COOL, HEAT_COOL; `HVAC_THERMOSTAT` HEAT, COOL; others HEAT only. Setting `temperatureHeat` requires heat mode available, `temperatureCool` cool mode. Supported functions: `HVAC_THERMOSTAT`, `HVAC_THERMOSTAT_HEAT_COOL`, `HVAC_THERMOSTAT_DIFFERENTIAL`, `HVAC_DOMESTIC_HOT_WATER`, `THERMOSTATHEATPOLHOMEPLUS`. **Not in spec.** | `HvacSetParametersActionExecutor.php`, `HvacThermostatConfigTranslator.php` | Medium |
| `SWITCH_TO_PROGRAM_MODE`, `SWITCH_TO_MANUAL_MODE` | No payload found in executors read; supported functions are the same five as `HVAC_SET_PARAMETERS`. **Not in spec.** | `SwitchToProgramModeActionExecutor.php` (function list) | Medium-Low (payload not read) |
| `COPY` | `sourceChannelId` integer. | spec l.3579 | High |

Request-body example shape only (own wording): the body is one JSON object with `action` set to the name plus the param keys at the same level, e.g. `{"action":"SHUT_PARTIALLY","percentage":40}`; the wiki shows `{"color":"0x00FF00","brightness":70}` style params.

### Per M3 function

Possible-actions column = server `possibleActions` map from `ChannelFunction.php` (https://github.com/SUPLA/supla-cloud/blob/master/src/Enums/ChannelFunction.php, 2026-11-30). State = v3 spec schemas (l.3751-4116) unless noted. Min API version: **not stated in the spec for any function** (see section 1).

| Function (id) | possibleActions | Action params | State keys | Config fields (v3 spec) | Read-only / notes | Conf. |
| --- | --- | --- | --- | --- | --- | --- |
| `DIMMER` (180) | `SET_RGBW_PARAMETERS`, `TURN_ON`, `TURN_OFF`, `TOGGLE`, `COPY` | `brightness` 0-100 | `brightness` 0-100, `on` (boolean), `connected` (spec `ChannelStateBrightness`) | none in spec | wiki state example shows only `brightness` (stale) | High |
| `DIMMER_CCT` (185) | same five as DIMMER | `brightness`, `white_temperature` 0-100 (source) | **No spec schema.** `white_temperature` appears only in `ChannelStateColorAndBrightness` | none | function name `Dimmer CCT`; not in wiki or v2 spec; id from source only | Medium |
| `RGBLIGHTING` (190) | same five | colour formats above | `color` (string `0x......`), `color_brightness` 0-100, `on`, `connected` | none | | High |
| `DIMMERANDRGBLIGHTING` (200) | same five | colour formats plus `brightness` | `color`, `color_brightness`, `brightness`, `white_temperature` 0-100, `on`, `connected` (spec `ChannelStateColorAndBrightness`) | none | `white_temperature` in the state schema description: "current dimmer white temperature value in percent" | High |
| `DIMMER_CCT_AND_RGB` (205) | same five | as above | No separate schema; presumably the same keys as `ChannelStateColorAndBrightness` (inference) | none | not in wiki or v2 spec | Medium-Low |
| `CONTROLLINGTHEGATEWAYLOCK` (10) | `OPEN` | none | `hi` only when an opening sensor is chosen (wiki; spec `ChannelStateSensor`: `hi`) | `ChannelConfigControllingTheGate` is for gate and garage door only | `OPENINGSENSOR_GATEWAY` (50) is a sensor: no actions, state `hi` | High |
| `CONTROLLINGTHEGATE` (20) | `OPEN`, `CLOSE`, `OPEN_CLOSE`, `COPY` | none | `hi`, `partial_hi` (primary and secondary sensor; spec `ChannelStateSensorPartial`, wiki: provided only if the sensor is configured), `connected` | `ChannelConfigControllingTheGate`: `relayTimeMs`, `timeSettingAvailable` (read-only), `openingSensorChannelId`, `openingSensorSecondaryChannelId`, `numberOfAttemptsToOpen` 1-5, `numberOfAttemptsToClose` 1-5, `stateVerificationMethodActive`, `closingRule {enabled, maxTimeOpen 300-28800, activeFrom, activeTo, activeHours, activeNow}` | `OPENINGSENSOR_GATE` (60): no actions, `hi` | High |
| `CONTROLLINGTHEGARAGEDOOR` (30) | `OPEN`, `CLOSE`, `OPEN_CLOSE`, `COPY` | none | as gate (`hi`, `partial_hi`) | as gate | `OPENINGSENSOR_GARAGEDOOR` (70): `hi` | High |
| `CONTROLLINGTHEDOORLOCK` (90) | `OPEN` | none | `hi` (spec lists the door lock under sensor-like state; wiki: `hi`) | none | `OPENINGSENSOR_DOOR` (100): `hi`; there is no `CLOSE`; spec does not say whether `hi` is conditional on a paired sensor for the lock (wiki says so for gateway lock) | High / Medium |
| `ROLLER_GARAGE_DOOR` (950) | `REVEAL`, `SHUT`, `REVEAL_PARTIALLY`, `SHUT_PARTIALLY`, `STOP`, `COPY` (captions use the function name) | `percentage` 0-100 | no dedicated schema; the source maps it to the shutter family; inference | none specific | not in the wiki | Medium-Low |
| `VALVEOPENCLOSE` (500) | `OPEN`, `CLOSE` | none | `closed`, `manuallyClosed`, `flooding`, `connected` (spec `ChannelStateValve`) | none | `OPEN` executor lists the valve; special handling for `IODeviceChannel` subjects (source) | High / Medium |
| `VALVEPERCENTAGE` (510) | **empty** (the entry exists but the only line, `OPEN_PARTIALLY`, is commented out in source) | none | no spec schema | none | **Read-only in the Cloud API** at the source of 2026-11-30: no action can be sent. Not in the wiki table of actions (shows `-`). | Medium |
| `CONTROLLINGTHEROOFWINDOW` (115) | `REVEAL`, `SHUT`, `REVEAL_PARTIALLY`, `SHUT_PARTIALLY`, `STOP`, `COPY` | `percentage` | same as roller shutter (spec `ChannelStateRollerShutter`: `shut` 0-100, `isCalibrating`, `notCalibrated`, `calibrationFailed`, `calibrationLost`, `motorProblem`, `connected`); the spec names only `CONTROLLINGTHEROLLERSHUTTER` | roller shutter config below | `OPENINGSENSOR_ROOFWINDOW` (125): `hi` | Medium |
| `CONTROLLINGTHEFACADEBLIND` (900) | same six as shutter | `percentage` 0-100 and `tilt` 0-100 | `shut`, `tiltPercent` 0-100, `tiltAngle`, `isCalibrating`, `notCalibrated`, `calibrationFailed`, `calibrationLost`, `motorProblem`, `connected` (spec `ChannelStateFacadeBlind`) | `ChannelConfigFacadeBlinds` (description says "for `CONTROLLINGTHEROLLERSHUTTER`", a spec typo): `openingTimeS`, `closingTimeS`, `tiltingTimeS`, `tiltControlType`, `tilt0Angle`, `tilt100Angle`, `timeMargin`, flags | | High |
| `VERTICAL_BLIND` (940) | same as facade blind | `percentage`, `tilt` | same family (inference; no own schema) | facade-blind config (inference) | | Medium-Low |
| `TERRACE_AWNING` (910), `PROJECTOR_SCREEN` (920) | `REVEAL`, `SHUT`, `REVEAL_PARTIALLY`, `SHUT_PARTIALLY`, `STOP`, `COPY` (`TERRACE_AWNING` copied from `PROJECTOR_SCREEN`) | `percentage` | shutter family (inference) | none specific | not in wiki or v2 spec | Medium-Low |
| `CURTAIN` (930) | same as roller shutter | `percentage` | shutter family (inference) | none specific | | Medium-Low |
| `CONTROLLINGTHEROLLERSHUTTER` (110) (known) | `REVEAL`, `SHUT`, `REVEAL_PARTIALLY`, `SHUT_PARTIALLY`, `STOP`, `COPY` | `percentage` | `shut` 0-100 etc. (above); `hi` only when an opening sensor is chosen (wiki) | `ChannelConfigRollerShutter`: `bottomPosition`, `openingTimeS`, `closingTimeS`, `timeSettingAvailable`, `recalibrateAvailable`, `autoCalibrationAvailable`, `motorUpsideDown`, `buttonsUpsideDown`, `timeMargin` | | High |
| `STAIRCASETIMER` (300) | `TURN_ON`, `TURN_OFF`, `TOGGLE`, `COPY` | none documented (source supports `durationMs` on the `_WITH_DURATION` actions, not listed for this function) | `on`, `currentOverload`, `connected` (spec `ChannelStateRelay`) | `ChannelConfigStaircaseTimer`: `relayTimeS` 0-7200, `timeSettingAvailable` (read-only), `relatedMeterChannelId` | | High |
| `POWERSWITCH` (130) / `LIGHTSWITCH` (140) (context) | `TURN_ON`, `TURN_OFF`, `TOGGLE`, `COPY` | none | `on`, `currentOverload` | | | High |
| `THERMOSTAT` (400) | `TURN_ON`, `TURN_OFF`, `TOGGLE`, `HVAC_SET_TEMPERATURE` | `temperature` | spec `ChannelStateOnOff`: `on` (wiki: `{}`) | none | legacy | Medium |
| `THERMOSTATHEATPOLHOMEPLUS` (410) | `TURN_ON`, `TURN_OFF`, `TOGGLE`, `SWITCH_TO_PROGRAM_MODE`, `SWITCH_TO_MANUAL_MODE`, `HVAC_SET_TEMPERATURE` | as HVAC | spec `ChannelStateOnOff` | HVAC config likely (executors list it as supported) | legacy "Home+ Heater" | Medium |
| `HVAC_THERMOSTAT` (420) | `TURN_ON`, `TURN_OFF`, `SWITCH_TO_PROGRAM_MODE`, `SWITCH_TO_MANUAL_MODE`, `HVAC_SET_TEMPERATURE` | see HVAC rows above | spec `ChannelStateHvac` (below) | `ChannelConfigHvacThermostat` (below), `subfunction` HEAT or COOL | `HVAC_SET_PARAMETERS` is accepted by the server for this function but is not in its `possibleActions` map in source | High (state, config) / Medium (actions) |
| `HVAC_THERMOSTAT_HEAT_COOL` (422) | `TURN_ON`, `TURN_OFF`, `SWITCH_TO_PROGRAM_MODE`, `SWITCH_TO_MANUAL_MODE`, `HVAC_SET_TEMPERATURES` | `temperatureHeat`, `temperatureCool` | `ChannelStateHvac` | as above | modes HEAT, COOL, HEAT_COOL | Medium |
| `HVAC_DRYER` (423), `HVAC_FAN` (424) | `TURN_ON`, `TURN_OFF`, `SWITCH_TO_PROGRAM_MODE`, `SWITCH_TO_MANUAL_MODE`, `HVAC_SET_TEMPERATURE` in the actions map | n/a | `ChannelStateHvac` | | **Inconsistency**: the `HVAC_SET_TEMPERATURE` executor and the `SWITCH_TO_PROGRAM_MODE` executor do not list these two functions as supported, though the actions map offers the actions. | Low-Medium |
| `HVAC_THERMOSTAT_DIFFERENTIAL` (425), `HVAC_DOMESTIC_HOT_WATER` (426) | `TURN_ON`, `TURN_OFF`, `SWITCH_TO_PROGRAM_MODE`, `SWITCH_TO_MANUAL_MODE`, `HVAC_SET_TEMPERATURE` | `temperature`; `HVAC_SET_PARAMETERS` heat only | `ChannelStateHvac` | | | Medium |
| `PUMPSWITCH` (960), `HEATORCOLDSOURCESWITCH` (970) | none in the actions map | | CLAUDE.md: `state.on` may be absent | | **Read-only** (matches CLAUDE.md) | Medium |
| Sensors paired with controls | `OPENINGSENSOR_*` (50, 60, 70, 100, 120, 125, 230) | none | `hi` | | read-only inputs | High |

### HVAC state (spec `ChannelStateHvac`, l.3932)
Keys: `connected`, `heating`, `cooling`, `manual` (boolean; true = manual mode, false = program/schedule), `countdownTimer`, `thermometerError`, `clockError`, `forcedOffBySensor`, `weeklyScheduleTemporalOverride`, `batteryCoverOpen`, `calibrationError` (all boolean), `mode` (string), `temperatureHeat`, `temperatureCool`, `temperatureMain` (measured), `humidityMain` (numbers). The spec gives no enum or description for `mode` and no `on` key. Source (`HvacChannelStateGetter.php`, `HvacIpcActionMode.php`) names the mode values as the keys of an enum: `NOT_SET`, `OFF`, `HEAT`, `COOL`, `HEAT_COOL`, `FAN_ONLY`, `DRY`, `CMD_TURN_ON`, `CMD_WEEKLY_SCHEDULE`, `CMD_SWITCH_TO_MANUAL`. Which of these are actually returned is not stated: **spec silent**. Confidence: High (key list), Medium (mode values).

### HVAC config and weekly schedule (spec `ChannelConfigHvacThermostat`, l.4372; `ChannelConfigHvacThermostatSchedule`, l.4359)
- Config fields: `subfunction`, `mainThermometerChannelId`, `auxThermometerChannelId`, `auxThermometerType`, `binarySensorChannelId`, `antiFreezeAndOverheatProtectionEnabled`, `auxMinMaxSetpointEnabled`, `temperatureSetpointChangeSwitchesToManualMode`, `availableAlgorithms` (read-only), `usedAlgorithm`, `temperatureControlType`, `defaultTemperatureConstraintName` (read-only), `minOnTimeS` 0-3600, `minOffTimeS` 0-3600, `outputValueOnError` -100..100, `heatingModeAvailable`, `coolingModeAvailable`, `temperatures {freezeProtection, heatProtection, auxMinSetpoint, auxMaxSetpoint, histeresis, auxHisteresis, eco, comfort, boost, belowAlarm, aboveAlarm}`, `temperatureConstraints {roomMin, roomMax, auxMin, auxMax, histeresisMin, histeresisMax, autoOffsetMin, autoOffsetMax}`.
- `weeklySchedule` and `altWeeklySchedule`: object with `programSettings` (object, shape not described) and `quarters` (array of exactly 672 integers: one per quarter-hour of the week, starting Monday; `0` is OFF, other values are program numbers).
- **Read**: `config.weeklySchedule` in `GET /channels/{id}` (or the list). **Write**: `PUT /channels/{id}` with a `config` object (spec l.327-). There is no dedicated schedule endpoint in the v3 spec. The `/schedules` path in the v3 spec (l.2335) is the generic Schedules feature (GET only, M4 scope), not the thermostat weekly schedule.
- Whether `PUT config` accepts a partial `weeklySchedule`, and what `programSettings` contains (mode and setpoints per program number): **spec silent**; the `HvacThermostatConfigTranslator.php` source file would settle it (assigned to another gatherer). Confidence: High for endpoint and 672-length, Low for payload details.

## 4. Rename

| Fact | Evidence | Confidence |
| --- | --- | --- |
| Verb is `PUT /channels/{id}`, body field `caption` (string). `PATCH` on the same path is reserved for actions. | v3 spec l.327-380 and l.405; v2.3 spec has the same (`put`, `caption`). | High |
| Other body fields travel on the same call (`functionId`, `altIcon`, `hidden`, `locationId`, `inheritedLocation`, `userIconId`, `config`, `configBefore`); the spec does not mark any as required, so a body with only `caption` is schema-valid (not verified live; no PUT was sent). Whether omitted fields are left untouched is not stated. | spec | Medium-Low |
| Response `200` with the full channel; `409` only when the update would lose data and `safe=true` is passed (e.g. changing the function drops schedules); a plain caption change is not described as data-losing. | spec | Medium |
| Scope: `channels_rw` ("Channels (read and modify)"; wiki: `GET\|PUT /channels/**`, "`_rw` access token implies `_r` access"). `channels_ea` covers only `PATCH /channels/**`. `channels_r` only `GET`. So rename needs **`channels_rw`**, which Ostoja's token (`channels_r`, `channels_ea`, `locations_r`) does not hold. | https://github.com/SUPLA/supla-cloud/wiki/OAuth-scopes ; spec securitySchemes l.4916-4945 | High (wiki + spec scope list agree) |
| A personal access token has a fixed scope set at creation; the Integrations wiki and spec do not say whether scopes can be edited later. Whether adding `channels_rw` forces a new token is **not answered by the spec or wiki**. | https://github.com/SUPLA/supla-cloud/wiki/Integrations | Low (silent) |
| Locations: `locations_r` is `GET /locations/**`; no location write is needed for rename. | OAuth-scopes wiki | High |

## 5. Scope summary per capability (Ostoja token: `channels_r`, `channels_ea`, `locations_r`)

| Capability | Request | Scope needed | Held? | Source |
| --- | --- | --- | --- | --- |
| Read channels, states, config (incl. weekly schedule), possibleActions | `GET /channels`, `/channels/states`, `/channels/{id}` | `channels_r` | yes | OAuth-scopes wiki |
| All actions (dimmer, RGB, CCT, gates, locks, valves, blinds, staircase, HVAC actions) | `PATCH /channels/{id}` | `channels_ea` | yes | OAuth-scopes wiki; spec |
| Rename | `PUT /channels/{id}` `caption` | `channels_rw` | **no** | as above |
| Write thermostat weekly schedule or any `config` | `PUT /channels/{id}` `config` | `channels_rw` | **no** | spec `updateChannel`; wiki |
| `PATCH /channels/{id}/settings` (recalibrate, reset counters) | `PATCH` | wiki: `channels_ea` (`PATCH /channels/**`) | yes | wiki; inference for this subpath |
| Measurement logs | `GET /channels/{channel}/measurement-logs` | `channels_r` (JSON); `channels_files` only for `-csv` | yes | wiki |
| Read locations | `GET /locations` | `locations_r` | yes | wiki |
| `GET /token-info` | returns `scope` string, `userShortUniqueId`, `expiresAt` | none beyond a valid token | yes | v3 spec l.2414 |

## 6. Contradictions and gaps

1. Plan lists `https://cloud.supla.org/api-docs/` as the spec; it returns 404. Real v3 file: `/api-docs/supla-api-docs-v3.yaml` (version 26.11.01). The repository file `config/supla-api-docs.yaml` is v2.3.0 and carries none of the M3 functions beyond 250/300.
2. Wiki Channel-Actions and Channel-Functions-states disagree with the source: they omit HVAC (420-426), facade blind and later cover functions (900-950), `DIMMER_CCT` (185), `DIMMER_CCT_AND_RGB` (205), valve states and action names 61, 71, 230-234. They also list `THERMOSTAT` state as `{}` while the v3 spec has `on`.
3. v3 spec `ChannelActionParamsRgbw` states hex pattern `^#[0-9A-F]{6}$`; the wiki and the source accept `0x` prefix too (and the app already sends `0x...` for reading). Spec omits `brightness`/`white_temperature`/`turnOnOff` for the colour action.
4. v3 spec states a `ChannelConfigFacadeBlinds` description of "`CONTROLLINGTHEROLLERSHUTTER`" (copy error); the schema content (`tiltingTimeS`, `tilt0Angle`, ...) is clearly for blinds.
5. `HVAC_DRYER` and `HVAC_FAN` appear in the actions map but not in the supporting executors' function lists (Low confidence which is right).
6. Silent in the spec: per-function `possibleActions`; the HVAC action params; the shape of `GET /channels/states` items; HVAC `mode` values; `programSettings` shape; minimum API version for any function; whether a personal token's scopes can be extended; the `tilt` applicability; whether `PUT` with `caption` only is safe. No "since" metadata exists in the v3 spec.
7. `/enum/functions` and `/enum/actions` (spec l.1198, l.1212) return the live id/name lists with `output` flag, `possibleVisualStates` and `maxAlternativeIconIndex` per function. They would settle gap 1-2 on the real account but are `GET` calls that were not made here (this gatherer is web-only and made no authenticated requests). Queries tried for other docs: WebFetch of `cloud.supla.org/api-docs/`, GitHub tree and raw searches for `openapi`/`swagger`/`api-doc`; no CHANGELOG or API release-notes file exists at `master` (`CHANGELOG.md` is 404).

## Rejected Information

| # | Information | Source | Rejection Reason | Re-include If |
| --- | --- | --- | --- | --- |
| 1 | Scenes, schedules (generic), notifications, reactions, direct links, channel groups, MQTT credentials, subdevices endpoints in the v3 spec | v3 spec paths l.507-2440 | M4 and later scope | Scope expands to M4 (scenes/groups/schedules) |
| 2 | Digiglass (800, 810) `SET` action; `SCENE`, `SCHEDULE`, `NOTIFICATION` pseudo-functions | `ChannelFunction.php`, wiki | Not in the M3 function list | The M3 list grows to include them |
| 3 | Electricity/impulse/heat meter states and config | v3 spec | Already covered by M2 (sensors-meters-icons) | Meter work revisited |
| 4 | Container, tank, flood, smoke, CO, gas, motion sensor functions (980-1050) | `ChannelFunction.php` | Read-only sensors outside M3 | A sensor-breadth milestone |
| 5 | Executor internals (IPC command strings `ACTION-HVAC-SET-...`, device-side argument encoding) | executor sources | Implementation of the server, GPL code, not needed for the client API | Own cloud (M-Rust) is designed against SUPLA server behaviour |
| 6 | OAuth app flow details (auth code, refresh token lifetime) | Integrations wiki | App uses a personal access token | Ostoja moves to OAuth |
| 7 | `/channels/{id}/subdevice`, `/iodevices` config endpoints | v3 spec | Device administration, not control | Device management enters scope |

## Actor Relevance

No actors are defined in `planning/research-plan.md` (research is actor-agnostic); this section is omitted by rule.
