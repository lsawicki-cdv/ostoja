# Findings: Supla source, HVAC and caption rename (category `supla-source-hvac-rename`)

Access date for all sources: 2026-11-30. Source: public repo SUPLA/supla-cloud, branch `master` (commit SHA not
captured; WebFetch does not expose it, so every citation is branch-level). Paths below are relative to
`https://raw.githubusercontent.com/SUPLA/supla-cloud/master/` (GitHub UI form: `https://github.com/SUPLA/supla-cloud/blob/master/<path>`).
The code is GPL-2.0; only behaviour and identifiers are described. File contents were read through WebFetch, which
summarises with a small model, so details are second-hand (see confidence per finding). No line numbers available.
Note: the old `src/SuplaBundle/...` paths return 404; the tree is now `src/Enums`, `src/Model`, `src/Controller/Api`,
`src/Auth`.

## 1. HVAC function ids and their possibleActions

Source: `src/Enums/ChannelFunction.php`. Confidence: Medium-High (single source, summarised read).

| id | identifier | possible actions listed |
| --- | --- | --- |
| 400 | THERMOSTAT | TURN_ON, TURN_OFF, TOGGLE, HVAC_SET_TEMPERATURE |
| 410 | THERMOSTATHEATPOLHOMEPLUS | TURN_ON, TURN_OFF, TOGGLE, SWITCH_TO_PROGRAM_MODE, SWITCH_TO_MANUAL_MODE, HVAC_SET_TEMPERATURE |
| 420 | HVAC_THERMOSTAT | TURN_ON, TURN_OFF, SWITCH_TO_PROGRAM_MODE, SWITCH_TO_MANUAL_MODE, HVAC_SET_TEMPERATURE |
| 422 | HVAC_THERMOSTAT_HEAT_COOL (auto; deprecated alias HVAC_THERMOSTAT_AUTO) | same four plus HVAC_SET_TEMPERATURES (plural, only this function) |
| 423 | HVAC_DRYER | TURN_ON, TURN_OFF, SWITCH_TO_PROGRAM_MODE, SWITCH_TO_MANUAL_MODE, HVAC_SET_TEMPERATURE |
| 424 | HVAC_FAN | same as 423 |
| 425 | HVAC_THERMOSTAT_DIFFERENTIAL | same as 423 |
| 426 | HVAC_DOMESTIC_HOT_WATER | same as 423 |
| 970 | HEATORCOLDSOURCESWITCH | none defined (read-only, matches CLAUDE.md) |

- HVAC_SET_PARAMETERS (230) is NOT in any function's possibleActions list, although an executor for it exists (section 3).
- Sensors 40 THERMOMETER and 45 HUMIDITYANDTEMPERATURE have no actions.
- Visual states: 420 heating/cooling; 422 and 423-426 default.

## 2. Action identifiers and ids

Source: `src/Enums/ChannelFunctionAction.php`. Confidence: Medium-High.

- HVAC: HVAC_SET_PARAMETERS=230, SWITCH_TO_PROGRAM_MODE=231, SWITCH_TO_MANUAL_MODE=232, HVAC_SET_TEMPERATURES=233, HVAC_SET_TEMPERATURE=234.
- Power: TURN_ON=60, TURN_ON_WITH_DURATION=61, TURN_OFF=70, TURN_OFF_WITH_DURATION=71; TOGGLE=110; STOP=100; others OPEN=10, CLOSE=20, SHUT=30, REVEAL=40, ENABLE=200, DISABLE=210.
- `HVAC_SWITCH_TO_PROGRAM_MODE` and `HVAC_SWITCH_TO_MANUAL_MODE` are deprecated names mapped to SWITCH_TO_PROGRAM_MODE / SWITCH_TO_MANUAL_MODE. The names given in the plan scope (with HVAC_ prefix) are therefore aliases; canonical names have no prefix.
- `fromString` accepts a numeric id, or a name upper-cased with `-` replaced by `_`, after resolving deprecated names. So the API accepts the name or the number.

## 3. Action payloads and validation

Sources: `src/Model/ChannelActionExecutor/*.php`. Confidence: Medium-High (each read once; executors for HVAC_SET_PARAMETERS parent class not seen).

- Wire format: PATCH body is `action` plus the remaining keys as params (section 5).
- TURN_ON / TURN_OFF (`TurnOnActionExecutor`): action params are not read; no payload fields. TURN_ON supports POWERSWITCH, LIGHTSWITCH, STAIRCASETIMER, dimmers, RGB, THERMOSTAT, THERMOSTATHEATPOLHOMEPLUS, HVAC_THERMOSTAT, HVAC_THERMOSTAT_HEAT_COOL, HVAC_THERMOSTAT_DIFFERENTIAL, HVAC_DOMESTIC_HOT_WATER (note: not HVAC_DRYER/HVAC_FAN in this executor's list). Server command `ACTION-TURN-ON`.
- SWITCH_TO_PROGRAM_MODE (`SwitchToProgramModeActionExecutor`): params ignored (no duration); command `ACTION-SWITCH-TO-PROGRAM-MODE`. Supported functions listed: HVAC_THERMOSTAT, HVAC_THERMOSTAT_HEAT_COOL, HVAC_THERMOSTAT_DIFFERENTIAL, HVAC_DOMESTIC_HOT_WATER, THERMOSTATHEATPOLHOMEPLUS.
- SWITCH_TO_MANUAL_MODE (`SwitchToManualModeActionExecutor`): extends the program-mode executor, params ignored; command `ACTION-SWITCH-TO-MANUAL-MODE`.
- HVAC_SET_TEMPERATURE (`HvacSetTemperatureActionExecutor`): exactly one param, `temperature` (numeric, extra keys rejected; error text "Parameter temperature is required."). Range default -1000..1000; if the channel has user config, bounds come from `temperatureConstraints` using the name in `defaultTemperatureConstraintName` (fallback `room`), keys `<name>Min` / `<name>Max`. Value is stored as round(temperature*100). Confirms the CLAUDE.md fact.
- HVAC_SET_TEMPERATURES (`HvacSetTemperaturesActionExecutor`): keys `temperatureHeat`, `temperatureCool` only; at least one required; each numeric within `roomMin`..`roomMax` from `temperatureConstraints` (defaults -1000..1000); when both are given, heat <= cool - `autoOffsetMin` (default offset 0), else "Too small difference between heat and cool temperatures."; scaled x100.
- HVAC_SET_PARAMETERS (`HvacSetParametersActionExecutor`): extends the one above. Allowed keys `temperatureHeat`, `temperatureCool`, `durationMs`, `mode`; all optional. `durationMs` integer 0..31536000000 (one year). `mode` string must be in the function's available modes (a falsy mode is dropped). `temperatureHeat` needs heat among modes (always true); `temperatureCool` needs cool among modes (only HVAC_THERMOSTAT_HEAT_COOL and HVAC_THERMOSTAT). Available modes: 422 heat, cool, heat-cool; 420 heat, cool; others heat only. Missing/unknown mode falls back to `CMD_SWITCH_TO_MANUAL`; `durationMs` defaults 0. Exact mode string spelling (case) not confirmed in the read; the state getter derives mode strings from `HvacIpcActionMode` key names (section 4).
- Errors are Assert/Assertion exceptions; the HTTP status they map to was not verified (Low confidence on status codes).

## 4. State keys

Sources: `src/Model/ChannelStateGetter/HvacChannelStateGetter.php`, `src/Enums/HvacIpcValueFlags.php`, `src/Enums/HvacIpcActionMode.php`. Confidence: Medium-High.

- Applies to 422, 420, 425, 426, 410 (supportedFunctions list). 423 and 424 are not in that list in the read (gap).
- Raw value is 7 comma-separated fields: isOn, mode, setpointTemperatureHeat, setpointTemperatureCool, flags, tempMain, humidityMain; else `SuplaServerIsDownException`.
- Returned keys: `heating`, `cooling`, `countdownTimer`, `thermometerError`, `clockError`, `forcedOffBySensor`, `weeklyScheduleTemporalOverride`, `batteryCoverOpen`, `calibrationError` (bool from flags); `manual` (= WEEKLY_SCHEDULE flag not set); `partially` (isOn-2 when isOn>=3, else 0; `isOn` itself is not returned); `mode` (string key of HvacIpcActionMode); `temperatureHeat`, `temperatureCool`, `temperatureMain`, `humidityMain`.
- Setpoints are null unless TEMPERATURE_HEAT_SET (bit0=1) / TEMPERATURE_COOL_SET (bit1=2) is set. temperatureMain null when raw <= -27300; humidityMain null when raw <= -1 (after /100).
- Flag bits: HEATING 4, COOLING 8, WEEKLY_SCHEDULE 16, COUNTDOWN_TIMER 32, THERMOMETER_ERROR 128, CLOCK_ERROR 256, FORCED_OFF_BY_SENSOR 512, WEEKLY_SCHEDULE_TEMPORAL_OVERRIDE 2048, BATTERY_COVER_OPEN 4096, CALIBRATION_ERROR 8192.
- HvacIpcActionMode values: NOT_SET 0, OFF 1, HEAT 2, COOL 3, HEAT_COOL 4, FAN_ONLY 6, DRY 7, CMD_TURN_ON 8, CMD_WEEKLY_SCHEDULE 9, CMD_SWITCH_TO_MANUAL 10 (5 unused). Whether `mode` JSON strings equal these key names verbatim (e.g. "HEAT") is inferred from the getter description (Medium).
- The getter's schema lists `connected`, which getState does not return; the `partially` key is undocumented in the schema (documentation mismatch noted by the reader).

## 5. Config and weekly schedule

Source: `src/Model/UserConfigTranslator/HvacThermostatConfigTranslator.php`. Confidence: Medium (large file, one summarised read).

- Applies to HVAC_THERMOSTAT, HVAC_THERMOSTAT_HEAT_COOL, HVAC_THERMOSTAT_DIFFERENTIAL, HVAC_DOMESTIC_HOT_WATER. THERMOSTATHEATPOLHOMEPLUS has its own translator (`ThermostatHeatpolHomePlusConfigTranslator.php`, not read). If `mainThermometerChannelNo` missing, config is only `waitingForConfigInit: true`.
- Read keys: `mainThermometerChannelId`, `auxThermometerChannelId`, `binarySensorChannelId`, `pumpSwitchChannelId`, `heatOrColdSourceSwitchChannelId`, `masterThermostatChannelId`, availability flags (`pumpSwitchAvailable`, `heatOrColdSourceSwitchAvailable`, `masterThermostatAvailable`, `heatingModeAvailable`, `coolingModeAvailable`), `auxThermometerType`, `antiFreezeAndOverheatProtectionEnabled`, `auxMinMaxSetpointEnabled`, `temperatureSetpointChangeSwitchesToManualMode`, `usedAlgorithm`, `availableAlgorithms`, `minOnTimeS`, `minOffTimeS`, `outputValueOnError`, `temperatureControlType`, `subfunction` (HVAC_THERMOSTAT only), `readOnlyTemperatureConfigFields`, `defaultTemperatureConstraintName`, `weeklySchedule`, `altWeeklySchedule` (HVAC_THERMOSTAT only), `temperatures` (auxMinSetpoint, auxMaxSetpoint, freezeProtection, heatProtection, histeresis; in degrees), `temperatureConstraints` (documented keys roomMin, roomMax, auxMin, auxMax, histeresisMin, histeresisMax, autoOffsetMin, autoOffsetMax; empty object when none), local UI lock fields (`localUILockingCapabilities`, `localUILock`, min/max allowed setpoint from local UI).
- Weekly schedule: object with `quarters` (672 integers, one per 15 minutes, 7x24x4; API order starts on Monday, internally rotated from Sunday) and `programSettings` (list of entries with `mode`, `setpointTemperatureHeat`, `setpointTemperatureCool`). Quarter value 0 = OFF; any other value = index of an entry in `programSettings` whose mode is allowed. Index base (0- vs 1-based into the list) was not stated in the read: UNVERIFIED. NOT_SET mode is never a valid quarter target.
- Allowed program modes: 422 HEAT, COOL, HEAT_COOL; other functions HEAT only; `altWeeklySchedule` COOL only (HVAC_THERMOSTAT).
- Write validation (`setConfig`): schedules can only be set if the stored value is already an array (not before initialisation); non-empty `quarters` and `programSettings`; each program has mode, setpointTemperatureHeat, setpointTemperatureCool; exactly 672 quarters, each 0 or a valid program index; setpoints checked against the default constraint; for HEAT_COOL heat <= cool - `autoOffsetMin`, and if `autoOffsetMax` is set and exceeded, an ApiExceptionWithDetails with min/max in degrees. Also: minOnTimeS/minOffTimeS 0..3600, outputValueOnError -100..100, subfunction COOL or HEAT, `temperatures` rounded to hundredths and bound-checked, keys in `readOnlyTemperatureConfigFields` cannot change, `usedAlgorithm` must be in `availableAlgorithms`, channel references must be same device (and often same location, specific function types).
- There is no per-quantum constraint beyond 15-minute quarters (672); there is no separate "program count" limit stated in the read beyond valid indices (Low confidence on absence).

## 6. Config write path and scopes

Source: `src/Controller/Api/ChannelController.php`. Confidence: High on routes and scopes (explicit annotations as reported), Medium on behaviour detail.

| Verb | Path | Scope role |
| --- | --- | --- |
| GET | /channels, /channels/states, /channels/{id} | ROLE_CHANNELS_R |
| PUT | /channels/{id} | ROLE_CHANNELS_RW (plus channel ownership, access-id check; unavailable in maintenance) |
| PATCH | /channels/{id} | ROLE_CHANNELS_EA (action only; no config) |
| PATCH | /channels/{id}/settings | ROLE_CHANNELS_RW (actions resetCounters, recalibrate, muteAlarm, ocr:takePhoto, ocr:markLastMeasurementValid, refreshState; unknown action throws "Invalid action given.") |
| DELETE, POST /channels, PATCH /channels/{id}/subdevice | ROLE_CHANNELS_RW |

- HVAC config (weekly schedule, temperature constraints, etc.) is written through PUT /channels/{id} with body key `config` (v3: array; merged with current config via `ArrayUtils::mergeConfigs`; `configBefore` required unless confirmed/safe; written via `SubjectConfigTranslator::setConfig`). Other accepted body keys: `functionId`, `caption`, `altIcon`, `hidden`, `locationId`, `inheritedLocation`, `userIconId`. Query `safe` (v2.4+) / `confirm` controls data-losing changes (409 with `conflictOn` function/location/hidden).
- So changing the weekly schedule needs `channels_rw`, which the app's token (channels_r, channels_ea, locations_r) does not have.
- PATCH /channels/{id} responds 202 from API v2.3 (matches CLAUDE.md), 204 on v2.2, 200 before.

## 7. Rename (caption)

Source: same `ChannelController.php` (PUT handler). Confidence: High for verb/scope, Medium for exact body shape.

- Verb PUT /channels/{id}; body key `caption`; must be a string, max length 100 (assertion otherwise). Scope ROLE_CHANNELS_RW. PATCH /channels/{id} with EA scope accepts only `action`, so it cannot rename; `channels_ea` does not suffice.
- Whether a PUT with only `{"caption": ...}` is accepted (partial body) was not explicitly confirmed; the handler lists the keys as optional-looking but treat as UNVERIFIED (Medium-Low). Not confirmed whether `channels_rw` rename needs the `safe`/`confirm` query (it applies to function/location/hidden dependency conflicts).
- Scope model, `src/Auth/OAuthScope.php`: `<name>_rw` implies `<name>_r` (pairs: accessids, account, channels, channelgroups, clientapps, directlinks, iodevices, locations, scenes, schedules). Standalone: restapi (deprecated), offline_access, channels_ea, channelgroups_ea, channels_files, state_webhook, mqtt_broker, scenes_ea. `channels_ea` is standalone and not implied by `channels_rw` according to this file (the read said no other implied relations): a token needing both rename and control must list both. Confidence Medium-High.

## 8. Effect of scopes on personal access tokens

Sources: `src/Controller/Api/OAuthController.php`, `src/Controller/Api/TokenController.php`, wiki `https://github.com/SUPLA/supla-cloud/wiki/Integrations` (via `https://github-wiki-see.page/m/SUPLA/supla-cloud/wiki/Integrations`), `https://svr1.supla.org/api-docs/docs.html`. Confidence: Medium-High.

- Routes: GET /oauth-personal-tokens and POST /oauth-personal-tokens (both ROLE_WEBAPP, i.e. web-app login only; POST body `name` non-blank, `scope` required; scope filtered to web-app-allowed scopes, empty result rejected; 201). DELETE /oauth-personal-tokens/{accessToken} and DELETE /access-tokens/{accessToken} (204).
- No route updates a personal token: the only PUT in that controller is for OAuth clients. TokenController has no scope-editing route; GET /token-info returns `userShortUniqueId`, `scope`, `expiresAt` of the presented token.
- Wiki: scopes are those selected at creation; personal tokens "never expire"; issued at My Account -> Integrations -> Personal access tokens. For OAuth apps, extra scopes require re-authorisation.
- Conclusion supported by evidence: no edit route exists, so adding `channels_rw` means creating a new token (and deleting the old one). A personal-token creation is only possible with a web-app session, not with a personal token itself. The UI might offer an edit that is not in the API reviewed (frontend not read): Low confidence on UI absence.
- Web-app-scope set excludes `offline_access`, `state_webhook`, `mqtt_broker`, so personal tokens cannot carry those.

## 9. Not covered / gaps

- supla-core and supla-android repos and the Supla forum were not read; no cross-check of program-mode/manual-mode behaviour on devices, or of what a real device reports. (Search showed supla-device docs `https://supla.github.io/supla-device/classHvacBase.html` only as a device-side C++ API.)
- Not read: `SingleChannelActionExecutor` / `ChannelActionExecutor` (per-function support check and the HTTP error mapping), `ThermostatHeatpolHomePlusConfigTranslator`, `SubjectConfigTranslator`, `ChannelFunction::forChannel`, the `AccessToken` entity, the frontend token UI, and the HVAC_SET_PARAMETERS parent mode names.
- Commit SHAs not captured; re-verify against a tagged release before relying on details.

## Rejected Information

| # | Information | Source | Rejection Reason | Re-include If |
| --- | --- | --- | --- | --- |
| 1 | Alexa/Google Home PUT integration routes (ROLE_CHANNELS_EA) | `src/Controller/Api/IntegrationsController.php` | Not HVAC or rename | Scope covers integrations |
| 2 | Local UI lock fields, pump/master thermostat linking | HvacThermostatConfigTranslator | Config detail outside control/rename | Scope includes full config editing |
| 3 | Non-HVAC executors (gate, RGBW, scenes, digiglass) | `src/Model/ChannelActionExecutor/` listing | Covered by other gatherers | Scope merged |

## Actor Relevance

Skipped: not verified whether research-plan.md defines Actors for this category; no actor tagging performed.
