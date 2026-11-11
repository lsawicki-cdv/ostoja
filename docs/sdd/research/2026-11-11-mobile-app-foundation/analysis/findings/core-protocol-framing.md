# core: SRPC protocol framing, versions, transport and TLS

Source: `/home/lsawicki/Projects/CDV/supla/supla-core` (commit `8cd3bbff3`, 2026-06-20). All `path:line` citations are relative to that repo root.
Category: core-protocol (local-only). Answers RQ2 (SRPC side), RQ3.

## Summary

- The wire unit is `TSuplaDataPacket` (`supla-common/proto.h:694-701`): 5-byte tag `SUPLA`, 1-byte version, `rr_id`, `call_id`, `data_size`, then `data`. Header = 18 bytes (confirmed by compile-time asserts: `618 == sizeof(TSuplaDataPacket)` with `SUPLA_MAX_DATA_SIZE 600`, `supla-common/proto_check.cpp:332`).
- Every packet on the wire is followed by a second 5-byte `SUPLA` trailer. This is NOT in `how-protocol-works.md` (see Declarative Conclusions).
- Protocol version: `SUPLA_PROTO_VERSION 28`, `SUPLA_PROTO_VERSION_MIN 1` (`supla-common/proto.h:122-123`). Packets outside [MIN, VERSION] are rejected with `SUPLA_RESULT_VERSION_ERROR` (`supla-common/proto.c:296-299`).
- Each call type has a minimum protocol version (`// ver. >= N` comments in `proto.h`); `srpc_call_allowed` gates sending (`supla-common/srpc.c:1870-1877`).
- Transport: TCP. Default plain port 2015, TLS port 2016 (`supla-server/src/svrcfg.c:58-62`). TLS is enabled by default on the server (`svrcfg.c:62`).
- TLS: server allows TLS 1.0 through 1.3 at security level 0 (`supla-common/supla-socket.c:278-281`). The client-side SSL context performs NO peer certificate verification (no `SSL_CTX_set_verify`, no hostname check anywhere in supla-core; `supla-common/supla-socket.c:195-205`, `:676-700`).
- The first call on a new connection decides whether the connection becomes a device or a client object: device handlers are tried first, then client handlers (`supla-server/src/conn/connection.cpp:310-328`).

## 1. Packet framing

### 1.1 Struct
- `supla-common/proto.h:112-113`: `SUPLA_TAG_SIZE 5`, `extern char sproto_tag[5]`. Tag value is `'S','U','P','L','A'` (`supla-common/proto.c:63`), i.e. bytes 83 85 80 76 65.
- `supla-common/proto.h:692-701` (with `#pragma pack(push, 1)` at `:692`, `pop` at `:3946`):
  ```c
  typedef struct {
    char tag[SUPLA_TAG_SIZE];
    unsigned char version;
    unsigned _supla_int_t rr_id;   // Request/Response ID
    unsigned _supla_int_t call_id;
    unsigned _supla_int_t data_size;
    char data[SUPLA_MAX_DATA_SIZE];  // Last variable in struct!
  } TSuplaDataPacket;
  ```
- Note: the field is named `call_id`, not `call_type` as in `how-protocol-works.md`.
- `_supla_int_t` is `int` (4 bytes) on the default Linux/x86 path (`supla-common/proto.h:68-87`, `:26`); `_supla_int16_t` is `short`.
- `SUPLA_MAX_DATA_SIZE`: 600 on Arduino/SUPLA_DEVICE builds (`proto.h:129-131`), 1536 on ESP8266 (`proto.h:132-135`), 10240 otherwise (`proto.h:137`).

### 1.2 Outgoing framing (trailer)
- `supla-common/proto.c:170-176`: packet bytes (`packet_size = sizeof(TSuplaDataPacket) - SUPLA_MAX_DATA_SIZE + data_size`) are appended to the out buffer, then `sproto_tag` (5 bytes) is appended.
- `supla-common/srpc.c:258-269` (`SRPC_WITHOUT_OUT_QUEUE` path): same pattern, tag written after the packet.
- Chunked device registration writes header, then channel structs, then `sproto_tag` (`supla-common/srpc.c:2225-2238`, `:2283-2290`).

### 1.3 Incoming framing
- `supla-common/proto.c:282-287`: on the first bytes of the stream the first 5 bytes must equal the tag (this is the first packet's own `tag` field) or the buffer is dropped with `SUPLA_RESULT_DATA_ERROR`.
- `supla-common/proto.c:291-325`: header size is computed as in 1.1; `data_size` is checked against `sizeof(TSuplaDataPacket) - header_size` (`:300-303`); the next 5 bytes after the packet must be `sproto_tag` (`:312-316`), otherwise `SUPLA_RESULT_DATA_ERROR`. The packet is then copied with `memcpy` (`:320`) and the packet plus trailer consumed.
- No `htonl`/`htons`/byte-order conversion exists in `srpc.c`, `proto.c` or `proto.h`; struct bytes are copied as they lie in host memory (`supla-common/proto.c:320`). Wire byte order equals host byte order. The only `htonl` in the server is for an IP address (`supla-server/src/conn/connection.cpp:189`).

### 1.4 Worked byte example check
`how-protocol-works.md` example bytes (`[83,85,80,76,65, 5,1,0,0,0, 65,0,0,0, 41,1,0,0, ...]`) are consistent with the struct: version 5, rr_id 1, call_id 65, data_size 0x129 = 297 (little-endian). The example omits the trailing `SUPLA` bytes.

## 2. Versions and version negotiation

- Server version: `SUPLA_PROTO_VERSION 28` (`supla-common/proto.h:122`). Server responds to registration with `version` and `version_min` fields (`supla-server/src/client/call_handler/abstract_register_client.cpp:88-94`).
- Version used on a connection:
  - Client library: uses `cfg.protocol_version` if non-zero (`supla-client/src/supla-client.c:1332-1335`); otherwise the srpc default (`SUPLA_PROTO_VERSION`, `supla-common/proto.c:95`).
  - Server: when no object exists yet and the first call's version is lower than the current version, the server adopts the caller's version (`supla-server/src/conn/connection.cpp:316-319`, log at `:307`).
  - Setter clamps: `sproto_set_version` ignores values outside [MIN, VERSION] and falls back to VERSION (`supla-common/proto.c:334-340`).
- Per-call gating: `srpc_call_allowed` (`supla-common/srpc.c:1870-1877`). Client library checks it before choosing a registration variant (`supla-client/src/supla-client.c:1363`, `:1395`, `:1422`, `:1451`).
- Version error: when the server receives an out-of-range version, it replies `SUPLA_SDC_CALL_VERSIONERROR` (call 30) with its version (`supla-server/src/conn/connection.cpp:82-91`; `supla-common/srpc.c:1971-1978`). Client handles it at `supla-client/src/supla-client.c:797-800` and `:110-112`.
- Version query: client may send `SUPLA_DCS_CALL_GETVERSION` (10) and receive `SUPLA_SDC_CALL_GETVERSION_RESULT` (20) carrying `SoftVer` and proto version (`supla-common/srpc.c:1954-1968`; client API `supla-client/src/supla-client.c:1644-1646`).
- Ping: `SUPLA_DCS_CALL_PING_SERVER` (40) / `SUPLA_SDC_CALL_PING_SERVER_RESULT` (50) (`supla-common/proto.h:186-187`).

### 2.1 Activity and registration timers
- Server registration wait: an unregistered connection is terminated after `REGISTER_WAIT_TIMEOUT 10` seconds (`supla-server/src/conn/connection.cpp:49`, `:355-364`).
- Server default activity timeout: `ACTIVITY_TIMEOUT 120` seconds (`supla-server/src/conn/connection.cpp:54`, `:226`). Connection is terminated on inactivity unless the object is a sleeping device (`connection.cpp:370-383`).
- Client may request a timeout with `SUPLA_DCS_CALL_SET_ACTIVITY_TIMEOUT` (210); server clamps to [10, 240] (`supla-server/src/conn/call_handler/set_activity_timeout.cpp:31-32`, `:47-56`).
- Client library does not pin a version unless `cfg.protocol_version` is set (`supla-client/src/supla-client.c:1332-1335`).

## 3. Transport and TLS

### 3.1 Ports and enable flags (server)
- `supla-server/src/svrcfg.c:57-62`: `[NET] tcp_port=2015` (`tcp_enabled=1`), `ssl_port=2016` (`ssl_enabled=1`), `cert`, `private_key` (`:64-65`).
- Both listeners are opened from these flags (`supla-server/src/supla-server.cpp:111`, `:120`).
- Client library defaults: `tcp_port=2015`, `ssl_port=2016`, `ssl_enabled=1` (`supla-client/src/supla-client.c:1211-1213`). Single-call client hard-codes TLS port 2016 (`supla-client/src/suplasinglecall.cpp:98`).
- Device simulator defaults: `[SERVER] tcp_port=2015`, `ssl_port=2016`, `ssl_enabled=1`, `protocol_version=SUPLA_PROTO_VERSION` (`supla-dev/src/devcfg.c:139-145`).

### 3.2 Server TLS
- Context: `TLS_server_method()` (`supla-common/supla-socket.c:109-121`). Certificate and key loaded from files; key/cert match is checked (`:123-148`).
- Expiry: logs an error when the certificate is expired and warns when expiring (`supla-common/supla-socket.c:150-161`).
- Protocol range: `SSL_CTX_set_min_proto_version(TLS1_VERSION)`, `set_max_proto_version(TLS1_3_VERSION)`, `set_security_level(0)` (`supla-common/supla-socket.c:278-281`). TLS 1.0 is therefore accepted.
- Per-connection: `SSL_accept` in `ssocket_ssl_new` (`supla-common/supla-socket.c:393-425`).

### 3.3 Client TLS (library used by apps and device simulator)
- `ssocket_client_initctx()` uses `TLS_client_method()` with no verify mode, no CA store, no min version (`supla-common/supla-socket.c:195-205`).
- `ssocket_client_connect` performs `SSL_connect` and logs the cipher (`supla-common/supla-socket.c:676-700`). No `SSL_get_verify_result`, `X509_check_host`, `SSL_set1_host` or SNI call exists in the repo (grep for `set_verify|get_verify_result|X509_check_host|SSL_set1_host|VERIFY_PEER|tlsext`: no hits outside `date/tz.cpp`, which is unrelated libcurl usage at `supla-server/src/date/tz.cpp:3013`, `:3032`).
- mbedTLS path declares `mbedtls_x509_crt mbed_cacert` (`supla-common/supla-socket.c:84-85`) but no `mbedtls_ssl_conf_authmode` or `mbedtls_ssl_conf_ca_chain` call exists in the repo.
- Consequence for the client library: a certificate chain is not validated by the C library itself; any validation must be done by the embedding app, if at all. The apps' own TLS stacks are outside this repo (not verified here).

## 4. Call-type catalogue (protocol surface)

Direction prefixes: `CS` client->server, `SC` server->client, `DS` device->server, `SD` server->device, `DCS`/`SDC` both, `CSD`/`SCD`/`DSC` see Section 6.

### 4.1 Connection-level (all peers)
| Call | ID | Ref |
| --- | --- | --- |
| `SUPLA_DCS_CALL_GETVERSION` / `_RESULT` | 10 / 20 | `supla-common/proto.h:183-184` |
| `SUPLA_SDC_CALL_VERSIONERROR` | 30 | `proto.h:185` |
| `SUPLA_DCS_CALL_PING_SERVER` / `_RESULT` | 40 / 50 | `proto.h:186-187` |
| `SUPLA_DCS_CALL_SET_ACTIVITY_TIMEOUT` / `_RESULT` | 210 / 220 | `proto.h:221-222` |
| `SUPLA_DCS_CALL_GET_REGISTRATION_ENABLED` / `_RESULT` | 320 / 330 | `proto.h:225-226` |

### 4.2 Client-to-server calls (CS) and server-to-client (SC) relevant to a mobile client
| Call | ID | min ver | Ref |
| --- | --- | --- | --- |
| `CS_CALL_REGISTER_CLIENT` (A) / `_B` / `_C` / `_D` | 80 / 85 / 86 / 87 | - / 6 / 7 / 12 | `proto.h:197-200` |
| `SC_CALL_REGISTER_CLIENT_RESULT` (+`_B/_C/_D`) | 90 / 92 / 94 / 96 | - / 9 / 17 / 19 | `proto.h:201-204` |
| `SC_CALL_LOCATION_UPDATE` / `LOCATIONPACK_UPDATE` | 130 / 140 | - | `proto.h:212-213` |
| `SC_CALL_CHANNELPACK_UPDATE` (+`_B/_C/_D/_E`) | 160, 360, 361, 362, 363 | -, 8, 10, 15, 23 | `proto.h:214`, `:229-232` |
| `SC_CALL_CHANNEL_VALUE_UPDATE` (+`_B`) | 170 / 171 | - | `proto.h:215-216` |
| `CS_CALL_GET_NEXT` | 180 | - | `proto.h:217` |
| `SC_CALL_EVENT` | 190 | - | `proto.h:218` |
| `CS_CALL_CHANNEL_SET_VALUE` (+`_B`) | 200 / 205 | - / 3 | `proto.h:219-220` |
| `CS_CALL_SET_VALUE` | 410 | 9 | `proto.h:241` |
| `CS_CALL_OAUTH_TOKEN_REQUEST` / `SC_..._RESULT` | 340 / 350 | 10 | `proto.h:227-228` |
| `SC_CALL_CHANNELGROUP_PACK_UPDATE` (+`_B`) | 380 / 381 | 9 / 10 | `proto.h:233-234` |
| `SC_CALL_CHANNELGROUP_RELATION_PACK_UPDATE` / `CHANNEL_RELATION_PACK_UPDATE` | 390 / 395 | 9 / 21 | `proto.h:235-236` |
| `SC_CALL_CHANNELVALUE_PACK_UPDATE` (+`_B`) | 400 / 401 | 9 / 15 | `proto.h:237-238` |
| `SC_CALL_CHANNELEXTENDEDVALUE_PACK_UPDATE` | 405 | 10 | `proto.h:239` |
| `SC_CALL_CHANNEL_STATE_PACK_UPDATE` | 408 | 26 | `proto.h:240` |
| `CS_CALL_SUPERUSER_AUTHORIZATION_REQUEST` / `GET_..._RESULT` / `SC_..._RESULT` | 420 / 425 / 430 | 10 / 12 / 10 | `proto.h:242-244` |
| `CS_CALL_DEVICE_CALCFG_REQUEST` (+`_B`) / `SC_..._RESULT` | 440 / 445 / 450 | 10 / 11 / 10 | `proto.h:245-247` |
| `CS_CALL_GET_CHANNEL_BASIC_CFG` / `SC_..._RESULT` | 520 / 530 | 12 | `proto.h:254-255` |
| `CS_CALL_SET_CHANNEL_FUNCTION` / `SC_..._RESULT` | 540 / 550 | 12 | `proto.h:256-257` |
| `CS_CALL_CLIENTS_RECONNECT_REQUEST` / `SC_..._RESULT` | 560 / 570 | 12 | `proto.h:258-259` |
| `CS_CALL_SET_REGISTRATION_ENABLED` / `SC_..._RESULT` | 580 / 590 | 12 | `proto.h:260-261` |
| `CS_CALL_DEVICE_RECONNECT_REQUEST` / `SC_..._RESULT` | 600 / 610 | 12 | `proto.h:262-263` |
| `CS_CALL_SET_CHANNEL_GROUP_CAPTION` / `SET_LOCATION_CAPTION` (+results) | 642/652, 645/655 | 20, 14 | `proto.h:268-271` |
| `CS_CALL_TIMER_ARM` | 800 | 17 | `proto.h:284` |
| `SC_CALL_SCENE_PACK_UPDATE` / `SCENE_STATE_PACK_UPDATE` | 900 / 910 | 18 | `proto.h:285-286` |
| `CS_CALL_EXECUTE_ACTION` / `_WITH_AUTH` / `SC_..._RESULT` | 1000 / 1010 / 1020 | 19 | `proto.h:287-289` |
| `CS_CALL_GET_CHANNEL_VALUE_WITH_AUTH` / `SC_..._RESULT` | 1030 / 1040 | 19 | `proto.h:290-291` |
| `CS_CALL_SET_SCENE_CAPTION` / result | 1045 / 1055 | 19 | `proto.h:292-293` |
| `CS_CALL_REGISTER_PN_CLIENT_TOKEN` / `SC_..._RESULT` | 1120 / 1121 | 20 | `proto.h:296-297` |
| `CS_CALL_GET_CHANNEL_CONFIG` / `SC_CALL_CHANNEL_CONFIG_UPDATE_OR_RESULT` | 1200 / 1210 | 21 | `proto.h:298-299` |
| `CS_CALL_SET_CHANNEL_CONFIG` | 1220 | 21 | `proto.h:300` |
| `CS_CALL_GET_DEVICE_CONFIG` / `SC_CALL_DEVICE_CONFIG_UPDATE_OR_RESULT` | 1240 / 1250 | 21 | `proto.h:301-302` |

Note on `CS_CALL_GET_CHANNEL_VALUE_WITH_AUTH` and `CS_CALL_EXECUTE_ACTION_WITH_AUTH`: these carry `TCS_ClientAuthorizationDetails` (AccessID+pwd, or Email+AuthKey+GUID+ServerName) so that a one-shot call can authenticate without a persistent registration (`proto.h:1701-1706`; server handlers `supla-server/src/client/call_handler/get_channel_value_with_auth.cpp:46`, `execute_action_with_auth.cpp:46`).

### 4.3 Device-side calls (for completeness; full device registration in core-device-registration-switchover.md)
- DS->server: `REGISTER_DEVICE` family 60/65/67/68/69/75/76 (`proto.h:188-196`); `DEVICE_CHANNEL_VALUE_CHANGED` 100/102/103 (`proto.h:205-207`); `DEVICE_CHANNEL_EXTENDEDVALUE_CHANGED` 105; `CHANNEL_SET_VALUE_RESULT` 120 (`proto.h:211`); `ACTIONTRIGGER` 700 (`proto.h:283`); `REGISTER_PUSH_NOTIFICATION` 1100; `SEND_PUSH_NOTIFICATION` 1110 (`proto.h:295`).
- server->device: `SD_CALL_CHANNEL_SET_VALUE` 110; `SD_CALL_CHANNELGROUP_SET_VALUE` 115; `SD_CALL_DEVICE_CALCFG_REQUEST` 460; config 682/685; `GET_FIRMWARE_UPDATE_URL_RESULT` 310 (`proto.h:209-210`, `:224`, `:248`, `:276-281`).
- Full list of server->device call types: no call exists that instructs a device to change its server address (see core-device-registration-switchover.md).

## 5. Result codes (client-visible)
- `SUPLA_RESULTCODE_*` are sent as unsigned char in `TSuplaDataPacket.data` (`supla-common/proto.h:316-362`). Relevant to registration: `TRUE` 3, `TEMPORARILY_UNAVAILABLE` 4, `BAD_CREDENTIALS` 5, `CLIENT_DISABLED` 11, `CLIENT_LIMITEXCEEDED` 12, `DEVICE_LIMITEXCEEDED` 13, `GUID_ERROR` 14, `REGISTRATION_DISABLED` 17, `ACCESSID_NOT_ASSIGNED` 18, `AUTHKEY_ERROR` 19, `NO_LOCATION_AVAILABLE` 20, `UNAUTHORIZED` 22, `INACTIVE` 31, `CLIENT_NOT_EXISTS` 36, `NOT_REGISTERED` 39, `RESTART_REQUESTED` 42, `IDENTIFY_REQUESTED` 43, `RESET_TO_FACTORY_SETTINGS` 45.
- Generic results: `SUPLA_RESULT_*` (negative and 0/1 values, `proto.h:305-314`).
- Newer result codes carry a version gate in their comment (for example `RESET_TO_FACTORY_SETTINGS` 45, `ver. >= 28`, `proto.h:362`). Clients on older versions cannot be assumed to receive them.

## 6. Documentation contradictions (how-protocol-works.md vs code)
1. Field name: doc says `call_type`; code says `call_id` (`proto.h:698`).
2. Prefix convention: doc lists six prefixes (DCS, SDC, DS, SD, CS, SC) and says the convention is "used consistently". Code also uses `CSD_` (`proto.h:252`, `SUPLA_CSD_CALL_GET_CHANNEL_STATE 500`), `SCD_` (`proto.h:267`, `SUPLA_SCD_CALL_SET_CHANNEL_CAPTION_RESULT 650`), `DSC_` (`proto.h:253`, `SUPLA_DSC_CALL_CHANNEL_STATE_RESULT 510`). Not documented.
3. Registration result example: doc says the server replies with `SUPLA_SD_CALL_REGISTER_DEVICE_RESULT` but the example packet has `callType = 90`, which is `SUPLA_SC_CALL_REGISTER_CLIENT_RESULT` (`proto.h:201`). `SUPLA_SD_CALL_REGISTER_DEVICE_RESULT` is 70 (`proto.h:193`). The example `result_code = 70` is not a defined `SUPLA_RESULTCODE_*` (highest defined value 45, `proto.h:362`). The example is stale or illustrative.
4. Doc's example structure name `TDS_SuplaRegisterDevice_B` with fields `locationId`, `locationPwd`, `guid` is an illustration; code uses `LocationID`, `LocationPWD`, `GUID` (`proto.h:1044-1054`, `:1062`).
5. Trailer `SUPLA` after each packet: omitted (see Section 1.2).
6. "Channel value changes" sections are marked `(to be documented)` (`how-protocol-works.md`, sections "Device -> server", "Server -> device"). Code evidence for these is in the client/device files of this category; see core-client-registration.md Section 3 and core-device-registration-switchover.md.

## Declarative Conclusions

| # | Claim | Speaker | Timestamp | Supporting Reasons (quoted) | Unsupported? |
| --- | --- | --- | --- | --- | --- |
| 1 | `[DECLARATIVE: how-protocol-works.md]` "All multi-byte values are encoded in **little-endian** format." | how-protocol-works.md (unnamed author) | last commit touching the file or README 2026-01-29 (`d9568fba8`) | None given. Table of examples only. | Partly. Code has no byte-order conversion (`supla-common/proto.c:320`). Only true on little-endian hosts; "little-endian" is a host property, not a protocol rule. |
| 2 | `[DECLARATIVE: how-protocol-works.md]` "This convention is used consistently across the entire protocol." (direction prefixes) | how-protocol-works.md | 2026-01-29 | None given. | Yes, contradicted by `CSD_`/`SCD_`/`DSC_` names in `supla-common/proto.h:252`, `:267`, `:253`. |
| 3 | `[DECLARATIVE: how-protocol-works.md]` "The only structure sent directly over the wire is `TSuplaDataPacket`. All other protocol structures are serialized into its `data` field." | how-protocol-works.md | 2026-01-29 | None given. | Mostly supported. Omits the trailing tag (proto.c:174-176). Chunked device registration writes channel structs as separate writes (srpc.c:2225-2238) but they are inside `data_size`. |
| 4 | `[DECLARATIVE: how-protocol-works.md]` "Each packet starts with a fixed ASCII tag: `SUPLA`." | how-protocol-works.md | 2026-01-29 | "This allows fast protocol identification on the receiving side." | No. True (`proto.h:695`), but incomplete: a 5-byte trailer also follows each packet (`proto.c:312-316`). |
| 5 | `[DECLARATIVE: proto.h:1055-1056]` "ServerName is equal to Server host name/IP" (comment on `TDS_SuplaRegisterDevice_C::ServerName`). | proto.h comment (unnamed) | file last changed 2026-06-10 (`856c610a5`) | None given. | Content claim is accurate about what the device sends (`supla-dev/src/devconnection.c:236-237` sends its configured host). But no server code reads the field for routing; it is only copied between struct versions (`supla-server/src/device/call_handler/register_device_d.cpp:67-68`, `register_device_e.cpp:67-68`, `register_device_f.cpp:68-69`). Stated without functional justification. |
| 6 | `[DECLARATIVE: how-protocol-works.md]` "Port **2015** – plain TCP; Port **2016** – TLS" | how-protocol-works.md | 2026-01-29 | None given. | No, defaults match (`svrcfg.c:58-62`), but both can be disabled by config (`svrcfg.c:59`, `:62`). |

## Rejected Information

| # | Information | Source | Rejection Reason | Re-include If |
| --- | --- | --- | --- | --- |
| 1 | `supla-common/proto.h` lines 218-302 device-only and calibration call types (`SUPLA_DS_CALL_*`, `SUPLA_SD_CALL_*` for config, calcfg) | supla-common/proto.h | Device/firmware internals; plan excludes device firmware beyond protocol surface | Device/firmware gatherer needs full device message list |
| 2 | `SUPLA_CALCFG_*` and `SUPLA_CONFIG_RESULT_*` constants, `CALCFG` pairing (`proto.h:2173-2272`) | supla-common/proto.h | Device-configuration subsystem, no client-facing REST or app function identified in scope | Feature inventory requires device pairing or calibration in the mobile app |
| 3 | HVAC/thermostat parameter structs (`proto.h:3385-3440` region: `TemperatureSetpointChangeSwitchesToManualModeHidden` bitfields, etc.) | supla-common/proto.h | Channel-function detail; belongs to RQ1 channel inventory (android/ios categories) | Feature inventory needs HVAC/thermostat function detail from core |
| 4 | `supla-common/proto_check.cpp` platform-specific size asserts for ESP/AVR (`:326-340` and large RegisterDevice sizes) | supla-common/proto_check.cpp | Embedded build constraints; confirms header size only | Device firmware (Rust device) sizing questions |
| 5 | `supla-common/test/SrpcTest.cpp`, `ProtoTest.cpp` and `supla-afl/` fuzzing | supla-core tests | Test infrastructure, relevant to RQ6 only if test strategy compares core tests | RQ6 scope extended to backend protocol tests |
| 6 | `supla-common/supla-socket.c` mbedTLS and Espressif/ESP8266 branches | supla-common/supla-socket.c | Embedded TLS stack; out of scope for Supla Cloud reimplementation | Rust device TLS stack needs to be specified |
| 7 | `supla-server/src/date/*` (Howard Hinnant date/tz library) | supla-server/src/date | Third-party time zone library | Scheduler time zone semantics needed |

## Actor Relevance

The plan's Actors section names three ecosystem roles that set the protocol surface: mobile client, Supla Cloud (REST + server), device/gateway. Relevance below is judged against the protocol evidence in this file (the plan gives no "Optimizes For" column).

| Actor | Relevance | Key Takeaway |
| --- | --- | --- |
| Mobile client | High | Every client call starts with the 18-byte header and a trailing 5-byte `SUPLA` tag; a Flutter client needs both to frame traffic. |
| Supla Cloud (server) | High | The server is the only component that interprets the version range and gates calls per version; a Rust reimplementation must reproduce [MIN=1, VERSION=28] and per-call minimum versions. |
| Device/gateway | Medium | Device TLS and framing are the same as for clients; the device's trust decision lives in its own TLS configuration, not in server-issued redirects. |
| Engineer (operator) | Medium | Plain port 2015 and TLS port 2016 are both enabled by default; certificate verification is absent in the C client, so an operator must not rely on the library for trust. |

## Confidence
- High: struct layouts, call IDs, port defaults, version constants, presence/absence of verification calls (grep-based absence, medium-high).
- Medium: whether the apps' own TLS stacks verify certificates (outside this repo, not checked).
