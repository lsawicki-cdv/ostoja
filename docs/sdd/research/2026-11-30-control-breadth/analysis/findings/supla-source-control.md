# Findings: supla-source-control (supla-cloud and supla-android behaviour for control functions)

Access date for every URL below: 2026-11-30. Revisions read: supla-cloud `master` at 4e2bfb5b503078f32d36f062f49fec9c7019c7d5
(commit of 2026-11-23); supla-android `master` at a206dd38a50d4772a1b45bae2a3793ef90b4695e (2026-11-02). Raw URLs use
branch `master`; the commit above was the head when read. Code is GPL-2.0: behaviour is described in own words, only
identifiers are quoted.

Method note: files were read through WebFetch, which returns a model-made digest of the file, not the raw text. Facts are
therefore "one authoritative source, digest" (medium) unless a second file agrees (high). `supla-core` was NOT read
(see Gaps). Repo layout note: supla-cloud no longer uses `src/SuplaBundle/`; enums are in `src/Enums/`.

Base paths (all under `https://raw.githubusercontent.com/SUPLA/supla-cloud/master/`):
`src/Enums/` (ChannelFunction.php, ChannelFunctionAction.php, RgbwCommand.php, ValveStateBits.php, RollerShutterStateBits.php,
RelayStateBits.php, ChannelFlistRgbw.php), `src/Model/ChannelActionExecutor/`, `src/Model/ChannelStateGetter/`,
`src/Model/UserConfigTranslator/`.

## 1. Function ids (ChannelFunction.php) - confidence high (single file, full table read)

Source: .../src/Enums/ChannelFunction.php

| id | name | | id | name |
| --- | --- | --- | --- | --- |
| 10 | CONTROLLINGTHEGATEWAYLOCK | | 300 | STAIRCASETIMER |
| 20 | CONTROLLINGTHEGATE | | 500 | VALVEOPENCLOSE |
| 30 | CONTROLLINGTHEGARAGEDOOR | | 510 | VALVEPERCENTAGE |
| 50 | OPENINGSENSOR_GATEWAY | | 900 | CONTROLLINGTHEFACADEBLIND |
| 60 | OPENINGSENSOR_GATE | | 910 | TERRACE_AWNING |
| 70 | OPENINGSENSOR_GARAGEDOOR | | 920 | PROJECTOR_SCREEN |
| 90 | CONTROLLINGTHEDOORLOCK | | 930 | CURTAIN |
| 100 | OPENINGSENSOR_DOOR | | 940 | VERTICAL_BLIND |
| 110 | CONTROLLINGTHEROLLERSHUTTER | | 950 | ROLLER_GARAGE_DOOR |
| 115 | CONTROLLINGTHEROOFWINDOW | | 960 | PUMPSWITCH (read-only per CLAUDE.md) |
| 120 | OPENINGSENSOR_ROLLERSHUTTER | | 970 | HEATORCOLDSOURCESWITCH (read-only per CLAUDE.md) |
| 125 | OPENINGSENSOR_ROOFWINDOW | | 1000 | FLOOD_SENSOR |
| 130 | POWERSWITCH | | 180 | DIMMER |
| 140 | LIGHTSWITCH | | 185 | DIMMER_CCT |
| 190 | RGBLIGHTING | | 200 | DIMMERANDRGBLIGHTING |
| 205 | DIMMER_CCT_AND_RGB | | | |

Also: 800/810 DIGIGLASS_HORIZONTAL/VERTICAL (action SET, out of M3 scope). There is no separate id for "gate opener"; the
gate (20) and garage door (30) are the gate-opener family. Other ids listed in the same file: 2000 SCENE, 2010 SCHEDULE,
2020 NOTIFICATION, 400-426 thermostat/HVAC (not covered here).

## 2. Action ids (ChannelFunctionAction.php) - high

Source: .../src/Enums/ChannelFunctionAction.php

OPEN 10, CLOSE 20, SHUT 30, REVEAL 40, REVEAL_PARTIALLY 50, SHUT_PARTIALLY 51, TURN_ON 60, TURN_ON_WITH_DURATION 61,
TURN_OFF 70, TURN_OFF_WITH_DURATION 71, SET_RGBW_PARAMETERS 80, OPEN_CLOSE 90, STOP 100, TOGGLE 110, OPEN_PARTIALLY 120,
CLOSE_PARTIALLY 130, UP_OR_STOP 140, DOWN_OR_STOP 150, STEP_BY_STEP 160, COPY 10100 (and others for scenes/HVAC).
Numeric ids are internal; the REST API uses the names. No numeric ranges are declared in this enum. The enum maps two
deprecated names (HVAC_SWITCH_TO_PROGRAM_MODE, HVAC_SWITCH_TO_MANUAL_MODE) to the current ones (HVAC out of scope).

## 3. Default possible actions per function (ChannelFunction::actions()) - high (one file; matches executors' supported lists)

Source: .../src/Enums/ChannelFunction.php

| function | actions in order |
| --- | --- |
| CONTROLLINGTHEGATEWAYLOCK (10), CONTROLLINGTHEDOORLOCK (90) | OPEN |
| CONTROLLINGTHEGATE (20), CONTROLLINGTHEGARAGEDOOR (30) | OPEN, CLOSE, OPEN_CLOSE, COPY |
| CONTROLLINGTHEROLLERSHUTTER, CONTROLLINGTHEFACADEBLIND, CONTROLLINGTHEROOFWINDOW | REVEAL, SHUT, REVEAL_PARTIALLY, SHUT_PARTIALLY, STOP, COPY |
| PROJECTOR_SCREEN, ROLLER_GARAGE_DOOR, TERRACE_AWNING | same six, with function-specific captions (awning reuses the projector-screen list) |
| CURTAIN | copy of the roller-shutter list |
| VERTICAL_BLIND | copy of the facade-blind list |
| POWERSWITCH, LIGHTSWITCH, STAIRCASETIMER | TURN_ON, TURN_OFF, TOGGLE, COPY |
| DIMMER, DIMMER_CCT, RGBLIGHTING, DIMMERANDRGBLIGHTING, DIMMER_CCT_AND_RGB | SET_RGBW_PARAMETERS, TURN_ON, TURN_OFF, TOGGLE, COPY |
| VALVEOPENCLOSE | OPEN, CLOSE |
| VALVEPERCENTAGE | none (OPEN_PARTIALLY exists as an executor for it, but is commented out of the list in this file) |

Contradiction/oddity to carry forward: the executor OpenPartiallyActionExecutor supports only VALVEPERCENTAGE and requires
exactly one parameter (error text "Opening percent missing"), but VALVEPERCENTAGE's default action list is empty. Net: the
cloud lists no controllable action for valve-percentage (510). Source: .../src/Model/ChannelActionExecutor/OpenPartiallyActionExecutor.php (medium).

The device-side function list is chosen by `forChannel`: relay/bridge/HVAC channels use a flag-list lookup
(ChannelFlistRelay); dimmer/RGB channel types use ChannelFlistRgbw when the function list is non-zero (bits: 0x01 dimmer,
0x02 RGB, 0x04 dimmer+RGB, 0x08 dimmer CCT, 0x10 dimmer CCT+RGB; digest says the bit-to-name alignment is an assumption).
Source: .../src/Enums/ChannelFlistRgbw.php (medium).

## 4. Dimmer / RGB / dimmer+RGB / CCT

### 4.1 Action payload (SetRgbwParametersActionExecutor.php) - high-ish (one file, detailed digest)

Source: .../src/Model/ChannelActionExecutor/SetRgbwParametersActionExecutor.php
- Supported functions: DIMMER, RGBLIGHTING, DIMMERANDRGBLIGHTING, DIMMER_CCT, DIMMER_CCT_AND_RGB.
- Allowed payload keys (any other key is rejected; 1 to 6 keys per request): `rgbw_command`, `hue`, `color_brightness`,
  `brightness`, `white_temperature`, `color`, `hsv`, `rgb`, `turnOnOff`.
- Only one colour form per request (mixing is rejected):
  - `color`: string starting `0x` or `#` plus hex digits; or an integer 1 to 0xFFFFFF (converted to `#RRGGBB`); or the string `random`.
  - `hue`: integer 0-359, or the strings `white` / `random`; saturation is fixed at full when the command is built.
  - `hsv`: object with `hue` 0-359, `saturation` 0-100, `value` 0-100 (`value` also sets brightness).
  - `rgb`: object with `red`, `green`, `blue`, each 0-255.
  - `color_brightness`: 0-100, combinable with `color` or `hue`; marked deprecated in the schema.
- `brightness` and `white_temperature`: numeric 0-100 (white_temperature is a 0-100 scale, not kelvin).
- `turnOnOff`: boolean turned into a function-dependent bit mask (0x2 for RGBLIGHTING, 0x1 for DIMMER, either/both for
  DIMMERANDRGBLIGHTING; other functions yield 0).
- `rgbw_command`: looked up by name in the RgbwCommand enum and must be valid for the channel's function (see 4.2).
- Unset values default to -1 at execution; missing `rgbw_command` defaults to NOT_SET. Colour `random` switches the server
  command to a random-colour variant. Server command id by default: `SET-RGBW-VALUE`.
- Confirms the user's list: brightness 0-100, hue 0-359, colour as int (1 to 0xFFFFFF) or hex string.

### 4.2 RgbwCommand enum - high
Source: .../src/Enums/RgbwCommand.php
NOT_SET 0; TURN_ON_DIMMER 1, TURN_OFF_DIMMER 2, TOGGLE_DIMMER 3; TURN_ON_RGB 4, TURN_OFF_RGB 5, TOGGLE_RGB 6; TURN_ON_ALL 7,
TURN_OFF_ALL 8, TOGGLE_ALL 9; SET_BRIGHTNESS_WITHOUT_TURN_ON 10, SET_COLOR_BRIGHTNESS_WITHOUT_TURN_ON 11,
SET_RGB_WITHOUT_TURN_ON 12; BRIGHTNESS_ADJUSTMENT_{DIMMER,COLOR,ALL}_START 13-15 and _STOP 16-18;
SET_DIMMER_CCT_WITHOUT_TURN_ON 19. The channel's config exposes `availableRgbwCommands` (a list of names, empty unless the
device flags say RGBW commands are supported) - .../src/Model/UserConfigTranslator/RgbwUserConfigTranslator.php (medium).
The translator writes nothing (no brightness limits or white-temperature range appear in it).

### 4.3 State keys (ColorAndBrightnessChannelStateGetter.php) - high (code); doc-vs-code mismatch noted
Source: .../src/Model/ChannelStateGetter/ColorAndBrightnessChannelStateGetter.php
- `on` (bool): true when `color_brightness` or `brightness` is above 0 (any of the applicable ones).
- `brightness` (int 0-100): DIMMER, DIMMER_CCT, DIMMERANDRGBLIGHTING, DIMMER_CCT_AND_RGB.
- `white_temperature` (int 0-100): DIMMER_CCT, DIMMER_CCT_AND_RGB.
- `color` (hex string 0x000001..0xFFFFFF), `color_brightness` (0-100), `hue`, `hsv` (hue, saturation, value), `rgb` (red,
  green, blue): RGBLIGHTING, DIMMERANDRGBLIGHTING, DIMMER_CCT_AND_RGB.
- Empty array if the server call fails. Mismatch: the OpenAPI annotation declares `connected` (never returned) and omits
  `hue`, `hsv`, `rgb` (returned).
- Per function: DIMMER {on, brightness}; DIMMER_CCT {on, brightness, white_temperature}; RGBLIGHTING {on, color,
  color_brightness, hue, hsv, rgb}; DIMMERANDRGBLIGHTING adds brightness; DIMMER_CCT_AND_RGB adds brightness and white_temperature.
- Visual states: single-output functions off/on; the two combined functions four states (rgb off/on x dimmer off/on).
  Source: ChannelFunction.php.

### 4.4 How look-alikes differ
DIMMER (180): brightness only. DIMMER_CCT (185): brightness plus white_temperature. RGBLIGHTING (190): colour plus
colour brightness, no `brightness`. DIMMERANDRGBLIGHTING (200): colour plus separate white/dimmer `brightness`.
DIMMER_CCT_AND_RGB (205): all of the above. TURN_ON/TURN_OFF/TOGGLE take no parameters (TurnOnActionExecutor.php, ToggleActionExecutor.php ignore parameters; ids ACTION-TURN-ON, ACTION-TOGGLE). Medium-high.

### 4.5 Official Android behaviour
- Simple press: BaseActionUseCase sends SET_RGBW_PARAMETERS; left press sets brightness and colour brightness to 0 (with on/off true), right press sets both to 100; colour and white temperature are not sent. No confirmation. Source: https://raw.githubusercontent.com/SUPLA/supla-android/master/app/src/main/java/org/supla/android/usecases/channel/BaseActionUseCase.kt (medium).
- CCT detail screen: while dragging, values go through a delayed (throttled) subject (`DelayedRgbwwActionSubject`); on release they are sent immediately, and a loading state is shown after release (implies waiting for the device). The local view state updates immediately while dragging. Saved colour presets, at most 10. Source: .../supla-android/master/app/src/main/java/org/supla/android/features/details/rgbanddimmer/dimmercct/DimmerCctDetailViewModel.kt (medium; timing constants not read).

## 5. Gates, garage door, door lock, gateway lock and sensors

- Action behaviour (cloud): OPEN on gate/garage door builds server command `ACTION-OPEN`; CLOSE builds `ACTION-CLOSE`; both ignore parameters. OPEN_CLOSE is a "toggle-type" action (it is a char-value setter; command id not seen). Locks (10, 90) support only OPEN, executed by OpenActionExecutor (it also covers VALVEOPENCLOSE). Sources: .../ChannelActionExecutor/OpenGateActionExecutor.php, CloseGateActionExecutor.php, OpenCloseActionExecutor.php, OpenActionExecutor.php (medium; each one file).
- STEP_BY_STEP executor id `ACTION-SBS`, derived from UpOrStopActionExecutor (shutter family) - not listed in actions() for gates (medium).
- State: a gate/garage/lock channel has no state of its own; its state is its paired sensor's. HiLowRelatedChannelStateGetter serves six functions (roller shutter, roof window, door lock, garage door, gateway lock, gate), reads the related sensor id from the primary-sensor slot and returns the sensor's `hi` (key `hi`, bool). PartialHiLowRelatedChannelStateGetter serves gate and garage door and returns `partial_hi` (bool) from the secondary sensor slot. Both return an empty array when no sensor is paired. Sources: .../ChannelStateGetter/HiLowRelatedChannelStateGetter.php, PartialHiLowRelatedChannelStateGetter.php (medium; digest of the first said "param2", the second "param3" - consistent with RelatedChannelsConnector below: primary on the controlling channel is param 2, secondary is param 3).
- Sensor state key: sensors (OPENINGSENSOR_*, 18 functions incl. FLOOD_SENSOR, BINARY_SENSOR) return `hi` only. Source: .../ChannelStateGetter/HiLowChannelStateGetter.php (high; agrees with CLAUDE.md).
- Visual states: gate and garage door: opened, closed, partially_closed; locks: opened, closed. ChannelFunction.php.
- Config (RelatedChannelsConnector.php, medium): `openingSensorChannelId` (primary) and `openingSensorSecondaryChannelId` (secondary, gate and garage door only), each a channel id or null. Pairing is by function (door sensor with door lock, roof-window sensor with roof window, roller-shutter sensor with roller shutter, gateway sensor with gateway lock, garage-door sensor with garage door, gate sensor with gate). Both channels must share location and hidden flag.
- Config (RelayTimeMsUserConfigTranslator.php, medium): `relayTimeMs` (milliseconds, default 500 when empty), `timeSettingAvailable` (read-only bool). Clamp: locks (10, 90) 500 to 120000 ms; gate and garage door 500 to 2000 ms. Docblock-only keys (not handled in that class): attempt counts 1-5, state verification, closing rule with `maxTimeOpen` 300-28800 (unit not stated). The web form for a gate lists time choices 500, 1000, 2000 ms for lock-control. Source for web form: https://raw.githubusercontent.com/SUPLA/supla-cloud/master/frontend/src/channels/params/channel-params-controllingthegate.vue (low-medium; key names of the closing rule and attempts not seen).
- Garage door (30) vs gate (20) vs gateway lock (10): in the cloud they have the same action list (30 and 20) or OPEN only (10, 90), the same executors and same sensor-state getters; the difference is caption/icon, and only sensor pairing function (OPENINGSENSOR_GARAGEDOOR 70 vs GATE 60 vs GATEWAY 50). Gateway lock (10) and door lock (90) are one-pulse relays with long allowed pulse lengths; gate (20) and garage door (30) have short pulses (max 2 s). ROLLER_GARAGE_DOOR (950) is a different family: a roller (percentage) device, see section 6.
- Android: button presses go through a generic `open` call with a value 0 (left) or 1 (right) for the default branch, which covers gate, garage door, door lock, gateway lock and also switch, staircase, valve (BaseActionUseCase.kt, medium). Gate detail view model sends ActionId OPEN_CLOSE (combined button), OPEN, CLOSE; the main button shows an "open" label for lock functions and a step-by-step label for other functions. Source: .../supla-android/master/app/src/main/java/org/supla/android/features/details/gatedetail/general/GateGeneralViewModel.kt (medium).
- Confirmation before opening a gate or lock: none found in either file. BaseActionUseCase has only a vibration on every press and a null-client early return; the gate view model sends fire-and-forget without a dialog. Gaps: other entry points (list long-press, widgets, Android Auto, NFC, lock screen/PIN) were not read. Confidence for "no confirmation in the detail view and the base action use case": medium; for "no confirmation anywhere in the app": low.
- Optimistic vs confirmed (gate): the gate screen derives state only from observed channel data (OPEN, PARTIALLY_OPENED, CLOSED); no local state change on press, no opening/closing states, Open/Close buttons only when a position sensor exists and function is 20 or 30. Medium.

## 6. Roller shutter family: shutter, roof window, facade blind, awning, projector screen, curtain, vertical blind, roller garage door

- Actions (cloud): REVEAL, SHUT (no parameters; SHUT calls the partial-shut logic with percentage 100 and tilt 100), STOP (sets char value 0), REVEAL_PARTIALLY, SHUT_PARTIALLY, plus executors UP_OR_STOP (`ACTION-UP-OR-STOP`) and DOWN_OR_STOP for the same eight functions (not in default actions(); require device flag for step-by-step shutter actions; single channel only, not groups), STEP_BY_STEP (`ACTION-SBS`). Sources: ShutActionExecutor.php, ShutPartiallyActionExecutor.php, RevealPartiallyActionExecutor.php, UpOrStopActionExecutor.php, StopActionExecutor.php under .../ChannelActionExecutor/ (medium-high).
- SHUT_PARTIALLY payload: `percentage` integer -100 to 100 (alias `percent`, only one of the two); `tilt` integer -100 to 100, used only for facade blind and vertical blind (ignored elsewhere). At least one of the two, at most two keys. Plain number = absolute; a value starting with `+`, `-` or a space is a relative change (stored as `percentageDelta` / `tiltDelta`). Meaning of 0 vs 100 is not decided in this file; SHUT sends 100, so 100 means shut (closed) (inference from SHUT, medium).
- REVEAL_PARTIALLY is derived from SHUT_PARTIALLY by inverting absolute values (100 minus value) and flipping the sign of deltas (medium). So the cloud percentage is "percent shut"; reveal-partially takes "percent open". Both exist in `possibleActions`.
- State keys: RollerShutterChannelStateGetter serves six functions (roller shutter, awning, projector screen, curtain, roller garage door, roof window) and returns `shut` (int 0-100, raw -1 reported as 0), `notCalibrated` (true when the raw position is -1), `isCalibrating`, `calibrationError`, `calibrationLost`, `motorProblem` (bools from flag bits). FacadeBlindChannelStateGetter (facade blind, and presumably vertical blind) adds `tiltPercent` (0-100 by schema, not clamped) and `tiltAngle` (int, no range). Mismatch: the OpenAPI annotation names `calibrationFailed` where code returns `calibrationError`, and declares `connected` which is never returned. Sources: .../ChannelStateGetter/RollerShutterChannelStateGetter.php, FacadeBlindChannelStateGetter.php; flag bits .../Enums/RollerShutterStateBits.php (CALIBRATION_FAILED 0x2, CALIBRATION_LOST 0x4, MOTOR_PROBLEM 0x8, CALIBRATION_IN_PROGRESS 0x10). Confidence high for key names. Gap: which getter serves VERTICAL_BLIND (900/940) was not confirmed in the facade-blind file's supportedFunctions (digest did not list it).
- Config:
  - Time config for all eight functions (OpeningClosingTimeUserConfigTranslator.php): `openingTimeS`, `closingTimeS` (seconds, one decimal, written range 0-600; zero with auto-calibration available sets both to 0), `timeSettingAvailable`, `recalibrateAvailable`, `autoCalibrationAvailable` (bools from device flags), and when present `timeMargin` (0-100 or the string `DEVICE_SPECIFIC`), `motorUpsideDown`, `buttonsUpsideDown`. Medium.
  - `bottomPosition` (0-100) for CONTROLLINGTHEROLLERSHUTTER only (RollerShutterUserConfigTranslator.php). Medium.
  - Tilt for facade blind and vertical blind (FacadeBlindsUserConfigTranslator.php): `tiltingTimeS` (seconds, written range 0-600), `tilt0Angle`, `tilt100Angle` (0-180), `tiltControlType` with values UNKNOWN, STANDS_IN_POSITION_WHILE_TILTING, CHANGES_POSITION_WHILE_TILTING, TILTS_ONLY_WHEN_FULLY_CLOSED. Until the device sends tilt config, read returns only `waitingForConfigInit`. Medium (one file; the OpenAPI annotation names the roller shutter, code says facade/vertical blind).
- Look-alikes: cloud-side the eight functions share executors and (except tilt and `bottomPosition`) the same state and config; differences are captions (`withFunctionCaption` for projector screen, awning, roller garage door, vertical blind, facade blind, curtain), visual states (revealed, shut for all), and which tilt fields exist (facade blind 900 and vertical blind 940 only). Roof window (115) is functionally a shutter in the cloud.
- Sensors: OPENINGSENSOR_ROLLERSHUTTER (120) and ROOFWINDOW (125) can be paired to 110 and 115 (primary slot); the shutter state getter set does not use them (they use `hi` via HiLowRelated for the six listed functions).
- Android (windowdetail): Open sends REVEAL, Close sends SHUT, Stop sends STOP (immediate, no confirmation). The slider drag (`MoveTo`) only changes local position with a "manually moving" flag; on release `OpenAt` sends SHUT_PARTIALLY with the position rounded to int (so the app uses the shut-percent convention). Hold-to-move uses a separate client operation (MoveUp/MoveDown); movement time shown only when position is unknown. Calibration button sends a recalibrate command after authorisation. Gate-like shutters with the step-by-step flag use DOWN_OR_STOP / UP_OR_STOP instead of SHUT / REVEAL. Position confirmed only from observed channel or group data; local drag value is optimistic. Sources: https://raw.githubusercontent.com/SUPLA/supla-android/master/app/src/main/java/org/supla/android/features/details/windowdetail/base/BaseWindowViewModel.kt, BaseActionUseCase.kt (medium).
- Android facade blinds: slat tilt is shown only when the value has valid tilt and a TILT_IS_SET flag is present; otherwise tilt is null and the screen falls back to timed movement. The config it reads: `tilt0Angle`, `tilt100Angle`, `tiltControlType`, tilting, opening, and closing times. Offline placeholders 25 (position) and 50 (tilt). The action payload for tilt is in `BaseBlindsViewModel`, which was not read (gap). Source: .../features/details/windowdetail/facadeblinds/FacadeBlindsViewModel.kt (medium).
- Android calls a roller garage door with the step-by-step flag the same as a shutter (`isGarageDoorRoller` branch). BaseActionUseCase.kt (medium).

## 7. Valves

- Functions: VALVEOPENCLOSE (500): actions OPEN, CLOSE. VALVEPERCENTAGE (510): empty action list (see section 3). Source: ChannelFunction.php.
- State keys (ValveChannelStateGetter.php, medium): `closed` (bool for 500; raw pass-through for other supported functions such as 510), `manuallyClosed`, `flooding`, `motorProblem` (bools from ValveStateBits FLOODING=1, MANUALLY_CLOSED=2, MOTOR_PROBLEM=4). Empty array when the server returns no closed value or flags. Mismatch: annotation declares `connected` (not returned) and omits `motorProblem`.
- Cloud guard: OpenActionExecutor rejects an OPEN on a valve that is manually closed or flooding with a conflict error ("must be opened manually"), for API and direct-link callers, unless the caller has ROLE_WEBAPP; missing state values count as true (fails closed). Medium. Implication evident from the file: through the REST API with a personal token, OPEN on a flooded or manually closed valve is refused.
- Config (ValveConfigTranslator.php, VALVEOPENCLOSE only, medium): `floodSensorChannelIds` (list of channel ids, at most 20, each must be a binary sensor of type SENSORNO; exposed only when the device supports flood sensors), `closeValveOnFloodType` (`ALWAYS` or `ON_CHANGE`), `motorAlarmSupported` (read-only bool).
- Android (valveDetail/ValveGeneralDetailViewModel.kt; ChannelActionUseCase.kt, medium): Right button = OPEN, left = CLOSE. Pre-check before the action: manually closed, flooding (while closed) or motor problem when opening, motor problem when closing raise typed errors; the screen then shows a confirmation dialog and, if accepted, forces the same OPEN/CLOSE action. No confirmation otherwise; no optimistic state (button highlight computed from observed `closed`). Note the pre-checks run in the app, in addition to the cloud guard above. Whether the forced action succeeds over the REST API is limited by the cloud guard (apparent conflict; the app uses the Supla client protocol, not the REST API, so it is not a contradiction).

## 8. Staircase timer (300)

- Actions: TURN_ON, TURN_OFF, TOGGLE, COPY (same as POWERSWITCH). TURN_ON executor ignores parameters (no duration for 300; TURN_ON_WITH_DURATION / TURN_OFF_WITH_DURATION exist for HVAC only, payload `durationMs` 0 to one year in ms). Sources: ChannelFunction.php, TurnOnActionExecutor.php, TurnOffTimerActionExecutor.php (medium-high).
- State: RelayChannelStateGetter serves POWERSWITCH, LIGHTSWITCH, STAIRCASETIMER and returns `on` (bool) and `currentOverload` (bool, from relay flag OVERCURRENT_RELAY_OFF = 1). No remaining-time key. Source: .../ChannelStateGetter/RelayChannelStateGetter.php, RelayStateBits.php (medium; "no timer key" is the digest's statement; also see OnOff getter: only `on`).
- Config (RelayTimeSUserConfigTranslator.php, STAIRCASETIMER only, medium): `relayTimeS` (seconds, one decimal on read; written range 0 to 7200 s; stored as ms), `timeSettingAvailable` (read-only). Docblock mentions `relatedMeterChannelId`, not handled by this translator.
- Android: no confirmation. A right press when the relay is off and overcurrent flagged is blocked (`ChannelExceedAmperage`); same applies to switches. Otherwise it uses the generic action path. Source: ChannelActionUseCase.kt (medium).

## 9. Optimistic vs confirmed in the official Android app (summary)

| area | observed | confidence |
| --- | --- | --- |
| gates and locks | no local state change; display from observed channel data; fire-and-forget; vibration on press | medium |
| valves | no local state; errors from pre-checks shown as confirm dialogs | medium |
| shutter-family buttons | no local state for buttons; slider drag shows local position (optimistic) until the observed value arrives | medium |
| shutter tilt | tilt is only set from observed data (no optimistic tilt in the file read) | low-medium (action path in base class not read) |
| dimmer/RGB/CCT | local view state updates while dragging; throttled send; loading state after release | medium |
| switches and staircase | no optimistic state found in the pre-check use case; overcurrent block only | low-medium |

## Gaps (no evidence found)
- supla-core not read. Queries not tried there: the value layout for dimmer/RGB/gate/valve, `SUPLA_CHANNELFNC_*` ids as C defines, white-temperature scale in the protocol, and the `SBS` / roller-shutter flags. Function ids above come from supla-cloud only.
- Android: `BaseBlindsViewModel`, `ChannelDetailRGBW`, the lists/widgets/NFC/Android-Auto entry points, `SuplaClientOperation` internals, and any confirmation for gates elsewhere were not read; searches for `confirmation` with gate/lock terms returned no Kotlin hits (queries: "gate open confirmation dialog", "OpenGateAction", "GateState", "ConfirmationDialog").
- Meaning of 0 versus 100 for `percentage` on the cloud side is inferred from SHUT sending 100 and from the Android slider sending the position unchanged; no explicit text.
- Which cloud getter serves VERTICAL_BLIND state not confirmed.
- Closing-rule and attempts key names for gates, and the OPEN_CLOSE server command id, not seen.
- Behaviour of the REST API when a gate is `partially_closed` without a paired sensor: not seen.

## Contradictions
- OpenAPI annotations vs code: `connected` declared in several state schemas, never returned; `calibrationFailed` (annotation) vs `calibrationError` (code); `hue/hsv/rgb` returned but undocumented; the facade-blind translator's annotation names the roller shutter while `supports()` lists facade and vertical blind; RollerShutterUserConfigTranslator annotation lists time keys that are handled by OpeningClosingTime translator.
- VALVEPERCENTAGE (510) is an "output" function with an empty action list while an OPEN_PARTIALLY executor exists for it.

## Rejected Information

| # | Information | Source | Rejection Reason | Re-include If |
| --- | --- | --- | --- | --- |
| 1 | HVAC function ids, actions (HVAC_SET_*, SWITCH_TO_*_MODE) and HVAC state getter | ChannelFunction.php, HVAC executors | HVAC handled by another gatherer | Scope merges the two |
| 2 | DIGIGLASS (800, 810) SET action | ChannelFunction.php | Not an M3 function listed in the brief | M3 covers glass |
| 3 | Scenes, schedules, notifications actions and executors | ChannelFunction.php | M4 scope | M4 research |
| 4 | Remote Android calibration flows, dimmer calibration tools | supla-android features/details | Setup flows, not control | Calibration becomes a requirement |
| 5 | Android preset colours (limit 10) and saved colours | DimmerCctDetailViewModel.kt | App-local feature | Presets are in scope |

## Actor Relevance

No actors are defined in the research plan; section omitted.
