# srpc-login: SRPC client registration, credentials, codes and account side effects (Q2)

Category: srpc-login (local-only). Sub-question: Q2 (login). Task: live-updates (M5).
Sources: Supla repos under `/home/lsawicki/Projects/CDV/supla` (supla-core commit `8cd3bbff3`, supla-cloud, supla-android,
supla-ios; GPL-2.0, read for facts only, no code copied). Ostoja files under `/home/lsawicki/Projects/CDV/ostoja`.
Citations are `path:line` relative to the repo named in each section.
Builds on and re-checks M1: `docs/sdd/research/2026-11-11-mobile-app-foundation/analysis/findings/core-client-registration.md`
and `ios-transport-auth.md`. The M1 corrections are in section 7.

## Summary (answers to Q2)

- **Variants.** Four REGISTER_CLIENT calls exist: A (call 80, legacy AccessID), B (85, AccessID + AccessID password),
  C (86, e-mail + AuthKey, no password), D (87, e-mail + AuthKey + optional account password). The client library
  picks the newest variant the negotiated protocol allows, and picks an e-mail variant whenever an e-mail is set.
  Confidence: High.
- **Per-install identity.** Each install (per profile) has a 16-byte GUID and a 16-byte AuthKey. Both are generated on
  the phone. Android uses a non-cryptographic PRNG (`Random(System.nanoTime())`); iOS uses `arc4random`. The server
  stores the AuthKey only as a bcrypt hash (rounds 4) of its hex form. Confidence: High (code), Medium (phone-side
  security impact, a design question).
- **Server check order.** GUID all-zero -> GUID_ERROR 14; AuthKey all-zero -> AUTHKEY_ERROR 19; DB down -> 4; AccessID or
  e-mail/AuthKey check fails -> BAD_CREDENTIALS 5; new client and registration closed -> 17 (or 5 if a password was sent);
  client limit -> 12; existing client disabled -> 11; then no access ID -> 18, access ID disabled -> 9, access ID
  inactive -> 31; success -> 3 (TRUE) plus the lists. Failures hold the connection 2 s. Confidence: High.
- **Approval.** There is no approval queue. A new client row is created enabled. Access is gated by (a) the account's
  client-registration window or the account password, (b) an access ID being assigned to the client (result 18 otherwise),
  (c) the client's `enabled` flag set in the cloud, and (d) the account's client limit. Confidence: High.
- **E-mail registration needs "client registration enabled"** for a NEW GUID only. An existing GUID re-logs in without the
  window. The account password (`_D` Password) bypasses the window. Window: 7 days after account creation, 24 h when the user
  turns it on. Confidence: High.
- **Side effects.** A `supla_client` row is written at each new registration and updated at each login. An e-mail
  notification "new client app" is queued. Rows survive failed results 9, 18 and 31, because the commit happens before those
  checks. Confidence: High.
- **PAT / OAuth token over SRPC.** Not possible. No REGISTER or one-shot auth structure has a token field. The
  OAUTH_TOKEN_REQUEST (340) goes the other way: it issues a REST token from an SRPC session that already holds an access ID.
  Confidence: High.
- **Account password over SRPC.** The `_D` Password field is the account (web) password, checked by bcrypt against
  `supla_user.password`. The same column backs `webapp-auth`. So the password is a valid SRPC credential, but the app
  would have to hold it to re-login. Confidence: High (code), Medium (that the webapp password grant uses the same column;
  read from the entity mapping, not run).

## 1. Registration variants and selection

| Call id | Struct (client -> server) | Min proto | Fields that matter | Evidence |
| --- | --- | --- | --- | --- |
| 80 | `TCS_SuplaRegisterClient` (A) | 1 | AccessID, AccessIDpwd, GUID, Name, SoftVer | `supla-common/proto.h:197`, `:1728-1739` |
| 85 | `TCS_SuplaRegisterClient_B` | 6 | A + ServerName | `proto.h:198`, `:1741-1752` |
| 86 | `TCS_SuplaRegisterClient_C` | 7 | Email, AuthKey, GUID, Name, SoftVer, ServerName | `proto.h:199`, `:1754-1765` |
| 87 | `TCS_SuplaRegisterClient_D` | 12 | Email, Password (optional, UTF-8), AuthKey, GUID, Name, SoftVer, ServerName | `proto.h:200`, `:1767-1779` |

Selection in the client library (`supla-core/supla-client/src/supla-client.c`):

- `:1362` if an e-mail is set and call 87 is allowed: send D (AuthKey and GUID copied from config, Password from config).
- `:1393` else if e-mail set and call 86 allowed: send C (no password field).
- `:1421` else if call 85 allowed: send B (AccessID path).
- `:1450` else call 80: send A.
- `:1360` the client logs the e-mail at DEBUG level (`"EMAIL: %s"`). Design note only: the e-mail is in client logs.

Result structs (server -> client): `TSC_SuplaRegisterClientResult` (base), `_B`, `_C` (>= 17), `_D` (>= 19),
`proto.h:1820-1836` for `_D`. The server picks the form by protocol version (`supla-server/src/client/call_handler/abstract_register_client.cpp:88-153`).
`_D` carries result_code, ClientID, counts (locations, channels, groups, scenes), activity timeout, version, version_min,
server time. No access ID is returned. ClientID, counts and time are filled only on TRUE (`:96-102` in the M1 numbering,
`abstract_register_client.cpp` send_result block).

Confidence: High.

## 2. GUID and AuthKey per install

### 2.1 Generation on the phone

- Android: `ProfileCredentials.create(randomGenerator)` fills `guid` with 16 random bytes and `authKey` with 16 random bytes
  (`supla-android/app/src/main/java/org/supla/android/data/model/settings/ProfileCredentials.kt:50-55`).
  The generator is `Random(System.nanoTime())` (`.../di/ApplicationModule.kt:124-126`, kotlin.random.Random, not a
  cryptographic source). The values are created on first read per profile and stored as JSON in encrypted preferences
  (`.../core/storage/EncryptedPreferences.kt:195-201`). Migration 47->48 creates them for old profiles
  (`.../db/room/app/migrations/Migration47to48.kt:62`).
- iOS: `getRandom` fills 16-byte GUID and AuthKey with `arc4random()` byte by byte (`supla-ios/SuplaApp.m:102-160`,
  `:172`, `:176`). Values are kept in the Keychain (`SAKeychain`, `SuplaApp.m:107-116`); legacy NSUserDefaults keys are
  migrated. Per-profile Keychain access is in `supla-ios/SUPLA/Model/Helper/AuthProfileItemKeychainHelper.swift`.
- Both apps pass these bytes unchanged into the client config (Android `SuplaClient.java:1523-1524`; iOS `SuplaClient.m:494-507`).

Confidence: High (code read). Note: the Android PRNG is seeded by nanoTime and is not a CSPRNG; the impact on the
AuthKey secrecy is a design question, not verified at runtime.

### 2.2 Server side

- Validity: GUID and AuthKey must not be all zero (`supla-server/src/conn/call_handler/abstract_register_object.cpp:92-100`).
- Storage: `supla_client.guid` as hex (`supla-server/src/client/client_dao.cpp:452-460` and `supla_add_client`
  `supla-cloud/migrations/mariadb/procedures/supla_add_client.sql:11-19`). AuthKey is hashed: hex-encode, then bcrypt with
  rounds 4 (`supla-core/supla-common/tools.c:649-660`, `:657`). The cost factor is low (4). This is a fact about the
  parameter only.
- Update: `supla_update_client` (`supla-cloud/migrations/mariadb/procedures/supla_update_client.sql`) writes `auth_key` only
  `WHERE auth_key IS NULL`. So the stored AuthKey hash is set once per client row and is not rotated by a later login. No
  SRPC call rotates it (checked the call list in `proto.h`).
- Legacy rows: a client row whose `auth_key` is NULL (created by a non-e-mail registration) accepts any AuthKey on a later
  e-mail call for the same GUID (`abstract_register_object.cpp:72-75`, comment "When is null then is authorized"). Then the
  AuthKey is stored (see above).

Confidence: High (code). Medium on the consequence (not run).

## 3. Server check order and result codes

Order in `supla_abstract_register_client::register_client` (`supla-server/src/client/call_handler/abstract_register_client.cpp:289-427`):

| Step | Check | Result | Evidence |
| --- | --- | --- | --- |
| 1 | GUID all zero | 14 GUID_ERROR | `:329-332` |
| 2 | D: AuthKey all zero | 19 AUTHKEY_ERROR | `:334-337` |
| 3 | DB connect fails | 4 TEMPORARILY_UNAVAILABLE | `:339-342` |
| 4 | B: access_id_auth (AccessID + password) fails; D: authkey_auth (e-mail + GUID + AuthKey) fails; user id 0 | 5 BAD_CREDENTIALS | `:167-189`, `:176-181` |
| 5 | Client row for (user, GUID) looked up; if row exists and disabled | 11 CLIENT_DISABLED | `:353-395` |
| 6 | New client and registration not enabled and no superuser auth | 17 REGISTRATION_DISABLED (5 if a password was sent) | `:197-202` |
| 7 | New client and client limit left <= 0 | 12 CLIENT_LIMITEXCEEDED | `:204-207` |
| 8 | New client insert fails | 4 | `:229-236` |
| 9 | Commit (for non-authentication calls) | none | `:401-404` |
| 10 | access_id == 0 | 18 ACCESSID_NOT_ASSIGNED (5 if a password was sent) | `:406-410` |
| 11 | access ID disabled | 9 ACCESSID_DISABLED | `:412-415` |
| 12 | access ID not active now | 31 INACTIVE | `:417-420` |
| 13 | success | 3 TRUE, then lists are queued | `:422-426`, `:156-158` |

Failure path: `usleep(hold_time_on_failure_usec)` (default 2 000 000 us, `abstract_register_object.cpp:37`;
`abstract_register_client.cpp:160-164`). The connection is also dropped if no registration completes within 10 s
(M1 section 6, `supla-server/src/conn/connection.cpp:355-364`).

Other codes that a client can see (`supla-common/proto.h:317-362`): 22 UNAUTHORIZED (PN and one-shot calls), 36
CLIENT_NOT_EXISTS (authentication-only path, `abstract_register_client.cpp:379-383`), 39 NOT_REGISTERED, 44
MALFORMED_EMAIL (defined in proto.h, grep found no use in supla-server/src; treat as unused by the server).

Confidence: High (order and codes read from code). Runtime behaviour not exercised.

## 4. E-mail registration: registration window, approval, access ID

### 4.1 Registration window ("client registration enabled")

- Applies only to a NEW GUID. The check is `get_client_reg_enabled` (`client_dao.cpp:403-409`):
  the user row's `client_reg_enabled` must be non-null and in the future.
- Bypass: a superuser authorisation with the account password (`_D` Password, see 4.4), `is_superuser_authorized()` in
  `abstract_register_client.cpp:197`.
- Who sets it (supla-cloud):
  - On account creation: `enableClientsRegistration(defaultClientsRegistrationTime)`, `supla-cloud/src/Model/UserManager.php:223`;
    value 604800 s (1 week), `supla-cloud/config/packages/supla.yaml:58-62`.
  - Manual: `PATCH` user action `change:clientsRegistrationEnabled` with `enable`, `supla-cloud/src/Controller/Api/UserController.php:239-245`;
    value 86400 s (24 h), `supla.yaml:58-62`.
  - Expiry: `User::getClientsRegistrationEnabled` clears a past value (`supla-cloud/src/Entity/Main/User.php:690-698`).
  - SRPC: `SET_REGISTRATION_ENABLED` 580 (`proto.h:260`) works only when superuser-authorised
    (`supla-core/supla-server/src/client/call_handler/set_registration_enabled.cpp:47-54`; DAO `client_dao.cpp:207-215`).

### 4.2 Approval

- No approval step. `supla_add_client` inserts the row with `enabled = 1` (`supla_add_client.sql:11-19`), and `add_client` sets
  `client_enabled = true` (`abstract_register_client.cpp:236`).
- Access ID gate: an e-mail client gets an access ID only if (a) the server finds one, and (b) the account has no clients yet,
  or the call is superuser-authorised (`abstract_register_client.cpp:209-227`). The server SELECTS an existing enabled and
  active access ID from `supla_v_accessid_active` (preferring enabled+active, then enabled, then any;
  `client_dao.cpp:424-449`). It does not create one (see 7.1). Otherwise the client has access_id 0 and gets 18.
- The cloud user assigns access IDs to a client app in the web UI or API: `AccessIDController.php:282-294` (`clientAppsIds`)
  and `ClientAppController.php:106-109` (`enabled` toggle) and `:139` (delete).
- The cloud's own gate for an access ID: `enabled` and `active_from`/`active_to` (`supla-cloud/src/Entity/Main/AccessID.php:59`,
  `:92`, `:98`); the view `supla_v_accessid_active` uses `is_now_active` (`supla-cloud/migrations/mariadb/views/supla_v_accessid_active.sql`).
- Client limit: `limit_client` minus existing client rows (`client_dao.cpp:411-417`).

So "approval" in practice = the account's access ID is enabled and active, and the cloud user has assigned one to the new
client (otherwise 18, 9 or 31).

Confidence: High.

### 4.3 Access ID creation at account level (cloud)

- Created by the cloud, not by SRPC: when an account is confirmed without an access ID (`supla-cloud/src/Model/UserManager.php:208-215`),
  by the REST API (`AccessIDController.php:166`), and in fixtures.

### 4.4 The account password in `_D`

- `_D` Password is optional and only used when non-empty (`abstract_register_client.cpp:344-345`).
- With a password, `superuser_authorize(user, Email, Password)` runs (`abstract_register_client.cpp:192-195`; `supla-server/src/client/client.cpp:204-226`).
- The check is `SELECT password FROM supla_user WHERE id = ? AND email = ?` followed by bcrypt compare
  (`supla-server/src/db/database.cpp:685-740`, bcrypt at `:733`). So the credential is the account password, the same
  one the web login uses (`supla-cloud/src/Entity/Main/User.php:79-80`, column `password`).
- Effects of a valid password: bypasses the registration window (4.1); allows access ID auto-assignment even when the
  account has clients (`abstract_register_client.cpp:209-212`); on an existing row with no access ID, assigns one
  (`:268-275`).
- Wrong password on a new registration returns 5 (`:197-199`).

Confidence: High (code). Medium on the "same password as web login" statement (read from the entity column and the bcrypt
compare; not run).

## 5. Account-side and database effects

| Effect | When | Where | Evidence |
| --- | --- | --- | --- |
| `supla_client` row inserted with name, GUID (hex), registration IP, software version, protocol version, user, access id, AuthKey hash, `enabled = 1`, reg date | New GUID, success or a later failure after insert | `supla_add_client.sql:11-19`; `client_dao.cpp:452-521` | High |
| `supla_email_notifications` row (template `new_client_app`, client app id) queued | Same procedure, every new row | `supla_add_client.sql:21-23`; sender `supla-cloud/src/Command/Cyclic/SendSuplaServerMessagesCommand.php:94-97`; message `supla-cloud/src/Message/Common/NewClientAppNotification.php`; e-mail `supla-cloud/src/Resources/views/Email/new_client_app.txt.twig` (shows name, software version and registration IP); opt-out key `new_client_app` (`src/Message/UserOptOutNotifications.php:10`, `src/Message/EmailFromTemplateHandler.php:34`) | High |
| `supla_on_newclient` hook called | After every insert | `client_dao.cpp:524-528`; procedure body is empty (`supla-cloud/migrations/mariadb/2018/Version20180423121539.php:15-19`) | High |
| `supla_client` row updated: access id, name, last access IP and date, software and protocol version; AuthKey only if NULL | Every successful login with an existing GUID | `client_dao.cpp:531-593`; `supla_update_client.sql` | High |
| Row kept on results 9, 18, 31 (access id missing, disabled or inactive) | New GUID | The commit at `abstract_register_client.cpp:402` runs before the access checks at `:406-420`; rollback happens only if the transaction is still open (`:70-75`) | High (order); Medium (runtime) |
| Client row not created on authentication-only calls | One-shot calls (M1 section 2.1) | `abstract_register_client.cpp:379-383` | High |
| Client appears in the web UI ("smartphones") | Visible once the row exists | `NewClientAppNotification` cloud URL `smartphones`; `ClientAppController.php` | High |
| Live list queued for the session | Success only | `abstract_register_client.cpp:156-158` | High |

Also: the client's IP is stored (`reg_ipv4`, `last_access_ipv4`). Do not record real IPs in fixtures or docs.

## 6. Can a PAT or an OAuth token log in over SRPC?

- No. None of the REGISTER structs has a token field (`proto.h:1728-1779`). The one-shot auth structure
  `TCS_ClientAuthorizationDetails` (`proto.h:1694-1701`) has AccessID + password, or e-mail + AuthKey + GUID.
  `client_auth` checks only those (`abstract_register_client.cpp:167-189`).
- The OAuth flow goes the other way: `OAUTH_TOKEN_REQUEST` 340 (`proto.h:227`) asks a registered session that holds an access
  ID for a REST token (`supla-server/src/client/call_handler/oauth_token_request.cpp:41-67`). Its token format
  (86 random characters, dot, base64 of the server's own OAuth URL) is in M1 section 5 (`supla-server/src/client/client_dao.cpp:169-175`).
  The default OAuth URL is `https://<gethostname()>` (`supla-server/src/svrcfg.c:90-98`), so it is not necessarily the cloud
  address. The token is valid 300 s by default (`svrcfg.c:99-100`).
- The cloud's PAT and webapp tokens carry the cloud's own base64 address as the last `.` segment
  (`supla-cloud/src/Auth/SuplaOAuth2.php:65-67`, `:119`). Ostoja decodes that segment (`apps/mobile/lib/use_cases/decode_cloud_account.dart:65-85`).
- The account password is the only other credential that SRPC accepts for a session (section 4.4). It is never a token.

Conclusion for Ostoja: an SRPC session cannot be opened with the PAT from ADR-0015. Each install must create its own
GUID and AuthKey and either (a) register with the e-mail and AuthKey while the window is open, then get an access ID
assigned in the web UI, or (b) send the account password once in `_D` to bypass the window and get the access ID.
Option (b) needs the password, which ADR-0015 says the app does not store. This is a design input, not a recommendation.

Confidence: High.

## 7. Verification of M1 findings (core-client-registration.md, ios-transport-auth.md)

| # | M1 claim | Result | Evidence |
| --- | --- | --- | --- |
| 1 | Four variants A/B/C/D, selection order | Confirmed | `supla-client.c:1362`, `:1393`, `:1421`, `:1450`; proto.h structs |
| 2 | Server checks AuthKey only for an existing object; "first registration accepts any AuthKey" | Confirmed for the branch (`abstract_register_object.cpp:59-63`). Note the M1 wording is about devices and clients alike, since `get_object_id` is shared. The consequence is bounded by the e-mail being the account's own and by the registration window (section 4.1) | `abstract_register_object.cpp:42-89` |
| 3 | "The server creates an access ID automatically for the first client of an account" | Partly wrong. The server only SELECTS an existing enabled and active access ID (`client_dao.cpp:424-449`). Access IDs are created by the cloud on account confirm (`UserManager.php:208-215`) and through the API (`AccessIDController.php:166`) | section 4.2 |
| 4 | Access ID is returned in the result | Not returned. The result structs have no AccessID field | `proto.h:1822-1836`, `abstract_register_client.cpp:88-153` |
| 5 | Failure codes via `TSC_SuplaRegisterClientResult_D` | Confirmed; ClientID and counts only on TRUE | `abstract_register_client.cpp:96-102` |
| 6 | Failure holds 2 s | Confirmed | `abstract_register_object.cpp:37`, `abstract_register_client.cpp:160-164` |
| 7 | Client selection "e-mail configured never uses AccessID" | Confirmed | `supla-client.c:1362-1393` |
| 8 | AuthKey stored as bcrypt rounds 4 | Confirmed | `tools.c:649-660` |
| 9 | iOS: e-mail path sets `scc.Email`, optional one-time password, AuthKey and GUID from profile | Confirmed; the password is cleared after each connect attempt (`SuplaClient.m:519-530`) | `ios-transport-auth.md` 2.1 |
| 10 | iOS autodiscover is REST, Bearer-less | Confirmed in M1; the host is `SuplaCloudClientRepository.swift:30` (not re-read here, taken from M1) | M1 |
| 11 | M1 did not record that a failed registration can leave a client row | New finding | section 5 |
| 12 | M1 did not record the `_D` account-password path for access ID auto-assign on existing clients | New finding | section 4.4 |
| 13 | M1 did not record the new-client e-mail notification | New finding | section 5 |

## 8. Gaps and open items

- Runtime not checked: no live SRPC call, no registration against any cloud (rule of the plan). All conclusions are from code.
- The `_D` password is the account password as far as the code shows; whether a changed or hashed password format from
  newer cloud versions matters is not checked.
- The registration window duration for the public cloud is taken from the repo config (`supla.yaml`); the deployed value
  may differ.
- `supla_on_newclient` is empty in the migration that defines it; later migrations were not searched for an override
  (grep found only that migration and test dumps).
- Whether the public autodiscover service returns the same value as the cloud's own `target_url` is not in this repo (see
  the cloud-address finding file).
- Android AuthKey generator quality impact: design question (see section 2.1).
- The ADR-0015 header says "superseded by ADR-0016". ADR-0016 is itself superseded by ADR-0018
  (`docs/adr/0016-...`, `docs/adr/0018-...`). The sign-in decision in ADR-0015 is still the one CLAUDE.md describes; the
  header refers only to the scope list. Flagged for the design phase, not changed here.

## Rejected Information

| # | Information | Source | Rejection reason | Re-include if |
| --- | --- | --- | --- | --- |
| 1 | Client-side SRPC session loop, ping, reconnect and TLS options | `supla-client.c` iterate, `supla-socket.c` | Belongs to srpc-wire (Q1) | Q1 needs the login sequence timing |
| 2 | Device registration variants D/E/F/G and device switchover | `abstract_register_device.cpp`, `register_device_*.cpp` | Device side (M11); out of scope | Scope includes device firmware |
| 3 | Superuser authorisation request 420 / result 430, and the call handler | `superuser_authorization_request.cpp:50-66` | Covered by section 4.4 for the registration effect; the call itself is an admin path | Operator tooling in scope |
| 4 | Calibration, channel config and set-channel-function calls (520-1250 family) | `proto.h`, `call_handler/*` | Device configuration, not login | Scope includes device config screens |
| 5 | Push token registration 1120 and the push recipient table | `register_pn_client_token.cpp`, `pn_recipient_dao.cpp` | Push is M6 | Push notifications in scope |
| 6 | Alexa, Google Home and MQTT credential code | `supla-server/src/amazon/*`, `src/google/*`, `src/mqtt/*` | Other integrations, not the mobile login | Integrations in scope |
| 7 | Android `EspHtmlParser` and device GUID parsing | `supla-android/.../addwizard/model/EspHtmlParser.kt` | Device provisioning, not client login | Device provisioning in scope |
| 8 | `supla-server` authkey cache internals (size, locking) | `supla-server/src/conn/authkey_cache.cpp` | Performance detail; the result is the same as the DB path | Performance of login in scope |
| 9 | Cloud `TargetSuplaCloud` forwarding for `webapp-auth` (`TokenController.php:77-91`) | supla-cloud | Covered in the cloud-address finding | Multi-cloud sign-in in scope |
| 10 | Test SQL and dumps | `supla-core/sql/*`, `supla-cloud/tests/.../dumps` | Test fixtures | Test design (Q8) |

## Actor Relevance

None. The research plan defines no actors.

## Confidence

- High: variant selection, check order, result codes, DB writes, notification, window rules, token format and absence of a token login.
- Medium: consequences that need a runtime run (access-ID auto-assign on an account that has clients, the NULL-AuthKey
  acceptance for legacy rows, the password being the web password).
- Low: none in this file.
