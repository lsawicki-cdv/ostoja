# Findings: fake cloud, tests and live suite for sign-in (category ostoja-test-safety, part 1)

Category: `ostoja-test-safety` (local only, no web access). Research: `email-sign-in` (M3b). Repo root:
`/home/lsawicki/Projects/CDV/ostoja`, HEAD `bdb3d45550d72d000bee01a6d2bdda1435d40171` (branch `email-sign-in`
at the same commit; the working tree has only the untracked research folder). Paths are repo-relative with line numbers.
Brief questions: RQ5 (testing and safety), RQ4 (tests part).

Placeholders only: no token, host, e-mail, caption or id is written here. Test fixture tokens and the live
environment variables are named, never valued.

## 1. What the fake cloud serves for auth today

| # | Finding | Source | Confidence |
| --- | --- | --- | --- |
| F1 | The fake has one bearer token, fixed at start (`token` argument). Every `/api/3/*` request must carry `Authorization: Bearer <token>` or it gets 401. There is no user, no password, no login. | `packages/supla_fake_cloud/lib/src/server.dart:12-18`, `:24-31`, `:150-152` | High |
| F2 | `GET /api/3/token-info` returns the fixture `tokenInfo` (`expiresAt`, `scope`, `userShortUniqueId`). `scope` is overridden by the optional `scopes` list given to `start()`; when none is given the recorded scope string is used. | `server.dart:155-158`; `lib/src/state.dart:20`, `:44`; `fixtures/token_info.json` | High |
| F3 | The fixture `expiresAt` is `0` and the server never reads or enforces an expiry: there is no clock check anywhere in `server.dart` or `state.dart`. Expiry cannot be simulated today. | `fixtures/token_info.json`; `server.dart` (no time use outside measurement logs, `:197`) | High |
| F4 | The recorder's sanitiser hard-codes `expiresAt: 0`, `userShortUniqueId: 'user-placeholder'` and the scope string `channels_r channels_rw channels_ea locations_r` for the recorded token-info, whatever the live reply said. A recorded fixture therefore cannot show the real expiry or the real scopes. | `packages/supla_fake_cloud/lib/src/sanitiser.dart:7`, `:100-104`; `bin/record.dart:75-79`, `:94-96` | High (code). Consequence for routes (a)/(b) is an inference: Medium |
| F5 | Test controls under `/_control/`: `reset` (clears state, `_revoked`, `_failStatus`, `_failDelay`), `actions`, `revoke-token` (sets `_revoked`, every later `/api/3` call is 401 until reset), `fail` (`{status}` and/or `{delayMs}`, one-shot for the next `/api/3` call), `devices/<id>/offline`. No control touches credentials, expiry or refresh. | `server.dart:118-141`; `server.dart:121-125` (reset clears revoke) | High |
| F6 | Order of checks in `_api`: the one-shot `fail` status and delay are consumed and applied before the bearer check, so a `fail` reply can be 500 or 403 even for a wrong token. Only then `_revoked` or a wrong bearer gives 401. | `server.dart:143-152` | High |
| F7 | The `PUT /channels/{id}` branch returns 403 when the fake was started with a scope list that lacks `channels_rw`. This is the only scope-dependent behaviour on the server. | `server.dart:204-207` | High |
| F8 | No route exists for `/oauth/v2/token`, `/oauth/v2/auth`, `/api/webapp-auth`, `/api/webapp-tokens`, `/api/oauth-personal-tokens`, `/api/access-tokens`, `/server-info`, `/autodiscover` or any refresh endpoint. Each unknown route is 404 (`/api/3/*` unknown route is 404 after the auth check). | `server.dart:85-89`, `:220-221` (grep for these paths: no hit in `packages/supla_fake_cloud`) | High |
| F9 | No SRPC server, no TLS listener, no port 2015/2016 code exists in the fake. The fake is plain HTTP on `127.0.0.1` (`HttpServer.bind(InternetAddress.loopbackIPv4, port)`). | `server.dart:29-31`; `grep -rn "2016\|SRPC\|TLS\|SecureServer" packages/supla_fake_cloud` gives no hit | High |
| F10 | The fake accepts any `Authorization: Bearer <token>` equal to its own token. It never verifies that a token's last segment decodes to its own base URL; the URL is supplied to the app by the test (`baseUrl: Uri.parse(cloud.url)` in tests). | `server.dart:150`; `apps/mobile/test/integration/supla_cloud_rest_client_test.dart:36-38` | High |

Fake-cloud needs per route (what would have to be added; no design choice made here):

| Route | Fake-cloud parts it would need | Current state | Evidence of the cloud behaviour to mirror |
| --- | --- | --- | --- |
| (a) password grant | Credential check on a token route (username + password -> token), a non-zero `expiresAt` with real expiry checks, no refresh token, a lock after 3 failures (1200 s), a 409 `disabled` reply for an unconfirmed account, a `_control` to set or reset credentials and the clock | None of these exist (F3, F8) | M1 `cloudrest-auth.md:71-89` (see part 2) |
| (b) authorization code | Authorize step that cannot be done inside the app's own form (browser or custom-tab redirect), code -> token exchange, refresh with rotation, revocation; a `_control` to act as the user's consent; redirect handling in Patrol or a loopback listener in tests | None (F8). Redirect and browser paths are not exercised by any test today (see section 2) | M1 `cloudrest-auth.md:58-70`, `:136-152` |
| (c) SRPC | A TLS listener on a port, SRPC framing (`TSuplaDataPacket`, tag, version, call ids), registration and `oauth_token` calls, and an autodiscover stand-in if the app asks it. Largest addition; it is the M5 protocol surface | None (F9). Only the REST adapter is faked | M1 `core-protocol-framing.md:12-14`, `:66-84`; `core-client-registration.md:8-12` |

## 2. Tests that touch sign-in

Counts are from `grep` of `test(`, `testWidgets(` and `group(` lines. Layers follow `CLAUDE.md` (tests that open real
sockets use `test()`; widget tests use in-memory fakes; adapter edge cases use `MockClient`).

### 2.1 Unit (`apps/mobile/test/unit`)

| Test file | What it asserts about sign-in / tokens | Lines | Confidence |
| --- | --- | --- | --- |
| `use_cases/decode_cloud_account_test.dart` | token-to-URL decode (last `.` segment, base64, unpadded, URL-safe), manual URL fallback, `http` rejected unless cleartext allowed, user-info in address rejected | `:9`, `:15`, `:22`, `:33`, `:49`, `:59` | High |
| `use_cases/save_access_token_test.dart` | a token lacking only `channels_rw` is refused and nothing saved; `missingScopesText` names the sorted scopes; `Unauthorized` passed through, nothing saved; all scopes present -> saved | `:37`, `:54`, `:66`, `:82`, `:89` | High |
| `use_cases/check_saved_token_test.dart` | four scopes -> returns; missing one -> `MissingScopes` naming it; other errors passed through | `:26`, `:30`, `:49` | High |
| `use_cases/sign_out_test.dart` | clears token and history store; still clears history when the token store throws | `:34`, `:42`, `:51` | High |
| `domain/cloud_account_test.dart` | `toString` never contains the token (test value is a made-up string) and contains the host placeholder; equality by url and token | `:5`, `:14` | High |
| `entry/secure_access_token_store_test.dart` | load null when empty; save then load; clear; load null when only one of two values is stored | `:20`, `:24`, `:29`, `:35` | High |
| `entry/channel_list_controller_test.dart` | `Unauthorized` from a write signs out and is rethrown | `:482` | High |
| `architecture_test.dart` | layer rule (`domain/`, `use_cases/` may not import Flutter, `package:http`, `entry/`) | `architecture_test.dart:40-47` | High |

Not found in unit tests: a test for the password (no password exists in the app), for expiry handling, for refresh,
for a re-login path, for a 2FA or lockout reply.

### 2.2 Widget (`apps/mobile/test/widget`)

| Test file | Sign-in assertions | Lines | Confidence |
| --- | --- | --- | --- |
| `sign_in_screen_test.dart` (17 `testWidgets`/`test` entries) | single card; error banner colours; paste fills the obscured field and clears the clipboard (`Clipboard.setData` with `''`); typing does not touch the clipboard; host shown and verification only after confirming; trims pasted token; asks for URL when the token does not decode; hints at four scopes; names missing scopes; `Unauthorized` reason; rejects `http`; explains how to revoke; `NotReachable` message; unexpected error without leaking it; second confirm in flight ignored; refuses userinfo address; empty token -> error and no request | `sign_in_screen_test.dart:74`, `:96`, `:112`, `:134`, `:151`, `:176`, `:187`, `:210`, `:221`, `:239`, `:251`, `:264`, `:272`, `:284`, `:306`, `:329`, `:344` | High (names read; bodies partly read) |
| `app_test.dart` `group('saved token check')` | token lacking `channels_rw` -> sign-in screen with the scope message, store cleared, history cleared, the closed account is the saved one; `Unauthorized` -> sign-in with its message, store and history cleared; `NotReachable` and `ServerError` -> list stays, nothing cleared; slow check does not delay first load | `app_test.dart:394-440` (read to `:440`) | High |
| `accessibility_test.dart` | sign-in screen in two states (no error, inline error) | `accessibility_test.dart:428-434` | High |

The widget tests use the in-memory `_Verifier` / store fakes, not HTTP (`check_saved_token_test.dart:8-13` shows the
pattern; `app_test.dart` uses a fake client with `verifyFailure`). The fake-token string used in widget tests is a
made-up value with a made-up cloud host (`sign_in_screen_test.dart:27-29`); it is not a real token.

### 2.3 Golden

| Test | Note | Lines | Confidence |
| --- | --- | --- | --- |
| `test/goldens/screens_golden_test.dart` sign-in golden (`sign_in.png`, `test/goldens/goldens/ci/sign_in.png`) | In-memory controller, made-up data (`CLAUDE.md`: goldens use only in-memory fakes) | `screens_golden_test.dart:715-731` | High |

### 2.4 Integration (`apps/mobile/test/integration`, real socket to the fake)

| Test | What it covers | Lines | Confidence |
| --- | --- | --- | --- |
| `supla_cloud_rest_client_test.dart` `group('verify')` | `verify` returns the scopes the fake grants (four scopes set by restart) | `:48-64` | High |
| `group('errors')` | revoked token -> `Unauthorized` on `listChannels` and `verify`; 403 -> `Unauthorized`; 500 -> `ServerError`; slow answer -> `NotReachable`; connection refused -> `NotReachable`; an error message never contains the token | `:863-911` (`:864`, `:870`, `:875`, `:880`, `:889`, `:902`) | High |
| `group('writes against the fake cloud')` scope test | scopes without `channels_rw` -> rename gives `Unauthorized` | `:1978-1986` | High |
| `unexpected 2xx and 4xx answers` | 2xx bodies that do not parse become `ServerError` (not auth) | `:1048-1075` | Medium (not read in full) |

Gaps in integration: no test of a changing or expiring token, of re-login, of a token that becomes invalid between
polls on a cold start with `CheckSavedToken` (the app-level case is only covered in widget tests with fakes), or of
the `Bearer` header being absent from any log output (no logging code exists to test, see part 2 rules file).

### 2.5 Fake-cloud package tests (`packages/supla_fake_cloud/test`)

| Test | Covers | Lines | Confidence |
| --- | --- | --- | --- |
| `server_test.dart` | 401 without or with a wrong bearer (`:102-104`); `token-info` returns configured scopes (`:107-111`; the server was started with `scopes: ['channels_r']` at `:16`) | `:102-110` | High |
| `server_test.dart` | `revoke-token` makes the next request 401 (`:643-647`); `fail` one-shot | `:643-660` | High |
| `server_test.dart` | `reset` restores fixtures and clears revocation (`:717-722`) | `:717-722` | High |
| `server_test.dart` | user-icons: needs bearer and obeys `fail` (`:86-100`) | `:86-100` | High |
| `package_smoke_test.dart`, `sanitiser_test.dart` | not read in this pass; sanitiser's token-info rewrite is in `sanitiser.dart:100-104` | — | Not verified |

The fake-cloud test token used in `server_test.dart:9` is a made-up string with a base64 suffix. It is not a real token
and is not reproduced here.

### 2.6 Patrol (`apps/mobile/patrol_test/app_test.dart`, run by `just ux`, manual, ADR-0006)

| Test | What it does | Lines | Confidence |
| --- | --- | --- | --- |
| `_signIn` helper | enters the fake token into the first `TextField`, expects the host-confirmation dialog, taps `Confirm and sign in` | `app_test.dart:103-108` | High |
| `patrolTest('sign in, see list, toggle a switch')` and about 20 further `_signIn` callers | each test signs in through the UI against the fake cloud | `:135-137` and `:161`, `:185`, `:218`, ... `:727` | High |
| `patrolTest('revoked token returns to sign-in')` | signs in, calls `/_control/revoke-token`, expects the `Sign in` text within 30 s and no `Channels` | `app_test.dart:559-568` | High |
| Token and URL come from `--dart-define` (`FAKE_CLOUD_TOKEN`, `FAKE_CLOUD_CONTROL_URL`) | set by `justfile` `ux` recipe | `app_test.dart:15-17`; `justfile` (`ux` recipe, `--dart-define=FAKE_CLOUD_TOKEN=...`) | High |

Gaps in Patrol: no test of a wrong token shown on the sign-in screen against the fake (the only wrong-token check is
at unit/integration level); no test of the paste-and-clear-clipboard path on a device; no test of expiry (the fake
cannot expire a token); no browser or redirect flow.

### 2.7 Live suite (`apps/mobile/test/live/supla_cloud_live_test.dart`, run by `just live`)

| Item | Finding | Lines / source | Confidence |
| --- | --- | --- | --- |
| Tag and skip | `@Tags(['live'])`; `dart_test.yaml` skips the tag everywhere; `just live` runs `flutter test test/live --run-skipped` | `supla_cloud_live_test.dart:1-2`; `apps/mobile/dart_test.yaml:1-4`; `justfile` (`live` recipe) | High |
| Not in `just check` | `just check` runs only `test/unit test/widget test/integration test/goldens` | `justfile` (`check` recipe) | High |
| Input | Reads `OSTOJA_LIVE_TOKEN` (required, `setUpAll` fails if absent) and `OSTOJA_LIVE_SAFE_CHANNEL_ID` (optional, test skipped if absent); no password variable exists | `supla_cloud_live_test.dart:19-26`, `:30-33` | High |
| What it can cover | Only PAT-based reads: `verify` (`:35-38`), channel list and states, parsing, user icons, measurement logs (`:40-146`), a valve (`:170`); one write: `STOP` to the safe roller shutter, after checking it is a roller shutter (`:189-206`) | as cited | High |
| What it cannot cover | Any password sign-in (2FA, lockout, captcha, rate limit), `POST` token issue, authorization-code consent, refresh, SRPC registration, token expiry; it can only test a token that already exists | by absence in the file; `justfile` `live` recipe | High (absence in the read file) |
| Output safety | Comments say never print token, host, captions or ids; failures show status or kind only | `supla_cloud_live_test.dart:17` and `:4-5` comments | High (comment; the code was read at the listed lines) |

Limits stated by the project (carried, not re-verified): the live safe channel is a real roller shutter and live tests
send only `STOP` to it (`CLAUDE.md`, safety rules; memory note `live-safe-channel-stop-only`).

### 2.8 Android config tests (`apps/mobile/test/unit/entry/android_config_test.dart`)

| Test | Covers | Lines | Confidence |
| --- | --- | --- | --- |
| manifest disables backup and wires the XML configs | `allowBackup="false"`, `fullBackupContent`, `dataExtractionRules`, `networkSecurityConfig` | `:13-19` | High |
| backup rules exclude everything; data extraction rules exclude everything for cloud and transfer | `:29-50` | High |
| main network config forbids cleartext; debug config permits cleartext only to the emulator alias | `:56-66`, `:68-80` | High |

The manifest and XML files these tests read: `apps/mobile/android/app/src/main/AndroidManifest.xml:7-9`,
`res/xml/backup_rules.xml:3-7`, `res/xml/data_extraction_rules.xml:4-15`, `res/xml/network_security_config.xml:3`,
`debug/res/xml/network_security_config.xml:3-10`. Relevance: these tests protect the token store from backup. They do not
check that a password would be excluded from anything (no password exists).

## 3. Flow of the token in the app as seen from the tests (for RQ4 test mapping)

- Paste: `sign_in_screen.dart:28-41` reads the clipboard, sets the field, clears the clipboard (`setData('')`),
  then calls `setToken` and `decode`. Controller trims in `sign_in_controller.dart:36-37`, so the untrimmed value passed
  at `sign_in_screen.dart:38` is trimmed inside the controller. Test `sign_in_screen_test.dart:176-186` covers it.
- Field: `sign_in_screen.dart:82-88`: `obscureText: true`, `enableSuggestions: false`, `autocorrect: false`,
  `onChanged: _c.setToken`.
- Covered by: widget tests above; no test asserts the clipboard is cleared when the user types (the test at
  `:134-146` asserts no clipboard call while typing).

## 4. Gaps and no-evidence findings

- No test or fake exercises an expiring token, a refresh, or a re-login. `token-info` fixture has `expiresAt: 0` (F3).
- No fake route for any password or token-issuing endpoint (F8).
- No test would catch a Bearer token written to logs: the app has no logging call (see rules file), and no test
  checks an HTTP log interceptor, because none exists in `apps/mobile/lib` or `packages/supla_fake_cloud/lib` (grep for
  `print(`, `debugPrint`, `logger`, `log(` over both `lib/` trees returned no hit; `grep -rn -i "password\|debugPrint\|print(\|logger\|log("`).
- Patrol and live suites both need a real emulator or a real token; neither runs in CI (`ux.yml` manual, `live` not in
  `ci`).
- The `ux` recipe passes the fake token on the `patrol` command line as a `--dart-define` (`justfile`, `ux` recipe).
  The token is generated per run and the fake is local, so the exposure is limited to the developer's own process list
  for the length of the run. Low; noted only.

## Actor Relevance

No actors identified in the research plan (the plan states research is actor-agnostic). Not applicable.

## Rejected Information

| # | Information | Source | Why Rejected | Re-include If |
| --- | --- | --- | --- | --- |
| 1 | Fake-cloud `bin/serve.dart` prints the one accepted token to stdout for the `ux` run | `packages/supla_fake_cloud/bin/serve.dart:27-31` | Test harness detail; no effect on sign-in behaviour beyond F1 | The UX suite changes how the token reaches the app |
| 2 | Live recorder (`bin/record.dart`) reads the real token and host from its environment and never prints them | `packages/supla_fake_cloud/bin/record.dart:3`, `:70-72` | Fixture recording, not sign-in behaviour; safety already covered by the rules | A design adds a live sign-in step to the recorder |
| 3 | Android backup and network config tests | `android_config_test.dart:13-80` | Covered in section 2.8 for completeness; they support the token-storage rule, not route behaviour | Route choice depends on Android backup or network policy |
| 4 | Ostoja Android manifest/XML references for redirect setup | `apps/mobile/android/app/src/main/AndroidManifest.xml` | No intent filter or redirect scheme exists today; route (b) redirect config belongs to the app-side gatherer | Route (b) is chosen and redirect handling must be tested |
| 5 | Fake-cloud `sanitiser_test.dart`, `package_smoke_test.dart` not read | `packages/supla_fake_cloud/test/` | Not sign-in tests on the file names; not opened in this pass | A test of token-info sanitising is needed for a route |
| 6 | Web-side scope set for webapp tokens (`OAuthScope.php`) | M1 `cloudrest-auth.md:187-191` | Cloud-side fact for the web gatherers, not a test or safety fact here | Route (a) scope check is designed |
| 7 | `justfile` `live` recipe checks `OSTOJA_LIVE_TOKEN` only; the sanitiser rewrites `userShortUniqueId` | `justfile` (`live`), `sanitiser.dart:100-104` | Already captured in section 2.7 and F4 | Recorder output format changes |

## Declarative Conclusions

No declarative conclusion from this category is tagged `[DECLARATIVE: doc]` in this file. The statements that
could distort a finding (the threat model's "never expiring" premise and the design's secrets rule) are in the rules
file, with their sources.
