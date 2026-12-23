# Findings: virtual devices (sub-question 5)

Date: 2026-12-24. Category `virtual-devices`. Nothing was built or run; every behaviour below is read from code or
documentation. Web sources were read on 2026-12-24 by anonymous shallow clone into the scratchpad, or anonymous GitHub
API search.

## Sources and short names

| Short | Source | Revision | Licence |
| --- | --- | --- | --- |
| SD | https://github.com/SUPLA/supla-device (branch `master`) | `d0b49d0`, 2026-12-22, version 26.12 | GPL-2.0(-or-later per file SPDX) |
| SVD | https://github.com/lukbek/supla-virtual-device (installer) | `b0b2544`, 2020-09-01 | no licence file |
| SVD-src | https://github.com/lukbek/supla-core branch `supla-mqtt-dev` | `9c30766`, 2023-08-03 | no licence file seen; fork of GPL-2.0 supla-core |
| SL | https://github.com/djungelorm/suplalite | `4f71915`, 2026-10-07 | GPL-3.0 |
| LS | https://github.com/QB4-dev/libsupla | `ede9de5`, 2026-12-10 | GPL-2.0 |
| core | local `S/supla-core` | `8cd3bbff3`, v26.06 | GPL-2.0 |
| cloud | local `S/supla-cloud` | `099f50f73` | GPL-2.0 |

Paths below are relative to the named source. `yaml.cpp` = SD `extras/porting/linux/linux_yaml_config.cpp`;
`README` = SD `extras/examples/linux/README.md`.

## 1. What exists

| # | Finding | Evidence | Confidence |
| --- | --- | --- | --- |
| V1 | `sd4linux` (SD on Linux/macOS) is an official, maintained device program, documented for simulating a device without flashing firmware. Channels are declared in YAML; values come from File, Cmd, HTTP or MQTT sources. | SD `docs/quickstart/sd4linux.md:14-28`; README:1465-1535 | High |
| V2 | `supla-virtual-device` exists (the planner did not find it): `lukbek/supla-virtual-device`. It is an installer that clones and builds the `supla-mqtt-dev` branch of the author's supla-core fork. Values come from files or MQTT. Last commits 2020 (installer) and 2023 (source). Protocol version 12. | SVD `install.sh`, README; SVD-src `supla-common/proto.h:93` | High |
| V3 | `fracz/supla-filesensors` is replaced by SVD; its README now holds only ideas for feeding files. | https://github.com/fracz/supla-filesensors README, `7e5bfd3` 2020-02-29 | High |
| V4 | A search of the SUPLA organisation's repository list found no virtual-device repository. SUPLA's device-side tools are `supla-device` and `supla-core/supla-dev`. | https://api.github.com/orgs/SUPLA/repos | Medium |
| V5 | `supla-dev` turns a Linux board into a device: relays, binary sensors, DS18B20/DHT thermometers, dimmer/RGB. Its I/O is GPIO, w1 and MCP23008; a local control socket can get and set a channel's "hi" value. No thermostat, cover, meter or valve type. | core `supla-dev/src/devcfg.c:33-70`, `channel-io.c:219-235`, `ipcctrl.cpp:29-32,98-125`; `supla-dev/README.md` | High for types; Low for use without hardware (not run) |
| V6 | `supla-console-client` is a client app (registers with client calls), not a device. | core `supla-console-client/src/supla-client-lib/supla-client.c:1391,1419` | High |
| V7 | `suplalite` is an unofficial Python library with a device side: relay, temperature, humidity, both, general purpose measurement, dimmer, RGB, RGBW. A script is needed; its predecessor `pysupladevice` is declared unmaintained. | SL `suplalite/device/channels.py:71-473`, `examples/device.py`; https://github.com/djungelorm/pysupladevice README | High |
| V8 | `libsupla` is a C library to write own devices, not a ready simulator. | LS README, `include/libsupla`, `example/app.c` | High |
| V9 | `magx2/jSupla` (MIT) is a Java protocol and server implementation, no device side described. | https://github.com/magx2/jSupla README, `aaaf2de` | Medium |
| V10 | The cloud's virtual channels are read-only data sources of two types: `OPEN_WEATHER` (temperature, humidity, pressure, wind, rain, distance, general purpose) and `ENERGY_PRICE_FORECAST` (general purpose). Created by `POST /api/3/channels` with `channels_rw`, limited by the user's `virtualChannels` limit, updated by `supla:cyclic:update-virtual-channels-state`. | cloud `src/Enums/VirtualChannelType.php`, `src/Model/VirtualChannel/*Configurator.php`, `src/Controller/Api/ChannelController.php:747-779`, `src/Command/Cyclic/VirtualChannelsUpdateStateCommand.php:36` | High |
| V11 | Weather data for virtual channels is fetched through Supla Autodiscover, so an unregistered instance gets no values (inferred from the call; `remoteRequest` not traced). | cloud `src/Supla/SuplaAutodiscover.php:448-454` | Medium |
| V12 | The server's MQTT support publishes the state of existing channels and accepts commands for them; it does not create devices. | core `supla-server/src/mqtt/mqtt_value_setter.cpp:54-175` | Medium |

No HTTP or MQTT bridge inside the official server or cloud that creates a simulated device was found. MQTT/HTTP are
inputs and outputs of sd4linux and SVD themselves.

## 2. Matrix: tool by channel function

Functions are those of `O/apps/mobile/lib/domain/entities/channel_function.dart`. Cell = answers actions / sends value
changes / cloud keeps measurement history. Y yes, N no, "-" not applicable, "?" unverified, empty = not covered.
History is shown only where Ostoja reads it (`historyKind`: 40, 42, 45, 310, 315-340).

| Function (id) | sd4linux (how) | SVD | supla-dev | suplalite | cloud virtual |
| --- | --- | --- | --- | --- | --- |
| Power, light switch (130, 140) | Y/Y/- `VirtualRelay`, `CmdRelay`, `CustomRelay` | Y/Y/- | Y/?/- | Y/Y/- | |
| Staircase timer (300) | Y/Y/- `VirtualRelay` | Y/Y/- (timer behaviour ?) | | ? | |
| Gateway lock, door lock (10, 90) | Y/Y/- `VirtualRelay` | Y/Y/- | | ? (relay with another `func`) | |
| Gate, garage door (20, 30) | Y/Y/- `VirtualRelay`; position only from a paired sensor | Y/Y/- | | ? | |
| Roller shutter, roof window (110, 115) | Y/Y/- `CmdRollerShutter`, position simulated from timing | code has a shutter case, README says "someday": ? | | | |
| Awning, screen, curtain, roller garage door (910, 920, 930, 950) | Y/Y/- same element, function chosen in Cloud or YAML | | | | |
| Facade, vertical blind (900, 940) | Y/Y/- same, with tilt times | | | | |
| Dimmer, CCT, RGB, combined (180, 185, 190, 200, 205) | Y/Y/- `RgbCctParsed` or `RgbCctRemote` with `layout` | 180/190/200: ? (code yes, README "someday") | ? (dimmer, RGB driver types) | Y/Y/- dimmer, RGB, RGBW; 185, 205 none | |
| Thermostat (420) | Y/Y/- `Hvac`, `CustomHvac`, `HvacRemote` | (only the older HomePlus heat-pool type) | | | |
| Thermostat heat/cool (422) | Y/Y/- same, `default_function: heat_cool` | | | | |
| Thermometer (40) | -/Y/Y `ThermometerParsed` | -/Y/Y | -/Y/Y (needs sensor) | -/Y/Y | -/Y/N |
| Humidity (42) | -/Y/Y `HumidityParsed` | -/Y/Y | | -/Y/Y | -/Y/N |
| Temperature + humidity (45) | -/Y/Y `ThermHygroMeterParsed` | -/Y/Y | -/Y/Y (needs sensor) | -/Y/Y | |
| Depth (210) | -/Y/- `DistanceParsed`, function changed to depth in Cloud | -/Y/- | | | |
| Distance, wind, pressure, rain (220, 250, 260, 270) | -/Y/- `*Parsed` | -/Y/- | | | -/Y/- |
| Weight (280) | -/Y/- `WeightParsed` | -/Y/- | | | |
| Opening sensors (50, 60, 70, 100, 120, 125, 230) | -/Y/- `BinaryParsed` | -/Y/- (not 125) | -/?/- binary sensor | | |
| Other binary (80, 235, 236, 240, 990, 1000, 1010, 1020) | -/Y/- `BinaryParsed` | 80, 240 only | -/?/- | | |
| Electricity meter (310) | -/Y/Y `ElectricityMeterParsed` | publisher case only: ? | | | |
| Impulse meters (315, 320, 330, 340) | -/Y/Y `ImpulseCounterParsed` | 315, 320, 330: -/?/? | | | |
| Valve (500) | Y/Y/- `CmdValve` (needs commands and a state source) | code has an open/close valve case: ? | | | |
| Pump, heat/cold source switch (960, 970) | ? only via `CustomChannel` with function number; read-only in Ostoja | | | ? (`Relay(func=...)`) | |
| Container, septic, water tank (980, 981, 982) | -/Y/- `ContainerParsed` | | | | |

Evidence:

| # | Claim | Evidence | Confidence |
| --- | --- | --- | --- |
| M1 | sd4linux channel types dispatched from YAML. | `yaml.cpp:1474-1605` | High |
| M2 | Relay functions accepted by `default_function`: gateway lock, gate, garage door, door lock, power, light, staircase. | README:949-975; `yaml.cpp:4405-4440`; SD `src/supla/control/relay.cpp:141-148` | High |
| M3 | The cover function mask holds roller shutter, roof window, awning, roller garage door, curtain, screen, facade and vertical blind. | SD `src/supla/channels/channel.h:312-318`; README:1031-1095 | High |
| M4 | `Hvac` needs `cmd_on`, `cmd_off` (any command) and a main thermometer channel on the same device; heat_cool needs the secondary pair too. | README:1128-1147 | High |
| M5 | `HvacRemote` with File source and output is documented for app and server testing. | README:1236-1283 | High |
| M6 | Lighting layouts `dimmer`, `cct`, `rgb`, `rgbw`, `rgbcct`; `output` optional for `RgbCctParsed`. | README:1314-1380 | High |
| M7 | Binary default functions cover all of Ostoja's binary sensor ids. | `yaml.cpp:2900-2965`; README:1762-1783 | High |
| M8 | Depth 210: the cloud lets a distance-sensor channel be set to depth or distance. | cloud `src/Enums/ChannelType.php:238-241` | High (cloud), Medium (end to end) |
| M9 | `CustomChannel` sends a fixed 8-byte value with any channel type and function number; no action handling seen. | README:1305-1313; SD `extras/porting/linux/supla/custom_channel.cpp` | High |
| M10 | No relay element advertises the pump or heat/cold bits, so 960/970 have no first-class simulator. | README:949-975; `yaml.cpp:4405-4440`; SD `src/supla-common/proto.h:571-572` | Medium (inferred) |
| M11 | SVD supported list and "someday" list. | SVD README "Supported sensors", "Control device supported"; SVD-src `supla-dev/src/devcfg.cpp:38-109`, `channel-io.cpp:143-300,672-690`, `client_publisher.cpp:32-141` | High for README, Low for code-only cells |
| M12 | SVD reports the value back on every set-value and can run a command or publish to MQTT. | SVD-src `supla-dev/src/channel-io.cpp:672-693` | High |
| M13 | The server logs temperature and humidity every 600 s from online devices; impulse and electricity logs come from extended values. | core `supla-server/src/datalogger/temperature_logger.cpp:41,55-90`, `impulse_logger.cpp:36-80` | High |
| M14 | The temperature logger excludes virtual channels from its database load (`c.is_virtual = 0`) and virtual channels are not connected devices, so they get no temperature history. | core `supla-server/src/datalogger/temperature_logger_dao.cpp:164` | Medium (inferred; no other writer searched in cloud) |

Note for `stack`: the impulse logger prefers TSDB and calls a PostgreSQL-style function, so meter history may depend on
the measurement-log database (core `impulse_logger.cpp:36`, `impulse_logger_dao.cpp:52`).

## 3. Build, run, register

| # | Finding | Evidence | Confidence |
| --- | --- | --- | --- |
| R1 | sd4linux: `cmake .. && make` in `extras/examples/linux`, needs libssl, libcurl (HTTP sources), yaml-cpp, cmake, a C++ toolchain. A Dockerfile and compose file exist under `extras/docker/supla_device_4_linux`; the image build clones `master`, so it is not pinned. | README:11-45; SD `extras/docker/supla_device_4_linux/Dockerfile` | High |
| R2 | sd4linux registers with server address and account e-mail; GUID and AuthKey are generated and kept in `guid_auth.yaml`. No location id or password. | README:287-305, 411-441 | High |
| R3 | sd4linux always uses TLS on port 2016 (not configurable); protocol default 27, range 23-30. | README:411-441 | High |
| R4 | Certificate checking: `security_level` 0 (default) validates, 2 skips; 1 (custom CA) is refused. For a server name outside `*.supla.org` the library selects a different bundled root, `SUPLA.ORG CA (Private Cloud)`, not the `SUPLA.ORG CA` that Ostoja bundles. So an own server's 2016 certificate must chain to what sd4linux trusts in that mode, or the check is turned off. | README:397-409; `yaml.cpp:305-320`; SD `src/supla/protocol/supla_srpc.cpp:1091-1101`, `src/supla/device/register_device.cpp:364-378`, `src/supla/device/supla_ca_cert.cpp` (subjects read with openssl) | High for selection; Medium for what it means with `supla-docker` certificates (`network-tls`) |
| R5 | supla-dev: `make all` in `supla-dev/Release` (libssl); config has host, 2015/2016, `ssl_enabled`, location id and password, or e-mail under `[AUTH]`; GUID in a file. No certificate verification call in its TLS client. | core `supla-dev/README.md`, `Release/supla.cfg.sample`, `src/devcfg.c:120-150`, `src/devconnection.c:223-265`, `src/supla-socket.c:195-206` | High (verification: Medium, by absence) |
| R6 | SVD: `install.sh` clones and builds; config has host, e-mail, optional MQTT. The sample points at `protocol_version=12`; no certificate verification call was found. | SVD `install.sh`, `supla-virtual-device.cfg.sample`; SVD-src `supla-common/supla-socket.c` | High; verification Medium |
| R7 | suplalite's device takes host, port, e-mail, GUID and AuthKey from the script, registers with call E, and sets `CERT_NONE` for TLS. | SL `suplalite/device/__init__.py:35-90,219`; `examples/device.py:44-55` | High |
| R8 | Server side: e-mail registration needs a matching user and AuthKey, the account's device registration window open for a new device, device limit left (default `limit_iodev` 100), and a location (picked automatically). | core `supla-server/src/device/call_handler/abstract_register_device.cpp:168-216`; cloud `src/Entity/Main/User.php:139-141,282,709-715` | High |
| R9 | After registration a device cannot drop channels or change their types: the server answers "channel conflict" and the device must be deleted in Cloud first. | core `abstract_register_device.cpp:385`; SVD README "Adding, removing and changing channels" | High for the result code; Medium for exact rules (not traced) |
| R10 | One device holds up to 128 channels, so one simulator instance can carry many functions. | core `supla-server/src/proto.h:373` | High |
| R11 | All tools need only an outbound connection to the server, so they can run on the server host or elsewhere (inferred). | R2, R3 | Medium |

## 4. Writing an own small simulator: what the protocol asks for (facts only)

| # | Fact | Evidence |
| --- | --- | --- |
| P1 | Ostoja has the frame codec (`SUPLA` tag, version byte, rr_id, call id, size, data, tag; little-endian), but only client call ids and structs, sends version 23 and its decoder refuses frames newer than 23. | `O/apps/mobile/lib/entry/adapters/srpc/srpc_frame.dart:28-79`, `srpc_proto.dart:14-31` |
| P2 | Device registration: `DS_REGISTER_DEVICE_E` (69, protocol 10+) = Email[256], AuthKey[16], GUID[16], Name[201], SoftVer[21], ServerName[65], Flags i32, ManufacturerID i16, ProductID i16, channel_count u8, then per channel `TDS_SuplaDeviceChannel_C`: Number u8, Type i32, FuncList/ActionTriggerCaps i32, Default i32, Flags i32, value[8]. F (75, 23+) and G (76, 25+) are newer forms. | core `supla-server/src/proto.h:192,925-944,1082-1102` |
| P3 | Result: `SD_REGISTER_DEVICE_RESULT` (70): result_code i32, activity_timeout u8, version u8, version_min u8; `_B` (71, 25+) adds a per-channel report. TRUE is 3. | core `proto.h:193-194,341-374,1168-1190` |
| P4 | Keep-alive: ping (40) within the activity timeout. | core `proto.h:186`; `supla-dev/src/devconnection.c:269-281` |
| P5 | Actions: server sends `SD_CHANNEL_SET_VALUE` (110): SenderID i32, ChannelNumber u8, DurationMS u32, value[8]; device answers with set-value result (120) and a value change (100/102/103; C carries offline flag and validity time). | core `proto.h:205-211,1192-1238` |
| P6 | Meters need extended values (call 105) for history. Thermostats need the HVAC value struct (`THVACValue`) and channel config exchange (680-692, protocol 21+) for weekly schedules. | core `proto.h:208,272-277,908-923,1220-1225` |
| P7 | TLS on 2016 or plain TCP on 2015 (supla-dev `ssl_enabled=N`); a device presents no client certificate, identity is GUID and AuthKey. | core `supla-dev/Release/supla.cfg.sample`; P2 |
| P8 | Local server's protocol version is 28. | core `supla-server/src/proto.h:122` |
| P9 | The value layout differs by channel type and function (for example temperature as a double or as two int32 x 1000). | `O/.../srpc_proto.dart:49-56`; core `supla-dev/src/channel-io.c:612-719` |

## Contradictions

- SVD README lists dimmer, RGB and roller shutter as "someday", while its source has cases for them (M11).
- The planner's sources say `supla-virtual-device` was not found; it exists (V2).

## Gaps (not verified; spike candidates)

1. Nothing was built or run: whether sd4linux, SVD (2020-2023 code, OpenSSL API of that time) or supla-dev build on a
   current distribution or arm64.
2. Whether a released `supla-docker` server's 2016 certificate passes sd4linux `security_level` 0 (R4).
3. Whether the released server and cloud versions accept sd4linux's newer elements (protocol 27, CCT, weekly schedule,
   container functions). Only the local checkouts were read.
4. 960 and 970: whether `CustomChannel` or suplalite registers a channel that the cloud keeps with that function.
5. supla-dev without GPIO hardware: whether set-value succeeds.
6. SVD meters, valve, lights and shutter end to end.
7. History for virtual channels and for general purpose channels was not traced in the cloud.
8. GitHub search was rate limited; further small community simulators may exist. The forum was not fetched.

## Open questions for the design

- Must the simulator cover pump and heat/cold switches (960, 970), which Ostoja only reads?
- Is turning certificate checking off acceptable for a simulator against the own server, if R4 does not pass?
- Should simulated devices run on the AWS host or on a developer machine?
- Is the device registration window opened by hand once per simulator?

## Rejected Information

| Item | Why rejected |
| --- | --- |
| `KlimasTech/supla-virtual-device-weather`, `enclude/matter2supla-linux-device`, `tijoto/supla-lg-thinq-bridge` | Narrow bridges to specific data or hardware, not general simulators; not read. |
| `Pelski/ha-supla-access-id` | Home Assistant client side, not a device. |
| `SUPLA/supla-arduino`, `supla-espressif-esp`, `raspberry`, `ESP8266` | Hardware firmware or images; superseded for this purpose by `supla-device`. |
| sd4linux SupLAN and remote channels; Fronius, SolarEdge, Afore elements | Peer features or real inverter sources, no simulation use. |
| suplalite's server side | Replaces the official server; outside M8. |
| Generic IoT simulators from the web search | No SUPLA protocol. |
| Cloud subdevices | Belong to physical gateway devices (`set_subdevice_details` device call), not virtual ones. |
