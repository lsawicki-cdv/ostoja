# core: client registration, authorisation, one-shot calls and live updates

Source: `/home/lsawicki/Projects/CDV/supla/supla-core` (commit `8cd3bbff3`). Citations are repo-relative `path:line`.
Category: core-protocol (local-only). Answers RQ2 (SRPC side): client registration flow, access IDs, e-mail registration, live updates.

## Summary

- Four client registration variants exist on the wire: `REGISTER_CLIENT` (A, call 80), `_B` (AccessID + password, call 85, v>=6), `_C` (Email + AuthKey, call 86, v>=7), `_D` (Email + AuthKey + optional Password, call 87, v>=12). The client library selects the newest allowed variant; e-mail variants are chosen whenever an e-mail is configured (`supla-client/src/supla-client.c:1355-1475`).
- The server checks the client's GUID and AuthKey against the user found by e-mail (`supla-server/src/conn/call_handler/abstract_register_object.cpp:42-89`). For a GUID that is not yet registered, the AuthKey is NOT checked: the object is authorised as soon as the e-mail resolves to a user (`abstract_register_object.cpp:59-63`, comment: "When client/device not exists then is authorized").
- Access IDs: the server creates an access ID automatically for the first client of an account on e-mail registration, or when a superuser password is supplied (`supla-server/src/client/call_handler/abstract_register_client.cpp:209-227`). Access ID is the group of channels/locations a client may see; `_B` registration requires it explicitly.
- Registration failure codes and success are returned in `TSC_SuplaRegisterClientResult_D` (`supla-common/proto.h:1836`); on success the server pushes location, channel, group, relation, scene and value lists (`abstract_register_client.cpp:156-158` triggers `remote_update_lists`).
- One-shot calls exist (`EXECUTE_ACTION_WITH_AUTH` 1010, `GET_CHANNEL_VALUE_WITH_AUTH` 1030, `REGISTER_PN_CLIENT_TOKEN` 1120) that authenticate with `TCS_ClientAuthorizationDetails` and do not keep a registered session (`supla-client/src/suplasinglecall.cpp:206-270`; `supla-server/src/client/call_handler/abstract_register_client.cpp:429-462`).
- OAuth token issuance over SRPC (`OAUTH_TOKEN_REQUEST` 340 -> 350): the returned token string embeds base64 of the cloud's own URL after a dot, which is how a client learns which REST host issued it (`supla-server/src/client/client_dao.cpp:137-180`, `supla-server/src/svrcfg.c:184-195`).
- Live data after registration: value packs (400/401), extended values (405), channel state (408), channel packs (160-363), scene state (910), events (190), action results (1020), config results (1210/1250). Pushed by the server; the client calls `GET_NEXT` (180) to force a refresh (`supla-server/src/client/client.cpp:177-194`).
- Client-to-server writes: `SET_VALUE` 410 (channel or group), `EXECUTE_ACTION` 1000 (channel, channel group, or scene, with `TCS_Action` parameters), legacy `CHANNEL_SET_VALUE` 200/205, and configuration calls 520-1240.

## 1. Client registration variants

### 1.1 Structs (client -> server)
- `TCS_SuplaRegisterClient` (A): `AccessID`, `AccessIDpwd[33]`, `GUID[16]`, `Name[201]`, `SoftVer[21]` (`supla-common/proto.h:1730-1739`).
- `TCS_SuplaRegisterClient_B`: A + `ServerName[65]` (`proto.h:1741-1752`).
- `TCS_SuplaRegisterClient_C`: `Email[256]`, `AuthKey[16]`, `GUID`, `Name`, `SoftVer`, `ServerName` (`proto.h:1754-1765`).
- `TCS_SuplaRegisterClient_D`: C + `Password[64]` ("Optional") (`proto.h:1767-1779`).
- Sizes: `SUPLA_EMAIL_MAXSIZE 256`, `SUPLA_PASSWORD_MAXSIZE 64`, `SUPLA_AUTHKEY_SIZE 16`, `SUPLA_GUID_SIZE 16`, `SUPLA_ACCESSID_PWD_MAXSIZE 33`, `SUPLA_CLIENT_NAME_MAXSIZE 201`, `SUPLA_SERVER_NAME_MAXSIZE 65` (`supla-common/proto.h:140-158`, `:369`, `:147`).

### 1.2 Client library selection
- `supla-client/src/supla-client.c:1362`: if `cfg.Email` is set and `REGISTER_CLIENT_D` is allowed by the negotiated version -> `_D` (`srpc_cs_async_registerclient_d`, `:1391`), with `Email`, `Password`, `AuthKey`, `GUID`, `Name`, `SoftVer`, and `ServerName = cfg.host` (`:1374-1390`).
- `:1393`: Email set and `_C` allowed -> `_C` (`:1419`).
- `:1421`: `_B` allowed -> AccessID + `AccessIDpwd` + GUID (`:1426-1448`).
- `:1450`: `_A` allowed -> legacy (`:1472-1473`).
- So a client that has an e-mail configured never uses AccessID, and the `ServerName` it sends is the host it connected to (`supla-client.c:1376`, `:1385`), which the server never reads (see core-device-registration-switchover.md, Section 4).

### 1.3 Server dispatch
- `supla-server/src/client/call_handler/register_client_a.cpp`, `_b`, `_c`, `_d`: each converts its struct to the internal form and calls `supla_register_client::register_client` (for example `register_client_d.cpp:45-65`).
- The first call on a fresh connection is tried against device handlers, then client handlers (`supla-server/src/conn/connection.cpp:310-328`); see Section 6.
- `supla_register_client::register_client` (`supla-server/src/client/call_handler/register_client.cpp:127-160`): if the connection is already registered it terminates (`:133-138`); otherwise delegates to `supla_abstract_register_client::register_client` (`abstract_register_client.cpp:289-427`).

## 2. Authorisation and registration sequence (server)

`supla_abstract_register_client::register_client` (`supla-server/src/client/call_handler/abstract_register_client.cpp:289-427`), in order:

1. Copy GUID/name/softver; for `_D` also AuthKey (`:317-327`). AccessID comes from `_B` (`:320`).
2. `is_valid_guid`: GUID must not be all zero (`supla-server/src/conn/call_handler/abstract_register_object.cpp:92-95`) -> `GUID_ERROR` 14 (`:329-332`).
3. `is_valid_authkey` for `_D`: AuthKey must not be all zero (`abstract_register_object.cpp:97-100`) -> `AUTHKEY_ERROR` 19 (`abstract_register_client.cpp:334-337`).
4. DB connect; if failing -> `TEMPORARILY_UNAVAILABLE` 4 (`:339-342`).
5. `pwd_is_set` = `_D` with a non-empty Password, and only when `restrict_to_authentication` is false (`:344-345`).
6. `client_auth()` (`:167-189`):
   - `_B`: `access_id_auth(AccessID, AccessIDpwd)` must succeed, else `BAD_CREDENTIALS` 5 (`:168-174`).
   - `_D`: `authkey_auth(GUID, Email, AuthKey)` must succeed, else `BAD_CREDENTIALS` (`:176-181`).
   - user id must be non-zero (`:183-186`).
7. Look up existing client by (user, GUID) (`client_dao->get_client_id`, `:353`), load enabled flag and access id (`:355-372`).
8. For a new client: `add_client()` (`:191-258`):
   - If `pwd_is_set`, superuser-authorise with Email+Password (`:192-195`).
   - Reject if client registration is disabled for the user (`:197-202`): `REGISTRATION_DISABLED` 17, or `BAD_CREDENTIALS` if a password was sent.
   - Reject if the user's client limit is reached (`:204-207`): `CLIENT_LIMITEXCEEDED` 12.
   - If no AccessID and this is an e-mail registration and the account has no clients yet (or superuser): create an access ID, preferring enabled+active, then enabled, then any (`:209-227`).
   - Insert client row (`client_dao->add_client`, `:229-231`); failure -> `TEMPORARILY_UNAVAILABLE` (`:233-236`).
9. For an existing client: if disabled -> `CLIENT_DISABLED` 11 (`:393-395`); else update row (`update_client`, `:260-287`, called at `:396-398`).
10. Commit (`:401-404`). Then checks in this order: `access_id == 0` -> `BAD_CREDENTIALS` if a password was given, else `ACCESSID_NOT_ASSIGNED` 18 (`:406-410`); access ID disabled -> `ACCESSID_DISABLED` 9 (`:412-415`); access ID inactive -> `INACTIVE` 31 (`:417-420`).
11. Success: `on_registraction_success` (`register_client.cpp:75-88`) sets id/GUID/AuthKey/name/access id, loads the user, loads config (locations, channels, groups, scenes, relations, channel state), marks registered, and adds the client to the user's live list. Then `send_result(TRUE)` (`abstract_register_client.cpp:422-426`).

### 2.1 Authentication-only path (no session)
- `supla_abstract_register_client::authenticate` (`abstract_register_client.cpp:429-462`) sets `restrict_to_authentication` and `dont_send_result`, so no new client row is created (`:379-383`, `CLIENT_NOT_EXISTS` 36 if the client is unknown) and no result is sent.
- Used by the one-shot calls below, and by PN token registration (`supla-server/src/client/call_handler/register_pn_client_token.cpp:59-70`).

### 2.2 E-mail + AuthKey authorisation (the core of `_C` and `_D`)
`supla-server/src/conn/call_handler/abstract_register_object.cpp:42-89` (`authkey_auth`), via the global cache (`supla-server/src/conn/authkey_cache.cpp:81-125`):
- Look up user by e-mail (`get_user_id_by_email`); unknown e-mail -> reject (`abstract_register_object.cpp:50-53`).
- Look up object id for (user, GUID). If none, the object is authorised: `*user_id = _user_id; return true` (`:59-63`). The source comment reads: "Yes. When client/device not exists then is authorized". No AuthKey check happens in this branch.
- If the existing object has a NULL stored hash, it is authorised with no key check (`:72-75`).
- Otherwise the AuthKey is converted to hex (`st_authkey2hex`) and checked with bcrypt against the stored hash (`:77-88`).
- Storage: the AuthKey is stored as a bcrypt hash of its hex form, computed by `st_get_authkey_hash_hex` (`supla-server/src/client/client_dao.cpp:453-503`; `supla-common/tools.c:649-660`). bcrypt is called with `rounds = 4` (`supla-common/tools.c:657`; signature `supla-common/tools.h:82`). Low cost factor; not a finding of exploitability, only a fact about the parameter.
- Cache: results are cached by (lower-case e-mail, GUID, AuthKey) with a configurable size limit, default-set via `CFG_LIMIT_AUTHKEY_AUTH_CACHE_SIZE` (`supla-server/src/conn/authkey_cache.cpp:81-125`; `supla-server/src/svrcfg.c:164`). Cache entries hold the raw AuthKey bytes in memory (`authkey_cache.cpp:111`).

Consequence (evidence-based, not a recommendation): for a GUID that the account does not yet have, e-mail alone authorises a new client or device registration. The AuthKey is stored at that moment and becomes the required secret for later logins.

### 2.3 AccessID + password path (`_B`)
- `client_dao->access_id_auth(access_id, AccessIDpwd, ...)` (`abstract_register_client.cpp:167-174`). The access-ID password is checked in `supla-server/src/client/client_dao.cpp:45-83`.
- `_B` cannot create access IDs, and `pwd_is_set` is never true for `_B` (`abstract_register_client.cpp:344-345`), so the superuser / auto-create paths are e-mail-only.

### 2.4 Superuser password (`_D` Password)
- If `_D` carries a Password, the server calls `superuser_authorize(user, Email, Password)` (`abstract_register_client.cpp:192-195`, `:262-265`; implementation `supla-server/src/client/client.cpp:204`). Used to enable registration or to create an access ID when none exists.
- Superuser status is revoked after each result (`abstract_register_client.cpp:69`).

## 3. Result message and what follows

- Result struct: `TSC_SuplaRegisterClientResult_D` (`supla-common/proto.h:1822-1836`): `result_code`, `ClientID`, `LocationCount`, `ChannelCount`, `ChannelGroupCount`, `SceneCount`, `Flags`, `activity_timeout`, `version`, `version_min`, `serverUnixTimestamp`. The server sends the `_D` form for protocol >= 19, `_C` for >= 17, `_B` for >= 9, and the base form otherwise (`abstract_register_client.cpp:88-153`).
- `ClientID`, counts and timestamp are filled only on success (`:96-102`). No AccessID is returned in the result.
- After a TRUE result: `remote_update_lists()` (`:156-158`) queues all lists for the client.
- After a failure: the server sleeps `hold_time_on_failure_usec` (default 2 000 000 us = 2 s, `supla-server/src/conn/call_handler/abstract_register_object.cpp:37`, `abstract_register_client.cpp:162-164`). Relevant for client retry design.

### 3.1 Lists sent to a registered client (server -> client)
Sent via the client's remote update queue (`supla-server/src/client/clientchannels.cpp:239-290`, `client.cpp:169-183`). Packet type depends on protocol version:

| Data | Calls (version gate) | Ref |
| --- | --- | --- |
| Locations | `SC_CALL_LOCATIONPACK_UPDATE` 140 | `supla-common/proto.h:213`; `supla-server/src/client/clientlocation.cpp` |
| Channels (full) | `CHANNELPACK_UPDATE` 160 / `_B` 360 (>=8) / `_C` 361 (>=10) / `_D` 362 (>=15) / `_E` 363 (>=23) | `clientchannels.cpp:239-290` |
| Channel values | `CHANNELVALUE_PACK_UPDATE` 400 (>=9) / `_B` 401 (>=15); single `CHANNEL_VALUE_UPDATE` 170 for <9 | `clientchannels.cpp:239-290` |
| Extended values | `CHANNELEXTENDEDVALUE_PACK_UPDATE` 405 (>=10) | `clientchannels.cpp:239-290`; `proto.h:239` |
| Channel state | `CHANNEL_STATE_PACK_UPDATE` 408 (>=26) | `supla-server/src/client/client_channel_state_remote_updater.cpp:95`; `proto.h:240` |
| Channel groups | `CHANNELGROUP_PACK_UPDATE` 380 / `_B` 381 (>=10); relations 390 / 395 (>=21) | `proto.h:233-236`; `supla-server/src/client/clientchannelgroups.cpp:212-217` |
| Scenes | `SCENE_PACK_UPDATE` 900; `SCENE_STATE_PACK_UPDATE` 910 (>=18) | `proto.h:285-286`; `supla-server/src/client/client_scene_remote_updater.cpp` |
| Events | `SC_CALL_EVENT` 190 | `supla-server/src/client/client.cpp:196-201` |

The client requests the next batch with `CS_CALL_GET_NEXT` 180 (`supla-server/src/client/call_handler/get_next.cpp`; `client.cpp:194`).

### 3.2 Live value updates (device -> server -> client)
- Device sends `DS_CALL_DEVICE_CHANNEL_VALUE_CHANGED` 100/102/103 or `_EXTENDEDVALUE_CHANGED` 105 (`supla-common/proto.h:205-208`).
- Server: `supla_user::on_channel_value_changed` (`supla-server/src/user/user.cpp:626-`) -> `supla_client::on_channel_value_changed` for each client (`client.cpp:169-175`) -> `supla_client_channels::on_channel_value_changed` (`clientchannels.cpp:292-297`) -> queued and sent as value packs (400/401) or extended pack (405).
- Value size: `SUPLA_CHANNELVALUE_SIZE 8` (`supla-common/proto.h:375`); value struct `TSuplaChannelValue_B` (`proto.h:1277`), value pack `TSC_SuplaChannelValuePack_B` with `SUPLA_CHANNELVALUE_PACK_MAXCOUNT 20` items (`proto.h:163`, `:1304`).
- Conditions on sending: the update is only sent to clients whose registration completed; `supla_client::on_channel_value_changed` also updates channel-group values (`client.cpp:169-175`).

### 3.3 Client-to-server value writes
- `SET_VALUE` 410 (`supla-common/proto.h:241`, `TCS_SuplaNewValue` at `:1850-1855`): handler `supla-server/src/client/call_handler/set_value.cpp:39-66`. For `SUPLA_TARGET_CHANNEL` (0), the server verifies the channel belongs to the client's device set and calls `supla_user::set_device_channel_value` (`supla-server/src/user/user.cpp:608-624`), which emits an HTTP-state event hook and forwards to the device channel (`supla-server/src/device/devicechannels.cpp:537-545`). For `SUPLA_TARGET_GROUP` (1) it checks group existence first (`set_value.cpp:50-66`).
- `EXECUTE_ACTION` 1000 (`supla-common/proto.h:287`, `TCS_Action` at `:1686-1692`): `supla-server/src/client/call_handler/abstract_execute_action.cpp:48-120`. The `ActionId` set is in `proto.h:1619-1652`; subject types (channel, channel group, scene, schedule) at `proto.h:1613-1617`. Result: `TSC_ActionExecutionResult` 1020 (`proto.h:1708-1713`, `abstract_execute_action.cpp:37-46`).
- Device-side result of a write: `DS_CALL_CHANNEL_SET_VALUE_RESULT` 120 (`proto.h:211`), handled in `supla-server/src/device/call_handler/channel_set_value_result.cpp:55-133`, which generates a `TSC_SuplaEvent` (see Section 3.4).

### 3.4 Events
- Event IDs (`supla-common/proto.h:553-569`): `CONTROLLINGTHEGATEWAYLOCK` 10, `CONTROLLINGTHEGATE` 20, `GARAGEDOOR` 30, `DOORLOCK` 40, `ROLLERSHUTTER` 50, `TERRACE_AWNING` 51, `CURTAIN` 52, `PROJECTOR_SCREEN` 53, `ROLLER_GARAGE_DOOR` 54, `ROOFWINDOW` 55, `FACADEBLIND` 56, `VERTICAL_BLIND` 57, `POWERONOFF` 60, `LIGHTONOFF` 70, `STAIRCASETIMERONOFF` 80, `VALVEOPENCLOSE` 90, `SET_BRIDGE_VALUE_FAILED` 100.
- Generation: after a device confirms a write with `Success == 1` (or bridge failure), the server builds the event from the channel function (`channel_set_value_result.cpp:55-133`). The event is broadcast to all of the user's connected clients (`supla-server/src/user/userclients.cpp:87-89`; `supla-server/src/client/client.cpp:196-201`). `SET_BRIDGE_VALUE_FAILED` is sent only to the sender (`client.cpp:197-198`).

## 4. One-shot (single-call) API

`supla-client/src/suplasinglecall.cpp` opens a fresh TLS connection to `auth_details.ServerName` on port 2016 (`:95-99`), sends one call, waits up to `RESPONSE_TIMEOUT_USEC` and closes (`:148-200`).
- `execute_action` -> `EXECUTE_ACTION_WITH_AUTH` 1010, waits for `ACTION_EXECUTION_RESULT` 1020 with matching ActionId/SubjectType/SubjectId (`suplasinglecall.cpp:206-232`).
- `register_pn_client_token` -> `REGISTER_PN_CLIENT_TOKEN` 1120, waits for 1121 (`:234-256`).
- `get_channel_value` -> `GET_CHANNEL_VALUE_WITH_AUTH` 1030, waits for 1040 (`:257-`).
- Auth details struct `TCS_ClientAuthorizationDetails` (`supla-common/proto.h:1694-1701`): AccessID+AccessIDpwd, or Email+AuthKey+GUID; plus `ServerName`. The server path uses `authenticate` (Section 2.1) so no session is created.
- Server check: these handlers call the client-side `is_registered()` guard first (`supla-server/src/client/call_handler/execute_action_with_auth.cpp:46`, `get_channel_value_with_auth.cpp:46`).

This is the only SRPC surface that is usable without holding a persistent session. A stateless one-shot path can therefore be implemented against the same server without the live-update stream.

## 5. OAuth token over SRPC

- Client sends `OAUTH_TOKEN_REQUEST` 340 (`supla-common/proto.h:227`); server answers `OAUTH_TOKEN_REQUEST_RESULT` 350 with `TSC_OAuthTokenRequestResult` (`proto.h:1896-1906`) (`supla-server/src/client/call_handler/oauth_token_request.cpp:41-67`).
- Preconditions: the client must hold an access ID (`oauth_token_request.cpp:46-47`), otherwise `SUPLA_OAUTH_RESULTCODE_ERROR`.
- Token: `Token = <86 random alpha chars> + "." + base64(OAUTH URL)`, where the URL is `https://<gethostname()>` unless configured (`supla-server/src/client/client_dao.cpp:169-175`; `supla-server/src/svrcfg.c:90-98`; constants `supla-server/src/svrcfg.h:28-29`). `CFG_OAUTH_URL_MAXSIZE 96`, `CFG_OAUTH_TOKEN_SIZE 86`.
- Lifetime: `CFG_OAUTH_TOKEN_LIFETIME` default 300 seconds (`svrcfg.c:99-100`; `client_dao.cpp:176`). Token inserted via stored procedure `supla_oauth_add_token_for_app` (`client_dao.cpp:177-186`) into the shared MariaDB schema (`supla_oauth_access_tokens`, `sql/TestDatabaseStructureAndData.sql`).
- Client identification: one row with `type = 2` in `supla_oauth_clients` is used as the app client (`client_dao.cpp:119-130`). The proc is created on demand (`:91-117`).
- Consequence: a client that obtains a token learns the issuing cloud's URL from the token suffix; no separate discovery message is involved in the SRPC path.

## 6. Connection-object dispatch (why the first call matters)

`supla-server/src/conn/connection.cpp:290-335`:
1. If an object (device or client) already exists, the call goes to its handler collection (`:296-305`).
2. If no object exists and the call's version is below the server's, the connection adopts the caller's version (`:316-319`).
3. Otherwise the server tries device handlers first (`:312-317`), then client handlers (`:320-326`). If neither accepts the call, `catch_unhandled_call` (`:328`).
4. Until an object is registered, the connection is killed after 10 s (`:355-364`, constant `:49`).

Practical reading: the first frame of a client session is a registration call; a client that sends any other first call is rejected.

## 7. Push-notification token registration (client side)

- `CS_CALL_REGISTER_PN_CLIENT_TOKEN` 1120 (`supla-common/proto.h:296`), handler `supla-server/src/client/call_handler/register_pn_client_token.cpp:45-100`.
- If the connection is not registered, it authenticates via `Auth` (`:59-70`); failure -> `UNAUTHORIZED` 22.
- Token and metadata are stored on the `supla_client` row (`push_token`, `push_token_update_time`, `platform`, `app_id`, `devel_env`, `profile_name`, `protocol_version`) (`supla-server/src/push/pn_recipient_dao.cpp:167-176`, `:196-205`).
- A recipient is eligible only if `push_token_update_time` is less than 2 months old (`pn_recipient_dao.cpp:174`, `:203`) and the access ID is enabled and active (`:172-173`, `:201-202`).
- Platform constants: `platform_push_ios = 1`, `platform_push_android = 2` (`supla-server/src/http/remote_gateway_access_token.h:25-29`). In SQL the platform column is 1 or 2 (`pn_recipient_dao.cpp:175`).

## 8. Gaps and unknowns (core-only)

- Whether the mobile apps verify the server certificate: outside this repo. Not checked here.
- How the cloud (PHP) assigns and rotates the AuthKey value for a client: the client sends a locally generated AuthKey (client side not in core); no core code generates it. Only the storage and check are in core.
- Client-side AuthKey generation in the apps: out of scope for core-protocol.
- `supla_client` table column for AuthKey: stored as bcrypt hash (see 2.2), column name not checked here (`sql/TestDatabaseStructureAndData.sql`, `supla_client`, `auth_key varchar(64)`).

## Declarative Conclusions

| # | Claim | Speaker | Timestamp | Supporting Reasons (quoted) | Unsupported? |
| --- | --- | --- | --- | --- | --- |
| 1 | `[DECLARATIVE: supla-server/src/conn/call_handler/abstract_register_object.cpp:59-60]` "Yes. When client/device not exists then is authorized" | source comment (unnamed author) | file in commit `8cd3bbff3` (2026-06-20) | None given beyond the comment itself. | Yes. Stated without justification. It makes the AuthKey unverified on first registration of a GUID, which affects the e-mail-authorisation finding in Section 2.2. |
| 2 | `[DECLARATIVE: supla-server/src/conn/call_handler/abstract_register_object.cpp:72-73]` "Yes. When is null then is authorized" | source comment | same | None given. | Yes. A NULL stored hash bypasses AuthKey check. Stated without justification. |
| 3 | `[DECLARATIVE: supla-server/src/conn/authkey_cache.cpp:86-88]` "The cache is designed to reduce the number of queries to the database, in particular the number of calls to the function st_bcrypt_check, which consumes CPU resources" | source comment | same | Given: reduces DB queries and CPU cost of bcrypt. | No. Consistent with code (cache lookup before DB and bcrypt, `authkey_cache.cpp:97-125`). |
| 5 | `[DECLARATIVE: supla-common/proto.h:1771]` "// Optional - UTF8" on `TCS_SuplaRegisterClient_D::Password` | proto.h comment | same | None given. | No. Consistent with code: `pwd_is_set` depends on Password being non-empty (`abstract_register_client.cpp:344-345`). |

## Rejected Information

| # | Information | Source | Rejection Reason | Re-include If |
| --- | --- | --- | --- | --- |
| 1 | Channel-function and channel-type enumerations (`SUPLA_CHANNELFNC_*`, `SUPLA_CHANNELTYPE_*`) used by `channel_set_value_result.cpp:63-130` and `mqtt_channel_message_provider.cpp:48-173` | supla-common/proto.h, supla-server | Belongs to RQ1 feature inventory (android-app, ios-app and cloud-rest categories) | Feature inventory needs core-side function list |
| 2 | MQTT topic composition and Home Assistant discovery payloads (`supla-server/src/mqtt/mqtt_channel_message_provider.cpp:838-1453`) | supla-server/src/mqtt | Integration with third-party HA; not a client protocol. Summary of MQTT transport is in core-server-components.md | RQ2 asks for MQTT as a realtime path for a Flutter client |
| 3 | Alexa and Google Home client code (`supla-server/src/amazon/*`, `supla-server/src/google/*`) | supla-server | Voice-assistant bridges; not part of the mobile-client backend surface | RQ1 requires voice-assistant features |
| 4 | Action-trigger and value-based trigger handling (`supla-server/src/device/call_handler/action_trigger.cpp`, `supla_value_based_trigger` table) | supla-server, sql | Automation engine; belongs to RQ1 scenes/schedules inventory | Feature inventory includes automations |
| 5 | Channel config and calibration calls (520-1250 family, `SET_CHANNEL_CONFIG`, `CALCFG_*`) | supla-common/proto.h | Device configuration, not in first client surface | Parity roadmap includes device configuration screens |
| 6 | Superuser authorisation details beyond Section 2.4 | supla-server/src/client/client.cpp | Admin path; only the registration effect is needed | Operator tooling in scope |
| 7 | Test SQL data (`sql/TestDatabaseStructureAndData.sql` row data, `sql/*.sql` scenarios) | sql/ | Test fixtures | RQ6 test fixture design |

## Actor Relevance

| Actor | Relevance | Key Takeaway |
| --- | --- | --- |
| Mobile client | High | Registration needs e-mail + AuthKey (new) or access ID (legacy). A first Flutter client on e-mail must generate and persist a 16-byte AuthKey and a GUID before its first call. |
| Supla Cloud (server) | High | The server, not the cloud REST layer, decides who is registered and which lists are sent. The first-registration path accepts any AuthKey for an unknown GUID once the e-mail resolves. |
| Device/gateway | Low | Clients do not share the device registration path; see device file. |
| Engineer (operator) | Medium | Access IDs and registration-enabled flags are server-side switches; a single-user self-hosted account must keep client registration enabled and at least one access ID. |

## Confidence
- High: variant selection, server check order, result codes, token format, list and event senders (direct reads with line numbers).
- Medium: the "first registration accepts any AuthKey" consequence, which follows from the comment and branch at `abstract_register_object.cpp:59-63` but was not exercised at runtime.
- Not verified: runtime behaviour; test suites in `supla-server/src/test/` were not run.
