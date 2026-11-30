# Gap-filling findings: supla-core, supla-android, supla-cloud (raw source)

Access date: 2026-11-30. Method: GitHub MCP read tools (raw file text, not WebFetch digests). Code is GPL-2.0: behaviour
described, only identifiers quoted. Evidence only.

Pinned commits (HEAD of default branch on 2026-11-30):

| repo | SHA |
| --- | --- |
| SUPLA/supla-core | 18abf34ca321b3bdad247dc5a92500791fc07ef5 |
| SUPLA/supla-android | a206dd38a50d4772a1b45bae2a3793ef90b4695e |
| SUPLA/supla-cloud | 4e2bfb5b503078f32d36f062f49fec9c7019c7d5 |

URL form: `https://github.com/SUPLA/<repo>/blob/<SHA>/<path>`. All confidence ratings below are "high" unless stated,
because the full file text was read.

## 1. supla-core: function ids, value layout, scales

Source: https://github.com/SUPLA/supla-core/blob/18abf34ca321b3bdad247dc5a92500791fc07ef5/supla-common/proto.h
(4154 lines, read in full; lines 423-492 hold the function ids). Confidence: high.

### 1.1 Function ids (confirms supla-source-control.md section 1, no differences)

| id | identifier | note in proto.h |
| --- | --- | --- |
| 10 | SUPLA_CHANNELFNC_CONTROLLINGTHEGATEWAYLOCK | |
| 20 | SUPLA_CHANNELFNC_CONTROLLINGTHEGATE | |
| 30 | SUPLA_CHANNELFNC_CONTROLLINGTHEGARAGEDOOR | |
| 90 | SUPLA_CHANNELFNC_CONTROLLINGTHEDOORLOCK | |
| 110 | SUPLA_CHANNELFNC_CONTROLLINGTHEROLLERSHUTTER | |
| 115 | SUPLA_CHANNELFNC_CONTROLLINGTHEROOFWINDOW | ver. >= 13 |
| 180 | SUPLA_CHANNELFNC_DIMMER | |
| 185 | SUPLA_CHANNELFNC_DIMMER_CCT | ver. >= 28 |
| 190 | SUPLA_CHANNELFNC_RGBLIGHTING | |
| 200 | SUPLA_CHANNELFNC_DIMMERANDRGBLIGHTING | |
| 205 | SUPLA_CHANNELFNC_DIMMER_CCT_AND_RGB | ver. >= 28 |
| 300 | SUPLA_CHANNELFNC_STAIRCASETIMER | ver. >= 8 |
| 500 | SUPLA_CHANNELFNC_VALVE_OPENCLOSE | ver. >= 12 |
| 510 | SUPLA_CHANNELFNC_VALVE_PERCENTAGE | ver. >= 12 |
| 900 | SUPLA_CHANNELFNC_CONTROLLINGTHEFACADEBLIND | ver. >= 24 |
| 910 | SUPLA_CHANNELFNC_TERRACE_AWNING | ver. >= 24 |
| 920 | SUPLA_CHANNELFNC_PROJECTOR_SCREEN | ver. >= 24 |
| 930 | SUPLA_CHANNELFNC_CURTAIN | ver. >= 24 |
| 940 | SUPLA_CHANNELFNC_VERTICAL_BLIND | ver. >= 24 |
| 950 | SUPLA_CHANNELFNC_ROLLER_GARAGE_DOOR | ver. >= 24 |
| 960 | SUPLA_CHANNELFNC_PUMPSWITCH | ver. >= 25 |
| 970 | SUPLA_CHANNELFNC_HEATORCOLDSOURCESWITCH | ver. >= 25 |

Naming difference only: the C identifier is `VALVE_OPENCLOSE` / `VALVE_PERCENTAGE` (with underscore); cloud uses
`VALVEOPENCLOSE` / `VALVEPERCENTAGE`. Ids match.

### 1.2 Shutter / blind value layout and the meaning of percent and tilt

- Device-to-client value (`TDSC_RollerShutterValue`, used for 110, 115, 910, 920, 930, 950): `position` is a signed
  char; the in-source comment says -1 means calibration, and "0% (open) - 100% (closed)". Also `bottom_position`,
  16-bit `flags`.
- Facade blind and vertical blind device-to-client value (`TDSC_FacadeBlindValue`, aliased for vertical blind):
  `position` as above, plus signed char `tilt` ("-1 == not used/calibration, -1, 0% - 100%"), plus `flags`.
- Flags (RS_VALUE_FLAG_*): TILT_IS_SET 0x1, CALIBRATION_FAILED 0x2, CALIBRATION_LOST 0x4, MOTOR_PROBLEM 0x8,
  CALIBRATION_IN_PROGRESS 0x10.
- Client-to-device value (`TCSD_RollerShutterValue`): `position` byte codes: 0 STOP, 1 DOWN (CLOSE), 2 UP (OPEN),
  3 DOWN_OR_STOP, 4 UP_OR_STOP, 5 STEP_BY_STEP, and "10-110 target position + 10 (0 open, 100 closed)".
- Client-to-device facade blind (`TCSD_FacadeBlindValue`): `position` as above with -1 meaning "not set (actual
  behavior is device specific)"; `tilt` -1 = not set, 10-110 = target + 10.
- Action parameters (`TAction_ShadingSystem_Parameters`): signed `Percentage`, `Flags`, signed `Tilt`; flags
  SSP_FLAG_PERCENTAGE_AS_DELTA (1<<0) and SSP_FLAG_TILT_AS_DELTA (1<<1); comment "ver. >= 19".
- Tilt control types (SUPLA_TILT_CONTROL_TYPE_*): UNKNOWN 0, STANDS_IN_POSITION_WHILE_TILTING 1,
  CHANGES_POSITION_WHILE_TILTING 2, TILTS_ONLY_WHEN_FULLY_CLOSED 3. Facade blind config carries `TiltingTimeMS`,
  `Tilt0Angle`, `Tilt100Angle` (0-180 degrees), `TiltControlType`.

Answer to the gap "is 100 fully shut": yes. 0 = open, 100 = closed, in the protocol header comments. Tilt is 0-100 with
the 0 and 100 ends mapped to the configured `Tilt0Angle` / `Tilt100Angle`; the tilt angle is not part of the device value
payload (supla-cloud supplies `tiltAngle` itself, see section 3.1). Resolves the earlier inference ("SHUT sends 100, so
100 means shut", medium) to high.

### 1.3 Dimmer / CCT / RGBW value layout and white temperature scale

- Channel value struct `TRGBW_Value` (8 bytes, fits SUPLA_CHANNELVALUE_SIZE 8): `brightness` 0..100,
  `colorBrightness` 0..100, `B`, `G`, `R` each 0..255 (note byte order B, G, R in the struct), `onOff`, `command`,
  `whiteTemperature` with the comment "v. >= 25, 0..100 (0 warm, 50 neutral, 100 cold)".
- `onOff` bit masks: RGBW_BRIGHTNESS_ONOFF 0x1, RGBW_COLOR_ONOFF 0x2.
- Commands (RGBW_COMMAND_*, require channel flag SUPLA_CHANNEL_FLAG_RGBW_COMMANDS_SUPPORTED 0x0100, ver. >= 21):
  0 NOT_SET, 1-3 dimmer on/off/toggle, 4-6 RGB on/off/toggle, 7-9 all on/off/toggle, 10 SET_BRIGHTNESS_WITHOUT_TURN_ON,
  11 SET_COLOR_BRIGHTNESS_WITHOUT_TURN_ON, 12 SET_RGB_WITHOUT_TURN_ON, 13-18 brightness-adjustment start/stop
  (dimmer, colour, all), 19 SET_WHITE_TEMPERATURE_WITHOUT_TURN_ON. The "without turn on" commands store a value and
  leave the output off if it is off.
- Action parameters (`TAction_RGBW_Parameters`, ver. >= 19): `Brightness` and `ColorBrightness` (char, -1 == ignore),
  `Color` (unsigned 32-bit, 0 == ignore), `ColorRandom`, `OnOff`, `Command`, `WhiteTemperature` (char, "ver. >= 28").

Internal inconsistency in the source: `TRGBW_Value.whiteTemperature` says "v. >= 25" while `SUPLA_CHANNELFNC_DIMMER_CCT`,
`DIMMER_CCT_AND_RGB` and `TAction_RGBW_Parameters.WhiteTemperature` say 28. Not a contradiction with earlier findings;
reported for completeness.

## 2. supla-android (HEAD a206dd3)

Base: https://github.com/SUPLA/supla-android/blob/a206dd38a50d4772a1b45bae2a3793ef90b4695e/app/src/main/java/org/supla/android/

### 2.1 Tilt send path (high)

Source: `features/details/windowdetail/base/ui/BaseBlindsViewModel.kt` and
`usecases/client/ExecuteShadingSystemActionUseCase.kt`.

- Tilt-only send (`ShadingSystemAction.TiltSetTo`): calls `ExecuteShadingSystemActionUseCase` with
  actionId SHUT_PARTIALLY and only `tilt` (rounded to int); `percentage` defaults to `VALUE_IGNORE` (-1). Skipped
  while the screen is calibrating.
- Position-and-tilt send (`MoveAndTiltSetTo`): SHUT_PARTIALLY with `percentage` = rounded position and `tilt`. When the
  state has no slat tilt (`slatTilt == null`), tilt is sent as `VALUE_IGNORE` (-1). Tilt control type shapes the value:
  CHANGES_POSITION_WHILE_TILTING limits tilt using tilting/opening/closing times (`limitTilt`); for
  TILTS_ONLY_WHEN_FULLY_CLOSED, tilt is 0 unless position equals 100.
- Drag (`TiltTo`, `MoveAndTiltTo`) only updates local state with `manualMoving = true`; nothing is sent until the
  matching `...SetTo` action (release).
- Use case: builds `ShadingSystemActionParameters(actionId, type, remoteId, percentage.toShort(), percentageAsDelta,
  tilt.toShort(), tiltAsDelta)`, passes it to the supla client `executeAction`, and vibrates on success. Defaults: -1
  for both values (matches the protocol's "ignore"), delta flags false.
- Tilt config: from channel config `SuplaChannelFacadeBlindConfig`; if `tilt0Angle == tilt100Angle` the defaults of
  `FacadeBlindWindowState` are used (constants DEFAULT_TILT_0_ANGLE / DEFAULT_TILT_100_ANGLE, values not read).

Confirms and completes supla-source-control.md section 6 ("action payload for tilt in BaseBlindsViewModel not read").
No contradiction.

### 2.2 RGB / dimmer detail screen send behaviour (high)

Sources: `features/details/rgbanddimmer/rgb/RgbDetailViewModel.kt`, `.../common/DelayedRgbwwActionSubject.kt`,
`usecases/client/ExecuteRgbwActionUseCase.kt`.

- Dragging the colour picker: `onColorSelecting` emits to `DelayedRgbwwActionSubject`, a sampler with `DELAY_MS = 250`
  (Mode.SAMPLE), so at most one send per 250 ms while dragging; sends are executed with `vibrate = false` and
  `onOff = false`.
- On release (`onColorSelected`) and on colour-dialog confirm: `sendImmediately` of the latest state (no delay).
- Every send is the SET_RGBW_PARAMETERS action with all of colour (full-brightness colour as ARGB long),
  `colorBrightness` (from the HSV value as a percent), `brightness` (current dimmer value from the observed channel),
  `whiteTemperature` (current CCT) and `onOff`. Fields not known are sent as the IGNORE_* constants.
- On/Off buttons: `turnOn` sends colourBrightness 100 with `onOff = true`; `turnOff` sends 0 with `onOff = true`. Saved
  colour click sends the colour and brightness (onOff false).
- Optimistic UI: the picked colour is written into the local state immediately; while `changing` is true, and for
  3000 ms after the last interaction (`REFRESH_DELAY_MS`), incoming channel updates are ignored. A loading timeout
  manager clears the loading flag after the turn on/off/colour-release commands.
- The screen is blocked when the channel is offline (callbacks return early).

### 2.3 Confirmation before gate, garage door or lock: entry-point survey (high for what was read)

Result: none of the entry points below asks for confirmation. Each was read in full.

| entry point | file | finding |
| --- | --- | --- |
| list buttons (left/right) | `features/channellist/ChannelListViewModel.kt` | `performAction` calls `ChannelActionUseCase`; the only error-to-dialog mappings are `ValveClosedManually`, `ValveFloodingAlarm`, `ValveMotorProblemClosing`, `ValveMotorProblemOpening`, `ChannelExceedAmperage`; anything else goes to the generic error handler. `forceAction` (re-send after dialog) exists only for those cases. |
| list item tap | same file | `onItemClick` opens the detail screen; no action sent. Long-press on the title opens a caption-change dialog (`onTitleLongClick`); no action. No long-press action handler found. |
| Android Auto | `automotive/screen/MainScreen.kt` | A grid-item click handler calls `executeAction` directly through `SingleCallProvider` with the stored action, subject type and id; shows an "executing" text for 5 s and an error text; optional spoken error. No dialog. |
| NFC tag | `features/nfc/call/screens/callaction/CallActionViewModel.kt` | On tag launch it resolves the tag to a configuration and calls `singleCall.executeAction`; success screen for 2 s; failure types shown. No confirmation step. |
| Widgets | `widget/shared/WidgetCommandWorkerBase.kt` (plus `widget/onoff/OnOffWidgetCommandWorker.kt`) | The worker vibrates then calls `callAction`; the function list that gets a plain action includes CONTROLLING_THE_GATE, CONTROLLING_THE_GARAGE_DOOR, CONTROLLING_THE_DOOR_LOCK and CONTROLLING_THE_GATEWAY_LOCK; result is a toast ("started") or an error toast. No confirmation. Note the worker lists functions explicitly and ignores unlisted ones (`else -> {}`). |
| Gate detail screen | already read in supla-source-control.md section 5 | no confirmation (medium there; unchanged). |

- Not confirmed: PIN / authorization dialogs. The directory listing shows `features/lockscreen`, `features/pinsetup` and
  `usecases/lock/CheckPinUseCase.kt`, `GetLockScreenSettingUseCase.kt`; these were listed but not read, so whether they
  gate individual actions is unverified. `ExecuteShadingSystemActionUseCase` / `ExecuteRgbwActionUseCase` contain no PIN
  logic; the earlier BaseWindowViewModel finding said the calibration button uses authorisation (setup flow only).
  Confidence: low for "PIN never gates a gate/lock action"; what was read shows none.
- A search for confirmation strings with `search_code` returned no hits (one hit set empty, then rate-limited), so the
  statement rests on reading the entry points, not on a repo-wide search.

Upgrades supported by evidence: "no confirmation in list, Android Auto, NFC and widgets" from low to high;
"no confirmation anywhere in the app" stays medium (lock screen/PIN unread, other entry points such as quick-action
shortcuts unlisted).

## 3. supla-cloud (HEAD 4e2bfb5)

Base: https://github.com/SUPLA/supla-cloud/blob/4e2bfb5b503078f32d36f062f49fec9c7019c7d5/

### 3.1 Which getter serves VERTICAL_BLIND (940) (high)

Source: `src/Model/ChannelStateGetter/FacadeBlindChannelStateGetter.php`. `supportedFunctions()` returns
CONTROLLINGTHEFACADEBLIND and VERTICAL_BLIND. Resolves the gap in supla-source-control.md (section 6, "digest did not
list it"; the earlier "presumably" is confirmed).

Behaviour: asks supla-server for the raw value with the command name `FACADE-BLIND`; the reply format in a comment is
`VALUE:%shutPercent,%tiltPercent,%tiltAngle,%flags` (exactly four values, otherwise it throws
`SuplaServerIsDownException`). Returned keys: `notCalibrated` (position == -1), `isCalibrating`, `calibrationError`,
`calibrationLost`, `motorProblem`, `shut` (clamped to 0-100), `tiltPercent` and `tiltAngle` (raw ints, not clamped).
Because the server returns the angle in the reply, the angle is computed server-side, not stored in the device value.
Matches earlier key list; the OpenAPI annotation `calibrationFailed` vs code `calibrationError` mismatch re-confirmed.

### 3.2 OPEN_CLOSE (high for the cloud side; low for device side)

Sources: `src/Model/ChannelActionExecutor/OpenCloseActionExecutor.php`, `SetCharValueActionExecutor.php`;
supla-core `supla-server/src/ipc/abstract_set_char_command.cpp`.

- `OpenCloseActionExecutor` supports only CONTROLLINGTHEGATE and CONTROLLINGTHEGARAGEDOOR, extends
  `SetCharValueActionExecutor`, and takes no parameters (base class rejects any params with "not supposed to have any
  parameters").
- It does not look at any sensor and does not toggle on the cloud side: it sends the IPC command `SET-CHAR-VALUE` with
  the char value 1 (the base default; `OpenCloseActionExecutor` does not override `getCharValue`).
- supla-server `SET-CHAR-VALUE` accepts values 0-255, replies `OK:<channel>`, `FAIL:<channel>`, `UNKNOWN:` or
  `VALUE OUT OF RANGE`, then sets the char value on the device channel.
- Whether the device opens, closes or toggles from that value (including any reaction to the opening sensor) is a
  device firmware concern; no supla-core file read states it. The Android gate screen derives state from the sensor and
  shows Open/Close buttons only with a sensor (supla-source-control.md section 5), which is the only evidence about
  sensor-dependent behaviour. Confidence that the cloud does not decide on the sensor: high; confidence about device
  behaviour: not established.
- Did not read `OpenActionExecutor` / `CloseGateActionExecutor` / `OpenGateActionExecutor` for gates in this pass, so the
  difference between OPEN and OPEN_CLOSE at the char-value level is not established.

### 3.3 HTTP status on action-parameter validation failure (high)

Sources: `src/Model/ChannelActionExecutor/ChannelActionExecutor.php`, `SingleChannelActionExecutor.php`,
`ShutPartiallyActionExecutor.php`, `src/EventListener/ApiExceptionHandler.php`.

- `ChannelActionExecutor::executeAction` selects the executor, then calls
  `validateAndTransformActionParamsFromApi` on it, then integration params, then `execute`.
- Validation uses the beberlei Assert library (`Assertion::...`, `Assert::that(...)`). The exception listener maps
  `Assert\InvalidArgumentException` to HTTP 400, `HttpException` to its own code (for example `ApiException` carries
  409 for the "Google Home / Alexa disabled for this channel" cases), and every other throwable to 500 with message
  "Internal server error" (the real message only in debug or dev).
- Error body (JSON): `status`, `message`, optionally `details` (for `ApiExceptionWithDetails`), and, for Assert
  exceptions that have a property path, `details.propertyPath`.
- Therefore: unknown action for the function ("Cannot execute the requested action ... on function ...", also a missing
  executor "Cannot execute requested action through API.") returns 400; wrong parameter count, key not allowed, a
  non-numeric value, or a value out of range returns 400. Also 400: any params on an action that takes none.
- Specific cases for SHUT_PARTIALLY: 1 or 2 keys only; allowed keys `percentage`, `percent`, `tilt`; value
  numeric and between -100 and 100; `tilt` is silently dropped for functions other than facade blind and vertical
  blind; if only `tilt` is given for a function without tilt, no param remains and it fails with 400 ("You have to set
  either percentage and/or tilt."). A plain negative number is treated as a delta (`extractDeltaParam` returns isDelta
  true when `$param < 0`).
- Other status paths from the same handler: any non-Assert exception thrown inside an executor (for example
  `SuplaServerIsDownException`) is a 500 unless it is an `HttpException`; the status of those subclasses was not read.

New point vs earlier findings: the OpenAPI schema `ChannelActionParamsPercentageAndTilt` declares
minimum 0 / maximum 100 for `percentage` and `tilt`, but the code accepts -100..100 and strings with a leading `+`,
`-` or space as deltas. This extends the earlier note (supla-source-control.md section 6) with the OpenAPI side and the
fact that a negative plain number is a delta.

## 4. Contradictions with earlier findings files

| # | earlier statement | this pass | status |
| --- | --- | --- | --- |
| 1 | supla-source-control.md section 6 gap: "which getter serves VERTICAL_BLIND not confirmed" | `FacadeBlindChannelStateGetter` lists VERTICAL_BLIND | resolved |
| 2 | "Meaning of 0 vs 100 inferred from SHUT sending 100" (medium) | proto.h comments: 0% open, 100% closed | confirmed, now high |
| 3 | "no confirmation anywhere in the app: low" | none in list, Android Auto, NFC, widgets; lock screen/PIN unread | raised to medium |
| 4 | supla-source-control.md section 5 notes "OPEN_CLOSE server command id not seen" | cloud sends `SET-CHAR-VALUE` with value 1 | resolved |
| 5 | OpenAPI percentage/tilt described as 0-100 (api-spec, if it quoted the annotation) | code accepts -100..100 with delta semantics | clarified; not re-read in api-spec.md for exact wording |

No finding contradicts the earlier function-id table, action ids, or the state key names. I did not re-read
supla-api-spec.md or the research brief in this pass; row 5 depends on that file's wording and is unchecked.

## 5. Remaining gaps

- Android PIN / lock-screen gating of individual actions; quick-action shortcuts; `GateGeneralViewModel` re-read.
- Device-side meaning of char value 1 for gates; `OpenActionExecutor`, `CloseGateActionExecutor`,
  `OpenGateActionExecutor` difference.
- Values of `IGNORE_BRIGHTNESS`, `IGNORE_CCT`, `IGNORE_COLOR` in supla-android (the protocol says -1 / 0).
- White-temperature handling in `SetRgbwParametersActionExecutor` (cloud) not read in this pass.

## Rejected Information

| # | Information | Source | Rejection Reason | Re-include If |
| --- | --- | --- | --- | --- |
| 1 | Full RGBW command list 13-18 (brightness adjustment start/stop) | proto.h | Hold-to-dim UX, not in REST action set | Continuous dimming is in scope |
| 2 | Android saved-colour list (limit 10) | RgbDetailViewModel.kt | App-local feature | Presets in scope |
| 3 | Widget update/refresh flow, network wait logic | WidgetCommandWorkerBase.kt | Not control | Widgets studied |
| 4 | Google Home / Alexa params in ChannelActionExecutor | ChannelActionExecutor.php | Integration-only params | Voice integrations in scope |
| 5 | Valve flag and relay flag constants | proto.h | Covered by earlier findings | Reconciliation needed |

## Actor Relevance

No actors are defined in the research plan; section omitted.
