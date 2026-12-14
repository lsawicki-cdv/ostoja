# srpc-wire: SRPC transport, framing, versions, timers, post-registration sends (Q1)

Category: srpc-wire (local-only). Sub-question: Q1. Research type: mixed (technical part).
Code root: `/home/lsawicki/Projects/CDV/supla/supla-core` (commit `8cd3bbff3`, 2026-06-20). Paths below are relative to that root
unless they start with `supla-android/`, `supla-ios/` or `supla-cloud/` (siblings under `/home/lsawicki/Projects/CDV/supla/`).
`supla-client/src/srpc.c`, `supla-client/src/proto.c` and `supla-client/src/supla-socket.c` were diffed against their
`supla-common/` counterparts and are byte-identical, so a citation to either copy applies to both. `proto.h` was compared only by
`diff -q` of the client copy against common (not repeated here; treat as high but not separately diffed in this pass).
Access: no network, no live connection. All facts are read from source; nothing was executed.

Prior finding checked: `docs/sdd/research/2026-11-11-mobile-app-foundation/analysis/findings/core-protocol-framing.md` (M1).
Section 7 lists what was confirmed, corrected or added.

## Summary (answers to Q1)

| Q1 part | Answer | Confidence |
| --- | --- | --- |
| Host and port | No host is fixed in the protocol. The server's defaults are TCP 2015 (plain) and TLS 2016. The apps take the host from the sign-in or profile data (srpc-login category). The cloud's own internal code also opens `tls://<host>:2016` and `<host>:2015` as liveness checks (`supla-cloud/src/Supla/SuplaServerReal.php:62-69`). | High (defaults), Medium (cloud-side use is internal, not a client contract) |
| TLS version | Server context allows TLS 1.0 to 1.3 at security level 0. The C client context sets no minimum or maximum, so it uses OpenSSL defaults (not verified for the prebuilt apps). | High (server), Medium (client default) |
| Certificate checks | None in the C client library. No verify mode, no CA store, no hostname check, no SNI. The apps' prebuilt native libraries are not in the repo, so their checks are unknown. | High for the source, Medium for shipped binaries |
| Framing | 18-byte header (tag `SUPLA`, version byte, rr_id, call_id, data_size) + data + a 5-byte `SUPLA` trailer. Integers are in host byte order (little-endian on every target that matters here). Max data 10240 bytes on non-embedded builds. | High |
| Protocol versions | Server VERSION 28, MIN 1. Packets with a version outside [1, 28] are rejected. Each call has a minimum version. The server adopts a lower client version on the first call. | High |
| Negotiation | Client sends the version it chose (default 28, or `cfg.protocol_version`). No handshake call exchanges versions before registration. The register result carries the server's `version` and `version_min`. | High |
| Keep-alive | Client sends PING (40) when registered, if the server's activity timeout is set: after (timeout minus 10 s) of silence, at most every 2 s. Server answers PING_RESULT (50). | High |
| Timeouts | Server: 10 s to register, 120 s inactivity (client can ask 10-240 s, call 210, not used by any client here). Client: TCP connect 5000 ms in both apps (poll-based); no TLS handshake timeout in the library. | High (server), High (apps' 5 s connect), Medium (handshake) |
| After registration | Register result, then (in order) locations, channels, channel groups, scenes, channel relations and channel states. Each list is sent in packs; continuation is driven by the client's CS GET_NEXT (180). Channel state packs need version 26 or later. | High (order), Medium (GET_NEXT continuation semantics) |
| Errors that end a session | A DATA_ERROR (bad tag, bad size, missing trailer) or a VERSION_ERROR makes `srpc_iterate` return FALSE, and the client loop then disconnects. The input buffer is discarded, so the stream is not re-synchronised. | Medium-high |

## 1. Host, ports and TLS

### 1.1 Ports and enable flags
- Server config defaults: `tcp_port=2015` (`tcp_enabled=1`), `ssl_port=2016` (`ssl_enabled=1`), `cert` and `private_key`
  (`supla-server/src/svrcfg.c:58-65`). Both listeners exist unless disabled by config.
- Client library defaults: `tcp_port=2015`, `ssl_port=2016`, `ssl_enabled=1` (`supla-client/src/supla-client.c:1211-1213`).
  The single-call helper hard-codes TLS 2016 (`supla-client/src/suplasinglecall.cpp:98`, M1-carried, not re-read).
- Android passes the same fields through `SuplaCfg` (`supla-android/app/src/main/java/org/supla/android/lib/SuplaCfg.java:34-37`);
  `protocol_version` defaults to 0 there (`:37`).
- Android connect timeout is 5000 ms (`supla-android/app/src/main/java/org/supla/android/lib/SuplaClient.java:109`, used at `:410`).
- iOS connect timeout is 5000 ms (`supla-ios/SUPLA/SuplaClient.m:44`, used at `:625`).

### 1.2 Server TLS context
- `TLS_server_method()` context, certificate and key loaded from files, key/cert match checked
  (`supla-common/supla-socket.c:109-148`). Expiry is logged, not enforced (`:150-161`).
- Protocol range is set on the server context only: `SSL_CTX_set_min_proto_version(TLS1_VERSION)`,
  `SSL_CTX_set_max_proto_version(TLS1_3_VERSION)`, `SSL_CTX_set_security_level(0)` (`supla-common/supla-socket.c:270-281`).
  Effect: TLS 1.0 to 1.3 accepted, security level 0 (weakest OpenSSL setting). Confirmed.

### 1.3 Client TLS context (library used by the apps' native code and the device simulator)
- `ssocket_client_initctx()` calls `TLS_client_method()` and `SSL_CTX_new`, nothing else (`supla-common/supla-socket.c:195-205`).
  No minimum or maximum protocol version, no verify mode, no CA file or path.
- `ssocket_client_connect()` runs `SSL_new`, `SSL_set_fd`, `SSL_connect`, logs the cipher, and switches to non-blocking
  (`supla-common/supla-socket.c:676-705`).
- Repository-wide grep for `set_verify`, `get_verify_result`, `X509_check_host`, `SSL_set1_host`, `VERIFY_PEER`,
  `tlsext`, `SSL_CTX_set_min`/`max` returned no hits outside the server branch and the unrelated `date/tz.cpp` (libcurl).
  Confirms M1 and extends it: no SNI either.
- The mbedTLS branch declares a CA chain but never configures authentication (`supla-common/supla-socket.c:84-85`; M1-carried).

### 1.4 Native code of the apps
- Android: the native library is shipped prebuilt only (`supla-android/app/src/main/**/libs/*/libsuplaclient.so`, M1). No
  JNI source for SRPC is in the repo. Certificate checks inside the prebuilt binary: unknown.
- iOS: `supla-ios/LibSuplaClient.xcframework/**/Headers/supla-client.h` is shipped as a binary. Source not in the repo: unknown.
- The Android app's certificate strings (`supla-android/app/src/main/res/values/strings.xml` family, `wizard_result_certificate_*`)
  and `EspCustomRootCaProvider.kt` belong to the ESP device-setup wizard over HTTPS, not to SRPC. Not evidence for SRPC.
- The Android Kotlin code that does validate certificates (`SuplaCloudConfigHolder.kt`, `OkHttpClientProvider.kt`) is for the
  REST cloud (M1, android-findings), not SRPC.

### 1.5 Cloud-side reference point (internal)
- The Supla Cloud opens `tls://<host>:2016` with `verify_peer` and `verify_peer_name` both false, then `<host>:2015`, before
  its own text-command session (`supla-cloud/src/Supla/SuplaServerReal.php:62-69`). This is server-to-server and uses a text
  command protocol, not SRPC. It shows only that the cloud's internal link does not verify the server certificate. It is not
  a client contract. Confidence on the meaning: Medium.

## 2. Packet framing

### 2.1 Header and trailer layout (wire, host byte order)

| Offset (bytes) | Size | Field | Value or note | Source |
| --- | --- | --- | --- | --- |
| 0 | 5 | `tag` | ASCII `SUPLA` (bytes 83 85 80 76 65) | `proto.h:112-113`, `proto.c:63` |
| 5 | 1 | `version` (unsigned char) | Protocol version of this packet | `proto.h:694-701` |
| 6 | 4 | `rr_id` | Request/response id, `unsigned int` on the default build | `proto.h:698` (struct), `proto.h:68-87` (type) |
| 10 | 4 | `call_id` | Call number (e.g. 80 register, 40 ping) | `proto.h:699` |
| 14 | 4 | `data_size` | Bytes of `data` that follow | `proto.h:700` |
| 18 | `data_size` | `data` | Serialised call structure | `proto.h:701` |
| 18 + `data_size` | 5 | trailer | ASCII `SUPLA` again | `proto.c:170-176` (write), `proto.c:312-316` (check) |

- Header = 18 bytes; a whole frame = 23 + `data_size` bytes. Compile-time check: `sizeof(TSuplaDataPacket) == 618` with
  `SUPLA_MAX_DATA_SIZE 600` (`supla-common/proto_check.cpp:332`), so the header is 18 bytes (M1-carried, consistent with the struct).
- `#pragma pack(push, 1)` (`proto.h:692`) removes padding, so the offsets above are exact.
- Integers are copied as they lie in memory (`proto.c:320`); there is no `htonl`/`htons` on this path. On every target
  the apps and the server use (little-endian ARM and x86), this means little-endian. The `how-protocol-works.md` statement
  "little-endian" is true only as a host property (M1 declarative conclusion 1, re-confirmed).
- Platform width: on the default build `_supla_int_t` is `int` (4 bytes) (`proto.h:68-87`); on AVR it is `long` (device-only,
  `proto.h:44`), so a non-default device build would change the offsets. Not relevant to a client.

### 2.2 Size limit
- `SUPLA_MAX_DATA_SIZE` is 600 on Arduino/SuplaDevice builds (`proto.h:129-131`), 1536 on ESP8266 (`:132-135`),
  10240 otherwise (`:137`). A non-embedded client therefore must accept `data_size` up to 10240.
- The receiver rejects `data_size` above the build's maximum with DATA_ERROR (`proto.c:300-303`).
- The sender refuses a packet larger than the struct (`proto.c`, function that appends a packet to the out buffer, `SUPLA_RESULT_DATA_TOO_LARGE`); a Dart sender should
  enforce the same 10240-byte limit.

### 2.3 Receive procedure (as implemented)
1. The first bytes of the stream must be the tag, else the buffer is dropped with DATA_ERROR (`proto.c:282-287`).
2. Once 18 header bytes are present: a version outside [1, 28] gives VERSION_ERROR and drops the whole buffer (`:296-299`).
3. `data_size` above the limit gives DATA_ERROR and drops the buffer (`:300-303`).
4. Wait until header + data + 5 bytes are present (`:305-310`), else FALSE (need more bytes).
5. The 5 bytes after the data must equal the tag, else DATA_ERROR and drop the buffer (`:312-316`).
6. Copy the packet, consume packet + 5 bytes (`:320-323`).

Note: the tag is checked as a "begin" marker only once (`begin_tag`, `:282-287`); later packets are validated by the trailer check.
A Dart parser should therefore check the trailer on every frame, which the C code does.

### 2.4 Worked example against the M1 example
M1 `how-protocol-works.md` example bytes (`83,85,80,76,65, 5,1,0,0,0, 65,0,0,0, 41,1,0,0, ...`) match this layout:
version 5, rr_id 1, call_id 65, data_size 0x129 = 297 (little-endian). The example omits the 5-byte trailer (M1, confirmed).

## 3. Versions and negotiation

### 3.1 Constants and gating
- `SUPLA_PROTO_VERSION 28`, `SUPLA_PROTO_VERSION_MIN 1` (`supla-common/proto.h:122-123`).
- Each call type has a minimum version in its comment, e.g. REGISTER_CLIENT B 6, C 7, D 12 (`proto.h:198-200`);
  REGISTER result B 9, C 17, D 19 (`proto.h:202-204`); channel packs B 8, C 10, D 15, E 23 (`proto.h:229-232`);
  channel state pack 26 (`proto.h:240`); scene pack 18 (`proto.h:285`); channel value pack B 15 (`proto.h:238`).
- `srpc_call_allowed` returns FALSE when the connection's version is below the call's minimum (`supla-common/srpc.c:1870-1877`).
- The client consults it to choose the register variant: D first, then C, B, and the base form (`supla-client/src/supla-client.c:1363`,
  `:1394`, `:1421`, `:1450`).

### 3.2 Which version the client uses
- The client uses `cfg.protocol_version` when non-zero (`supla-client/src/supla-client.c:1332-1335`), otherwise the srpc default
  `SUPLA_PROTO_VERSION` (`supla-common/proto.c:95`).
- Setter clamp: `sproto_set_version` replaces an out-of-range value with 28 (`supla-common/proto.c:334-340`).
- Android sets `cfg.protocol_version` from the stored profile preference (`SuplaClient.java:1553`). The preference is forced to 4
  after two failed AccessID registrations, comment "supla-server v1.0 for Raspberry Compatibility fix" (`:1533-1535`). M1 carried.
- Android also learns a lower server version: on a version error with `RemoteVersion >= 7` and the client's version above the
  server's, it stores the server's version as the preference (`SuplaClient.java:911-918`). See correction C3 in section 7.

### 3.3 Server side adoption
- If no object exists yet and the first call's version is lower than 28, the server switches its srpc version to the caller's
  (`supla-server/src/conn/connection.cpp:316-319`, log at `:307`). Higher versions are not adopted; they go to the version error path.

### 3.4 What the server tells the client about versions
- Register result (see section 5) carries `version` and `version_min` (both 28 and 1 on this build), in all four result forms
  (`supla-server/src/client/call_handler/abstract_register_client.cpp:88-94` for D, `:105-111` for C, `:122-128` for B and the base
  form `:139-145`). This is the only version information a client gets in-band before its own calls are checked.
- `SUPLA_DCS_CALL_GETVERSION` (10) gets `SUPLA_SDC_CALL_GETVERSION_RESULT` (20) with `proto_version`, `proto_version_min`
  and `SoftVer` (`supla-common/srpc.c:1954-1968`; handler `supla-server/src/conn/call_handler/get_version.cpp:34`).

## 4. Keep-alive, ping and timers

### 4.1 Ping
- Client PING: `SUPLA_DCS_CALL_PING_SERVER` (40) (`proto.h:186`), sent by `supla_client_ping` only when the client is registered
  (`supla-client/src/supla-client.c:1505-1507`, `:1480-1492`).
- Rule (as coded): if the server activity timeout `T` is above 0, send a ping when all hold:
  - at least 2 s since the last ping;
  - at least `T - 10` s since the last call sent, or at least `T - 10` s since the last call received (`:1480-1490`).
  With the default `T = 120`, a ping goes out after about 110 s of silence in either direction.
- Server answer: `sdc_async_ping_server_result` (50, `proto.h:187`) from `supla-server/src/conn/call_handler/ping_server.cpp:40-44`.
  The ping handler is registered in the device and client handler sets (`supla-server/src/client/call_handler/call_handler_collection.cpp`,
  `supla-server/src/device/call_handler/call_handler_collection.cpp`).
- Server activity tracking: only a call that an object handles resets the activity clock (`supla-server/src/conn/connection.cpp:296-299`).
  So a ping counts once the client is registered.
- The ping payload struct `TDCS_SuplaPingServer` carries a timestamp; the server accepts a shorter compat size too
  (`supla-common/srpc.c:856-870`). The Dart client may send the full size.

### 4.2 Activity timeout
- Server default: `ACTIVITY_TIMEOUT 120` (`supla-server/src/conn/connection.cpp:54`, initialised at `:226`).
- Sent to the client in each register result as `activity_timeout` (`abstract_register_client.cpp:91`, `:109`, `:126`, `:142`).
- Client may change it: `SUPLA_DCS_CALL_SET_ACTIVITY_TIMEOUT` (210) with result 220 (`proto.h:221-222`). The server clamps to
  [10, 240] and echoes the value (`supla-server/src/conn/call_handler/set_activity_timeout.cpp:31-32`, `:47-56`).
- Nobody in this repo sends 210: no call site in `supla-client/src`, no use in `supla-android` (only the constant at
  `SuplaConst.java:198`), none in `supla-ios` (grep). Confidence High for "not used by the library"; Medium for the apps.
- Server kill rule: in the connection loop, an object that has been inactive for `T` is terminated, unless it is a sleeping device
  (`supla-server/src/conn/connection.cpp:370-383`).

### 4.3 Registration deadline
- An accepted connection that is not registered within 10 s is terminated (`supla-server/src/conn/connection.cpp:49`,
  `:355-364`, measured from `init_time`). Not checked: where `init_time` is set relative to the TLS handshake.

### 4.4 Connect and iterate timing (client side)
- TCP connect: non-blocking `connect` with `poll(POLLOUT, conn_timeout_ms)` when the timeout is above 0
  (`supla-common/supla-socket.c:578-600`). Socket flags are restored afterwards (`:611`).
- The TLS handshake (`SSL_connect`, `:693`) runs after the flags are restored, so the socket is blocking. The library sets no
  handshake timeout (no `SO_RCVTIMEO`/`SO_SNDTIMEO` on this client path; setsockopt calls at `:412` and `:430` are in the
  server TLS helper, not verified which side). Confidence Medium-high. Result: the app's 5 s applies only to the TCP connect.
- Iterate wait: Android calls `scIterate(ptr, 100000)` = 100 ms per loop (`SuplaClient.java:464`). The C default for non-Windows is
  1 s (`supla-client/src/supla-client.c:1217`).
- Client loop: each iteration may send a ping, runs `srpc_iterate`, and disconnects when it returns FALSE
  (`supla-client/src/supla-client.c:1500-1514`).

## 5. What the server sends after registration

### 5.1 Register result (first packet after a successful registration)
- The result form depends on the client's version: D (call 96) for ≥19, C (94) for ≥17, B (92) for ≥9, base (90) otherwise
  (`abstract_register_client.cpp:88-153`).
- D fields (`proto.h:1822-1836`, M1-carried): `result_code`, `ClientID`, `LocationCount`, `ChannelCount`, `ChannelGroupCount`,
  `SceneCount`, `Flags`, `activity_timeout`, `version`, `version_min`, `serverUnixTimestamp`.
  The server fills `ClientID` and the counts only when the result is TRUE (`abstract_register_client.cpp:96-100`).
- On a failed result the server holds for a failure delay before returning (`abstract_register_client.cpp`, `usleep` after the success branch, M1-carried).

### 5.2 Initial lists (order and version gates)
After a TRUE result the server calls `remote_update_lists()` (`abstract_register_client.cpp:157-158`). Its iterate then sends, in this
order, at most one list per pass (`supla-server/src/client/client.cpp:350-372`):

| Order | Data | Call (min version) | Source |
| --- | --- | --- | --- |
| 1 | Locations | LOCATIONPACK_UPDATE 140 (none) | `proto.h:213`; `client.cpp:355-357` |
| 2 | Channels | CHANNELPACK_E 363 (23), D 362 (15), C 361 (10), B 360 (8), base 160 | `proto.h:214, 229-232`; `clientchannels.cpp:245-266` |
| 3 | Channel groups | CHANNELGROUP_PACK 380 (9), _B 381 (10) | `proto.h:233-234`; `client.cpp:361-363` |
| 4 | Scenes | SCENE_PACK_UPDATE 900 (18) | `proto.h:285`; `client.cpp:365` |
| 5 | Channel relations | CHANNELGROUP_RELATION 390 (9), CHANNEL_RELATION 395 (21) | `proto.h:235-236`; `client.cpp:367` |
| 6 | Channel states | CHANNEL_STATE_PACK 408 (26); gated off below 26 | `proto.h:240`; `client_channel_state_remote_updater.cpp:35-38`; `client_channels_state.cpp:40-41` |

- Channel value packs (400 / 401 B, 15) and extended value packs (405) are sent from the channel and group updaters,
  not from the list above (`clientchannels.cpp:271-281`, `clientchannelgroups.cpp:212-217`). For a value-pack and state-pack
  mapping see the srpc-live-data category.
- Pack items carry an end-of-list flag (`EOL`) on the last item (`clientchannels.cpp:231-235`), and `total_left` counts what is left.
- Continuation: the client library calls CS `GET_NEXT` (180) after a location pack and after each list entry marked for it
  (`supla-client/src/supla-client.c:216-256`; server handler `supla-server/src/client/call_handler/get_next.cpp`, which calls
  `remote_update_lists()`). So the server sends the next portion when asked. Confidence Medium: the flag is cleared at the start
  of each pass, and I did not trace every list path to prove that only GET_NEXT re-arms it.
- Apps: the Android and iOS apps are not checked here for GET_NEXT. The grep found the constant only (`SuplaConst.java:194`)
  and no call site in the Android or iOS app code (grep).

### 5.3 Later server pushes (for completeness)
- Events: `SC_CALL_EVENT` (190) through `supla_client::call_event` (`client.cpp:197-203`).
- Channel changes and list changes: pushed by the same iterate pass as above (`client.cpp:340-375`).

## 6. Error handling that ends a session

| Event | Where | Effect on the client |
| --- | --- | --- |
| Bad first tag | `proto.c:282-287` | Buffer dropped, DATA_ERROR. |
| Version outside [1, 28] | `proto.c:296-299` | Buffer dropped, VERSION_ERROR. |
| Data size above max | `proto.c:300-303` | Buffer dropped, DATA_ERROR. |
| Missing trailer | `proto.c:312-316` | Buffer dropped, DATA_ERROR. |
| DATA_ERROR returned by pop | `supla-common/srpc.c:366-376`, client copy identical | Logged; `srpc_iterate` returns FALSE. |
| VERSION_ERROR returned by pop | `supla-common/srpc.c:366-372`, client copy `supla-client/src/srpc.c:447-451` | `on_version_error` is NULL on the client (no assignment in `supla-client.c`), so it falls through and `srpc_iterate` returns FALSE. |
| `srpc_iterate` returns FALSE | `supla-client/src/supla-client.c:1511-1514` | `supla_client_disconnect`, returns 0. |

- Consequence: on a DATA_ERROR the client drops the connection (the M1 text stopped at "buffer dropped"). The client's own log line
  `DATA ERROR!` at `supla-client/src/supla-client.c:1204` is a different branch (a parse result on a received call), so it does
  not show that the connection stays up. Confidence Medium-high (branch structure read from the code, not run).
- The buffer is dropped as a whole (`sproto_shrink_in_buffer(..., data_size)`), so there is no resync to the next tag. A
  Dart client that wants to survive a bad frame must close the connection anyway.

## 7. Check of the M1 finding (`core-protocol-framing.md`)

| # | M1 claim | Status | Evidence and note |
| --- | --- | --- | --- |
| C1 | Header 18 bytes, tag `SUPLA`, version, rr_id, call_id, data_size, data (`proto.h:692-701`) | Confirmed | Section 2.1 above. Field name `call_id` confirmed; the how-protocol-works.md name `call_type` is wrong. |
| C2 | Outgoing trailer and incoming trailer check (`proto.c:170-176`, `:312-316`) | Confirmed | Section 2.1, 2.3. |
| C3 | Version 28, MIN 1 (`proto.h:122-123`) and rejection outside range (`proto.c:296-299`) | Confirmed | Section 3.1. |
| C4 | VERSIONERROR reply (call 30) with its version (`connection.cpp:82-91`, `srpc.c:1971-1978`) and client handling at `supla-client.c:797-800` and `:110-112` | Incomplete / likely wrong | The reply is sent with the incoming, out-of-range version byte (`srpc.c:1880-1896`: `sdp.version = *version`, and `connection.cpp:86` passes the peer's version). A client using the same receive code then sees VERSION_ERROR at pop (`srpc.c:366-376`), not call 30. Because `on_version_error` is NULL in the client (`supla-client.c`), it disconnects. So `supla-client.c:797-800` is not reached for the server's own reply. The Android version-adoption path (`SuplaClient.java:902-918`) therefore depends on the prebuilt library, which is not in the repo. Confidence Medium. |
| C5 | TLS server range 1.0-1.3, security level 0 (`supla-socket.c:278-281`) | Confirmed | Section 1.2. The client has no such settings (M1 implied both; now stated). |
| C6 | Client TLS: no peer verification, no hostname check (`supla-socket.c:195-205`, `:676-700`) | Confirmed | Section 1.3. Adds: no SNI, no min or max version. |
| C7 | Connect and registration timers: 10 s register, 120 s activity, 10..240 s clamp (`connection.cpp:49,54,355-364`, `set_activity_timeout.cpp:31-32`) | Confirmed | Section 4.2-4.3. |
| C8 | Client library ports and defaults (`supla-client.c:1211-1213`) | Confirmed | Section 1.1. |
| C9 | "Client may request a timeout with 210" | Confirmed, with note | No client in the repo sends it (section 4.2). |
| C10 | "Server responds to registration with version and version_min" (`abstract_register_client.cpp:88-94`) | Confirmed, incomplete | Same fields in the C, B and base forms (`:105-111`, `:122-128`, `:139-145`). Only the D form is cited by M1. |
| C11 | DATA_ERROR "buffer dropped" | Incomplete | M1 omitted the session consequence (section 6): `srpc_iterate` returns FALSE and the client disconnects. |
| A1 | Added: client ping schedule (`supla-client.c:1477-1492`) | New | Section 4.1. |
| A2 | Added: connect timeout 5 s in both apps, no handshake timeout | New | Section 1.1, 4.4. |
| A3 | Added: what the server sends after registration, with version gates | New | Section 5. |
| A4 | Added: max data size 10240 on non-embedded builds, sender refuses larger | New | Section 2.2. |
| A5 | Added: client-library copies (`srpc.c`, `proto.c`, `supla-socket.c`) are identical to common | New | Header note. |

M1 items verified as wrong or stale (from its Section 6 contradictions) are still correct in this pass: the `call_type` name, the
undocumented `CSD_`/`SCD_`/`DSC_` prefixes (`proto.h:252`, `:267`, `:253`), and the missing trailer in the documentation.

## 8. Open questions and gaps (for the design phase or other categories)

1. Which TLS stack and verification do the shipped apps use? The prebuilt `libsuplaclient` (Android) and the xcframework (iOS) are
   not in the repo. Needs a binary check, or the Android/iOS category. Confidence of "no verification" for the apps: Low.
2. Does the server really reply to a version error with the out-of-range version byte? Code reading says yes (C4). A live probe would
   settle it but is out of scope (no live connection in this research).
3. Does GET_NEXT alone re-arm the list push (C-section 5.2)? Confirmed for the client library; the apps' use is not checked.
4. Handshake timeout: the library sets none. A Dart client can wrap `SecureSocket.connect` with its own timeout. Dart API facts are not
   verified here (no network); they belong to the testing-dart category.
5. The client sends its version in every header, so the Dart client must pick 28 (or the server's lower version) explicitly; no
   handshake call exists before registration. Decide whether to send 28 always or follow Android's fallback.
6. Server-side limits the Dart client must respect: 10240-byte data max, 10 s to register, 120 s inactivity (ping at 110 s).
7. `how-protocol-works.md` was not re-read in this pass; M1 items from it are carried, not re-verified.

## Rejected Information

| # | Information | Source | Rejection Reason | Re-include If |
| --- | --- | --- | --- | --- |
| 1 | Android ESP wizard certificate messages (`wizard_result_certificate_*`, pin mismatch) | `supla-android/app/src/main/res/values*/strings.xml`, `EspCustomRootCaProvider.kt` | HTTPS device-setup flow for ESP, not SRPC | Device-setup over HTTPS becomes part of M5 |
| 2 | Cloud internal text command session to supla-server (`SuplaServerReal.php` command/fread) | `supla-cloud/src/Supla/SuplaServerReal.php:62-80` | Server-to-server text protocol, not SRPC; only the TLS-no-verify fact is kept (section 1.5) | Cloud-to-server protocol becomes a research topic |
| 3 | Device-only call types 60-76, 100-120, 460-685, 700, 1100-1110 | `supla-common/proto.h:188-210`, `:276-281` | Device side, M11 scope | Device protocol research |
| 4 | AVR/ESP8266 packet size and `long` integer width | `proto.h:44`, `:129-137`, `proto_check.cpp:326-340` | Embedded device builds; not used by a client | Rust device or embedded client work |
| 5 | Server ACL and call-handler registration details | `supla-server/src/conn/call_handler/*.cpp` | Covered by login and live-data categories | Login or live-data gatherers need handler details |
| 6 | Supla server tests (`SrpcTest.cpp` ping and version cases) | `supla-common/test/SrpcTest.cpp:408-962` | Test infrastructure; relevant to the testing-dart category | Test strategy for the fake server |
| 7 | Android `SuplaClient` cloud sign-in and autodiscover code | `SuplaClient.java:1429-1438` | REST / login, not wire | srpc-login category |
| 8 | `supla-server/src/date/*` (time zone library) | `supla-server/src/date` | Third-party time code | Scheduling research |

## Actor Relevance

None. The research plan lists no actors ("No actors identified: research is actor-agnostic"), so this section is omitted.

## Confidence

- High: header layout, constants, call numbers and their version gates, port defaults, absence of client-side verification in the
  C library, server timers and clamp, list send order.
- Medium-high: DATA_ERROR and VERSION_ERROR consequences (branch structure read by hand), handshake has no timeout.
- Medium: VERSIONERROR reply behaviour (C4), GET_NEXT re-arming, the client's default TLS minimum (OpenSSL defaults, not checked).
- Low: what the shipped apps verify (not in repo).
