# core: device/gateway registration, server switch-over, certificates

Source: `/home/lsawicki/Projects/CDV/supla/supla-core` (commit `8cd3bbff3`). Citations are repo-relative `path:line`.
Category: core-protocol (local-only). Answers RQ3 (device side of self-hosting) and the RQ2 device path.

## Summary

- A device registers with one of two credential models: (a) `LocationID` + `LocationPWD` (struct C, call 67, v>=6; legacy B, call 65, upgraded to C) or (b) `Email` + `AuthKey` (struct D/E/F/G, calls 68/69/75/76, final form G at v>=25). Server-side, all legacy variants are upgraded to C or G before the common registration code runs (`supla-server/src/device/call_handler/register_device_b.cpp:51-78`, `register_device_f.cpp:52-69`).
- Device identity is `GUID` (16 bytes) plus, for model (b), `AuthKey` (16 bytes). The server stores the AuthKey only as a bcrypt hash of its hex form (`supla-server/src/device/device_dao.cpp:418-470`; `supla-common/tools.c:649-660`).
- Location model (a): `supla_location.password` (varchar(32), `sql/TestDatabaseStructureAndData.sql:1153`) is compared with SQL equality (`supla-server/src/device/device_dao.cpp:182-184`). The compare is against the stored value directly; no hashing is visible in that path.
- There is NO server-to-device message that changes the device's server address. Reconnect requests only close the TCP connection (`supla-server/src/conn/abstract_connection_object.cpp:59-73`). A device switches servers only by a configuration change on the device side (host, ports, and location or e-mail credentials), then a fresh registration against the new server. No code in supla-core moves device or client rows between servers.
- `ServerName` is sent by devices and clients but no server routing logic reads it (see core-protocol-framing.md, Declarative Conclusions row 5).
- Certificates: the device/client TLS path does not verify the server's certificate (core-protocol-framing.md Section 3.3). The server side needs a certificate and private key file (`supla-server/src/svrcfg.c:64-65`) and logs expiry warnings (`supla-common/supla-socket.c:150-161`). The device config has no CA or certificate option (`supla-dev/src/devcfg.c:139-145`).
- Key generation in the reference device and console tools uses a time-seeded `rand_r` for GUID and AuthKey (`supla-common/tools.c:289-315`). This is evidence about the tools in this repo; the apps' and firmware's generators are not in this repo.

## 1. Device registration messages

### 1.1 Structures (device -> server)
- `TDS_SuplaRegisterDevice_C` (`supla-common/proto.h:1046-1062`): `LocationID`, `LocationPWD[33]`, `GUID[16]`, `Name[201]`, `SoftVer[21]`, `ServerName[65]`, `channel_count`, `channels[128]` (`SUPLA_CHANNELMAXCOUNT 128`, `proto.h:373`).
- `TDS_SuplaRegisterDevice_D` (`proto.h:1064-1080`): `Email[256]`, `AuthKey[16]`, `GUID`, `Name`, `SoftVer`, `ServerName`, `channel_count`, `channels`.
- `TDS_SuplaRegisterDevice_E` (`proto.h:1082-1102`): D + `Flags` (`_supla_int_t`), `ManufacturerID`, `ProductID`; channels are the v>=10 type.
- `TDS_SuplaRegisterDevice_F` (`proto.h:1104-1144`, v>=23): adds a 64-bit `ConfigFields` map (`proto.h:622-` "BIT map definition for TDS_SuplaRegisterDevice_F::ConfigFields (64 bit)").
- `TDS_SuplaRegisterDevice_G` (`proto.h:1146-1166`, v>=25): same as F with the v>=25 channel struct.
- Call IDs: `SUPLA_DS_CALL_REGISTER_DEVICE` 60, `_B` 65 (v>=2), `_C` 67 (v>=6), `_D` 68 (v>=7), `_E` 69 (v>=10), `_F` 75 (v>=23), `_G` 76 (v>=25) (`supla-common/proto.h:188-196`).

### 1.2 Server-side upgrade chain
- `register_device_b.cpp:51-78`: B -> C (copies LocationID, LocationPWD, GUID, Name, SoftVer).
- `register_device_d.cpp:56-68`: D -> E (copies Email, AuthKey, GUID, Name, SoftVer, ServerName).
- `register_device_e.cpp:56-68`: E -> F (includes ServerName copy at `:67-68`).
- `register_device_f.cpp:52-69`: F -> G (includes ServerName copy at `:68-69`).
- `register_device_c.cpp` and `register_device_g.cpp` pass through to `supla_abstract_register_device::register_device`.

### 1.3 Results (server -> device)
- `TSD_SuplaRegisterDeviceResult` (`proto.h:1168-1175`): `result_code`, `activity_timeout`, `version`, `version_min`. Call `SUPLA_SD_CALL_REGISTER_DEVICE_RESULT` 70 (`proto.h:193`).
- `TSD_SuplaRegisterDeviceResult_B` (`proto.h:1181-1193`, v>=25): adds `channel_report_size` and `channel_report[256]` (`proto.h:1177-1191`). Call 71 (`proto.h:194`). Sent only for `CHANNEL_CONFLICT` (`abstract_register_device.cpp:134-148`).
- Channel report bits: `CHANNEL_REPORT_CHANNEL_REGISTERED` (bit 0), `CHANNEL_REPORT_INCORRECT_CHANNEL_TYPE` (bit 1) (`proto.h:1177-1178`).

## 2. Registration sequence (server)

`supla_abstract_register_device::register_device` (`supla-server/src/device/call_handler/abstract_register_device.cpp:394-491`):
1. Copy GUID, name, SoftVer, flags, channel count; for C: `location_id = LocationID` (`:422-427`); for G: AuthKey, Flags, ManufacturerID, ProductID (`:428-436`). Empty name becomes `unknown` (`:439-441`).
2. GUID must be non-zero -> `GUID_ERROR` 14 (`:443-446`, check at `abstract_register_object.cpp:92-95`).
3. For G: AuthKey must be non-zero -> `AUTHKEY_ERROR` 19 (`:448-451`).
4. DB connect (`:462-465`).
5. `device_auth()` (`:160-191`):
   - For C: `device_dao->location_auth(LocationID, LocationPWD)` must succeed, else `BAD_CREDENTIALS` 5 (`:161-166`).
   - For G: `authkey_auth(GUID, Email, AuthKey)` must succeed, else `BAD_CREDENTIALS` (`:169-183`). The same first-registration rule as clients applies (core-client-registration.md Section 2.2): a GUID the account does not yet have is authorised by e-mail alone (`supla-server/src/conn/call_handler/abstract_register_object.cpp:59-63`).
   - user id must be non-zero (`:185-188`).
6. Look up existing device for (user, GUID) and its variables (enabled, original location, location, location enabled, flags, channel-addition block) (`:471-483`).
7. If `location_id == 0` (G path without a location), use the stored location, or on a new device the user's enabled location, else a disabled one, else `NO_LOCATION_AVAILABLE` 20 (`:485-487`, `:204-215`; `device_dao.cpp:206`).
8. For a new device: check device registration enabled (`REGISTRATION_DISABLED` 17), device limit (`DEVICE_LIMITEXCEEDED` 13), then insert (`:193-237`; `device_dao.cpp:416-470`).
9. Channels are then reconciled; channel conflicts produce the report in Section 1.3.

### 2.1 Location password model
- `supla_device_dao::location_auth` (`supla-server/src/device/device_dao.cpp:164-197`): returns false if `location_id == 0`, password null, or password empty (`:166-169`). Query: `SELECT id, user_id, enabled FROM supla_location WHERE id = ? AND password = ?` (`:182-184`).
- Table: `supla_location.password varchar(32) NOT NULL` (`sql/TestDatabaseStructureAndData.sql:1153`). The column is not hashed in this path.
- The location's `enabled` flag is returned and later checked: a disabled location results in `LOCATION_DISABLED` 10 (`abstract_register_device.cpp:500-501`); device-table load at `abstract_register_device.cpp:478`; code constant `supla-common/proto.h:327`.
- Caveat: the SQL equality is evaluated by the DB collation of `supla_location` (utf8mb3 default, `sql/TestDatabaseStructureAndData.sql:1159`). Case-sensitivity of the comparison was not tested.

### 2.2 Device table
- `supla_iodevice` (`sql/TestDatabaseStructureAndData.sql:1089-1120`): `guid varbinary(16)`, `auth_key varchar(64)` (bcrypt of the AuthKey hex form, `:1104`), `location_id`, `original_location_id`, `protocol_version`, `UNIQUE KEY UNIQUE_USER_GUID (user_id, guid)` (`:1112`).
- Uniqueness is per user, not global. The same GUID can exist as a different row on another Supla server database. Nothing in supla-core reconciles them.
- AuthKey storage: `device_dao.cpp:462-470` stores `st_get_authkey_hash_hex(authkey)` (`supla-common/tools.c:649-660`), a bcrypt hash of the hex form with `rounds = 4` (`tools.c:657`).

## 3. Device connection behaviour

- Device-side C call: `devconnection.c:225-242` (location branch, `LocationID` + `LocationPWD`, `ServerName` = configured host). E-mail branch: `devconnection.c:243-260` sends `TDS_SuplaRegisterDevice_D` with `Email`, `AuthKey`, `GUID`, and the configured host as `ServerName`.
- Selection: `if (Email == NULL || strnlen(Email) == 0)` -> location branch, else e-mail branch (`devconnection.c:225`, `:243`).
- Keep-alive: device sends `DCS_CALL_PING_SERVER` when idle; the server activity timeout is 120 s by default and the device may be told a timeout from the server (`supla-dev/src/devconnection.c:267-275` (`devconnection_ping`); server default `supla-server/src/conn/connection.cpp:54`).
- Registration errors that the device handles: `GUID_ERROR` (`devconnection.c:141-143`), `AUTHKEY_ERROR` (`:151-153`).

## 4. Server switch-over: what exists and what does not

### 4.1 What the server can do to a connected device
- `supla_abstract_connection_object::terminate` closes the TCP connection (`supla-server/src/conn/abstract_connection_object.cpp:59-62`).
- `reconnect()` terminates if `can_reconnect()` (`abstract_connection_object.cpp:65-70`). Devices: `supla_device::can_reconnect` (`supla-server/src/device/device.cpp:102-104`).
- Triggers:
  - Superuser client request `SUPLA_CS_CALL_DEVICE_RECONNECT_REQUEST` 600 -> `device->reconnect()` if the client is superuser-authorised, otherwise `UNAUTHORIZED` 22 (`supla-server/src/client/call_handler/device_reconnect_request.cpp:40-60`).
  - User-level reconnect over IPC `USER-RECONNECT:<user_id>` (`supla-server/src/ipc/abstract_user_reconnect_command.cpp:30-45`) -> `supla_user::reconnect` -> `devices->reconnect_all()` (`supla-server/src/user/user.cpp:718-735`).
  - Client-level reconnect `CS_CALL_CLIENTS_RECONNECT_REQUEST` 560 (`proto.h:258`).
- None of these sends a message with a new server address. The device sees only a closed socket and reconnects to the host in its own configuration.

### 4.2 Call types that could carry a server address
- Searched the server-to-device call list: `SD_CALL_*` and `SDC_CALL_*` IDs are listed in core-protocol-framing.md Section 4.3. None has a server-address field. No `SERVER_TO`, `REDIRECT` or `reconnect-to` identifier was found in `supla-common/proto.h`, `supla-common/srpc.c`, `supla-server/src` or `supla-client/src` (grep, no hits).

### 4.3 Procedure a device needs to point to a different server (derived from code)
From the configuration keys in `supla-dev/src/devcfg.c` (the reference device simulator):
- `[SERVER] host` (`devcfg.c:139`), `tcp_port` 2015 (`:140`), `ssl_port` 2016 (`:141`), `ssl_enabled` 1 (`:142`), `protocol_version` default `SUPLA_PROTO_VERSION` (`:143-144`).
- Credentials, one model or the other:
  - Location model: `[LOCATION] ID` (`:148`) and `PASSWORD` (`:149`).
  - E-mail model: `[AUTH] email` (`:129`) plus the AuthKey file (below).
- Identity files:
  - `[GLOBAL] device_guid_file` (`:133`): GUID is created with `st_read_guid_from_file(..., create=1)` if missing (`devcfg.c:163`).
  - AuthKey file is `<device_guid_file>.authkey` (`devcfg.c:174-177`), also created if missing (`create=1`).
  - `[GLOBAL] state_file` (`:135`) and `alt_cfg` (`:134`), `device_name` (`:136`).
- Start-up: GUID then AuthKey are read; failures exit (`supla-dev/src/supla-dev.cpp:61-73`).
- Result for a switch: change `[SERVER] host`, then on the new server either create the location password or the e-mail account and let the device register. Because the GUID is per user per server (Section 2.2), the device appears as a new device row on the new server. The old device row on the old server is not touched by the code.

No migration of channels, schedules, scenes, or history is performed by any routine in supla-core. The only server-side export-like code is the TimescaleDB writer (`supla-server/src/tsdb/tsdb_access_provider.cpp`), which is a storage connector, not a transfer tool.

## 5. Certificates and TLS for a device

- Device/client side: no verification (core-protocol-framing.md Section 3.3). Hence a device connecting to a self-hosted server does not need the CA chain in its config for the C library to connect. The consequence is the library's behaviour, not a recommendation.
- Device config has no CA, certificate, or hostname-verification key (`supla-dev/src/devcfg.c:139-145`). The only TLS-related settings are `ssl_enabled` and `ssl_port`.
- Server side: `[NET] cert` and `private_key` files (`supla-server/src/svrcfg.c:64-65`), loaded and matched (`supla-common/supla-socket.c:123-148`), with expiry logging (`:150-161`). TLS range 1.0-1.3, security level 0 (`:278-281`).
- Test certificate material: `extras/docker/certs/server.crt` and `server.key` are present in the repo (developer material, referenced by `extras/docker/supla.cfg:2-3`). Their validity and subject were not inspected.

## 6. Random material for GUID and AuthKey (tools in this repo)

- `supla-common/tools.c:289-315` (`st_read_randkey_from_file`), when the file is absent and `create == 1`:
  - Non-Android branch: `seed = tv_sec + tv_usec` (32-bit), each byte `KEY[a] = (unsigned char)(rand_r(&seed) + tv.tv_usec)` (`tools.c:306-311`).
  - Android branch (`#ifdef __ANDROID__`): `srand48(tv_usec)`, each byte `(unsigned char)(rand() + tv_usec)` (`tools.c:302-306`).
- The output is therefore derived from a 32-bit time-based seed and then offset by a microsecond value. It is not a cryptographically secure random generator. The same function produces `GUID` (16 bytes) and `AuthKey` (16 bytes) for `supla-dev` (`supla-dev/src/devcfg.c:163`, `:177`) and `supla-console-client` (`supla-console-client/src/clientcfg.c:133`, `:142`).
- Test coverage: `supla-common/test/ToolsTest.cpp:113-` tests the function's file behaviour; no entropy test found.
- Scope note: the mobile apps' AuthKey generation and the Rust device firmware are not in this repo. The evidence here applies to the reference tools only.

## 7. Firmware update URL (device feature touching the server)

- Device asks `SUPLA_DS_CALL_GET_FIRMWARE_UPDATE_URL` 300 (`supla-common/proto.h:223`); server handler `supla-server/src/device/call_handler/get_firmware_update_url.cpp:37-50` reads the URL from the DB (`get_device_firmware_update_url`), returns `SD_CALL_GET_FIRMWARE_UPDATE_URL_RESULT` 310 (`proto.h:224`). Tables: `esp_update`, `esp_update_log` (`sql/TestDatabaseStructureAndData.sql`).
- So a device that moves to another server receives its firmware URL from that server's database.

## Declarative Conclusions

| # | Claim | Speaker | Timestamp | Supporting Reasons (quoted) | Unsupported? |
| --- | --- | --- | --- | --- | --- |
| 1 | `[DECLARATIVE: supla-common/proto.h:1055-1056]` "ServerName is equal to Server host name/IP" on `TDS_SuplaRegisterDevice_C`. (Repeated from framing file, row 5.) | proto.h comment | 2026-06-10 (`856c610a5`) | None given. | Partly. The device does send its configured host (`devconnection.c:236-237`), but no server code uses it. |
| 2 | `[DECLARATIVE: README.md]` "It is not a complete, ready-to-run SUPLA installation and does not provide deployment or hosting instructions." | supla-core README.md | file committed in `8cd3bbff3` | None given. | Partly. Repo contains a developer Docker set (`extras/docker/docker-compose.yml`, `extras/docker/Dockerfile*`), not a production deployment. Statement is consistent with the dev-only scope. |
| 3 | `[DECLARATIVE: supla-server/src/conn/call_handler/abstract_register_object.cpp:59-60]` "When client/device not exists then is authorized". | source comment | 2026-06-20 | None given. | Yes. Stated without justification. Affects the first-registration rule for devices (Section 2, step 6). |
| 4 | `[DECLARATIVE: supla-dev/src/devcfg.c:143-144]` `protocol_version` default is `SUPLA_PROTO_VERSION`. | source code (default value) | - | Compile-time constant. | No. Consistent with `supla-common/proto.h:122`. |

## Rejected Information

| # | Information | Source | Rejection Reason | Re-include If |
| --- | --- | --- | --- | --- |
| 1 | Device channel-value and config-update calls (`DS_CALL_SET_CHANNEL_CONFIG` 681, `SD_CALL_SET_DEVICE_CONFIG` 685, etc.) | supla-common/proto.h:276-281, supla-server/src/device/call_handler/set_device_config*.cpp | Device configuration protocol; belongs to the device-firmware scope and to RQ1 device-settings inventory | Parity roadmap includes device settings screens |
| 2 | `supla-dev` GPIO, W1, MCP23008, DHT22 and Raspberry Pi MMIO code (`supla-dev/src/gpio.c`, `w1.c`, `mcp23008.c`, `pi_2_*`, `common_dht_read.c`) | supla-dev | Device hardware drivers for the reference simulator; plan excludes firmware internals | Rust device firmware needs hardware drivers |
| 3 | `supla-dev/src/channel-io.c` channel mapping | supla-dev | Simulator internals | Device test harness design needs channel mapping |
| 4 | Calibration and CALCFG flow (`proto.h:2173-2272`, `SD_CALL_DEVICE_CALCFG_REQUEST` 460) | proto.h; supla-server device handlers | Device-tool protocol | Device pairing/calibration in the mobile app |
| 5 | Sub-device pairing and details (`SUPLA_DS_CALL_SET_SUBDEVICE_DETAILS` 1260, `supla_subdevice` table) | proto.h:302-; sql | Advanced device feature; not in first client surface | Roadmap requires sub-device pairing |
| 6 | Auto-gate closing and OCR photo IPC commands (`supla-server/src/ipc/abstract_take_ocr_photo_command.cpp`, `supla_auto_gate_closing`) | supla-server/ipc, sql | Feature-specific automation | RQ1 feature inventory lists gate automation |
| 7 | Espressif/ESP8266 branches of `supla-socket.c` and `tools.c` | supla-common | Embedded platform code | Rust device network stack specification |

## Actor Relevance

| Actor | Relevance | Key Takeaway |
| --- | --- | --- |
| Device/gateway | High | A device changes server only by its own host config plus re-registration on the new server; the server cannot redirect it. |
| Supla Cloud (server) | High | The server has no redirect or migration routine. A Rust reimplementation must accept both credential models (location password and e-mail + AuthKey) and must bcrypt-compatible AuthKey hashes if it reads existing rows. |
| Mobile client | Low | Clients do not share the device path; see core-client-registration.md. |
| Engineer (operator) | High | Self-hosting requires: host in the device config, certificate and key files on the server, and a location password or an account e-mail. None of these is validated against the cloud's own state beyond the DB check. |

## Gaps and unknowns (core-only)

- Whether `supla-dev` hardware drivers reflect the Rust device needs: not evaluated.
- Whether there is an out-of-band mechanism (supla-cloud UI, supla-docker scripts) that moves rows between servers: outside supla-core; to be checked by the cloud-rest and supla-external categories.
- Whether the device stores the old server address after a switch: device firmware is outside this repo.
- The AuthKey generator used by the apps and by real firmware: not in supla-core.

## Confidence
- High: structure layouts, upgrade chain, DB table constraints, absence of a redirect call (grep over proto.h, srpc.c, supla-server, supla-client), config keys in supla-dev.
- High: random generator code path (direct read).
- Medium: consequence for cross-server switching (derived from absence of code, not from a runtime test).
