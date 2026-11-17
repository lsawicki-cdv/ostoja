# core: server components, data stores, cloud interfaces, push and MQTT

Source: `/home/lsawicki/Projects/CDV/supla/supla-core` (commit `8cd3bbff3`, 2026-06-20). Citations are repo-relative `path:line`.
Category: core-protocol (local-only). Answers RQ3 (components of a self-hosted Supla Cloud and what a Rust reimplementation must match) and the server side of RQ2 (push, MQTT, realtime).

## Summary

- Executables in this repo: `supla-server` (device and client protocol server), `supla-scheduler` (executes schedules through the server's IPC socket), `supla-console-client` (CLI client), `supla-dev` (reference device simulator). `supla-client` is a C client library; `supla-common` holds shared protocol and socket code.
- Data stores: MariaDB/MySQL for the operational schema (`sql/TestDatabaseStructureAndData.sql`, 43 `CREATE TABLE` statements), and TimescaleDB/PostgreSQL for measurement logs (`sql/TSDB_TestDatabaseStructureAndData.sql`, `supla_*_log` tables with `TIMESTAMPTZ`). Both are configured in `supla-server/src/svrcfg.c:67-84`.
- Cloud-to-server control path: a Unix domain socket (default `/var/run/supla/supla-server-ctrl.sock`, `supla-server/src/svrcfg.c:86-88`) that accepts line-based text commands after a banner `SUPLA SERVER CTRL` (`supla-server/src/ipc/abstract_ipc_ctrl.cpp:63`). About 90 command names are registered (for example `USER-ON-CHANNEL-ADDED:`, `ACTION-TURN-ON:`, `CLIENT-RECONNECT:`, `USER-RECONNECT:`, `EXECUTE-SCENE:`, `SEND-PUSH:`).
- Realtime to clients is SRPC over TCP/TLS (core-client-registration.md). There is no WebSocket, SSE or long-poll path in supla-core (grep over `supla-core` for `websocket`, `websock`, `text/event-stream`: no hits).
- MQTT: supla-server is an MQTT CLIENT that publishes device state and subscribes to action topics on an external broker (`supla-server/src/mqtt/`). Enabled per user in the DB and globally in INI.
- Push: device-initiated push notifications (`SUPLA_DS_CALL_SEND_PUSH_NOTIFICATION` 1110) are delivered to FCM (Android) and APNs (iOS) through gateway URLs and tokens obtained from `https://autodiscover.supla.org/service-tokens` (`supla-server/src/http/remote_gateway_access_token_provider.cpp:227-231`). A self-hosted server therefore depends on Supla-operated infrastructure for push delivery.
- Other outbound dependencies: Alexa and Google Home bridges and a HomeBridge path use Supla-operated AWS endpoints (hard-coded) and Google's HomeGraph API.
- Outbound state webhooks: user-configured URLs receive state POSTs with OAuth access tokens (`supla-server/src/webhook/state_webhook_client.cpp:161-175`).
- Licence of all four repos: GPL-2.0 (`LICENSE` first lines "Version 2, June 1991" in `supla-android`, `supla-ios`, `supla-cloud`, `supla-core`).

## 1. Executables and libraries

| Component | Role | Evidence |
| --- | --- | --- |
| `supla-server` | Accepts TCP/TLS connections from devices and clients, handles SRPC calls, pushes value updates, runs IPC control socket, MQTT client, push senders, webhooks, OAuth token issuance | `supla-server/src/supla-server.cpp:111-163`; `accept_loop.cpp`; `ipc/ipc_ctrl.cpp` |
| `supla-scheduler` | Polls scheduled executions in the DB and runs them as IPC commands to `supla-server` | `supla-scheduler/src/database.cpp:56-78` (SQL `supla_scheduled_executions` JOIN `supla_schedule`); `supla-scheduler/src/ipcclient.cpp:123-148` (connects to `CFG_IPC_SOCKET_PATH` and sends commands `ACTION-*`, `EXECUTE-SCENE`, `INTERRUPT-*`); `supla-scheduler/src/supla-scheduler.cpp:83-89` (queue loop thread and 1 s main loop) |
| `supla-client` | C client library (SRPC over TLS) used by the native clients and the single-call helper | `supla-client/src/supla-client.c`; `supla-client/src/suplasinglecall.cpp` |
| `supla-console-client` | CLI for basic control and diagnostics; default ports 2015/2016 (`supla-console-client/src/clientcfg.c:97`), ID and AuthKey files via `st_read_guid_from_file` / `st_read_authkey_from_file` (`supla-console-client/src/clientcfg.c:133-142`) | repo `README.md` |
| `supla-dev` | Reference device simulator; config `supla-dev/src/devcfg.c:129-149` | `supla-dev/src/devconnection.c` |
| `supla-common` | Shared: SRPC, proto, sockets, INI config, DB helpers, tools | `supla-common/*.c`; schema version `DB_VERSION` at `supla-common/dbcommon.h:22` (`"20260330150252"`) |

Startup version gate: both the server and the scheduler refuse to start if the DB schema version differs from `DB_VERSION` (`supla-server/src/supla-server.cpp:99-100` with minimum 60; `supla-scheduler/src/supla-scheduler.cpp:61-63`). A Rust reimplementation of the cloud DB would need to produce the same version marker, or the components would not start (evidence-based dependency).

## 2. Configuration surface (server)

`supla-server/src/svrcfg.c` (INI sections, defaults):
- `[GLOBAL] user`, `group` (`:53-55`).
- `[NET] tcp_port=2015`, `tcp_enabled=1`, `ssl_port=2016`, `ssl_enabled=1`, `cert`, `private_key` (`:57-65`).
- `[MySQL] host`, `port=3306`, `database=supla`, `user`, `password` (`:67-72`).
- `[TimescaleDB] host`, `port=5432`, `database`, `user`, `password`, `sslmode`, `sslrootcert`, `sslcert`, `sslkey` (`:74-84`).
- `[IPC] socket_path=/var/run/supla/supla-server-ctrl.sock` (`:86-88`).
- `[OAUTH] url=https://<hostname>`, `access_token_lifetime=300` (`:90-100`).
- `[HTTP]` thread and timeout settings (`:102-125`); `[ALEXA]` and `[GOOGLE-HOME]` timeouts (`:127-141`); `[PUSH]` thread and timeout settings (`svrcfg.c:143-153`).
- `[LIMIT]` concurrent registrations and authkey cache size (`svrcfg.c:164`).
- `[OCR]` host and minimum interval (`svrcfg.c` OCR block, after `:164`).
- `[MQTT-BROKER] enabled=0`, `host`, `port=8883`, `username`, `password`, `prefix`, `ssl=1`, `client_id`, `CFG_MQTT_KEEP_ALIVE_SEC` (`:37-51`).

Development example: `extras/docker/supla.cfg` (secrets not reproduced here) sets `[NET] cert=/etc/supla-server/server.crt`, `private_key=/etc/supla-server/server.key`; `[MySQL] host=db`; `[MQTT-BROKER] enabled=1`, `host=192.168.111.30`, `port=1883`, `ssl=0`, `prefix=%email%`, `client_id=NunYnx`. The `%email%` value is used literally by the server code (no placeholder substitution found; `supla-server/src/mqtt/mqtt_message_provider.cpp:65-66` writes the prefix verbatim).

## 3. Data stores

### 3.1 MariaDB/MySQL (operational)
- Schema: `sql/TestDatabaseStructureAndData.sql` (43 `CREATE TABLE`). Tables referenced by the server and scheduler (grep count from `supla-server/src`, `supla-scheduler`, `supla-common`):
  - Identity and config: `supla_user` (quota columns `limit_aid 10`, `limit_loc 10`, `limit_iodev 100`, `limit_client 200`, `limit_schedule 20`, `limit_channel_group 20`, `limit_direct_link 50`, timezone; `sql:1834-1860`), `supla_location` (`password varchar(32)`, `:1150-1159`), `supla_accessid`, `supla_client`, `supla_iodevice`, `supla_dev_channel`, `supla_dev_channel_value`, `supla_dev_channel_extended_value`, `supla_dev_channel_state`, `supla_dev_channel_group`, `supla_rel_aidloc`, `supla_rel_cg`, `supla_subdevice`.
  - Automation: `supla_schedule`, `supla_scheduled_executions`, `supla_scene`, `supla_scene_operation`, `supla_value_based_trigger`, `supla_auto_gate_closing`.
  - Push and notifications: `supla_push_notification`, `supla_rel_aid_pushnotification`, `supla_email_notifications`.
  - Integrations: `supla_amazon_alexa`, `supla_google_home`, `supla_state_webhooks`, `supla_direct_link`, `supla_settings_string`.
  - OAuth: `supla_oauth_clients`, `supla_oauth_access_tokens`, `supla_oauth_refresh_tokens`, `supla_oauth_auth_codes`, `supla_oauth_client_authorizations`.
  - Firmware and migration: `esp_update`, `esp_update_log`, `migration_versions`, `doctrine_migration_versions`, `supla_audit`.
  - Measurement logs in MariaDB: `supla_temperature_log`, `supla_em_log` etc. are defined in TimescaleDB schema; the MariaDB file defines the operational tables only.
- Schema style markers: `DC2Type` comments and `doctrine_migration_versions` (`sql/TestDatabaseStructureAndData.sql`), which indicate the Doctrine/PHP cloud owns migrations. Not verified here (cloud repo is out of this category).
- Stored procedures used by server code: `supla_oauth_add_token_for_app` (`supla-server/src/client/client_dao.cpp:177-186`), `supla_mqtt_broker_auth` (`sql/TestDatabaseStructureAndData.sql:2873-2878`).

### 3.2 TimescaleDB/PostgreSQL (measurements)
- Schema: `sql/TSDB_TestDatabaseStructureAndData.sql`. Tables: `supla_temperature_log`, `supla_temphumidity_log`, `supla_thermostat_log`, `supla_em_log`, `supla_em_voltage_log`, `supla_em_current_log`, `supla_em_power_active_log`, `supla_em_voltage_aberration_log`, `supla_gp_meter_log`, `supla_gp_measurement_log`, `supla_ic_log`. All have `date TIMESTAMPTZ(0)` and a composite primary key on `(channel_id, date[, phase_no])`.
- Writer in server: `supla-server/src/datalogger/temperature_logger.h`, `supla-server/src/tsdb/tsdb_access_provider.cpp:102-160` (connect), and `supla-server/src/cyclictasks/agent.cpp` (cyclic tasks writing logs).
- Read path for charts is outside supla-core (REST in supla-cloud). Not verified in this category.

### 3.3 Sample data and test SQL
- `sql/*.sql` scenario scripts (for example `CreatePushForChannelId303.sql`, `EnableMqttForUser48.sql`) set up test fixtures. Not part of the schema.

## 4. Server to cloud and cloud to server

### 4.1 IPC control socket (cloud -> server)
- Server listens on `CFG_IPC_SOCKET_PATH` (`supla-server/src/supla-server.cpp:153`, accept loop `accept_loop.cpp:130`).
- Protocol: after accept the server sends `SUPLA SERVER CTRL\n` (`supla-server/src/ipc/abstract_ipc_ctrl.cpp:63`). Commands are newline-terminated, max 4096 bytes (`supla-server/src/ipc/abstract_ipc_ctrl.h:25`), parameters comma-separated and parsed with `sscanf` (for example `abstract_ipc_command.cpp:126`, `abstract_client_reconnect_command.cpp:40`). Unknown command -> `COMMAND_UNKNOWN` and termination (`abstract_ipc_ctrl.cpp:86-94`).
- Idle timeout: 5 s (`supla-server/src/ipc/abstract_ipc_ctrl.h:26`); the connection closes after no commands for that period (`abstract_ipc_ctrl.cpp:110-114`).
- Command families (from `get_command_name()` in `supla-server/src/ipc/`):
  - User-scoped notifications from the cloud: `USER-ON-CHANNEL-ADDED`, `USER-ON-CHANNEL-CONFIG-CHANGED`, `USER-ON-CHANNEL-DELETED`, `USER-ON-DEVICE-CONFIG-CHANGED`, `USER-ON-DEVICE-DELETED`, `USER-ON-MQTT-SETTINGS-CHANGED`, `USER-ON-SCENE-ADDED/CHANGED/REMOVED`, `USER-ON-SETTINGS-CHANGED`, `USER-ON-VBT-CHANGED`, `USER-ON-STATE-WEBHOOK-CHANGED`, `USER-GOOGLE-HOME-CREDENTIALS-CHANGED`, `USER-ALEXA-CREDENTIALS-CHANGED`, `USER-BEFORE-CHANNEL-FUNCTION-CHANGE`, `USER-BEFORE-DEVICE-DELETE`, `USER-RECONNECT`, `USER-ON-SETTINGS-CHANGED`.
  - Control: `ACTION-OPEN/CLOSE/TURN-ON/TURN-OFF/TOGGLE/STOP/COPY/UP-OR-STOP/DOWN-OR-STOP/SBS/SHUT-PARTIALLY`, `ACTION-HVAC-*`, `ACTION-CG-*` (channel-group variants), `SET-CHAR-VALUE`, `SET-CG-CHAR-VALUE`, `SET-RGBW-VALUE`, `SET-DIGIGLASS-VALUE`, `EXECUTE-SCENE`, `INTERRUPT-SCENE`, `INTERRUPT-AND-EXECUTE-SCENE`, `CLIENT-RECONNECT`, `IDENTIFY-DEVICE`, `IDENTIFY-SUBDEVICE`, `RESTART-DEVICE`, `RESTART-SUBDEVICE`, `RECALIBRATE`, `RESET-COUNTERS`, `FACTORY-RESET`, `OTA-CHECK-UPDATES`, `OTA-PERFORM-UPDATE`, `ENTER-CONFIGURATION-MODE`, `SET-CFG-MODE-PASSWORD`, `PAIR-SUBDEVICE`, `TAKE-OCR-PHOTO`, `MUTE-ALARM-SOUND`, `SEND-PUSH`, `UPDATE-CHANNEL-STATE`.
  - Queries: `GET-STATUS`, `GET-CHAR-VALUE`, `GET-DOUBLE-VALUE`, `GET-RELAY-VALUE`, `GET-HUMIDITY-VALUE`, `GET-TEMPERATURE-VALUE`, `GET-HVAC-VALUE`, `GET-EM-VALUE`, `GET-IC-VALUE`, `GET-GPM-VALUE`, `GET-RGBW-VALUE`, `GET-ROLLERSHUTTER-VALUE`, `GET-VALVE-VALUE`, `GET-FACADE-BLIND-VALUE`, `GET-DIGIGLASS-VALUE`, `GET-SCENE-SUMMARY`, `GET-CONTAINER-VALUE`, `PN-GET-LIMIT`, `IS-CHANNEL-CONNECTED`, `IS-IODEV-CONNECTED`, `IS-CLIENT-CONNECTED`, `DEVICE-SET-TIME`, `GET-ROLLERSHUTTER-VALUE`.
  - Source list: `supla-server/src/ipc/*_command.cpp` (`get_command_name` return values; e.g. `abstract_action_command.cpp`, `abstract_client_reconnect_command.cpp:32`).
- Cloud-side client of this socket: not in supla-core. The scheduler implements the same client protocol (`supla-scheduler/src/ipcclient.cpp:38` hello string, `:123-148` connect). This is the only in-repo client.

### 4.2 Server to cloud (outbound)
- Shares the operational DB (no service-to-service API). Writes channel values, logs, and push rows directly.
- OAuth tokens: issued to apps via SRPC (core-client-registration.md Section 5); token carries the cloud URL (`svrcfg.c:184-195`).
- Target token for push proxy: `supla_settings_string` row `name = 'target_token'` (`supla-server/src/db/server_settings_dao.cpp:45-47`). The row value is not set in supla-core; provisioning is out of this repo.

## 5. Push notifications

### 5.1 Device-initiated and client-registered flow
1. Client registers its push token: `CS_CALL_REGISTER_PN_CLIENT_TOKEN` 1120 (core-client-registration.md Section 7).
2. Device registers push config: `DS_CALL_REGISTER_PUSH_NOTIFICATION` 1100 (`supla-common/proto.h:294`; handler `supla-server/src/device/call_handler/register_push_notification.cpp`), stored in `supla_push_notification` (`sql/TestDatabaseStructureAndData.sql:1368`).
3. Device sends a notification: `DS_CALL_SEND_PUSH_NOTIFICATION` 1110 (`proto.h:295`; handler `supla-server/src/device/call_handler/send_push_notification.cpp`).
4. Recipients: clients with `push_token` set, enabled, access ID enabled and active, token updated within the last 2 months, platform 1 or 2 (`supla-server/src/push/pn_recipient_dao.cpp:164-205`).
5. Delivery: `supla-server/src/push/pn_delivery_task.cpp:142-150` creates `supla_fcm_client` for `platform_push_android` recipients and `supla_apns_client` for `platform_push_ios` recipients.
6. Endpoint and credentials: `supla-server/src/http/remote_gateway_access_token_provider.cpp:227-231` requests `https://autodiscover.supla.org/service-tokens` with `Authorization: Bearer <target_token>` and parses `push_android` / `push_ios` arrays, each entry with `token`, `expires_in`, `url`, `development_url`, and for iOS `bundle_id` (`:139-202`).
7. Send: FCM uses `Authorization: Bearer <token>` against the URL from the AD response (`supla-server/src/push/fcm_client.cpp:163-170`). APNs uses `apns-topic` = bundle ID and bearer token, endpoint from AD (`supla-server/src/push/apns_client.cpp:109-123`).
8. Failure handling: FCM 404/403 disables the token path (`fcm_client.cpp:181-186`); APNs reasons `BadDeviceToken`, `ExpiredToken`, `DeviceTokenNotForTopic` are handled (`apns_client.cpp:167-168`).

Consequences (evidence-based):
- Push delivery to phones is routed through `autodiscover.supla.org` for tokens and gateway URLs. A self-hosted server does not hold FCM or APNs credentials itself in this code path. Whether AD also handles the Supla-side FCM/APNs keys is outside this repo.
- Rate limits and throttling are in `supla-server/src/push/pn_throttling.cpp` and `pn_limit_exceeded.cpp` (not read in detail).

### 5.2 Platform constants
- `platform_push_ios = 1`, `platform_push_android = 2`, `platform_homegraph = 3` (`supla-server/src/http/remote_gateway_access_token.h:25-30`).

## 6. MQTT (server as broker client)

### 6.1 Configuration and enablement
- Global broker settings from INI: `[MQTT-BROKER]` (`supla-server/src/svrcfg.c:37-51`); `isMQTTEnabled` requires `enabled > 0` and a host (`supla-server/src/mqtt/mqtt_client_ini_settings.cpp:48-51`). SSL default on (`svrcfg.c:50`, `mqtt_client_ini_settings.cpp:53-54`).
- Per user: `supla_user.mqtt_broker_enabled` (`sql/TestDatabaseStructureAndData.sql:1866`) and `mqtt_broker_auth_password varchar(128)` (`:1867`). Queries filter on `mqtt_broker_enabled = 1` (`supla-server/src/mqtt/mqtt_db.cpp:119-134`, `:186-188`).
- Per-user change notifications arrive over IPC: `USER-ON-MQTT-SETTINGS-CHANGED` (`supla-server/src/ipc/abstract_on_mqtt_settings_changed_command.cpp`).

### 6.2 Broker authentication
- Stored procedure `supla_mqtt_broker_auth(in_suid, in_password)` computes `SHA2(in_password, 512)` and matches it against `supla_user.mqtt_broker_auth_password` or `supla_oauth_client_authorizations.mqtt_broker_auth_password` for an enabled user with that `short_unique_id` (`sql/TestDatabaseStructureAndData.sql:2873-2878`). The hash is unsalted SHA-512 of the password.
- The MQTT user name equals the user's `short_unique_id` (`mqtt_db.cpp` queries use `u.short_unique_id`; `mqtt_client_db_datasource.cpp`).

### 6.3 Topic layout (observed in code)
- Root: `[<prefix>/]supla/<short_unique_id>/` (`supla-server/src/mqtt/mqtt_message_provider.cpp:65-80`).
- Channel state: `devices/<device_id>/channels/<channel_id>/state/...` (`mqtt_abstract_state_message_provider.cpp:193-211`).
- Channel action: `devices/<device_id>/channels/<channel_id>/action/<name>` (`mqtt_abstract_action_message_provider.cpp:93`).
- Value setter (subscribe): parses `devices/`, `channels/` segments (`mqtt_abstract_value_setter.cpp:446-523`) to write values back.
- Home Assistant discovery payloads are generated (`mqtt_channel_message_provider.cpp:838-1453`, comments referencing HA integrations). Discovery topic structure not inspected in detail.

### 6.4 Realtime implication
MQTT is a second realtime channel for third-party consumers. It is not used by the native SRPC clients. It carries state on publish (server to broker) and action commands on subscribe (broker to server).

## 7. Webhooks and voice assistants (outbound HTTP)

- State webhooks: `supla-server/src/webhook/state_webhook_client.cpp:161-175` POSTs to a stored URL with `Authorization: Bearer <access_token>`. Credentials from `supla_state_webhooks` (`state_webhook_credentials_dao.cpp:55-56`: `WHERE user_id = ? AND enabled = 1 AND LENGTH(access_token) > 0`). Refresh flow on token expiry (`state_webhook_client.cpp:107-150`, `refresh_token`).
- Alexa event gateway: `supla-server/src/amazon/alexa_client.cpp:607-615` (`https://api.amazonalexa.com/v3/events`).
- Supla-operated AWS endpoints (hard-coded):
  - `https://xatgh8yc1j.execute-api.eu-west-1.amazonaws.com/default/amazonRefreshTokenBridge` (`supla-server/src/amazon/alexa_client.cpp:686-687`).
  - `https://kune6om4mlleevu2kh4vt2ic5i0otrmw.lambda-url.eu-west-1.on.aws` (`supla-server/src/amazon/alexa_discover_payload_obtainer.cpp:112`).
  - `https://odokilkqoesh73zfznmiupey4a0uugaz.lambda-url.eu-west-1.on.aws/` (HomeBridge path, `supla-server/src/google/google_home_client.cpp:105-106`).
- Google HomeGraph: `https://homegraph.googleapis.com/` (`supla-server/src/google/google_home_client.cpp:89`).
- Voice assistant bridge via `supla-server/src/http/voice_assistant_client.cpp` (not read in detail).
- Consequence: a self-hosted server with Alexa or Google enabled depends on these Supla-operated endpoints for refresh-token and discovery paths.

## 8. Scheduling and scenes (server side)

- Scheduler writes `supla_scheduled_executions` results: `set_expired_result`, `set_zombie_result`, `consumed`, `set_unfetched` (`supla-scheduler/src/database.cpp:266-388`).
- Executions are dispatched to the server over IPC (`supla-scheduler/src/ipcclient.cpp:57-75` command names). The server executes scenes (`supla-server/src/scene/scene_operations.cpp`, `scene_operation.cpp`) and channel actions (`supla-server/src/actions/`).
- Schedule records: `supla-server/src/schedule/schedule_dao.cpp` (not read in detail).

## 9. Development environment (not production)

- `extras/docker/docker-compose.yml`: `mariadb:10.5` (`:3-17`), `timescale/timescaledb:latest-pg17` with host port 5432 (`:19-27`), and build images `devel/supla-core`, `devel/supla-core-debian11`, `devel/supla-core-debian12` (`:51-90`). The compose file is for developer builds and integration tests.
- `extras/docker/certs/server.crt` and `server.key` are committed test material (`supla.cfg:2-3` refers to them).
- `README.md`: "It is not a complete, ready-to-run SUPLA installation and does not provide deployment or hosting instructions." Production deployment is in `supla-docker` (out of this repo; category supla-external).

## 10. Gaps and unknowns

- Whether supla-cloud (PHP) writes the IPC commands directly or via a helper: cloud repo is out of this category.
- The FCM/APNs keys and whether AD signs them: not in supla-core.
- Exact behaviour of `supla_mqtt_broker_auth` in a non-Mosquitto broker: no broker config in repo.
- Scheduler polling interval for `supla_scheduled_executions` (queue loop body) was not measured.
- TimescaleDB chart query layer: outside supla-core.

## Declarative Conclusions

| # | Claim | Speaker | Timestamp | Supporting Reasons (quoted) | Unsupported? |
| --- | --- | --- | --- | --- | --- |
| 1 | `[DECLARATIVE: README.md]` "It is not a complete, ready-to-run SUPLA installation and does not provide deployment or hosting instructions." | supla-core README.md | `8cd3bbff3` | None given. | Partly. Developer compose exists (`extras/docker/docker-compose.yml`); production deployment is not in this repo. |
| 2 | `[DECLARATIVE: supla-server/src/mqtt/mqtt_client_ini_settings.cpp]` none. No comment asserts MQTT security. | - | - | - | - |
| 3 | `[DECLARATIVE: supla-server/src/http/remote_gateway_access_token_provider.cpp:226]` no comment. Endpoint is hard-coded. | - | - | - | - |
| 4 | `[DECLARATIVE: sql/TestDatabaseStructureAndData.sql:2873-2878]` procedure body hashes with `SHA2(in_password, 512)`; no comment on salting or on the hash choice. | SQL procedure (unnamed author) | file `8cd3bbff3` | None given. | Yes for security posture. Unsalted SHA-512 of the broker password stored in `mqtt_broker_auth_password` (`sql:1867`). Stated without justification. |
| 5 | `[DECLARATIVE: supla-common/dbcommon.h:22]` `DB_VERSION "20260330150252"` defines the schema version both server and scheduler require. | source constant | - | None given beyond the startup check. | No. Startup check verified (`supla-server/src/supla-server.cpp:99`, `supla-scheduler/src/supla-scheduler.cpp:61`). |
| 6 | `[DECLARATIVE: supla-server/src/push/pn_recipient_dao.cpp:174]` push token is considered current only if updated within 2 months (SQL `TIMESTAMPDIFF(MONTH, ...) < 2`). | SQL in source | `8cd3bbff3` | None given. | No. Consistent with the SQL. Business justification not given. |

## Rejected Information

| # | Information | Source | Rejection Reason | Re-include If |
| --- | --- | --- | --- | --- |
| 1 | `supla-server/src/crypt_blowfish/` (third-party password hashing) | supla-server | Third-party library | Hash algorithm for legacy password comparison needed |
| 2 | `supla-server/src/date/*` time zone library and `tz.cpp` curl SSL verification disabled at `:3013`, `:3032` | supla-server/src/date | Third-party time library; the two `CURLOPT_SSL_VERIFYPEER false` lines are in the tz-data download helper, not in the protocol path | Time zone data download is in scope |
| 3 | MQTT-C library internals (`mqttc_library_adapter.cpp`) | supla-server/src/mqtt | Third-party MQTT client wiring | Broker client library choice in design |
| 4 | Google Home and Alexa protocol payload details (`amazon/alexa_client.cpp` event bodies, `google/google_home_client.cpp` sync requests) | supla-server | Voice-assistant integration | RQ1 voice-assistant feature parity |
| 5 | Supla-server OCR feature (`supla_ocr`, `TAKE-OCR-PHOTO`, `[OCR] host`) | svrcfg.c OCR block (after `:164`), ipc | Feature outside first client scope | Parity roadmap includes OCR |
| 6 | `supla-server/src/test/integration/*` and `tests/`, `.drone.yml`, `.github/` CI | repo | Test and CI infrastructure; RQ6 covers Flutter tests only | Backend test strategy compared in RQ6 |
| 7 | `supla-afl/` fuzzing harness | repo | Testing tool for C code | Security review requested |
| 8 | `supla-scheduler` cron-like scheduling math (`supla-server/src/astro/`, `active_period.cpp`) | supla-server | Scheduler internals | Schedule semantics RQ1 detail |
| 9 | Email notifications table `supla_email_notifications` and related SQL | sql | Notification feature, not in mobile protocol | RQ1 notification settings inventory |

## Actor Relevance

| Actor | Relevance | Key Takeaway |
| --- | --- | --- |
| Supla Cloud (server) | High | The server needs a MariaDB schema at the exact `DB_VERSION` and a Unix socket for cloud commands; a Rust cloud must reproduce both interfaces or the components will not start. |
| Mobile client | Medium | Push delivery depends on `autodiscover.supla.org` tokens and gateway URLs; a Flutter client's push works only if the server can obtain them. |
| Device/gateway | Medium | Devices trigger push through `DS_CALL_SEND_PUSH_NOTIFICATION`; MQTT state is published by the server, not by the device. |
| Engineer (operator) | High | A self-hosted stack needs MariaDB and TimescaleDB, cert and key files, an IPC socket path for the cloud, and either supla.org (push, Alexa/Google) or those features disabled. |

## Confidence
- High: component list, config keys, IPC command names (grep and direct reads), table names, push and MQTT flows, hard-coded external endpoints.
- Medium: consequence statements about AD-issued push credentials (code-derived; AD service not inspected).
- Not verified: runtime behaviour, cloud-side IPC callers, scheduler poll interval.
