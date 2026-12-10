# SRPC live data: messages, value encodings and actions (srpc-live-data)

Sub-questions: Q4 (live data), Q5 (actions). Scope: which SRPC messages a client receives and sends for channels,
values, extended values, locations, scenes, groups and config; the 8-byte value per function; actions over SRPC
versus REST `PATCH`. Ostoja-side mapping is in `srpc-live-data-mapping.md` (same folder).

Local sources only (GPL-2.0 Supla repos, read for facts; no code copied). Paths relative to
`/home/lsawicki/Projects/CDV/supla/supla-core/`:
- `supla-common/proto.h` (`PROTO`), `supla-common/proto_check.cpp` (`CHK`)
- `supla-server/src/client/clientchannel.cpp` (`CC`), `clientchannels.cpp` (`CCS`), `client_channel_state_remote_updater.cpp`,
  `client_scene_remote_updater.cpp`, `clientchannelgroupvalue.cpp`, `clientchannelgroups.cpp`, `client_scene_dao.cpp`
- `supla-server/src/client/call_handler/` (`set_value.cpp`, `execute_action.cpp`, `abstract_execute_action.cpp`,
  `get_channel_value_with_auth.cpp`)
- `supla-server/src/device/value/` (value classes), `supla-server/src/device/extended_value/` (`channel_em_extended_value.cpp`)
- `supla-server/src/user/user.cpp` (`get_channel_value`, sub-value logic)
- `supla-server/src/actions/abstract_action_executor.cpp` (action dispatch)
- `supla-client/src/supla-client.c` (`SCD` client dispatch), `supla-client/src/supla-client.h`
- `supla-common/srpc.c` (`srpc_*_async_*` wrappers, call ids)
- `how-protocol-works.md` (packet and byte-order overview)

## 1. Framing facts relevant to the tables

- Protocol version constants: `SUPLA_PROTO_VERSION 28`, `SUPLA_PROTO_VERSION_MIN 1` (PROTO:122-123). Version-gated
  messages carry `// ver. >= N` in proto.h; the table gives that N.
- All structs are packed (`#pragma pack`) and little-endian (`how-protocol-works.md`, "Deserialization"). Sizes are
  checked at compile time in `CHK`, e.g. `TSuplaChannelValue` 16 bytes (CHK:39), `TSC_SuplaChannelValue` 22 bytes
  (CHK:64), `TElectricityMeter_Value` 5 bytes (CHK:120), `TSC_ImpulseCounter_Value` 8 bytes (CHK:122),
  `TDSC_ChannelState` 50 bytes (CHK:160). `TSuplaChannelValue` is `value[8]` + `sub_value[8]`
  (PROTO:749-752); `_B` adds `sub_value_type` (PROTO:754-758).
- `TSuplaDataPacket` is the only wire struct; the payload is chosen by `call_type` (`how-protocol-works.md`, "Packet format").
- Pack structs share one shape: `count`, `total_left`, then `items[MAXCOUNT]`; the last item of a pack gets `EOL=1`
  (`CCS` set_pack_eol; `TSC_SuplaChannel_E` etc. carry `EOL` as first field). Pack maxima: channels 20
  (`SUPLA_CHANNELPACK_MAXCOUNT`, PROTO:152), channel values 20 (PROTO:163), extended values 5 bytes of pack
  budget 1024 (PROTO:164-165), groups 20 (PROTO:161), group relations 100 (PROTO:171-173), scenes 20 and scene
  states 20 (PROTO:176-177), channel relations 100 and channel states 20 (PROTO:179-181).

## 2. Message table

Direction: SC = server to client, CS = client to server. Call ids from PROTO line numbers in brackets.
Protocol version = the `ver. >=` in proto.h (the server only sends a message to clients at or above it, see
`CCS` `get_data_for_remote` version branches, CCS:~100-175).

### 2a. Server to client (receive)

| Message | Call id | Dir | Min proto | Struct (proto.h lines) | Purpose | Evidence |
| --- | --- | --- | --- | --- | --- | --- |
| REGISTER_CLIENT_RESULT_D | 96 | SC | 19 | `TSC_SuplaRegisterClientResult_D` 1822-1836 | Registration result, counts of locations, channels, groups, scenes; `Flags`, `activity_timeout`, server time | PROTO:197-204 (ids 80-96), client CASE `supla-client.c:958` |
| LOCATION_UPDATE | 130 | SC | 1 | `TSC_SuplaLocation` (PROTO ~787-796) | One location (id, caption) | PROTO:212; `supla-client.c:962-964` |
| LOCATIONPACK_UPDATE | 140 | SC | 1 | location pack (PROTO ~798-804) | Pack of locations, max 20 | PROTO:213; `supla-client.c:967` |
| CHANNELPACK_UPDATE (v1) | 160 | SC | 1 | `TSC_SuplaChannel` (PROTO 1319-1331) | Channel list, legacy | PROTO:214 |
| CHANNELPACK_UPDATE_B / _C / _D / _E | 360 / 361 / 362 / 363 | SC | 8 / 10 / 15 / 23 | `TSC_SuplaChannel_B` .. `_E` (PROTO 1359-1444), packs at PROTO 1368-1471 | Channel list; `_E` adds `ProtocolVersion`, `Flags` (64-bit), `DefaultConfigCRC32`, `UserIcon` and an embedded `TSuplaChannelValue_B` | PROTO:229-232; `CCS` `get_data_for_remote` picks the variant by version (CCS:~173-200); `supla-client.c:972-996` |
| CHANNEL_VALUE_UPDATE / _B | 170 / 171 | SC | 1 / 15 | `TSC_SuplaChannelValue` 1259-1267, `_B` 1269-1277 | Single channel value (legacy; `_B` adds `sub_value_type`) | PROTO:215-216; `CCS:278` |
| CHANNELVALUE_PACK_UPDATE / _B | 400 / 401 | SC | 9 / 15 | `TSC_SuplaChannelValuePack` (PROTO ~1286-1294), `_B` 1296-1304 | Live channel values, packs of up to 20 | PROTO:237-238; `CCS` DATA2 branch (CCS:~205-220); `supla-client.c:1037-1047` |
| CHANNELEXTENDEDVALUE_PACK_UPDATE | 405 | SC | 10 | `TSC_SuplaChannelExtendedValue` 1279-1284, pack 1306-1315 (`pack` holds packed `TSC_SuplaChannelExtendedValue` entries, size-prefixed) | Extended values: electricity meter, impulse counter, thermostat, channel state; up to 5 per pack, 1024 bytes | PROTO:239; `CCS` `get_ev_datapack_for_remote` (CCS:126-160); `supla-client.c:1049-1053` |
| CHANNEL_STATE_PACK_UPDATE | 408 | SC | 26 | `TSC_SuplaChannelStatePack` 3939-3944 with `TDSC_ChannelState` 2693-2728 | Per-channel state: battery, power, Wi-Fi, uptime, light-source lifespan, `EOL` | PROTO:240; `client_channel_state_remote_updater.cpp:59-95` (`TDSC_ChannelState` copied as-is, `CHK:160`) |
| CHANNELGROUP_PACK_UPDATE / _B | 380 / 381 | SC | 9 / 10 | `TSC_SuplaChannelGroup` 1473-1486, `_B` pack 1513-1520 (caption follows) | Channel groups: id, location, function, alt/user icon, flags | PROTO:233-234; `clientchannelgroups.cpp:150-170` (master scope) |
| CHANNELGROUP_RELATION_PACK_UPDATE | 390 | SC | 9 | `TSC_SuplaChannelGroupRelation` 1522-1528, pack 1530-1538 | Group to member channel pairs (`ChannelGroupID`, `ChannelID`) | PROTO:235; `clientchannelgroups.cpp:172` (detail1 scope) |
| CHANNEL_RELATION_PACK_UPDATE | 395 | SC | 21 | `TSC_SuplaChannelRelation` 1554-1559, pack 1561-1566 | Channel to parent/related channel with `Type` (`CHANNEL_RELATION_TYPE_*`, PROTO:1532-1551) such as METER (3), OPENING_SENSOR (1), MASTER_THERMOSTAT (20) | PROTO:236; `client_channel_relation_remote_updater.cpp:77` |
| CHANNELVALUE of groups | reuses 400/401 | SC | 9 / 15 | channel value pack with member channel ids | Group member state, one entry per member channel; no group aggregate | `clientchannelgroupvalue.cpp:40-70` (`Id` = member channel) |
| SCENE_PACK_UPDATE | 900 | SC | 18 | `TSC_SuplaScene` 1568-1580, pack 1582-1588 | Scene list: id, location, alt/user icon, caption | PROTO:285; `client_scene_remote_updater.cpp:111` |
| SCENE_STATE_PACK_UPDATE | 910 | SC | 18 | `TSC_SuplaSceneState` 1590-1602, pack 1604-1611 | Scene run state: `MillisecondsFromStart`, `MillisecondsLeft`, initiator id and name | PROTO:286; `client_scene_remote_updater.cpp:125` |
| ACTION_EXECUTION_RESULT | 1020 | SC | 19 | `TSC_ActionExecutionResult` 1708-1713 | Server verdict on an EXECUTE_ACTION: `ResultCode` (TRUE=3 accepted, see section 4) | PROTO:289; `abstract_execute_action.cpp` `send_result` (sends right after dispatch) |
| GET_CHANNEL_VALUE_RESULT | 1040 | SC | 19 | `TSC_GetChannelValueResult` 1715-1723 (`Value` + `ExtendedValue`) | Answer to GET_CHANNEL_VALUE_WITH_AUTH | PROTO:291; `get_channel_value_with_auth.cpp:78-79` |
| CHANNEL_CONFIG_UPDATE_OR_RESULT | 1210 | SC | 21 | `TSC_ChannelConfigUpdateOrResult` (PROTO ~3103-3109), `TSCS_ChannelConfig` 3093-3101 | Channel config (e.g. weekly schedule, per CLAUDE.md config is REST-side today) | PROTO:299 |
| DEVICE_CONFIG_UPDATE_OR_RESULT | 1250 | SC | 21 | `TSC_DeviceConfigUpdateOrResult` (PROTO ~2904-2909) | Device config | PROTO:302 |
| EVENT | 190 | SC | 1 | `TSC_SuplaEvent` 1857-1868 | Generic server event | PROTO:218; `supla-client.c:1061-1063` |
| Caption results | 652, 655, 1055 | SC | 20, 14, 19 | `TSCD_SetCaptionResult` (PROTO ~2810) | Acks for group, location and scene caption writes | PROTO:269-271, 293 |
| Channel basic cfg result | 530 | SC | 12 | `TSC_ChannelBasicCfg` 2776 | Basic channel config (function, flags) | PROTO:255 |

### 2b. Client to server (send)

| Message | Call id | Dir | Min proto | Struct (proto.h lines) | Purpose | Evidence |
| --- | --- | --- | --- | --- | --- | --- |
| REGISTER_CLIENT_D | 87 | CS | 12 | `TCS_SuplaRegisterClient_D` 1767-1779 | Registration (context only; login is in srpc-login) | PROTO:200 |
| CHANNEL_SET_VALUE (legacy) | 200 / 205 | CS | 0 / 3 | `TCS_SuplaChannelNewValue` 1839-1842 (deprecated), `_B` 1844-1848 | Old set-value | PROTO:219-220 |
| SET_VALUE | 410 | CS | 9 | `TCS_SuplaNewValue` 1850-1855: `Id` int, `Target` char (`SUPLA_TARGET_CHANNEL`=0, `_GROUP`=1, PROTO:577-579), `value[8]` | Write the 8-byte value to a channel or group | PROTO:241; `srpc.c:3019` (`srpc_cs_async_set_value`); server `call_handler/set_value.cpp` (channel: `set_device_channel_value`; group: `set_new_value`, after `groupExists`); client `supla-client.c:1550, 1607, 1934` |
| EXECUTE_ACTION | 1000 | CS | 19 | `TCS_Action` 1686-1692: `ActionId`, `SubjectId`, `SubjectType` (0 unknown, 1 channel, 2 group, 3 scene, 4 schedule, PROTO:1613-1617), `ParamSize`, `Param[500]` | Run an action on a channel, group or scene | PROTO:287; `srpc.c:3308`; `supla-client.c:1971-1995` (param copied only if `param_size <= 500`); server `call_handler/execute_action.cpp` and `abstract_execute_action.cpp` |
| EXECUTE_ACTION_WITH_AUTH | 1010 | CS | 19 | `TCS_ActionWithAuth` 1703-1706 (`TCS_ClientAuthorizationDetails` just above, carries AccessID, pwd, e-mail, AuthKey, GUID) | Same as 1000 without a registered session | PROTO:288; `srpc.c:3321` |
| GET_CHANNEL_VALUE_WITH_AUTH | 1030 | CS | 19 | `TCS_GetChannelValueWithAuth` 1728-1731 | One-shot read of a channel value | PROTO:290; `srpc.c:3344` |
| GET_NEXT | 180 | CS | 1 | (PROTO:217) | Ask for next pack (server side pagination) | PROTO:217 (not traced) |
| Caption writes | 642, 645, 1045 | CS | 20, 14, 19 | `TCS_SetCaption*` (PROTO ~2800-2810) | Write group, location or scene caption | PROTO:268-271, 292 |
| GET_CHANNEL_CONFIG / SET_CHANNEL_CONFIG | 1200 / 1220 | CS | 21 | `TCS_GetChannelConfigRequest` 3085-3090 | Channel config read or write | PROTO:298, 300 |
| GET_DEVICE_CONFIG | 1240 | CS | 21 | (PROTO:301) | Device config | PROTO:301 |
| REGISTER_PN_CLIENT_TOKEN | 1120 | CS | 20 | `TCS_RegisterPnClientToken` 3930-3934 | Push token (M6, out of scope) | PROTO:296 |

### 2c. Not present in the client protocol (checked by grep)

- No call id for schedules (`SCHED` grep in proto.h matches only config/Weekly-schedule fields, none as a message).
- No call id for measurement history or measurement logs (`HISTORY`, `LOG` grep: none). History is REST only.
- No call id for icon images. The client gets `AltIcon` and `UserIcon` ids in the channel, group and scene structs
  (e.g. `TSC_SuplaChannel_E`, PROTO:1420-1444; `TSC_SuplaScene`, PROTO:1568-1580), not bytes.
- No `possibleActions` field. The channel struct carries `Func`, `Flags`, `Type` and `ProtocolVersion` (PROTO:1420-1444),
  but no list of allowed actions.
Confidence: high (grep over proto.h and `supla-client.c` dispatch).

## 3. Value encodings: function to 8-byte value

Server rule: the server stores the device's raw 8-byte payload per channel and sends the same bytes to clients. Value
classes only add typed accessors and, in some cases, a fixed layout by function. Path: `user.cpp:330-425`
(`get_channel_value`), `clientchannel.cpp:375-400` (`proto_get_value`, which copies the stored value, and reuses the last
known value while the channel is offline within its validity time). The factory that picks the class per function is
`device/value/channel_value_factory.cpp:44-107`.

Layouts are the packed structs in proto.h; byte offsets are from the start of the 8-byte value.

| Function id(s) | Channel type(s) | Class (value/) | Layout | Notes | Confidence |
| --- | --- | --- | --- | --- | --- |
| Relay/switch 130, 140, 300, 960, 970 | any | `channel_onoff_value.cpp:43-47` | `TRelayChannel_Value` (PROTO:2440-2446): [0] `hi` (0 off, >=1 on), [1-2] `flags` (bit0 overcurrent-off, bit1 weekly schedule), [3] `RelayMode` (v28, only if the mode flags are set) | For protocol < 15 the server zeroes bytes 1-7 (`channel_onoff_value.cpp` `apply_channel_properties`) | high |
| Lights 180, 185, 190, 200, 205 | any | `channel_rgbw_value.cpp:58-128` | `TRGBW_Value` (PROTO:2410-2420): [0] brightness 0-100, [1] colorBrightness 0-100, [2] B, [3] G, [4] R (0-255), [5] onOff, [6] command (`RGBW_COMMAND_*`, PROTO:2407-2408), [7] whiteTemperature 0-100 (v25) | Colour is RGB bytes, not hue. REST gives `hue` 0-359 and `color_brightness` (CLAUDE.md). Conversion not verified | high for layout; medium for hue |
| Roller shutter 110, 115, 910, 920, 930, 950 | any | `channel_rs_value.cpp` (list at :~80-90 and `is_function_supported`) | `TDSC_RollerShutterValue` (PROTO:2090-2098): [0] `position` (-1 calibration; 0 open .. 100 closed), [2] `bottom_position`, [3-4] `flags` int16 (`RS_VALUE_FLAG_*`, PROTO:2077-2081: TILT_IS_SET 0x1, CALIBRATION_FAILED 0x2, CALIBRATION_LOST 0x4, MOTOR_PROBLEM 0x8, CALIBRATION_IN_PROGRESS 0x10) | Command form `TCSD_RollerShutterValue` (PROTO:2107-2116) is device-side. Position -1 as "not calibrated" is inferred from the comment | high for layout; medium for -1 meaning |
| Facade blind 900, 940 (CLAUDE.md) | any | `channel_fb_value.cpp` | `TDSC_FacadeBlindValue` (PROTO ~2120-2149): [0] position, [1] tilt (-1 unused), [3-4] flags | Only 900/940 have tilt | medium (layout read from proto.h only) |
| Valve 500 (open/close) and 510 (percentage) | 7000 / 7010 | `channel_valve_value.cpp` | `TValve_Value` (PROTO:3834-3841): [0] union `closed` (0 open, 1 closed) or `closed_percent` (510), [1] flags: FLOODING 0x1, MANUALLY_CLOSED 0x2, MOTOR_PROBLEM 0x4 (PROTO:3827-3831) | The cloud's REST flags (`closed`, `manuallyClosed`, `flooding`, `motorProblem`) map 1:1 to these bits | high |
| Thermometer 40 | 3034, 3000 (thermometer types) | `channel_temphum_value.cpp` `set_temperature` / `get_temperature` | 8-byte IEEE double (temperature in Celsius) | Encoding depends on type, not only function: see next row | high |
| Thermometer 40 on other types, Humidity 42, Humidity+temp 45 | 3036, 3038 and others | `channel_temphum_value.cpp` | [0-3] temperature as int32 x 1000 (default -273 = no reading), [4-7] humidity as int32 x 1000 (-1 = no reading) | Humidity is used only when the type is not a thermometer type; the rule is `is_humidity_available()` (channel_temphum_value.cpp) | high |
| Depth 210, distance 220, wind 250, pressure 260, rain 270, weight 280 | 3042-3050 etc. | `channel_floating_point_sensor_value.cpp` | 8-byte IEEE double | One scalar | high |
| Binary sensors 50, 60, 70, 80, 100, 120, 125, 230, 235, 236, 240, 990, 1000, 1010, 1020 | 1000 (binary) and others | `channel_binary_sensor_value.cpp` | [0] `hi` (0/1) | Opening sensors are also used as sub-values of gate, door and window channels (see row below) | high |
| Gate 20, garage door 30 | 1000 related | `channel_gate_value.cpp` | No own bits used for REST `hi`; the state comes from the paired sensor (sub value) | `user.cpp:393` copies the opening sensor's byte 0 into `sub_value[0]` (type `SUBV_TYPE_SENSOR`). With no sensor, nothing | medium (CLAUDE.md agrees) |
| Gateway lock 10, door lock 90 | 1500 etc. | `channel_openclosed_value.cpp` | [0] `closed` (1 closed) | | high |
| Electricity meter 310 | 5000 | `channel_em_value.cpp` | `TElectricityMeter_Value` (PROTO:2054-2057, 5 bytes packed): [0] flags, [1-4] `total_forward_active_energy` uint32 (the unit comment reads "* 0.01 kW", not verified against the device side) | Full per-phase detail is in the extended value (section 5) | medium (unit comment unresolved) |
| Impulse counters 315, 320, 330, 340 | 5010 | `channel_ic_value.cpp` | `TDS_ImpulseCounter_Value` (PROTO:2073-2075): [0-7] `counter` uint64 | `calculated_value` and the unit come in the extended value | high |
| HVAC thermostat 420, 422 (and 423-426) | 6100 | `channel_hvac_value.cpp` | `THVACValue` (PROTO:915-923): [0] `IsOn` (0/1, or 2..102 = 0-100 %), [1] `Mode`, [2-3] `SetpointTemperatureHeat` int16 x 0.01 C, [4-5] `SetpointTemperatureCool` int16 x 0.01 C, [6-7] `Flags` uint16 | Mode values: NOT_SET 0, OFF 1, HEAT 2, COOL 3, HEAT_COOL 4, FAN_ONLY 6, DRY 7 (PROTO:895-901). Flags (PROTO:866-888): SETPOINT_HEAT_SET bit0, SETPOINT_COOL_SET bit1, HEATING bit2, COOLING bit3, WEEKLY_SCHEDULE bit4, COOL bit10, WEEKLY_SCHEDULE_TEMPORAL_OVERRIDE bit11, BATTERY_COVER_OPEN bit12, FORCED_OFF_BY_SENSOR bit9 | high for layout |
| Heatpol thermostat 410 | 6010 | proto.h `TThermostat_Value` (6 bytes, CHK:147) | Not read in detail | Ostoja does not map function 410 (`channel_function.dart`) | low |
| Containers 980, 981, 982, 990 | 3200 | `channel_container_value.cpp` | Not read in detail | Ostoja maps them to tank and sensor kinds | low |
| Digiglass 800, 810 | 12000 | `channel_dgf_value.cpp` | `TCSD_Digiglass_NewValue` (PROTO ~2462) | Not in Ostoja | low |

Notes:
- The type column matters: function 40 switches encoding by channel type (row above), so a client needs the channel
  `Type` from the channel list (`TSC_SuplaChannel_E.Type`, PROTO:1420-1444).
- Channel `Flags` (64-bit, `SUPLA_CHANNEL_FLAG_*`, PROTO:651-690) include capability bits Ostoja may need:
  `RGBW_COMMANDS_SUPPORTED` 0x100, `RS_AUTO_CALIBRATION` 0x1000, `PHASE1..3_UNSUPPORTED` 0x20000-0x80000,
  `CHANNELSTATE` 0x10000, `WEEKLY_SCHEDULE` 0x10000000, `HAS_PARENT` 0x20000000, `RELAY_MODE_*` 0x200000000+.

## 4. Action and set-value messages compared with REST PATCH

### 4a. Message semantics

| Aspect | SRPC (EXECUTE_ACTION 1000, SET_VALUE 410) | REST (`PATCH /channels/{id}`, `PATCH /scenes/{id}`, `PATCH /channel-groups/{id}`) |
| --- | --- | --- |
| Request | `TCS_Action` {ActionId, SubjectType, SubjectId, ParamSize, Param[500]} (PROTO:1686-1692); or `TCS_SuplaNewValue` {Id, Target, value[8]} (PROTO:1850-1855) | JSON `{"action": NAME, ...params}` |
| Reply | `TSC_ActionExecutionResult` {ResultCode, ActionId, SubjectId, SubjectType} (PROTO:1708-1713); SET_VALUE has none | 202 with empty body (CLAUDE.md) |
| Meaning of success | Server accepted and dispatched (`send_result(...TRUE)` runs right after `aexec->execute_action`, `abstract_execute_action.cpp`); the device outcome comes later as a value update | 202 accepted; outcome later as state |
| Refusals | Immediate `ResultCode`: SUBJECT_NOT_FOUND 34, CHANNEL_IS_OFFLINE 38, INACTIVE 31 (scene), INCORRECT_PARAMETERS 35 (`abstract_execute_action.cpp`, see 4c) | 409 (scene running or outside window; valve flooded or closed by hand), 400 (action not in possibleActions, group refusal) |
| Set-value failure | Silent (`set_value.cpp` has no reply) | Not applicable |
| Auth | Registered session (EXECUTE_ACTION) or AuthKey/AccessID/e-mail in every message (EXECUTE_ACTION_WITH_AUTH, PROTO:1690-1706) | PAT in header |
| Groups | `SubjectType` 2 (`ACTION_SUBJECT_TYPE_CHANNEL_GROUP`) with the group id; the server checks the client's group access (`execute_action.cpp:54`) | `PATCH /channel-groups/{id}`; per-member result not returned (CLAUDE.md) |
| Scenes | `SubjectType` 3; EXECUTE requires the scene to be active (`is_scene_active`, else INACTIVE 31) | `PATCH /scenes/{id}` EXECUTE/INTERRUPT/INTERRUPT_AND_EXECUTE, 409 when running |

Confidence: high for message fields and call ids; medium for the exact REST-side refusal rules (they come from CLAUDE.md, not
from a cloud source read here).

### 4b. Action ids used by the app (REST name to SRPC ActionId)

From `proto.h:1619-1650`. Subject types from `PROTO:1613-1617`.

| REST action (CLAUDE.md, ADR-0013) | SRPC `ActionId` | Param struct | Notes |
| --- | --- | --- | --- |
| OPEN | 10 `ACTION_OPEN` | none | gateway lock, door lock, gate, garage door, valve |
| CLOSE | 20 | none | |
| SHUT | 30 | none | cover |
| REVEAL | 40 | none | cover |
| REVEAL_PARTIALLY | 50 | `TAction_ShadingSystem_Parameters` (16 bytes, PROTO:1657-1662) | size must match exactly (4c) |
| SHUT_PARTIALLY | 51 | same | |
| TURN_ON / TURN_OFF | 60 / 70 | none | lights, switches |
| SET_RGBW_PARAMETERS | 80 | `TAction_RGBW_Parameters` (16 bytes, PROTO:1664-1674) | `-1` means ignore for brightness and colour brightness |
| OPEN_CLOSE | 90 | none | gate, garage door |
| STOP | 100 | none | cover |
| HVAC_SET_PARAMETERS | 230 | `TAction_HVAC_Parameters` (PROTO:1676-1684) | |
| HVAC_SWITCH_TO_PROGRAM_MODE / _MANUAL_MODE | 231 / 232 | none | |
| HVAC_SET_TEMPERATURES | 233 | (no parser, see 4c) | |
| HVAC_SET_TEMPERATURE | 234 | (no parser, see 4c) | |
| EXECUTE / INTERRUPT / INTERRUPT_AND_EXECUTE (scenes) | 3000 / 3001 / 3002 | none | |
| (not used by the app) | 20 more ids, e.g. TOGGLE 110, UP/DOWN 170/180, ENABLE 200, DISABLE 210, SEND 220 | | PROTO:1632-1650 |

Set-value (410) writes the raw 8-byte value. The app does not use it for these actions (REST only). Its
usefulness would be for light or thermostat writes that the action set does not cover.

### 4c. Parameter handling gap (found in code)

- `call_handler/abstract_execute_action.cpp` builds a parameter object only for ids 51/50 (ShadingSystem), 80 (RGBW)
  and 230 (HVAC parameters), with an exact size check; any other size is refused with INCORRECT_PARAMETERS 35.
- `abstract_action_executor.cpp:315-330` dispatches `ACTION_HVAC_SET_TEMPERATURE` (234) and
  `ACTION_HVAC_SET_TEMPERATURES` (233) only when `params` is a `supla_action_hvac_setpoint_temperature(s)` object. No
  code path builds those objects from the wire (grep for `supla_action_hvac_setpoint_temperature(` finds only the class
  itself, `actions/action_hvac_setpoint_temperature.cpp:21-27`).
- Result: an EXECUTE_ACTION 234 or 233 over SRPC is accepted with ResultCode TRUE and, as far as this code shows,
  does nothing. Confidence: medium-high (code reading; not run). This matters for Q5: the REST
  HVAC_SET_TEMPERATURE path cannot be copied one-to-one, and SET_PARAMETERS (230) is the only SRPC HVAC write that
  is parsed. Ostoja's thermostat state has a heat target and a cool target (ChannelState `ThermostatState`).

### 4d. Other checks on the server side

- `abstract_execute_action.cpp`: subject existence (`subject_exists`), channel online (`is_channel_online`, for channel
  subjects only), and scene activity for EXECUTE. No per-function check of ActionId against the channel's function was
  seen in this file. Confidence medium (absence in the code read).
- The valve guard that REST applies (no OPEN while flooded or closed by hand, CLAUDE.md) was not found in the SRPC
  action path. The app's `ValveState.canOpen` therefore has no SRPC counterpart in the server code read here. Open
  question for the design phase.

## 5. Extended values (meters, impulse counters, thermostat, channel state)

Sent in CHANNELEXTENDEDVALUE_PACK_UPDATE (405, v10+). Each entry is `{Id, value {type, size, data}}`, where `type` is
`EV_TYPE_*` (PROTO:764-781, `EV_TYPE_NONE` onwards).

| EV type | Used for | Payload struct | Key fields | Confidence |
| --- | --- | --- | --- | --- |
| 14 `EV_TYPE_ELECTRICITY_METER_MEASUREMENT_V3` | electricity meter 310, emitted by `channel_em_extended_value.cpp:55-100` (server converts older v1/v2 to v3) | `TElectricityMeter_ExtendedValue_V3` (PROTO:2013-2047) | `total_forward_active_energy[3]`, `total_reverse_active_energy[3]` uint64 x 0.00001 kWh per phase; `total_forward_reactive_energy[3]` etc.; `voltage_phase_angle_12/13`, `phase_sequence`; `total_cost` x 0.01; `price_per_unit` x 0.0001; `currency[3]`; `measured_values` bit mask (EM_VAR_*, PROTO:1924-1947); `period` s; `m_count`; `m[5]` of `TElectricityMeter_Measurement` (62 bytes, CHK:106) | Phases are the 3-element arrays. `m[]` holds up to 5 measurement samples, not phases; which sample is "latest" is not verified. `EM_VAR_POWER_ACTIVE_KW` (0x100000) selects kW for `power_active` (PROTO:1945), the same rule Ostoja's REST adapter uses. medium-high |
| 20 `EV_TYPE_IMPULSE_COUNTER_DETAILS_V1` | impulse counters 315-340 | `TSC_ImpulseCounter_ExtendedValue` (PROTO:2059-2071, 40 bytes, CHK:121) | `total_cost` x 0.01, `price_per_unit` x 0.0001, `currency[3]`, `custom_unit[9]`, `impulses_per_unit`, `counter` uint64, `calculated_value` int64 x 0.001 | high |
| 30 `EV_TYPE_THERMOSTAT_DETAILS_V1` | Heatpol-style thermostat details (not HVAC) | `TThermostat_ExtendedValue` (PROTO:2623-2631, 246 bytes) | measured and preset temperatures, flags, schedule | high for layout; app does not map it |
| 40 `EV_TYPE_CHANNEL_STATE_V1` | channel state, server-built | `TDSC_ChannelState` (PROTO:2693-2728, 50 bytes) | battery level, power source, Wi-Fi, uptime | high |
| 100 `EV_TYPE_MULTI_VALUE` | multiple values in one | (not read) | | low |

## 6. Confidence summary

- Message names, call ids, versions, and struct names: high (proto.h and dispatch code).
- Value layouts per function: high for the packed structs; medium where the layout is taken from proto.h alone (facade
  blind, valve percentage) or where a unit comment is unresolved (electricity meter value).
- Action ids and the SRPC-to-REST name mapping: high for ids; the refusal rules on the REST side are medium (CLAUDE.md).
- The HVAC 233/234 no-op over SRPC: medium-high (code reading; needs a probe against a real or fake server before
  relying on it).

## Gaps

1. The RGBW to hue and colour brightness conversion done by the REST side is not verified (supla-cloud not read for this
   category; the research plan lists supla-cloud only for srpc-login).
2. The electricity meter `m[]` sample order and the meaning of `m_count` are not verified.
3. The `TElectricityMeter_Value` unit comment ("* 0.01 kW") is not reconciled with the server's use (`channel_em_value.cpp`
   uses it only as an initial-value hook); the device side was not read.
4. Pack-level `total_left` semantics and the initial dump order (which packs come first after REGISTER_CLIENT_RESULT) are
   in `CCS`, `clientchannels.cpp` and `client.cpp`; not traced in this category (srpc-wire owns the session flow).
5. `GET_NEXT` (180) use was not traced.
6. The `TThermostat_Value` (Heatpol) and digiglass layouts were not read (not used by Ostoja).
7. Local M1 findings (`android-findings.md`, `ios-transport-auth.md`) were not re-read in this category; cross-check
   belongs to the verification phase.
8. The official apps (Android and iOS) were not read here; the official-apps category covers their use of these messages.

## Rejected Information

| # | Information | Source | Rejection Reason | Re-include If |
| --- | --- | --- | --- | --- |
| 1 | Channel-group master, detail1 and detail2 scopes feed the group list, relations and member values | `clientchannelgroups.cpp:150-185` | Session flow and scope mechanics belong to srpc-wire; only the message shapes were needed here | Design needs the group update flow in detail |
| 2 | `SUPLA_SC_CALL_CHANNEL_BASIC_CFG_RESULT` and set-function call ids (530-550) | PROTO:254-257 | Configuration of channel function is a write path the app does not use; out of Q4/Q5 | App adds channel function editing |
| 3 | Device-side calls (DS_*, SD_*): device registration, device channel value changed, set-value to device | PROTO:100-120 | Device side is M11, out of scope | M11 starts |
| 4 | Firmware update URL, registration enabled, activity timeout calls | PROTO:300-330 | Admin and device topics | Client admin features |
| 5 | Push token registration | PROTO:296-297 | M6 scope | M6 starts |
| 6 | Timer arm (800) and countdown timer | PROTO:284 | Not in the app's ChannelAction set | Timer control is added |
| 7 | Superuser and OAuth token request calls (340-350, 420-430) | PROTO:227-228, 242-244 | Not used by a normal client | Security review of admin calls |
| 8 | Action trigger events and their caps (SUPLA_ACTION_CAP_*) | PROTO:700, 11000 region | Function 700 not used by Ostoja | Action trigger support is added |
| 9 | Full EM V1 and V2 extended value conversions | `channel_em_extended_value.cpp:69-86` | Server-side compatibility for old clients; the app gets V3 at protocol 28 | App supports protocol versions below 25 |
| 10 | Digiglass value layout | `channel_dgf_value.cpp`, PROTO:2462 | Function not mapped in Ostoja | Digiglass support |

## Actor Relevance

None. The research plan states the research is actor-agnostic.
