# Research — web and management (M7b)

Date: 2026-12-13 · Tier: L1 · Type: mixed · Issues: #27 (part of #24)

## Question

What does the Supla Cloud web UI let a user do, through which REST API v3 calls and token scopes, and can a personal
access token (PAT) do each of them? Which of these does the official mobile app lack? Can a browser build of Ostoja
call the cloud (CORS), which of its dependencies and adapters work on the web, and what token-scope strategy would
management features need? This is input to a work breakdown of M7b and to an ADR superseding the current token
decision.

## Scope

Included: the `supla-cloud` checkout (controllers, routes, scopes, CORS configuration, Vue frontend), `supla-android`
and `supla-ios` for the mobile gap, Ostoja's code, pubspec, ADRs and SDD artifacts, public Supla docs and releases,
pub.dev and Flutter docs, and a read-only probe (GET and OPTIONS only) of the account's cloud and the public cloud
host.

Excluded: design decisions (which features to build, UI, architecture), M8/M9 beyond the CORS options, iOS build
details. No live write was made, `POST /api/webapp-auth` was not called, and no host, id, caption, e-mail, token,
IP or MAC is recorded.

## Sources consulted

- Plan and sources: `planning/research-plan.md`, `planning/sources.md`.
- Findings (eight gatherers): [devices and channels](analysis/findings/inv-devices-channels.md),
  [automation](analysis/findings/inv-automation.md), [organisation](analysis/findings/inv-organisation.md),
  [account and integrations](analysis/findings/inv-account-integrations.md),
  [scopes and tokens](analysis/findings/auth-scopes.md), [CORS](analysis/findings/cors-live.md),
  [Flutter web](analysis/findings/flutter-web.md), [mobile gap and docs](analysis/findings/mobile-gap-and-docs.md).
- Merge: [summary](analysis/findings/00-summary.md), [verification](analysis/findings/99-verification.md),
  [rejected](analysis/findings/98-rejected.md).

## Key findings

**K1. The Supla-run cloud blocks browser calls from any third-party origin** (high; V1). CORS on `^/api/` sends
`Access-Control-Allow-Origin` only to the deploy-time regex `CORS_ALLOW_ORIGIN`. The production cloud allows
`https://app.supla.org` and `https://cloud.supla.org` and refused a made-up origin, `localhost` (any port),
`127.0.0.1` and `null`, both on the account's cloud and the public host, for `/api/3/*` and the `webapp-auth`
preflight. Options seen: a proxy (sees the token, the password at sign-in and all data), a self-hosted cloud with its
own `CORS_ALLOW_ORIGIN` (M8), asking Supla to allow an origin, or a non-browser shell. SRPC cannot run in a browser
at all.

**K2. Almost the whole web UI is reachable with a PAT** (high; V2-V4). About 110 routes were inventoried. A PAT can
carry any of 24 scopes; it cannot hold `offline_access`, `state_webhook` or `mqtt_broker`. Webapp-only (need the
`webapp-auth` token): creating, listing and revoking PATs; OAuth apps and authorised apps; sessions and logout; the
device configuration-mode password; opening a valve closed by hand or flooding. State webhooks and MQTT credentials
need an OAuth client.

**K3. Token facts** (high in code; V2, V13). PATs never expire, their scope set is fixed at creation (adding a scope
means a new PAT and a new sign-in), there is no count limit in code, and a PAT never gets `ROLE_WEBAPP`. `_rw`
implies `_r`; `_ea` implies nothing. The webapp token lives 1200-1320 s with no refresh; three wrong passwords lock
sign-in for 1200 s. Confirming with one read-only `GET /api/3/token-info` is still open.

**K4. Scope gap for management** (high; V8-V10). The app's ten scopes cover schedule create/edit/delete
(`schedules_rw`) and reactions (`channels_rw`), and already allow deleting channels and whole measurement histories
(`channels_rw`). They do not cover scene or group create/edit/delete (`scenes_rw`, `channelgroups_rw`), devices
(`iodevices_r`/`_rw`), locations (`locations_rw`), access IDs, client apps, direct links or the account
(`accessids_*`, `clientapps_*`, `directlinks_*`, `account_*`).

**K5. Destructive effects and guards** (high in code; V9, V14). Guarded by `safe=1` (409 with a dependency list):
device delete, channel delete, channel function change, device disable, scene and group delete. Unguarded: whole
history delete, voltage-aberration delete, meter counter reset, factory reset, schedule delete, reaction delete,
user-icon delete (clears it from every channel), client-app delete (Ostoja's own SRPC client app is one). Full-replace
PUTs reset omitted fields: scene operations, schedule, location, client app (omitting `enabled` disables it), direct
link. Account deletion is a two-step e-mail flow whose second step is public.

**K6. Secrets in the API** (high). `include=password` returns location and access-ID passwords in plain text;
direct-link slugs run actions without a token; MQTT password regeneration returns the new password once in a
response header.

**K7. Cloud access-control oddities** (high in code, not probed; V5-V7). `PUT /accessids/{id}` checks only that the
access ID is the user's, with no scope: any authenticated token of the account, Ostoja's included, can change an
access ID's password, locations and client apps. `GET /notifications` and `GET /settings/mqtt-broker` need any
token. `PATCH /api/confirm-device-unlock/{device}` is public, guarded by the e-mailed code, like account deletion.

**K8. The official mobile apps do no REST management** (high for REST; V11). Android uses REST for reads only
(history, OCR images, one channel, icons). Over SRPC it renames channels, groups, locations and scenes, changes a
channel's function, opens the registration window and calibrates devices. Schedules, reactions, direct links, access
IDs, client apps and integrations exist only in the web UI. iOS adds nothing. REST equivalents exist for the captions
(PUT on channels, groups, scenes, locations).

**K9. Flutter web readiness** (high; V12). `fl_chart` and `http` support web (`http.Client()` becomes
`BrowserClient`); `flutter_secure_storage` is experimental on web, with the key in LocalStorage next to the
ciphertext; `path_provider` has no web support. `dart:io` appears only in `main.dart` and three adapters: the file
history store (ADR-0009), the SRPC client (ADR-0020/0021) and two `catch` clauses in `http_errors.dart`. A CORS
block would surface as `NotReachable`, indistinguishable from an offline cloud. `OstojaApp` requires the three live
factories, so a web entry point needs no-op versions.

**K10. API facts that bite a client** (high). Many behaviours depend on the `version` request value (for example
`safe` replaces `confirm` from 2.4; scenes and reactions need 2.4). Channel and device PUTs take `config` with
`configBefore` (merge on conflict). Measurement-log `limit` is 10000 in code, 5000 in the docs. The local OpenAPI
file is v2.3.0 and stale; the controllers are the source.

## Proposed order of management features

Evidence-based order for the work breakdown, not a decision. Criteria: scopes the app already holds or only read
scopes; destructive reach; effort from the inventories and the mobile-gap table; parity with the official app first.

| Step | Features | Scopes needed (new in bold) | Why here |
| --- | --- | --- | --- |
| 1 | Read-only management views: devices (status, firmware, connection), locations, client apps, access IDs, notifications config, account info | **`iodevices_r`**, `locations_r`, **`clientapps_r`**, **`accessids_r`**, `channels_r`, **`account_r`** | No writes; shows what later steps act on; all PAT-capable |
| 2 | Renames for locations, scenes and groups (official-app parity over REST); icon upload | **`locations_rw`**, **`scenes_rw`**, **`channelgroups_rw`**, `channels_rw` | Low effort and risk; the official app already does these |
| 3 | Schedule create and edit; reactions | `schedules_rw`, `channels_rw` (held) | No new scope; high effort (modes, triggers); medium risk, as they fire on real devices |
| 4 | Scene and group create, edit, delete | `scenes_rw`, `channelgroups_rw` | Full-replace PUTs; delete clears dependants unless `safe=1` |
| 5 | Locations create and delete; client apps enable and delete; access IDs; direct links | `locations_rw`, **`clientapps_rw`**, **`accessids_rw`**, **`directlinks_rw`** | Secrets (K6), lockout risk, and Ostoja's own client app can be deleted |
| 6 | Device and history operations: device edit, restart, identify, set time, OTA; history CSV; counter reset; history delete; device delete; factory reset | **`iodevices_rw`**, `channels_rw` | Most destructive and irreversible; last |
| — | Webapp-only actions: PAT management, OAuth apps, sessions, device password, valve open after manual close | `webapp-auth` token (step-up) | Needs a re-authentication path, not a PAT scope |
| — | Web build | — | Blocked on the Supla-run cloud by CORS (K1) until a hosting route is chosen |

## Contradictions

- **C1.** A gatherer said ADR-0018's status "superseded by ADR-0020" is a mistake. It is not: ADR-0020 carried the
  ten-scope rule forward and ADR-0021 superseded ADR-0020. The current token decision is ADR-0021, so a scope change
  supersedes ADR-0021. CLAUDE.md still names ADR-0018 for the scope list.
- **C2.** Docs say measurement-log `limit` ≤ 5000; code allows 10000. Code wins.
- **C3.** Gatherers cite different line numbers in `OAuthScope.php` for the same lists; content agrees.
- **C4.** The local OpenAPI file lists 28 paths; the controllers have many more. Controllers are the source.

## Open questions for the design

1. **Web build route.** Given K1: a proxy (who runs it, what it may log, how it is trusted), a self-hosted cloud only
   (M8), asking Supla to allow an origin, or no web build until M8/M9?
2. **Token strategy (ADR superseding ADR-0021).** One broad PAT, several PATs by feature group, read scopes in the
   PAT with a webapp-token step-up for writes, or step-up only for webapp-only actions? Each new scope forces a new
   sign-in (K3).
3. **Destructive actions.** Extend ADR-0013's confirmation rule to the unguarded operations in K5? Always send
   `safe=1` and show the 409 dependency list?
4. **Full-replace PUTs.** Read-modify-write with which conflict handling (the `configBefore` model exists only for
   channels and devices)?
5. **Browser token storage.** Accept `flutter_secure_storage` on web, keep the token in memory only, or a session
   store, given K9?
6. **Which management features go into the mobile build** (#24 says those that fit a phone), and in which order (the
   table above is a proposal)?
7. **Report K7 to Supla?** The access-ID PUT without a scope check widens what any Ostoja token can change.
8. **Web history store.** IndexedDB or localStorage behind the `HistoryStore` port, and whether 30 days still fit.
9. **Verify before relying on it:** one read-only `GET /api/3/token-info` (scope expansion, `expiresAt` 0); whether a
   password change deletes PATs; a `flutter build web` and `--wasm` smoke build.

## Confidence

- Inventory, scopes, webapp-only gates and destructive effects: high, from annotations and handlers with file and
  line; write behaviour (409, 400) not probed.
- CORS: high for the tested origins (code and live); the production regex itself is not visible.
- Flutter web: high for dependencies and `dart:io` places; no web build was run.
- Mobile gap: high for REST; medium for SRPC completeness. Effort and risk columns are assessments.
- Proposed order: medium; it combines verified scopes and destructive effects with assessed effort.
