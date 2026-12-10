# testing-dart: side effects of a read-only live SRPC test (Q8, part 3)

Gathered 2026-12-10. Local reading of supla-core only; no connection made. Paths relative to
`/home/lsawicki/Projects/CDV/supla/supla-core`. Facts are cited, not re-analysed: the registration flow is already
documented in M1 `core-client-registration.md` (Ostoja repo, `docs/sdd/research/2026-11-11-mobile-app-foundation/analysis/findings/`); this file re-checked the lines that decide side effects.

## Answer
A live SRPC test that registers a client (`REGISTER_CLIENT_B/C/D`) is not read-only for the account: it creates a client record the first time a GUID is used and updates the record on every later registration. Only the one-shot "WITH_AUTH" calls avoid creating or updating a record. Confidence: High for the server code path; Medium for what a hosted Supla Cloud deployment adds (not visible in this repo).

## Evidence

| # | Fact | Evidence |
| --- | --- | --- |
| 1 | For a GUID the account does not yet have, registration calls `add_client()`, which inserts a `supla_client` row (access id, guid, name, enabled=1, registration ip and date, last access ip and date, software and protocol version, auth key hash). | `supla-server/src/client/call_handler/abstract_register_client.cpp:191-258` (insert via `client_dao->add_client` at `:229-231`); `supla-server/src/client/client_dao.cpp:495-520` (`CALL supla_add_client`); `sql/TestDatabaseStructureAndData.sql:2352-2366` (test schema of that procedure) |
| 2 | The same stored procedure also inserts a row into `supla_email_notifications` with template `new_client_app` and the user id, so a new client queues an e-mail notification to the account owner. | `sql/TestDatabaseStructureAndData.sql:2362-2364` (test schema; the production schema lives in supla-cloud and was not read here: Medium) |
| 3 | New registration is refused unless client registration is enabled for the user (`client_reg_enabled >= UTC_TIMESTAMP()`) or the request carries a valid superuser e-mail + password (variant D). Without either: `REGISTRATION_DISABLED` (or `BAD_CREDENTIALS` if a password was sent). So the registration window is itself an account setting that someone has to open. | `abstract_register_client.cpp:191-202`; `client_dao.cpp:403-409` |
| 4 | A client limit applies: `limit_client - COUNT(supla_client)`; at 0 the result is `CLIENT_LIMITEXCEEDED`. A test client counts against the limit. | `abstract_register_client.cpp:204-207`; `client_dao.cpp:411-417` |
| 5 | For an existing GUID, registration calls `update_client()` -> `supla_update_client`, which rewrites `access_id`, `name`, `last_access_date`, `last_access_ipv4`, `software_version`, `protocol_version` (and `auth_key` when supplied). A repeat live test therefore changes the stored record each run, even though no new row appears. | `abstract_register_client.cpp:260-287, 393-398`; `client_dao.cpp:531-600`; `sql/TestDatabaseStructureAndData.sql:3569-3583` |
| 6 | A disabled client (`enabled = 0`) gets `CLIENT_DISABLED` and no update. | `abstract_register_client.cpp:393-395` |
| 7 | On the first client of an account with e-mail registration, an access id may be selected or created in the same step (`get_access_id` preference order enabled+active, enabled, any). This is also a write path on first use. | `abstract_register_client.cpp:209-227`; `client_dao.cpp:424-450` |
| 8 | For a GUID that is not yet registered, e-mail alone authorises the new registration (AuthKey is not checked); the AuthKey sent is stored and is required afterwards. Treat it as secret like a token. | `supla-server/src/conn/call_handler/abstract_register_object.cpp:42-89` (cited from M1; same lines as M1 `core-client-registration.md` section 2.2) |
| 9 | Registration commit happens before the access-id checks, so a registration that ends in `ACCESSID_NOT_ASSIGNED`, `ACCESSID_DISABLED` or `INACTIVE` still leaves the new or updated client row. | `abstract_register_client.cpp:400-420` |
| 10 | Authentication-only path (`restrict_to_authentication`): no client row is created (`CLIENT_NOT_EXISTS` 36 for an unknown GUID), no result is sent, and the `update_client` branch is skipped. Used by `EXECUTE_ACTION_WITH_AUTH`, `GET_CHANNEL_VALUE_WITH_AUTH` and PN token registration. It requires an already-registered GUID. | `abstract_register_client.cpp:379-383, 396, 429-462`; M1 `core-client-registration.md` section 2.1 |
| 11 | The server loads the user's lists and adds the client to the user's live client list on success; this is in-memory session state, removed on disconnect. | `supla-server/src/client/call_handler/register_client.cpp:75-88` |

## Consequences for a read-only live suite (facts, not decisions)
- "Read-only" can only be promised at the data level (no channel, scene, group or schedule is changed), not at the account level: a client record exists and its last-access fields move on every connect.
- The first run needs client registration opened by the account owner (or the owner's password sent in variant D); later runs with the same persisted GUID and AuthKey do an update, not an insert, and do not need the window to be open (existing client path at `:353-398` has no reg-enabled check).
- The record is visible to the owner in the Supla web UI as a client app with the name the test sends (inference: the record stores `name`; the cloud UI was not read). The name field is `SUPLA_CLIENT_NAME_MAXSIZE 201` bytes (`supla-common/proto.h`, per M1).
- The existing REST live suite already follows a comparable rule: its optional e-mail sign-in test creates and deletes `Ostoja · live-test` tokens on the account and is opt-in (CLAUDE.md "Commands", `just live`). There is no SRPC delete-client call in the registration handlers read here; deleting a client record happens in the web UI or REST (supla-cloud side not read: Low).
- Existing live tests send only `STOP` to the safe channel and only list scenes/groups/schedules (CLAUDE.md "Safety rules"); an SRPC live test that only registers and reads values would respect those rules at the data level.

## Gaps
- Whether hosted Supla Cloud rate-limits or alerts on client registrations, and the production `supla_add_client` body (supla-cloud migrations), were not read.
- Whether a REST-created personal token can substitute for registration was left to the srpc-login category.

## Rejected Information

| # | Information | Source | Rejection Reason | Re-include If |
| --- | --- | --- | --- | --- |
| 1 | Device registration (`supla_add_device`) side effects | `supla-server/src/device/` | Device side is out of scope | M11 |
| 2 | Push-notification client token registration side effects | `register_pn_client_token.cpp` | Push is M6 | M6 research |

## Actor Relevance

None: the research plan defines no actors.
