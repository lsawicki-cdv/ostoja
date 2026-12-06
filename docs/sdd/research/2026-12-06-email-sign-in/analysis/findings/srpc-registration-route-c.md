# srpc-registration: route (c), e-mail registration and OAuth token over SRPC

Category: srpc-registration (web). Access date: 2026-12-06. Gatherer scope: RQ3 only; evidence, no design decisions.
Source read through the GitHub MCP tools (`get_file_contents`, `search_code`, `list_commits`), not via WebFetch digests.
No Supla server was contacted. GPL code is described, not copied (only struct, constant and call names are quoted).
No tokens, passwords, e-mails, hosts or ids appear here.

## Pinned commits (latest on the default branch `master` when read)

| Repo | SHA |
| --- | --- |
| SUPLA/supla-core | 18abf34ca321b3bdad247dc5a92500791fc07ef5 |
| SUPLA/supla-android | a206dd38a50d4772a1b45bae2a3793ef90b4695e |
| SUPLA/supla-ios | 05bd9617c42e41758346bb04f01a729a3f90ea74 |
| SUPLA/supla-cloud | 4e2bfb5b503078f32d36f062f49fec9c7019c7d5 |

Citations are `path@repo:line` where the file was saved and line-numbered locally (`proto.h`, `srpc.c`, `supla-client.c`),
otherwise `path` plus the function name (the MCP returned small files inline, without a line index; the SHA pins them).
The M1 research read supla-core at `8cd3bbff3`; this run is on a later commit, so M1 line numbers are not reused.

## Summary (headline for the design phase)

1. **Message flow confirmed.** TLS to port 2016, then (optionally GETVERSION), then `REGISTER_CLIENT_D` (call 87) with
   e-mail, optional password, AuthKey, GUID, name; result `REGISTER_CLIENT_RESULT_D` (call 96); then `OAUTH_TOKEN_REQUEST`
   (340) answered by `OAUTH_TOKEN_REQUEST_RESULT` (350).
2. **The password goes inside call 87**, not necessarily in a separate superuser call. A separate
   `SUPERUSER_AUTHORIZATION_REQUEST` (420, result 430) also exists. The password is only checked when the client cannot
   register otherwise (registration window closed, or access ID has to be assigned).
3. **The SRPC OAuth token is NOT a general REST token.** supla-cloud's stored procedure inserts it with scope
   `channels_r channels_files` and binds it to the client's access ID. It carries neither `channels_rw`, `channels_ea`
   nor `locations_r`. Ostoja needs all four (CLAUDE.md "Required token scopes"). This changes the M1 K2 claim.
4. **Lifetime** is a server config value, default 300 s in supla-core (`[OAUTH] access_token_lifetime`). There is no
   refresh token; the apps ask again over SRPC. The value on the hosted cloud is unknown.
5. **The native client library does not verify the server certificate** (no verify mode or host check in the OpenSSL
   client context). The Android app adds a custom trust manager only for the REST side.
6. All four repos are **GPL-2.0** (GitHub licence metadata); source headers in supla-core say `GPL-2.0-or-later`.

## F1. Transport: port, TLS, protocol version

- Default ports: plain 2015, TLS 2016; the client library defaults to TLS on 2016.
  Source: `supla-client/src/supla-client.c@supla-core:1210-1212` (`tcp_port = 2015`, `ssl_port = 2016`, `ssl_enabled = 1`);
  server defaults `supla-server/src/svrcfg.c` (`tcp_port` 2015, `ssl_port` 2016, `ssl_enabled` 1). Confidence: High.
- Server TLS context accepts TLS 1.0 up to 1.3 with OpenSSL security level 0. Source: `supla-common/supla-socket.c`
  `ssocket_server_init` (`SSL_CTX_set_min_proto_version(TLS1_VERSION)`, max `TLS1_3_VERSION`, `SSL_CTX_set_security_level(0)`).
  Client context uses `TLS_client_method()` (any version the local OpenSSL allows). Confidence: High.
- Protocol constants: `SUPLA_PROTO_VERSION 29`, `SUPLA_PROTO_VERSION_MIN 1` (`supla-common/proto.h@supla-core:106-107`).
  A packet whose header version is above the server's max or below its min is answered with `VERSIONERROR` (call 30) with
  `server_version_min`/`server_version` (`proto.c` `sproto_pop_in_sdp`, `srpc.c@supla-core:2022-2030`). Confidence: High.
- Minimum version per call (from the `// ver. >=` comments, `proto.h`): `REGISTER_CLIENT_D` 12, `REGISTER_CLIENT_RESULT_D` 19,
  `OAUTH_TOKEN_REQUEST`/`_RESULT` 10, `SUPERUSER_AUTHORIZATION_REQUEST`/`_RESULT` 10. A client announcing version >= 19 gets
  result D (`abstract_register_client.cpp` `send_result`: >=19 D, >=17 C, >=9 B, else base). So a client that speaks
  version 19 or newer reaches the whole flow; the library picks the newest allowed register call (`supla-client.c@supla-core:1355-1475`).
  Confidence: High.
- Certificate checks (native layer used by both apps): `ssocket_client_initctx` creates a plain `SSL_CTX` and
  `ssocket_client_connect` calls `SSL_connect`; the file contains no `SSL_CTX_set_verify`, no `SSL_get_verify_result`, no
  hostname check, and `ssocket_showcerts` only logs subject and issuer. Reading: the C client accepts any server
  certificate. Source: `supla-common/supla-socket.c@supla-core` (whole file read, functions `ssocket_client_initctx`,
  `ssocket_client_connect`). Confidence: Medium-High (absence of a call in one file; a wrapper in supla-android JNI or
  supla-ios could add a check, not read).
- REST side, Android: `SuplaCloudConfigHolder.trustManagers` returns null (system default trust) for hosts containing
  `.supla.org`; for any other host it installs a trust manager that checks the chain with the system trust only if the
  server sent more than one certificate (a single, self-signed certificate passes unchecked). Source:
  `app/src/main/java/org/supla/android/core/networking/suplacloud/SuplaCloudConfigHolder.kt@supla-android` (`trustManagers`).
  Confidence: High.

## F2. Packet framing (needed for a Dart client)

- Packet layout, little-endian host structs, no padding (`#pragma pack(1)`): 5-byte tag `SUPLA`, 1 byte version, 4 bytes
  `rr_id` (request/response id), 4 bytes `call_id`, 4 bytes `data_size`, then `data_size` bytes of payload, then the 5-byte
  tag `SUPLA` again as a trailer. Header is 18 bytes before the payload. Source: `proto.h@supla-core:698-705`
  (`TSuplaDataPacket`), `proto.c` (`sproto_tag`, `sproto_out_buffer_append`, `sproto_pop_in_sdp`). Confidence: High.
- Receiver rules: first 5 bytes must be the tag; version outside min..max gives `VERSION_ERROR`; `data_size` larger than
  the max data size gives `DATA_ERROR`; the trailer tag must follow the payload or the buffer is dropped (`sproto_pop_in_sdp`).
  Max payload `SUPLA_MAX_DATA_SIZE` 10240 on non-embedded builds (`proto.h@supla-core:121`); the in-buffer cap is 131072.
  Confidence: High.
- Byte order: no byte-swapping calls in `proto.c`/`srpc.c` for integers, so fields are the sender's native order
  (little-endian on every shipping platform). Not stated in a spec; inferred. Confidence: Medium.
- `rr_id` starts at 1 and is incremented per request, skipping 0 (`proto.c` `sproto_sdp_init`); the server echoes the id of
  the request in its result. Confidence: High for the increment; Medium for "echoed" (call handlers use `rd` ids; not traced).
- Strings are fixed-size NUL-terminated arrays: `SUPLA_EMAIL_MAXSIZE 256`, `SUPLA_PASSWORD_MAXSIZE 64`,
  `SUPLA_AUTHKEY_SIZE 16` (binary), `SUPLA_GUID_SIZE 16` (binary), `SUPLA_CLIENT_NAME_MAXSIZE 201`,
  `SUPLA_SOFTVER_MAXSIZE 21`, `SUPLA_SERVER_NAME_MAXSIZE 65`, `SUPLA_OAUTH_TOKEN_MAXSIZE 256` (`proto.h@supla-core:140-144,354,121`).
  Confidence: High.

## F3. Message sequence (call ids, structs)

| Step | Direction | Call (id, min ver) | Struct | Source |
| --- | --- | --- | --- | --- |
| 0 | C to S | `DCS_CALL_GETVERSION` (10), result `SDC_CALL_GETVERSION_RESULT` (20) | `TSDC_SuplaGetVersionResult` (version min, version, soft ver) | `proto.h@supla-core:181-210`, `srpc.c@supla-core:2010-2020` |
| 1 | C to S | `CS_CALL_REGISTER_CLIENT_D` (87, v12) | `TCS_SuplaRegisterClient_D`: Email, Password (optional), AuthKey, GUID, Name, SoftVer, ServerName | `proto.h@supla-core:1808-1821` |
| 2 | S to C | `SC_CALL_REGISTER_CLIENT_RESULT_D` (96, v19) | `TSC_SuplaRegisterClientResult_D`: result_code, ClientID, Location/Channel/ChannelGroup/Scene counts, Flags, activity_timeout, version, version_min, serverUnixTimestamp | `proto.h@supla-core:1862-1879` |
| 2b | S to C | on success the server then pushes location, channel, group, scene, value lists | not needed for the token | `abstract_register_client.cpp` `send_result` (calls `remote_update_lists`) |
| 3 (optional) | C to S | `CS_CALL_SUPERUSER_AUTHORIZATION_REQUEST` (420, v10), result `SC_CALL_SUPERUSER_AUTHORIZATION_RESULT` (430) | request: Email, Password; result: `Result` (`SUPLA_RESULTCODE_AUTHORIZED` 23 / `UNAUTHORIZED` 22 / `TEMPORARILY_UNAVAILABLE` 4) | `proto.h@supla-core:226-228,2200-2208`; `superuser_authorization_request.cpp` |
| 4 | C to S | `CS_CALL_OAUTH_TOKEN_REQUEST` (340, v10), no payload | none | `proto.h@supla-core:211`; `supla-client.c@supla-core:1647-1650` |
| 5 | S to C | `SC_CALL_OAUTH_TOKEN_REQUEST_RESULT` (350, v10) | `TSC_OAuthTokenRequestResult`: ResultCode (0 error, 1 success, 2 temporarily unavailable), then `TSC_OAuthToken`: `ExpiresIn` (seconds), `TokenSize` (with NUL), `Token` (up to 256 bytes) | `proto.h@supla-core:212,349-351,1938-1948` |

Confidence: High (all constants and struct names read at the pinned SHA).

Result codes seen on registration failure (`proto.h@supla-core:295-340`): 5 `BAD_CREDENTIALS`, 4 `TEMPORARILY_UNAVAILABLE`,
9 `ACCESSID_DISABLED`, 11 `CLIENT_DISABLED`, 12 `CLIENT_LIMITEXCEEDED`, 14 `GUID_ERROR`, 17 `REGISTRATION_DISABLED`,
18 `ACCESSID_NOT_ASSIGNED`, 19 `AUTHKEY_ERROR`, 31 `INACTIVE` (access ID outside its active period), 44 `MALFORMED_EMAIL`,
3 `TRUE`. Confidence: High.

## F4. Server-side registration logic (when the password is needed)

Source: `supla-server/src/client/call_handler/abstract_register_client.cpp` (`register_client`, `client_auth`, `add_client`,
`update_client`, `send_result`) and `supla-server/src/conn/call_handler/abstract_register_object.cpp` (`authkey_auth`).
Confidence: High (read in full).

- GUID must be non-zero (else `GUID_ERROR`); for variant D the AuthKey must be non-zero (else `AUTHKEY_ERROR`).
- Identification: the e-mail resolves to a user. If no client with this GUID exists for the user, the AuthKey is not
  checked ("when client/device not exists then is authorized"). If a client exists and its stored AuthKey hash is null,
  it is authorised; otherwise the AuthKey is checked against a bcrypt hash. Unknown e-mail gives `BAD_CREDENTIALS`.
- `pwd_is_set` is true when the Password field of call 87 is non-empty.
- New client (`add_client`): if a password was sent, the server runs the superuser authorisation with it first. Then, if the
  account's client registration window is closed (`supla_user.client_reg_enabled` must be a timestamp not in the past,
  `client_dao.cpp` `get_client_reg_enabled`) and the connection is not superuser-authorised, the result is
  `REGISTRATION_DISABLED` (no password) or `BAD_CREDENTIALS` (password sent but wrong). Then the client limit is checked
  (`CLIENT_LIMITEXCEEDED`).
- Access ID: when the client has none and uses variant D, the server assigns one automatically if it is the user's first
  client or the connection is superuser-authorised (enabled and active access ID preferred). Otherwise the result is
  `ACCESSID_NOT_ASSIGNED` (or `BAD_CREDENTIALS` if a password was sent).
- Existing client (same GUID): `CLIENT_DISABLED` if disabled in the web app; if the client has no access ID and a password
  was sent, the server superuser-authorises and assigns the first enabled, active access ID.
- After checks: `ACCESSID_DISABLED`, `INACTIVE`, then `TRUE`.
- Failures are slowed: the server sleeps 2 s (`hold_time_on_failure_usec = 2000000`) after a failed registration and after
  a failed superuser authorisation. Confidence: High.
- Superuser authorisation is dropped when the registration result is sent (`revoke_superuser_authorization()` in
  `send_result`), so a password sent in call 87 authorises that registration only. Confidence: High.

Reading for the "needs web-app approval first?" question: a brand-new GUID with no password needs the client registration
window to be open (web app switch, `client_reg_enabled`) or must be the account's first client; a GUID that sent the
password is authorised by the password itself and needs no window. After registration the client can be disabled in the
web app (`CLIENT_DISABLED`) and its access ID can be disabled or time-limited (`ACCESSID_DISABLED`, `INACTIVE`). The
window can also be set over SRPC (`CS_CALL_SET_REGISTRATION_ENABLED` 580, v12; `proto.h@supla-core:244`), not traced further.
Confidence: High for the server rules; Medium that the first-client rule applies to the hosted cloud unchanged.

Android supplies the password through a one-time value in the client config (`cfg.setPassword(oneTimePassword)` in
`app/src/main/java/org/supla/android/lib/SuplaClient.java@supla-android`) and has a `superUserAuthorizationRequest(email,
password)` entry. How the UI collects the password was not traced (line numbers not available). Confidence: Medium.

## F5. Token issuing in supla-core and supla-cloud (lifetime and scopes)

- supla-core, `oauth_token_request.cpp` `handle_call`: uses the registered client's access ID; if it is 0 the result is
  `ERROR`. Otherwise `supla_client_dao::oauth_get_token` runs. Confidence: High.
- `client_dao.cpp` `oauth_get_token`: token = random alphabetic string of `CFG_OAUTH_TOKEN_SIZE` characters, a `.`, and the
  base64 of the server's configured OAuth URL; `ExpiresIn` = config `access_token_lifetime`; the row is created with the
  stored procedure `supla_oauth_add_token_for_app(user_id, token, expires_at, access_id)`. It uses the OAuth client of
  `type = 2` (created on first use by `supla_oauth_add_client_for_app`). The token string's last `.`-segment is therefore
  the cloud URL in base64, which is the same trick `DecodeCloudAccount` uses for the PAT. Confidence: High.
- Default lifetime: `scfg_add_int_param(CFG_OAUTH_TOKEN_LIFETIME, "OAUTH", "access_token_lifetime", 300)` in
  `supla-server/src/svrcfg.c` (300 s); the OAuth URL defaults to `https://<hostname>`; both are overridable in
  `/etc/supla-server/supla.cfg`. The hosted cloud's real value is not in the repos. Confidence: High for the default,
  Low for the hosted value.
- Scopes and binding, supla-cloud: `migrations/mariadb/procedures/supla_oauth_add_token_for_app.sql@supla-cloud` inserts
  into `supla_oauth_access_tokens` with `scope = 'channels_r channels_files'` and the client's `access_id`, only if that
  access ID belongs to the user. The file's last commit is the 2026-04 "Move migrations to new directory". Confidence: High.
- What `channels_files` means: `DefaultController.php` lists it as "Download files from API (measurements history, user
  icons)". `SuplaOAuth2Authenticator.php` accepts a token from the URL or form body only if it has `channels_files`;
  header Bearer tokens get roles `ROLE_<SCOPE>` per scope. `UserIconController` and `ChannelMeasurementLogsController`
  (CSV) require `ROLE_CHANNELS_FILES`. Confidence: High.
- Token also carries the access ID (`REQUEST_ATTRIBUTE_ACCESS_ID` in `SuplaOAuth2Authenticator.php`), and the channel
  controllers check `accessIdContains` for some routes (seen in the CSV route). So the token sees only the access ID's
  channels. Confidence: Medium (checked on one route).
- Refresh: there is no refresh token in this flow. The apps ask again over SRPC. Each call creates a fresh random token;
  nothing in `oauth_get_token` revokes earlier ones (they expire by `expires_at`). Confidence: Medium (absence).
- Consequence for Ostoja's current needs (statement of fact, no decision): the app calls `GET /channels` with
  `include=location,state`, `PATCH /channels/{id}` and `PUT /channels/{id}` (CLAUDE.md "Supla Cloud facts"). The required
  scopes are `channels_r`, `channels_rw`, `channels_ea`, `locations_r`. The SRPC token has `channels_r` plus
  `channels_files` only, so by its scope alone it could not execute actions, edit captions or read locations. Whether the
  cloud also rejects `GET /channels?include=location` for a token without `locations_r` was not traced.
  Confidence: High for the stored scope; Medium for the route-level consequences.

## F6. How the Android and iOS apps use the token for REST

- Android: the token is held in `SuplaCloudConfigHolder.token` (type `SuplaOAuthToken`); the base URL is derived from the
  token's embedded URL. `SuplaCloudService.Provider.requireUrl` calls `oAuthTokenRequest()` over the live SRPC client and
  waits up to about 5 s (51 polls of 100 ms) for the token to arrive. `TokenAuthenticator` (OkHttp `Authenticator`) on a
  401 asks again over SRPC if the held token is not alive, polls the same way, and retries with
  `Authorization: Bearer <token>`. Sources: `SuplaCloudService.kt`, `SuplaCloudConfigHolder.kt`, `TokenAuthenticator.kt`
  (all under `app/src/main/java/org/supla/android/...@supla-android`). Confidence: High.
- iOS: `SuplaCloudConfigHolderImpl.requireToken` returns the held token if `isAlive()`, else calls `oAuthTokenRequest()` on
  the SRPC client and polls (up to 51 rounds of 100 ms, 1 round in tests) for a fresh token, else throws "Token could not
  by retrieved". `requireUrl` takes the URL from the token. Source: `SUPLA/Core/Networking/SuplaCloud/SuplaCloudConfigHolder.swift@supla-ios`.
  Confidence: High.
- Which REST routes the Android app calls with it (interface `SuplaCloudService`, API version 3): `GET
  /channels/{id}/measurement-logs` (all history types, params `order`, `limit`, `offset`, `afterTimestamp`,
  `beforeTimestamp`, `logsType`), `GET /integrations/ocr/{id}/...` (impulse counter photos), `GET /channels/{id}/`,
  `GET /user-icons?ids=&include=images`. No action execution, no channel list and no caption edit are done over REST in
  the app: those go over SRPC. Confidence: High (interface read in full).
- Both apps therefore treat the REST token as a short-lived, SRPC-refreshed credential for history, icons and photos.
  Confidence: High.

## F7. Finding the account's server from the e-mail (autodiscover)

- iOS: `GET https://autodiscover.supla.org/users/<url-encoded e-mail>` returns JSON with `email` and `server` (strings);
  the parse fails (`parseError`) if either is missing. Sources: `SUPLA/Repositories/SuplaCloudClientRepository.swift`
  (`usersUrl`, `users(email:)`) and `SUPLA/Model/CloudApi/Autodiscover.swift@supla-ios`. Confidence: High.
- The result `server` is the SRPC host to connect to (the Android/iOS "server address" field is filled from it), and the
  `ServerName` field of call 87 carries the host the client used. `UpdateServerHostNameUseCase.swift` exists in iOS and
  likely stores it; not read. Android's autodiscover code was not located (code search rate-limited). The cloud's own
  autodiscover endpoint implementation (supla-cloud or a separate service) is out of this category (see
  cloud-multiserver-terms). Confidence: High for the iOS request/response shape; Low for the Android side.
- supla-server has an `AUTODISCOVER` config section (statistics export), which suggests the server also talks to the
  autodiscover service; not traced (`svrcfg.c`). Confidence: Low.

## F8. What a Dart SRPC client would need (for roadmap M5) if only token acquisition is built

Derived from F1-F5; this lists the protocol surface only.

1. Framing: pack and unpack the 18-byte header and the `SUPLA` trailer; buffer partial reads; handle `VERSIONERROR` (30).
2. TLS: connect to host:2016 with TLS (certificate verification policy is a separate question; the reference library does none).
3. Optional `GETVERSION` (10/20) round trip; otherwise send the version in every header (use 19 or newer).
4. `REGISTER_CLIENT_D` (87): fill E-mail, Password (when needed), AuthKey (16 random bytes kept per install, together with the
   GUID, 16 random bytes), Name, SoftVer, ServerName; parse `REGISTER_CLIENT_RESULT_D` (96): only `result_code`,
   `version`, `version_min`, `activity_timeout` matter for token acquisition.
5. Handle the pushed list packets after success (they arrive unrequested; they can be read and discarded by call id, but
   the server keeps sending them) and keep-alive: `SET_ACTIVITY_TIMEOUT` (210/220) and `PING_SERVER` (40/50) exist; the
   server's `activity_timeout` is in the result. The server closes idle connections; exact timeout rule not traced.
6. Optional `SUPERUSER_AUTHORIZATION_REQUEST` (420/430) if the password is not sent in call 87.
7. `OAUTH_TOKEN_REQUEST` (340) and parse the 350 result: ResultCode, ExpiresIn, TokenSize, Token (NUL-terminated).
Not needed for a token-only client: channel/location/scene pack decoding, value updates, actions, device calls.
Confidence: Medium (derived; no running client was built or tested, and no server contacted).
Persisted state implied by the protocol: GUID and AuthKey per install (the server stores a bcrypt hash of the AuthKey and
the GUID as the client identity). The Dart side would hold them in secure storage. Statement of fact, no design.

## F9. Licences

| Repo | Licence | Evidence |
| --- | --- | --- |
| supla-core | GPL-2.0 (SPDX headers `GPL-2.0-or-later` in `proto.h`, `proto.c`, `supla-socket.c`; older files carry the "version 2 or any later version" notice) | GitHub repo metadata (`license.spdx_id` GPL-2.0), file headers |
| supla-cloud | GPL-2.0 (file header "version 2 of the License, or (at your option) any later version") | repo metadata, `SuplaOAuth2Authenticator.php` header |
| supla-android | GPL-2.0 (same header in read files) | repo metadata, `SuplaCloudService.kt` header |
| supla-ios | GPL-2.0 (same header in read files) | repo metadata, `SuplaCloudConfigHolder.swift` header |

- Implications for a clean-room Dart client: copying or translating the C/Kotlin/Swift code makes the result a derivative
  under GPL-2.0(+). Wire formats, constants and call ids are functional interface facts; a client written from the
  documented behaviour (this file) without copying code is the usual clean-room position. Whether the packet layout is
  itself protectable is a legal question not answered by the repos. The trademark "SUPLA" and the hosted service terms are
  outside the licence (see cloud-multiserver-terms). Confidence: High for licence identity; this is not legal advice.
- Ostoja's own licence was not checked here.

## Gaps and unverified points

- Android autodiscover code and the Android UI path that collects the password were not read (search rate limits, large
  files); iOS client-side native wrapper (Objective-C around the C client) not read for extra certificate checks.
- Hosted-cloud settings (token lifetime, whether the client registration window defaults to open, `limit_client`) are not in
  the repos.
- The M1 claim K2 ("the apps get their REST bearer token over SRPC") is confirmed, with the scope limitation above that
  M1 did not record (M1 findings are local, at supla-core `8cd3bbff3`).
- No live test was done (not allowed).

## Rejected Information

| # | Information | Source | Why Rejected | Re-include If |
| --- | --- | --- | --- | --- |
| 1 | Channel, location, scene, value pack structs and the live-update calls (130-410, 900-1020) | `proto.h@supla-core` | Out of RQ3: the token acquisition needs none of them | M5 scope is widened to a full SRPC client |
| 2 | Device-side registration (`REGISTER_DEVICE_*`, calls 60-76) and the server's device handlers | `proto.h@supla-core` | Different actor (devices), not clients | Rust devices milestone research |
| 3 | `EXECUTE_ACTION` (1000), `EXECUTE_ACTION_WITH_AUTH` (1010), `CS_CALL_SET_VALUE` (410) action calls over SRPC | `proto.h@supla-core:200-260` | Only relevant to a design that sends actions over SRPC instead of REST | A route where actions go over SRPC is evaluated |
| 4 | Server throttling constants (concurrent registrations 50, authkey cache size 2000) | `svrcfg.c@supla-core` | Server tuning, not a client contract | Rate-limit analysis (cloud-multiserver-terms) |
| 5 | Push-notification client token registration (call 1120) and OCR integration routes | `proto.h`, `SuplaCloudService.kt` | Unrelated to sign-in | Notifications or OCR features |
| 6 | MQTT-broker, Alexa, Google Home sections of `svrcfg.c` | `svrcfg.c@supla-core` | Unrelated server config | Never for this task |
