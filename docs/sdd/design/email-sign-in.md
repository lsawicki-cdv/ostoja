# Design: email-sign-in

Status: draft
Reads: docs/sdd/psp.md, docs/roadmap.md, docs/sdd/research/2026-12-06-email-sign-in/research.md,
docs/sdd/research/2026-12-06-email-sign-in/analysis/findings/00-summary.md,
docs/sdd/research/2026-12-06-email-sign-in/analysis/findings/99-verification.md,
docs/sdd/design/mobile-app-foundation.md, docs/sdd/threats/mobile-app-foundation.md,
docs/sdd/design/channel-writes.md, docs/adr/0002-mobile-app-uses-supla-cloud-rest-with-pat.md,
docs/adr/0003-test-strategy-fake-cloud-live-suite-patrol.md, docs/adr/0005-flutter-app-structure-and-rest-client.md,
docs/adr/0014-token-requires-channels-rw-checked-each-session.md

## 1. Problem

Ostoja signs in only with a personal access token (PAT) that the user makes in the Supla Cloud web UI and pastes.
The engineer wants Ostoja to replace the official Supla app for other users later. Those users sign in with their
Supla e-mail and password and stay signed in, so Ostoja must offer the same (roadmap M3b).

## 2. Goals and non-goals

Goals:

- **G1: e-mail sign-in.** The user signs in with e-mail and password. The sign-in server is `cloud.supla.org` by
  default, which reaches every account on Supla's public clouds through its broker, or an https server address the
  user types.
- **G2: stay signed in.** The user stays signed in until they sign out, revoke access in Supla Cloud, or the
  session-start check fails, as with a PAT today.
- **G3: what the phone keeps.** The password is never stored or logged. The phone keeps only a token with exactly
  the four scopes of ADR-0014.
- **G4: one PAT per install.** Each install keeps at most one live PAT of its own in the account: an e-mail sign-in
  deletes the PATs that earlier sign-ins on the same install created.
- **G5: PAT sign-in stays.** Signing in with a pasted PAT keeps working as today, as the second option on the screen.
- **G6: clear errors.** A wrong e-mail or password, a sign-in blocked after failed attempts, an account not yet
  activated, and an unreachable server each show their own message.

Non-goals:

- **Other routes:** OAuth (authorization code or a public client) and SRPC, both left for later (research K5–K8).
- **Keeping the password:** storing it, or signing in again in the background.
- **Revoking the PAT at sign-out**, because the app holds no token that may delete it.
- **Account management:** two-factor authentication (Supla has none), account creation, password reset.
- **Elsewhere on the roadmap:** several accounts (M7), iOS (M7), and publishing the app.

## 3. Constraints

- **Supla endpoints** (research K1, K2, K9; supla-cloud `4e2bfb5b`, production v26.11.01):
  - `POST /api/webapp-auth` is public only at `/api/webapp-auth` and `/api/<d.d.d>/webapp-auth`, not at `/api/3/`.
    Its body is `username` and `password`, and it needs no client id or secret.
  - Its answer holds `access_token`, `expires_in`, `target_url` and more. The token has every scope except
    `offline_access`, `state_webhook` and `mqtt_broker`, lasts about 1200 s, and cannot be refreshed.
  - `oauth-personal-tokens` (create, list, delete) accepts only such a webapp token, never a PAT.
- **Refusals** (K4): 401 means a wrong e-mail or password. 429 `locked` comes after 3 failures for the same e-mail
  and IP, and lasts 1200 s. 409 `disabled` means the account is not confirmed.
- **Tokens:** a PAT never expires (`expiresAt` 0), and every Supla token is `<random>.<base64(cloud url)>`
  (research G5), which `DecodeCloudAccount` already reads.
- **Architecture:** Clean Architecture B (ADR-0005). `domain/` and `use_cases/` import no Flutter, no
  `package:http` and nothing from `entry/` (`architecture_test.dart`).
- **Release builds** accept only `https://` (debug builds also allow `http://10.0.2.2`). The live suite's safe
  channel receives `STOP` only.
- **Safety:** never print or commit the token, the password, the e-mail or the cloud host.

## 4. Options considered

Options (research comparison table; chosen by the engineer, 2026-12-06):

- **A. Password once, then the app's own PAT (chosen).** `webapp-auth` gives a short token, the app uses it to
  create a PAT with the four scopes, and keeps only the PAT.
  - For: the simplest option. Users stay signed in forever without a stored password, the token keeps the least
    privilege, and the store, client, poll and session check do not change.
  - Against: it relies on undocumented endpoints, and it leaves one `Ostoja · <install id>` entry in the user's PAT
    list.
- **B. A public OAuth client.** Supla would list Ostoja as a public app, and sign-in would use the browser with
  PKCE, an https App Link and a 60-day rotating refresh.
  - For: the documented route.
  - Against: it is blocked until Supla approves the client, embeds the client secret in the app, and needs a domain,
    expiry and single-flight refresh in the client, plus new packages.
- **C. Keep the webapp token.** To stay signed in, the app would store the password and sign in again every ~20 min.
  - Against: a password at rest and an all-scope token on the phone.

Smaller choices, made in dialogue on 2026-12-06:

- **Earlier PATs:** each sign-in deletes this install's earlier PATs, as opposed to asking for the password at
  sign-out or never deleting.
- **Server:** `cloud.supla.org`, with an "Other server" field for an https address, as opposed to
  `cloud.supla.org` only or always typing the address.
- **PAT name:** `Ostoja · <install id>`, as opposed to adding the device model, which needs `device_info_plus`.
- **Live test:** an opt-in test that uses an e-mail and password from `~/.config/ostoja.env`, as opposed to the fake
  cloud only.

## 5. Chosen design

![Sign in with e-mail and password](../diagrams/email-sign-in/sign-in-with-password.svg)

Diagram source: [sign-in-with-password.puml](../diagrams/email-sign-in/sign-in-with-password.puml).
ADRs: [0015. E-mail sign-in creates the app's own personal access token][adr-0015] (proposed, supersedes ADR-0014).

[adr-0015]: ../../adr/0015-email-sign-in-creates-own-pat.md

### 5.1 Domain

- **New port `PasswordSignIn`** (`domain/repositories/password_sign_in.dart`):
  - `signIn(Uri server, String email, String password) -> WebappSession`.
  - `createPersonalToken(WebappSession, String name, Set<String> scopes) -> ({int id, String token})`, the new PAT
    and its id.
  - `personalTokens(WebappSession) -> List<PersonalToken>`.
  - `deletePersonalToken(WebappSession, int id)`.
- **New entities** (`domain/entities/personal_token.dart`):
  - `WebappSession(baseUrl, token)` is the short-lived webapp token and the account's cloud URL. Its `toString`
    shows only the host. It is never stored, and it is a separate type from `CloudAccount`, so it cannot reach
    `AccessTokenStore.save`.
  - `PersonalToken(id, name)` is an entry in the account's PAT list.
- **New exception `SignInRefused(reason)`**, with `reason` one of `wrongCredentials`, `locked` or `notConfirmed`. It
  lives in the port file, next to the port, as `MissingScopes` lives next to `SaveAccessToken`. It implements
  `Exception` and is not a `DomainError`, so the exhaustive `DomainError` switches in the list and history
  controllers stay as they are. Other failures are the existing `NotReachable` and `ServerError`.
- **`AccessTokenStore` gains `installId() -> String`.** It returns a random 32-bit hex id, 8 characters, created on
  first use and kept in secure storage under `ostoja.installId`. `clear()` does not remove it, so sign-out keeps it,
  and uninstalling removes it (`allowBackup="false"`).

### 5.2 Use case `SignInWithPassword`

`use_cases/sign_in_with_password.dart`, built from `PasswordSignIn`, `AccessTokenStore`, `DecodeCloudAccount` and
`SaveAccessToken`. `call(server, email, password) -> CloudAccount` runs:

1. `name = 'Ostoja · ${await store.installId()}'`.
2. `session = signIn(server, email, password)`. `SignInRefused`, `NotReachable` and `ServerError` pass through.
3. `(id, token) = createPersonalToken(session, name, requiredScopes)`.
4. `account = decodeCloudAccount(token)`, which gives the cloud URL from the PAT's suffix. Its exceptions, a
   suspicious address or a refused cleartext URL, become `ServerError('Unexpected answer from the cloud.')`. The URL
   decoded from the PAT must equal `session.baseUrl`; otherwise the result is also `ServerError`, and the PAT is
   never used.
5. `saveAccessToken(account)` checks the four scopes with `token-info` and saves the account (`MissingScopes`
   passes through).
6. Best effort, with every failure ignored: for each `personalTokens(session)` entry with the same `name` and an id
   other than the new PAT's, `deletePersonalToken(session, id)`.
7. Return `account`. `session` goes out of scope and expires in the cloud.

A failure after step 3 leaves the new PAT unsaved. It carries the install's name, so the next e-mail sign-in deletes
it.

### 5.3 Adapter `SuplaPasswordSignInClient`

`entry/adapters/supla_password_sign_in_client.dart` implements `PasswordSignIn` with its own `http.Client`, created
for one sign-in attempt and closed after it. Requests:

- **`signIn`:** `POST <server>/api/webapp-auth` with the JSON body `{"username": email, "password": password}`.
  Answers:
  - 200 with `access_token` and `target_url`: `WebappSession(target_url, access_token)`. A missing `target_url`
    means the server itself. `target_url` is parsed by the same URL rules as `DecodeCloudAccount`: https only unless
    cleartext is allowed, and no user info. A failure is `ServerError`.
  - 401: `wrongCredentials`. 429: `locked`. 409: `notConfirmed`.
  - Other statuses map as in `SuplaCloudRestClient`: 5xx and other 4xx to `ServerError`, transport errors to
    `NotReachable`.
- **PAT routes:** `POST`, `GET` and `DELETE <session.baseUrl>/api/3/oauth-personal-tokens[/<id>]`, each with
  `Authorization: Bearer <session.token>`.
  - `POST` sends `{"name": name, "scope": "channels_r channels_rw channels_ea locations_r"}` and reads `id` and
    `token`.
  - 401 and 403 become `ServerError('The cloud refused to create a token.')`, not `Unauthorized`, so they never
    trigger a sign-out path.
  - Any body that cannot be decoded is `ServerError`, as ADR-0005 requires.
- **Shared mapping:** the transport-error mapping (timeout, socket, client and handshake errors to `NotReachable`)
  moves out of `SuplaCloudRestClient._send` into a library-private helper in `entry/adapters/`, used by both
  adapters.
- **What the adapter keeps out of errors:** no request or answer body, header, e-mail, password or token appears in
  an exception message.

### 5.4 Sign-in screen and controller

- **Two modes, e-mail first.** `SignInScreen` opens in e-mail mode. A text button, "Sign in with an access token
  instead", switches to today's token form, unchanged. The token form's matching button is "Sign in with e-mail
  instead".
- **E-mail mode fields:**
  - E-mail, with `keyboardType: emailAddress`, `autocorrect: false` and the autofill hint `email`.
  - Password, with `obscureText: true`, `enableSuggestions: false`, `autocorrect: false` and the autofill hint
    `password`. It has no paste button, so the clipboard is never read; keyboard paste and password managers work.
  - Server: the line "Server: cloud.supla.org" with an "Other server" button. The button shows a URL field, checked
    by the same URL rules as `DecodeCloudAccount`.
- **Before sending:** above the button the screen states "Your e-mail and password will be sent to `<host>`.",
  using the host from the server field (threats T2). The "Sign in" button stays disabled while the e-mail or password
  is empty, or a request is in flight.
- **`SignInController`** gains:
  - `setEmail`, `setPassword` and `setServer`;
  - `signInWithPassword()`, which calls `SignInWithPassword` and on success calls `onSignedIn(account)` as the token
    path does;
  - `mode` (`email` or `token`), defaulting to `email`.

  The password is held only in the `TextEditingController` and in the call. The controller clears its copy when the
  call returns.
- **Messages:**

  | Outcome | Message |
  | --- | --- |
  | `wrongCredentials` | "Wrong e-mail or password." |
  | `locked` | "Too many failed attempts. Supla Cloud blocks sign-in from this network for 20 minutes." |
  | `notConfirmed` | "This Supla account is not activated yet. Open the link in the e-mail from Supla." |
  | `MissingScopes` | `missingScopesText`, as today |
  | Other `DomainError` | its message |
  | Anything else | the fixed text "Could not sign in" (threats T1) |

- **Revoke hint:** the footer text becomes: "Signing in with e-mail adds an access token named `Ostoja · <id>` to
  your Supla Cloud account (Security → Personal access tokens). Signing out keeps it there until you sign in with
  e-mail again on this phone, or revoke it." `<id>` is the install id, read from the store when the screen opens.
  The line about revoking a pasted token stays.
- **`OstojaApp`:** builds a `SignInWithPassword` with a new `SuplaPasswordSignInClient` per attempt, through a
  `passwordSignInFactory` parameter, as `restClientFactory` works. `main.dart` passes the production factory.
  - The default server comes from `OstojaApp.defaultSignInServer`, `https://cloud.supla.org` in production.
  - Patrol passes the fake cloud's address through `--dart-define`, as it does the token today.

### 5.5 Fake cloud

- **Start parameters:** `FakeSuplaCloud.start` gains `email` and `password`, both optional. When they are set,
  `POST /api/webapp-auth` is served. It answers:
  - for the right credentials, 200 with a fresh webapp token, which is `<random>.<base64 advertise url>`, along with
    `expires_in` 1200 and `target_url`;
  - otherwise 401, or 429 `locked` after 3 consecutive failures, until `/_control/reset`;
  - 409 when `/_control/account-disabled` is set.
- **PAT routes:** `GET`, `POST` and `DELETE /api/3/oauth-personal-tokens` accept only a webapp token, and answer 403
  to a PAT.
  - `POST` validates the name and the scope string, and returns `{id, name, token}`. The new token is
    `<random>.<base64 advertise url>`.
  - A created PAT is accepted as a bearer token with its scopes, so `token-info` returns them.
  - `DELETE` removes the token, which then gets 401.
- **Unchanged:** the token passed to `start(token:)` still works as today.
- **`/_control/` additions:** the new `account-disabled` control. `GET /_control/personal-tokens` lists names and
  ids for assertions.
- **`bin/serve.dart`:** prints a made-up e-mail and a random password next to the token, for `just ux`.

### 5.6 Live suite

- **New opt-in test:** `test/live/supla_cloud_live_test.dart` gains a test that runs only when both
  `OSTOJA_LIVE_EMAIL` and `OSTOJA_LIVE_PASSWORD` are set, and is skipped otherwise. It:
  1. runs `SignInWithPassword` against `https://cloud.supla.org`, with a test-only install id `live-test`, so the
     PAT is named `Ostoja · live-test`;
  2. checks the four scopes with `token-info`;
  3. signs in again, which deletes the first PAT, and checks through `personalTokens` that only the second PAT
     remains;
  4. deletes the second PAT with that session.
- **What it sends:** no action. It prints nothing about the account.
- **Setup:** `just live` still requires `OSTOJA_LIVE_TOKEN`. `docs/development-setup.md` §8 documents the two
  optional variables in `~/.config/ostoja.env` (mode 600).

### 5.7 Docs

- **CLAUDE.md:** the Supla Cloud facts gain `POST /api/webapp-auth` and the PAT routes. The safety rules add the
  password and the e-mail to what is never printed or committed.
- **`docs/development-setup.md`:** gains the live variables.
- **`docs/roadmap.md`:** marks M3b with the chosen route.

## 6. Architecture

Approach B, Clean Architecture (ADR-0005), with no deviation.

| Layer | Directory | New or changed |
| --- | --- | --- |
| Domain / Entities | `lib/domain/entities/` | `personal_token.dart`: `WebappSession`, `PersonalToken` |
| Domain / Repositories (ports) | `lib/domain/repositories/` | `password_sign_in.dart`: `PasswordSignIn`, `SignInRefused`; `access_token_store.dart`: `installId()` |
| UseCases | `lib/use_cases/` | `SignInWithPassword` (new); `DecodeCloudAccount` exposes its URL check as `parseCloudUrl(text, allowCleartext)` for the server field and `target_url` |
| Entry / Adapters | `lib/entry/adapters/` | `SuplaPasswordSignInClient` (new); `SecureAccessTokenStore.installId`; the shared transport-error helper |
| Entry / Framework | `lib/entry/flutter/sign_in/` | `SignInScreen` (e-mail mode), `SignInController` |
| Entry / Config | `lib/entry/config/app.dart`, `lib/main.dart` | `passwordSignInFactory`, `defaultSignInServer` |
| Tests | `test/unit`, `test/widget`, `test/integration`, `test/goldens`, `patrol_test`, `test/live` | see §8 |
| Fake cloud | `packages/supla_fake_cloud` | `webapp-auth`, PAT routes, controls, `serve.dart` |

## 7. Security-relevant surface

- **Inputs:**
  - the e-mail, password and server address typed by the user;
  - the `webapp-auth` answer (`access_token`, `target_url`);
  - the PAT list and the created PAT, all parsed defensively.

  `target_url` and the PAT's cloud URL come from the server, so both must pass the URL rules and must agree (§5.2
  step 4).
- **Trust boundaries:**
  - phone ↔ the sign-in server over HTTPS, with platform certificate validation as today;
  - sign-in server ↔ the account's cloud, which is Supla's broker forwarding the password, outside Ostoja's control;
  - phone ↔ the account's cloud for the PAT routes;
  - developer machine ↔ the real cloud in the opt-in live test.
- **Secrets:**
  - **The password.** It is held in memory for one sign-in, sent only in the body of one POST to the host shown on
    screen, and never stored, logged, put in an error text or put on the clipboard by the app.
  - **The webapp token.** It has every scope but three (account, devices, client apps, PATs …) and lasts about
    20 min. It is held in memory for one sign-in, never stored, and left to expire.
  - **The PAT.** Exactly four scopes, never expires, stored as today (ADR-0015).
  - **The live suite's password.** It sits in `~/.config/ostoja.env` (mode 600) next to the token.
- **Brute force:** the cloud locks an e-mail and IP pair after 3 failures. The app adds no retry: one tap sends one
  attempt.
- **Network exposure:** unchanged. The app opens no ports.
- **PSP §3 data:** the PSP §3 table is still empty. This feature adds the account's e-mail (personal data) and
  password (credential).
- **PSP §2 context:** the engineer intends to share the app with other users later, which would change the security
  context from personal use. This feature does not publish the app, and the tier stays L1 unless the PSP owner
  changes it.

## 8. Testing approach

| Level | What |
| --- | --- |
| Unit | `SignInWithPassword` with in-memory fakes: step order, the PAT name, exactly the four scopes, deleting only same-name, other-id PATs, ignored delete failures, a URL mismatch giving `ServerError`, refusals passing through; `parseCloudUrl`; `SecureAccessTokenStore.installId` (created once, kept by `clear`) |
| Adapter edge cases (`MockClient`) | `webapp-auth` 200/401/409/429/500, a missing `target_url`, an http `target_url` in release mode, bodies that cannot be decoded, PAT create/list/delete bodies and statuses, no secret in any error message |
| Integration (fake cloud, `test()`) | Full sign-in against the fake: the created PAT lists channels, a second sign-in deletes the first PAT, the lock after 3 failures, 409 |
| Fake-cloud package | The new routes and controls, a PAT refused on the PAT routes, a deleted PAT refused |
| Widget | E-mail mode first, mode switch, button enablement, host line, "Other server" validation, each message, the token form unchanged |
| Golden | The sign-in screen's e-mail mode, light and dark (the token-mode golden stays) |
| Patrol (`just ux`) | One test signs in with the fake's e-mail and password and reaches the list; the existing tests keep the token helper |
| Live (opt-in) | §5.6 |
| Architecture | `architecture_test.dart` unchanged and passing |

## 9. Open questions

None. The engineer answered the purpose, session length, approach, earlier PATs, server, live test and PAT name on
2026-12-06.

## 10. Behaviour changes and consequences

- **The sign-in screen opens in e-mail mode.**
  - Before: it asked only for a PAT.
  - Now: it opens with e-mail and password; the token form is one tap away.
  - Who relies on it: users, the Patrol `_signIn` helper, the sign-in widget tests and the golden.
  - Consequence: the Patrol helper and the widget tests switch to token mode first, and the golden is regenerated.
- **E-mail sign-ins create PATs in the account.**
  - Before: the app never wrote to the account's PAT list.
  - Now: an e-mail sign-in creates `Ostoja · <install id>` and deletes the install's earlier ones.
  - Who relies on it: the user's view of Security → Personal access tokens.
  - Consequence: one entry per install. A reinstall leaves its old entry until the user revokes it, which the
    footer text explains.
- **The app stores an install id.**
  - Before: the store held only the URL and the token.
  - Now: it also holds `ostoja.installId`, which survives sign-out.
  - Who relies on it: the backup exclusions (`android_config_test.dart`).
  - Consequence: no change there. The key is in secure storage, which is already excluded from backup.
- **The fake cloud gains routes.**
  - Before: one fixed bearer token, and no `webapp-auth` or PAT routes.
  - Now: it has the §5.5 routes and controls, and `serve.dart` also prints an e-mail and a password.
  - Who relies on it: the integration and fake-cloud tests, and `just ux`.
  - Consequence: existing tests keep working, because `start(token:)` is unchanged.
- **The live suite has an opt-in password test.**
  - Before: it used only the PAT.
  - Now: with the two variables set, it signs in and creates and deletes PATs on the account.
  - Who relies on it: the engineer's account.
  - Consequence: each run adds an `Ostoja · live-test` PAT and removes it. Three wrong passwords lock sign-in from
    the machine's IP for 20 minutes.

## 11. Effect on existing specs

| Artifact | Section | Statement | Kind | What holds now |
| --- | --- | --- | --- | --- |
| docs/sdd/design/mobile-app-foundation.md | 5.3 Flows, Sign in | "The user pastes a PAT." | stale | The user signs in with e-mail and password, from which the app creates its own PAT, or pastes a PAT (email-sign-in §5.2, §5.4; ADR-0015) |
| docs/sdd/design/mobile-app-foundation.md | 7 Security-relevant surface | "**Inputs:** the pasted PAT and the cloud URL decoded from it (or typed)" | stale | Also the e-mail, the password and the sign-in server address, and the `webapp-auth` answer (email-sign-in §7) |
| docs/sdd/design/mobile-app-foundation.md | 7 Security-relevant surface | "**Secrets:** the PAT (control of the account's channels within its scopes; never expires)." | stale | Also the password and the short-lived webapp token, held in memory for one sign-in and never stored (email-sign-in §7) |
| docs/adr/0003-test-strategy-fake-cloud-live-suite-patrol.md | Decision | "The same contract tests, tagged `live`, run on demand against the real cloud with a token" | stale | An opt-in live test also uses the account's e-mail and password, creating and deleting a PAT (email-sign-in §5.6) (ADR, not annotated) |

ADR-0014's decision on how the user gets the PAT changes: ADR-0015 supersedes it (§5). ADR-0002 is already
superseded by ADR-0014.

## 12. Assumptions

- `POST /api/webapp-auth` answers a native client as the code read shows (research K1, not run). The opt-in live
  test verifies it before release.
- `oauth-personal-tokens` answers under `/api/3/`.
  - `POST` takes `name` and a space-separated `scope`, and returns the new token's `id` and `token`.
  - `GET` lists `id` and `name`.
  - `DELETE /<id>` removes the token.

  This is from code read in the M1 research (`cloudrest-auth.md` §3.3) and is not run; the live test verifies it.
- A PAT made through `webapp-auth` on `cloud.supla.org` carries the account's own cloud URL (`svrN`) in its suffix,
  equal to `target_url`.
- The webapp token expires on its own after about 20 minutes. Supla offers no logout call that the app should make.
- Supla keeps `webapp-auth` and the PAT routes open to non-browser clients. If not, e-mail sign-in fails with a
  message, and PAT sign-in still works.
