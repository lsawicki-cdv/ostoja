# Findings: password, token and logging rules; M1 claims K2, K4, K16 to re-verify (category ostoja-test-safety, part 2)

Category: `ostoja-test-safety` (local only). Research: `email-sign-in` (M3b). Repo root:
`/home/lsawicki/Projects/CDV/ostoja`, HEAD `bdb3d45550d72d000bee01a6d2bdda1435d40171`. Brief: RQ5 (password, token,
logging), plus the M1 claims listed in the research plan. The M1 claims are recorded as claims to re-verify, not as
facts. Their external sources were read in M1 at commits `8cd3bbff3` (supla-core) and `099f50f73` (supla-cloud); the
supla-android and supla-ios repos have no commit SHA recorded in their M1 findings files. Nothing here was re-read
from those external repos (no web access in this category).

Placeholders only: no token, host, e-mail, caption or id is written here.

## 1. Password, token and logging rules in the project documents

| # | Rule | Source (file:line) | Status / note | Confidence |
| --- | --- | --- | --- | --- |
| R1 | PSP data table (sensitivity of stored data) is an empty template: no row for the PAT or any password. | `docs/sdd/psp.md:77-80` (blank rows under "Data | Sensitivity") | Empty; no password rule in the PSP | High |
| R2 | PSP §5 (d) "Access control protection [authn/authz, password storage, rate limiting]" is an empty row. | `docs/sdd/psp.md:118` | Empty | High |
| R3 | PSP §5 (g) "Data minimisation ... nothing sensitive in logs" and (k) "Security-relevant logging/monitoring" are empty rows. | `docs/sdd/psp.md:121`, `:125` | Empty. The only logging rule in the project is the design's "never logged" (R7) | High |
| R4 | PSP §5 (b) "no default/shared credentials" and (e) "Confidentiality ... key handling" are empty. | `docs/sdd/psp.md:116`, `:119` | Empty | High |
| R5 | Threat model T1: leak of the never-expiring PAT from the phone (backup, logs, clipboard). Mitigations: exclude secure storage from Android auto-backup; clear the clipboard after paste; tell the user how to revoke in the web UI. | `docs/sdd/threats/mobile-app-foundation.md:9-10`, `:19-21` | Approved 2026-11-11. Names the PAT only; no threat for a typed password | High |
| R6 | Threat model T8 (rate limiting or lockout from polling or retry storms) and T2 (token sent to a wrong host, host shown and confirmed before first request). | `mobile-app-foundation.md:16-17`, `:18-19`, `:22` | T8 is about the app's own polling, not a cloud-side lock on a password | High |
| R7 | Design "Secrets": the PAT is "Stored only in Keystore-backed secure storage; never logged, never in fixtures; the live suite reads it from an environment variable." | `docs/sdd/design/mobile-app-foundation.md:365-367` | Stated rule. Test evidence: `secure_access_token_store_test.dart` (section 2.1 of part 1), `android_config_test.dart` backup tests, `supla_cloud_rest_client_test.dart:902-911` (error message never holds the token). No test asserts "never logged" | High (rule); the "never logged" part is untested |
| R8 | ADR-0002 (superseded by ADR-0014) on the PAT: "A PAT that never expires is a long-lived secret on the phone: stored in Keystore-backed secure storage, revocable from the cloud web UI." | `docs/adr/0002-mobile-app-uses-supla-cloud-rest-with-pat.md:11-12` (context), `:29` (consequences) | Superseded: ADR-0014 supersedes it for scopes; the storage rule is carried by R7 | High |
| R9 | Design "Least privilege": "the app requests and checks only `channels_r`, `channels_ea`, `locations_r`". | `docs/sdd/design/mobile-app-foundation.md:368-369` | Stale: ADR-0014 adds `channels_rw` and says it is checked at each session start. Code: `sign_in_screen_test`/`save_access_token_test` require all four | High (stale statement confirmed by ADR-0014 header line 1-4 and code `save_access_token_test.dart:37`) |
| R10 | Code: `CloudAccount.toString` excludes the token. | `apps/mobile/test/unit/domain/cloud_account_test.dart:5-9` (test); production class not read in this pass | Test-enforced | High (test) |
| R11 | Code: the clipboard is read and cleared only on the paste button; typing leaves it alone. | `apps/mobile/lib/entry/flutter/sign_in/sign_in_screen.dart:28-41`; tests `sign_in_screen_test.dart:112-146` | Test-enforced | High |
| R12 | Code: the token field is `obscureText: true`, `enableSuggestions: false`, `autocorrect: false`. | `sign_in_screen.dart:82-88` | No test checks `enableSuggestions` / `autocorrect`; obscure is asserted at `sign_in_screen_test.dart:120` | High (code); partly tested |
| R13 | Code: no logging call exists in `apps/mobile/lib` or `packages/supla_fake_cloud/lib`; no HTTP logging interceptor. | grep over both `lib/` trees for `print(`, `debugPrint`, `logger`, `log(`: no hit | Absence by grep, not a proof of absence in a future build; no test pins it | Medium-High (grep) |
| R14 | Code: the `http` client adapter maps failures to domain errors and an error message never holds the token. | `supla_cloud_rest_client_test.dart:902-911` | Tested for `ServerError` only | High |
| R15 | Password rule: none in the PSP, ADRs, design or threat model. A typed e-mail password does not exist in the app today. The phrase "password" appears only in ADR-0002's list of cloud options and in the design's data sentence. | `grep -rn -i password docs/adr docs/sdd/design docs/sdd/threats` gives ADR-0002:11 only | Gap: no password handling rule exists to test against | High |
| R16 | Live suite: "Never print the token, host, captions or ids; failures show status/kind only." | `apps/mobile/test/live/supla_cloud_live_test.dart:17-18` (comment), `:4-5` | Comment-level rule, the code follows it in the read lines | High |

Stated rules without tests (for the design to decide): "never logged" (R7); password never stored or logged (no rule
exists, R15); lock or rate-limit handling after failed sign-in (none, R6).

### Declarative conclusions in these documents

| # | Claim | Speaker | Timestamp | Supporting Reasons (quoted) | Unsupported? |
| --- | --- | --- | --- | --- | --- |
| D1 | [DECLARATIVE: doc] "No residual risk is accepted beyond the token never expiring, which is inherent to Supla personal access tokens and is limited by revocation in the cloud." | `mobile-app-foundation.md:22-23` (threat discussion, approved) | Łukasz Sawicki (approver) with the assistant, 2026-11-11 (header line 4, 7) | The threat text gives no source for "inherent". The M1 cloud code gives the mechanism: `AccessToken` sets `expiresAt = 0` (M1 `cloudrest-auth.md:94-96`, see M1-claim section). "Limited by revocation" rests on the cloud's revoke route, which the M1 findings list as `DELETE /api/oauth-personal-tokens/{accessToken}` (`cloudrest-auth.md:97-99`) | Partly. The lifetime mechanism is supported by M1 code claim (to re-verify). The "limited by revocation" part has no test in Ostoja (the fake's `revoke-token` only simulates it) |
| D2 | [DECLARATIVE: doc] "Secrets: the PAT (control of the account's channels within its scopes; never expires)." | `mobile-app-foundation.md` via `docs/sdd/design/mobile-app-foundation.md:365-366` | Design author (approved design) 2026-11-11 | Same mechanism as D1 | Same as D1 |
| D3 | [DECLARATIVE: doc] ADR-0002 Context: "access tokens (PATs) that never expire and encode the cloud URL" | `docs/adr/0002-...md:11-12` | ADR author, 2026-11-11, status superseded | Stated; the "encode the cloud URL" part is supported by the token-suffix decode in `decode_cloud_account_test.dart:9-13` | Expiry part: same as D1. Superseded by ADR-0014 on scopes only |
| D4 | [DECLARATIVE: M1 cloudrest-auth.md] "Two scenarios produce non-expiring tokens we MUST preserve" (docblock quoted in M1) | `supla-cloud` `src/Auth/SuplaAccessTokenManager.php:31-43` (quoted in M1 `cloudrest-auth.md:216` and Declarative table row 1) | Repo author, undated | Quoted reasoning in M1: `expiresAt = 0` set by constructor and guard `expiresAt > 0` at `:48` | No (supported by code in M1 finding; re-verify at SHA) |

## 2. M1 claims K2, K4, K16 (claims to re-verify, not facts)

Each claim is quoted from `docs/sdd/research/2026-11-11-mobile-app-foundation/research.md`, then its cited M1 findings
with the exact lines the M1 finding gives. "Re-verify" means the web gatherers (or a later check) must confirm at a SHA.

### K2

- Claim (research.md:34): "The apps get their REST bearer token **over SRPC**; they have no OAuth/PKCE/PAT login." Confidence in M1: High.
- Cited: `android-findings.md` §2 and `ios-transport-auth.md`.
- Exact M1 lines supporting it:
  - `android-findings.md:15-18` (REST token only via SRPC: `SuplaClient.java:547-550`, `oAuthTokenRequest()` returns early when `!registered()`; no OAuth2 authorization-code, PKCE or PAT flow; grep for `pkce|code_challenge|authorization_code|authorize\?|personal.?access|client_id|/oauth` in `app/src/main` and `shared-core/src` returned no matches).
  - `android-findings.md:40-41` (`scOAuthTokenRequest` `SuplaClient.java:547-566`; `SuplaOAuthToken` `:56-75`, `:85-87`).
  - `android-findings.md:157` ("OAuth2 for REST. No auth-code, PKCE or PAT flow in the app; the only token path is SRPC `scOAuthTokenRequest`.").
  - `ios-transport-auth.md:11` ("REST calls authenticate with an OAuth2 bearer token obtained over SRPC.") and `:42` (`SUPLA/SuplaClient.m:1359-1372`, one request per 5 s).
- Re-verify: the grep is an absence claim over two directories of the Android repo at an unrecorded SHA. Re-check at a pinned SHA, including `supla-android` for any `/oauth` string in the whole tree (not only `app/src/main`). The iOS claim rests on `SuplaClient.m:1359-1372` and `:1040-1043`; confirm those lines at a SHA.
- Ostoja relevance (for RQ4/RQ5 only): the official apps do not use the cloud auth routes; the fake cloud and tests would not need an SRPC server for routes (a) and (b). Route (c) would need one (part 1, section 1).

### K4

- Claim (research.md:36): "REST auth for a third-party client: OAuth authorization-code (3600 s, 60-day rotating refresh, no PKCE; client created in the web app), webapp password grant (1200 s, no refresh), personal access tokens (never expire)." Confidence in M1: High. Cited: `cloudrest-auth.md`; `suplaext-public-docs.md`.
- Exact M1 lines supporting it (supla-cloud at `099f50f73`):
  - Auth-code with user client and refresh: `cloudrest-auth.md:58-65` (`src/Controller/Api/OAuthController.php:93`; `src/Auth/SuplaOAuth2.php:93`, `offline_access` check).
  - Lifetimes: `cloudrest-auth.md:136-145` (client_app 3600 s access, 5184000 s = 60 days refresh at `config/packages/supla.yaml:87`; user `:89`; declared "60 days" in comment).
  - Rotation: `cloudrest-auth.md:149-150` (`src/Auth/SuplaOAuth2.php:83-87`, `:97-99`). Reuse detection disabled: `cloudrest-auth.md:151-152` (`src/Auth/SuplaOAuth2.php:139-143`, call at `:142`).
  - Password grant: `cloudrest-auth.md:71-82` (`POST /api/webapp-auth` `TokenController.php:77-78`; `POST /api/webapp-tokens` `:97-99`; no refresh `SuplaOAuth2.php:93`; lifetime 1200 s `config/packages/supla.yaml:23`, `:86`). Lockout: `cloudrest-auth.md:84-86` (3 failed attempts lock the username 1200 s, `config/packages/supla.yaml:54-57`; `TokenController.php:120-127`).
  - Personal tokens: `cloudrest-auth.md:90-96` (`src/Entity/Main/OAuth/AccessToken.php:98-99` expiresAt 0; `src/Auth/SuplaAccessTokenManager.php:44-52`).
  - Route summary: `cloudrest-auth.md:194-197` (table: webapp password grant no refresh 1200 s; auth-code 3600 s, refresh 60 days).
  - PKCE: `cloudrest-auth.md:37` ("no `code_challenge` or PKCE handling in `src/` or `config/` (grep, no hit). Library support unverified."), `:202` (grep over `src/` and `config/`).
  - Public docs side: `suplaext-public-docs.md:72-77` (OAuth2 authorization-code only; "Access tokens approx 1 hour (example response `expires_in: 3610`), refresh tokens approx 30 days, authorization code approx 30 seconds"; personal tokens never expire).
- Contradiction inside M1 (not resolved in M1 beyond verification C4): refresh lifetime is 60 days in code (`cloudrest-auth.md:143`) and about 30 days in the public docs (`suplaext-public-docs.md:73`). `99-verification.md:31` (C4) resolves it in favour of the code "at the checked-out commit" (Medium). Re-verify at the target instance or a pinned SHA, and check whether the public docs are stale.
- Other M1-internal conflict: `cloudrest-auth.md:216-217` (Declarative row 2): `config/packages/fos_oauth_server.yaml:11-12` gives 300 s and 500 s, overridden at runtime by `config/packages/supla.yaml:84-90`. Anyone reading only the fos file would get wrong lifetimes.
- Documentation gap: `cloudrest-auth.md:220` (Declarative row 5): the static API spec declares only `authorizationCode`; the password grant for webapp and the broker flows are not in the static contract. Relevant to RQ1 (third-party usability; no public docs for the password grant).
- Re-verify: the lifetimes, the disabled reuse detection, the webapp client's `password`/`refresh_token` allowance (`cloudrest-auth.md:79`), the lockout values, and whether the webapp password grant is reachable from a non-webapp user-agent (M1 says "code path only; not exercised", `cloudrest-auth.md:208`). M1 notes the webapp token also gets a `download_token` with `channels_files` (`cloudrest-auth.md:87`, `SuplaOAuth2.php:100-109`).

### K16

- Claim (research.md:48): "Security-relevant: the Android app disables cert/hostname checks for non-`.supla.org` REST hosts in some cases; the core C client does no TLS peer verification; first device/client registration is authorised by e-mail alone." Confidence in M1: High. Cited: `android-findings.md` §2; `core-protocol-framing.md`; `core-client-registration.md`.
- Exact M1 lines supporting it:
  - Android custom trust: `android-findings.md:48-50` (custom trust manager applies when the token URL authority does not contain `.supla.org`; `core/networking/suplacloud/SuplaCloudConfigHolder.kt:59-65`).
  - `android-findings.md:51-52` (`checkServerTrusted` validates only when `certs.size > 1`, `SuplaCloudConfigHolder.kt:76-95`; a single-certificate chain is accepted without validation).
  - `android-findings.md:53` (`checkClientTrusted` empty, `:73-74`).
  - `android-findings.md:54-55` (`hostnameVerifier { _, _ -> true }`, `core/networking/suplacloud/OkHttpClientProvider.kt:53-54`).
  - `android-findings.md:56-57` (HTTP logging `BODY` in debug, `BASIC` in release, `OkHttpClientProvider.kt:38-44`; no `redactHeader`, so debug logs would include the Bearer header).
  - Core C client: `core-protocol-framing.md:13` (no peer verification, `supla-common/supla-socket.c:195-205`, `:676-700`), `:82` (no `SSL_get_verify_result`, `X509_check_host`, `SSL_set1_host`), `:84` (validation must be done by the embedding app).
  - Registration by e-mail: `core-client-registration.md:9` ("For a GUID that is not yet registered, the AuthKey is NOT checked: the object is authorised as soon as the e-mail resolves to a user", `abstract_register_object.cpp:59-63`); `core-client-registration.md:27-28` (`_D` / `_C` chosen when e-mail configured, `supla-client.c:1362`, `:1393`); `core-client-registration.md:54` (client registration disabled gives `REGISTRATION_DISABLED`).
  - Ports: `core-protocol-framing.md:12` (plain 2015, TLS 2016, TLS enabled by default, `svrcfg.c:58-62`).
- Note on scope: the Android trust-manager condition is `!authority.contains(".supla.org")` (`android-findings.md` §6 row 4 in its Declarative table, `SuplaCloudConfigHolder.kt:63`). The code comment says "private supla cloud instances only", broader than the code (M1 `android-findings.md` §6 row 4).
- Ostoja relevance: the Ostoja design says it uses the platform default validation, "no custom trust manager, unlike the official Android app, K16" (`docs/sdd/design/mobile-app-foundation.md:362-363`). The Ostoja network config is read in part 1, section 2.8. No Ostoja test checks TLS validation against a self-signed chain (the debug config allows cleartext only to the emulator alias).
- Re-verify: the `.supla.org` condition at a pinned SHA; whether the apps' own TLS stack (outside `supla-core`) verifies the chain (`core-protocol-framing.md:191`, unverified in M1); the `e-mail-only first registration` claim at the current `supla-core` SHA (M1 pinned `8cd3bbff3`, 2026-06-20).

## 3. Contradictions and gaps relevant to safety and testing

| # | Item | Sources | Note |
| --- | --- | --- | --- |
| G1 | Refresh lifetime: 60 days (code) vs about 30 days (public docs) | `cloudrest-auth.md:143`; `suplaext-public-docs.md:73`; `99-verification.md:31` (C4) | Code wins per M1 verification; re-verify |
| G2 | Design says the app checks only three scopes; ADR-0014 requires four | `design/mobile-app-foundation.md:368-369`; `ADR-0014` header and context; `save_access_token_test.dart:37` | Stale design statement; ADR-0014 is accepted |
| G3 | No password rule in PSP, ADRs, design or threats | R1-R4, R15 | Gap |
| G4 | "Never logged" has no test | R7, R13 | Gap |
| G5 | No fake route, no test, for expiry or refresh | part 1, F3, F8 | Gap |
| G6 | The recorded token-info cannot carry the real expiry (sanitiser hard-codes `expiresAt: 0`) | part 1, F4 | Gap for any route that expires tokens |
| G7 | M1 K2 grep is over two directories only at an unrecorded SHA | `android-findings.md:15-18` | Re-verify |

## Actor Relevance

No actors identified in the research plan. Not applicable.

## Rejected Information

| # | Information | Source | Why Rejected | Re-include If |
| --- | --- | --- | --- | --- |
| 1 | M1 password hashing and legacy md5 migration in `SuplaOAuthStorage` | `cloudrest-auth.md:229` | Cloud-side storage detail; the app never sees a stored hash. Route (a) would send the password to the cloud once | A route stores or sends passwords and the storage review is needed |
| 2 | M1 user password reset and e-mail flows (`UserController.php:462-569`) | `cloudrest-auth.md:232` | Account lifecycle; not a sign-in step the app would call | A design includes "forgot password" in the app |
| 3 | M1 broker and autodiscover flows (`ForwardRequestToTargetCloudException`, broker token lifetimes 86400 s / 5184000 s) | `cloudrest-auth.md:104-126` | Multi-server and M8/M9 scope; for the web gatherers | Route (a) or (b) must handle a non-home cloud |
| 4 | M1 Android F24/F35 superuser authorisation dialog (user name and password over SRPC) | `android-findings.md:97`, `:108` (F24, F35); `ios-transport-auth.md:56` (super-user login sent over SRPC, `SuplaClient.m:1384`) | It is the password path of route (c), not a test or fake fact here; the app-side gatherer and SRPC gatherer cover it | Route (c) is chosen; then it is a primary finding for the SRPC gatherer |
| 5 | M1 TLS note: "single-certificate chain accepted" in the Android trust manager | `android-findings.md:51-52` | Included in K16 above; repeated only once | Re-listed under K16 re-verification |
| 6 | M1 Android status screen authorisation not traced to its SRPC call | `android-findings.md:161` | Unresolved gap in M1, outside Ostoja's tests | SRPC gatherer finds the call |
| 7 | Patrol UX tests: sign-in is entered 20+ times through the UI | `apps/mobile/patrol_test/app_test.dart:103-108`, many callers | Covered in part 1 section 2.6 | A route changes the UI flow used by Patrol |
| 8 | Live-suite safe channel rule (STOP only) | `CLAUDE.md` safety section; `supla_cloud_live_test.dart:189-206` | Already a standing project rule; not a sign-in fact | A live sign-in test is proposed |

## Declarative Conclusions

Listed above in section 1 (D1 to D4). Each is tagged `[DECLARATIVE: doc]` or `[DECLARATIVE: M1 ...]` as shown.
Conclusions drawn from D1 (the "never expires" premise) in this file inherit its uncertainty: G5, G6 and R9-R10 rely
on the M1 mechanism that is not re-verified.
