# Design — email-sign-in

Status: approved
Approved-by: Łukasz Sawicki · 2026-12-06
Reads: docs/sdd/psp.md, docs/roadmap.md, docs/sdd/research/2026-12-06-email-sign-in/research.md,
docs/sdd/research/2026-12-06-email-sign-in/analysis/findings/00-summary.md,
docs/sdd/research/2026-12-06-email-sign-in/analysis/findings/99-verification.md,
docs/sdd/design/mobile-app-foundation.md, docs/sdd/threats/mobile-app-foundation.md,
docs/sdd/design/channel-writes.md, docs/sdd/threats/channel-writes.md, docs/sdd/design/ux-refresh.md,
docs/adr/0002-mobile-app-uses-supla-cloud-rest-with-pat.md, docs/adr/0003-test-strategy-fake-cloud-live-suite-patrol.md,
docs/adr/0005-flutter-app-structure-and-rest-client.md, docs/adr/0014-token-requires-channels-rw-checked-each-session.md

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
- **G3: what the phone keeps.** Neither the password nor the e-mail is stored or logged. The phone keeps only a token
  with exactly the four scopes of ADR-0014.
- **G4: one PAT per install.** Each install keeps at most one live PAT of its own in the account: an e-mail sign-in
  deletes the PATs that earlier sign-ins on the same install created.
- **G5: PAT sign-in stays.** Signing in with a pasted PAT keeps working as today, as the second option on the screen.
- **G6: clear errors.** A wrong e-mail or password, a sign-in blocked after failed attempts, an account not yet
  activated, and an unreachable server each show their own message.

> Superseded by scenes-groups-schedules design §11 · 2026-12-06: G3 — the phone keeps only a token with exactly the
> eight scopes of ADR-0016.
>
> Superseded by cloud-schedules design §11 · 2026-12-08: G3 — the phone keeps only a token with exactly the ten
> scopes of ADR-0018.
>
> Superseded by live-updates design §11 · 2026-12-10: G3 — the password is never stored; the phone also keeps the
> e-mail, SRPC host, GUID and AuthKey in secure storage while the install is registered for live updates, never
> logged (live-updates design G4).
>
> Superseded by web-build design §11 · 2026-12-14: G2 — in the web build the sign-in also ends when the tab closes,
> or when an e-mail sign-in in another tab revokes its PAT (web-build design §5.3).
>
> Superseded by management-token design §11 · 2026-12-23: G3 — the stored token has exactly the fourteen scopes of
> ADR-0024.

Non-goals:

- **Other routes:** OAuth (authorization code or a public client) and SRPC, both left for later (research K5–K8).
- **Keeping the password:** storing it, or signing in again in the background.
- **Revoking the PAT at sign-out**, because the app holds no token that may delete it.
- **Account management:** two-factor authentication (Supla has none), account creation, password reset.
- **Elsewhere on the roadmap:** several accounts (M7), iOS (M7), and publishing the app.

> Superseded by live-updates design §11 · 2026-12-10: e-mail sign-in also registers the install over SRPC
> (live-updates design G3); OAuth stays for later.
>
> Superseded by management-token design §11 · 2026-12-23: during a management unlock the app holds a token that could
> delete the PAT; the decision stands, sign-out leaves the PAT in the account (ADR-0024).

## 3. Constraints

- **Supla endpoints** (research K1, K2, K9; supla-cloud `4e2bfb5b`, production v26.11.01):
  - `POST /api/webapp-auth` is public only at `/api/webapp-auth` and `/api/<d.d.d>/webapp-auth`, not at `/api/3/`.
    Its body is `username` and `password`, and it needs no client id or secret.
  - Its answer holds `access_token`, `expires_in`, `target_url` and more. The token has every scope except
    `offline_access`, `state_webhook` and `mqtt_broker`, lasts about 1200 s, and cannot be refreshed.
  - `oauth-personal-tokens` (create, list, delete) accepts only such a webapp token, never a PAT.
- **Refusals** (K4): 401 means a wrong e-mail or password, 429 `locked` comes after 3 failures and lasts 1200 s, and
  409 `disabled` means the account is not confirmed. The lock is keyed by e-mail and the client IP the account's
  cloud sees. Behind `cloud.supla.org` that may be the broker's IP, not the phone's (research C7, unresolved).
- **Tokens:** a PAT never expires (`expiresAt` 0), and every Supla token is `<random>.<base64(cloud url)>`
  (research G5), which `DecodeCloudAccount` already reads.
- **Architecture:** Clean Architecture B (ADR-0005). `domain/` and `use_cases/` import no Flutter, no
  `package:http` and nothing from `entry/` (`architecture_test.dart`).
- **Release builds** accept only `https://` (debug builds also allow `http://10.0.2.2`). The live suite's safe
  channel receives `STOP` only.
- **Safety:** never print or commit the token, the password, the e-mail or the account's cloud host.
  `cloud.supla.org` is Supla's public default, named in code and docs.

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

> Superseded by scenes-groups-schedules design §11 · 2026-12-06: option A's PAT has the eight scopes of ADR-0016.
>
> Superseded by cloud-schedules design §11 · 2026-12-08: option A's PAT has the ten scopes of ADR-0018.
>
> Superseded by management-token design §11 · 2026-12-23: option A's PAT has the fourteen scopes of ADR-0024.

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
ADRs: [0015. E-mail sign-in creates the app's own personal access token][adr-0015] (accepted, supersedes ADR-0014).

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
    shows neither the token nor the host. It is never stored, and it is a separate type from `CloudAccount`, so it
    cannot reach `AccessTokenStore.save`.
  - `PersonalToken(id, name)` is an entry in the account's PAT list.
- **New exception `SignInRefused(reason)`**, with `reason` one of `wrongCredentials`, `locked` or `notConfirmed`. It
  lives in the port file, since the port's adapter raises it. It implements
  `Exception` and is not a `DomainError`, so the exhaustive `DomainError` switches in the list and history
  controllers stay as they are. Other failures are the existing `NotReachable` and `ServerError`.
- **`AccessTokenStore` gains `installId() -> String`.** It returns a random 32-bit hex id, 8 characters, created on
  first use and kept in secure storage under `ostoja.installId`. `clear()` does not remove it, so sign-out keeps it,
  and uninstalling removes it (`allowBackup="false"`).

> Superseded by web-build design §11 · 2026-12-14: the web build keeps the install id in the browser's local storage;
> sign-out keeps it and clearing the site's data removes it (web-build design §5.3).
>
> Superseded by management-token design §11 · 2026-12-23: `WebappSession` also has `expiresIn`, and `PasswordSignIn`
> also has `accountId` and `revoke` (management-token design §5.2).

### 5.2 URLs

- **`parseCloudUrl(String text, {required bool allowCleartext}) -> Uri`** becomes a top-level function in
  `use_cases/decode_cloud_account.dart`. It holds the URL rules `DecodeCloudAccount` applies today:
  - http or https only, and `http` only when cleartext is allowed;
  - a host is required, and user info is refused.

  It throws the existing `UrlNeeded`, `CleartextRejected` and `SuspiciousAddress`. `DecodeCloudAccount` calls it
  and behaves as before.
- **`sameCloud(Uri a, Uri b) -> bool`**, in the same file: true when scheme, lower-cased host and effective port
  (443 for https, 80 for http when no port is given) are equal. Path, query and a trailing slash are ignored.
- **Origins only.** The sign-in server and `session.baseUrl` are reduced to their origin (scheme, host, port) before
  a request path is appended. A typed path or trailing slash is dropped.
- **`suplaCloud`** is the constant `https://cloud.supla.org` in the same file. It is the production default server.

### 5.3 Use case `SignInWithPassword`

`use_cases/sign_in_with_password.dart`, built from `PasswordSignIn`, `AccessTokenStore`, `DecodeCloudAccount` and
`SaveAccessToken`. `call(Uri server, String email, String password) -> CloudAccount` runs:

1. `name = 'Ostoja · ${await store.installId()}'`.
2. `session = signIn(server, email, password)`. `SignInRefused`, `NotReachable` and `ServerError` pass through.
3. **Check where the session lives** (threats T2, §7). When `sameCloud(server, suplaCloud)`, whether it is the
   default or typed under "Other server", the session's host must be `cloud.supla.org` or end with `.supla.org`.
   The check compares with the constant, not with `OstojaApp.defaultSignInServer`, so Patrol's fake server is not
   subject to it. Otherwise the result is
   `ServerError('Unexpected answer from the cloud.')` and nothing more is sent.
4. `(id, token) = createPersonalToken(session, name, requiredScopes)`.
5. `account = decodeCloudAccount(token)`, which gives the cloud URL from the PAT's suffix.
   - Any of its exceptions (`UrlNeeded`, `SuspiciousAddress`, `CleartextRejected`) becomes
     `ServerError('Unexpected answer from the cloud.')`.
   - If `sameCloud(account.baseUrl, session.baseUrl)` is false, the result is `CloudMismatch(host)`, a new exception
     next to `SignInRefused` carrying the PAT's host. Its message is "The server reports its address as `<host>`.
     Enter `<host>` as the server." This happens when an "Other server" address differs from the address the cloud
     is configured with. The PAT is never used against the other host.
6. `saveAccessToken(account)` checks the four scopes with `token-info` and saves the account (`MissingScopes`
   passes through).
7. If step 5 or 6 fails, `deletePersonalToken(session, id)` is attempted, best effort, so an unsaved PAT does not
   stay in the account. The original error is then rethrown.
8. Best effort, with every failure ignored: for each `personalTokens(session)` entry with the same `name` and an id
   other than `id`, `deletePersonalToken(session, id)`.
9. Return `account`. `session` goes out of scope and expires in the cloud.

> Superseded by scenes-groups-schedules design §11 · 2026-12-06: step 6 checks the eight scopes of ADR-0016.
>
> Superseded by cloud-schedules design §11 · 2026-12-08: step 6 checks the ten scopes of ADR-0018.
>
> Superseded by management-token design §11 · 2026-12-23: step 6 checks the fourteen scopes of ADR-0024.

### 5.4 Adapter `SuplaPasswordSignInClient`

- **Construction:** `entry/adapters/supla_password_sign_in_client.dart` implements `PasswordSignIn`.
  - Constructor: `SuplaPasswordSignInClient({required bool allowCleartext, Duration timeout = 10 s, http.Client?
    httpClient})`.
  - One instance serves one sign-in attempt. `close()` releases its `http.Client`, and `SignInController` calls it
    when the attempt ends.
- **`signIn`:** `POST <server>/api/webapp-auth` with the JSON body `{"username": email, "password": password}`.
  Answers:
  - 200 with `access_token` and `target_url`: `WebappSession(target_url, access_token)`. A missing `target_url`
    means the server itself. `target_url` goes through `parseCloudUrl(…, allowCleartext)`, and a failure is
    `ServerError`.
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

> Superseded by scenes-groups-schedules design §11 · 2026-12-06: the `POST` scope string holds the eight scopes of
> ADR-0016.
>
> Superseded by cloud-schedules design §11 · 2026-12-08: the `POST` scope string holds the ten scopes of ADR-0018.
>
> Superseded by management-token design §11 · 2026-12-23: the `POST` scope string holds the fourteen scopes of ADR-0024.
>
> Superseded by management-token design §11 · 2026-12-23: the session from `signIn` also carries `expires_in` when the
> answer has a usable one; only the management unlock needs it (management-token design §5.2, §5.3).
>
> Superseded by management-token plan T11 · 2026-12-23: one instance serves one e-mail sign-in, one management unlock or
> one revoke; `ManagementLock` also creates instances through `passwordSignInFactory` and closes them
> (management-token design §5.5).

### 5.5 Sign-in screen and controller

- **Two modes, e-mail first.** `SignInScreen` opens in e-mail mode. A text button, "Sign in with an access token
  instead", switches to today's token form, whose fields, texts and host confirmation stay as they are. The token
  form's matching button is "Sign in with e-mail instead".
- **E-mail mode fields:**
  - E-mail, with `keyboardType: emailAddress`, `autocorrect: false` and the autofill hint `email`.
  - Password, with `obscureText: true`, `enableSuggestions: false`, `autocorrect: false` and the autofill hint
    `password`. It has no paste button, so the clipboard is never read; keyboard paste and password managers work.
  - Server: the line "Server: cloud.supla.org" with an "Other server" button. The button shows a URL field, checked
    with `parseCloudUrl` when "Sign in" is tapped. The checks give "Enter a valid server URL starting with
    https://", "Only https:// server URLs are accepted." and "This server address looks suspicious".
- **Before sending:** above the button the screen states "Your e-mail and password will be sent to `<host>`.",
  using the default host, or the host of the "Other server" field once it parses (threats T2). While that field is
  open and empty or unparseable, the line is hidden and "Sign in" is disabled. "Sign in" is also disabled while the
  e-mail or password is empty, or a request is in flight.
- **`SignInController`** gains:
  - constructor dependencies: `AccessTokenStore` (passed to `SignInWithPassword`, which calls `installId()`; the
    controller itself reads it only for the footer's id), `passwordSignInFactory`,
    `defaultSignInServer`, plus the `DecodeCloudAccount` and `SaveAccessToken` it already has;
  - `setEmail`, `setPassword` and `setServer`;
  - `signInWithPassword()`, which builds a `SignInWithPassword` with a fresh client from `passwordSignInFactory`,
    runs it, closes the client, and on success calls `onSignedIn(account)` as the token path does;
  - `mode` (`email` or `token`), defaulting to `email`.

  The password lives in the password field and in the controller's copy, set by `setPassword`. The controller
  clears its copy, and the screen clears the field, on success and when the screen is disposed. After a failure
  both keep the text, so the user can correct and retry. The e-mail is not stored or pre-filled at the next sign-in.
  On success, `onSignedIn(account)` opens the list as the token path does. `_showList` reuses the client that
  `SaveAccessToken`'s per-account verifier built for the same account.
- **Messages:**

  | Outcome | Message |
  | --- | --- |
  | `wrongCredentials` | "Wrong e-mail or password." |
  | `locked` | "Too many failed attempts. Supla Cloud blocks sign-in for this e-mail for 20 minutes." |
  | `notConfirmed` | "This Supla account is not activated yet. Open the link in the e-mail from Supla." |
  | `CloudMismatch` | its message (§5.3 step 5) |
  | `MissingScopes` | "Supla Cloud gave the new token fewer permissions than needed: `<names>`." |
  | Other `DomainError` | its message |
  | Anything else | the fixed text "Could not sign in" (threats T1) |

- **Revoke hint:** the footer, shown in both modes, becomes: "Signing in with e-mail adds an access token named
  `Ostoja · <id>` to your Supla Cloud account (Security → Personal access tokens). Signing out keeps it there until
  you sign in with e-mail again on this phone, or revoke it." `<id>` is the install id, read from the store when the
  screen opens. The existing line about revoking a pasted token stays.

> Superseded by web-build plan T12 · 2026-12-14: the footer says "Security > Personal access tokens" (ASCII ">"
> instead of "→") on every platform, because Roboto has no arrow glyph and the web build's fallback-font fetch is
> same-origin and 404s (web-build design §5.7).
- **`OstojaApp` wiring:**
  - New parameters `passwordSignInFactory` (`PasswordSignIn Function()`, required, alongside `clientFactory`) and
    `defaultSignInServer` (`Uri`, default `suplaCloud`). Every place that builds `OstojaApp` passes the factory:
    `main.dart`, `test/widget/app_test.dart` (an in-memory fake) and `patrol_test/app_test.dart`.
  - `main.dart` passes `() => SuplaPasswordSignInClient(allowCleartext: kDebugMode)`.
    `patrol_test/app_test.dart` passes `() => SuplaPasswordSignInClient(allowCleartext: true)`, for the fake at
    `http://10.0.2.2`.
  - Patrol passes the fake cloud's address as the default server, plus its e-mail and password, through the new
    `--dart-define`s `FAKE_CLOUD_EMAIL` and `FAKE_CLOUD_PASSWORD` next to `FAKE_CLOUD_TOKEN`. The `just ux` recipe
    reads them from `serve.dart`'s output.

> Superseded by live-updates design §11 · 2026-12-10: the line before sending also says the password is sent once to
> the account's Supla server for live updates (live-updates design §5.7).
>
> Superseded by live-updates design §11 · 2026-12-10: the e-mail is stored for SRPC login when registration
> succeeds; it is still not pre-filled at the next sign-in.
>
> Superseded by web-build design §11 · 2026-12-14: the web build shows "Server: cloud.supla.org" without the "Other
> server" button (web-build design §5.6).

### 5.6 Fake cloud

- **Start parameters:** `FakeSuplaCloud.start` gains:
  - `email` and `password`, both optional;
  - `advertiseUrl`, which defaults to the server's own `url` and is set by `serve.dart` from `--advertise-url`. The
    webapp tokens, `target_url` and the PATs the fake mints use it.
- **`POST /api/webapp-auth`** is served when `email` and `password` are set. It answers:
  - for the right credentials, 200 with a fresh webapp token, which is `<random>.<base64 advertiseUrl>`, along with
    `expires_in` 1200 and `target_url` = `advertiseUrl`;
  - otherwise 401, or 429 `locked` after 3 consecutive failures, until `/_control/reset`;
  - 409 when `/_control/account-disabled` is set.
- **PAT routes:** `GET`, `POST` and `DELETE /api/3/oauth-personal-tokens` accept only a webapp token, and answer 403
  to a PAT.
  - `POST` requires a non-empty `name` and a `scope` that is a space-separated subset of the cloud's scope names,
    and answers 400 otherwise. It returns `{id, name, token}`. The new token is
    `<random>.<base64 advertiseUrl>`.
  - A created PAT is accepted as a bearer token with its scopes, so `token-info` returns them.
  - `DELETE` removes the token, which then gets 401.
- **Answers are built in memory.** They are not recorded fixtures: the cloud's `webapp-auth` and PAT answers carry
  live secrets, and the fields used are those in the cloud's source (research K1, K9).
- **Unchanged:** the token passed to `start(token:)` still works as today.
- **`/_control/` additions:** the new `account-disabled` control. `GET /_control/personal-tokens` lists names and
  ids for assertions.
- **`bin/serve.dart`:** prints `email:` (a made-up address) and `password:` (random) lines next to `token:`.

### 5.7 Live suite

- **New opt-in test:** `test/live/supla_cloud_live_test.dart` gains a test that runs only when both
  `OSTOJA_LIVE_EMAIL` and `OSTOJA_LIVE_PASSWORD` are set, and is skipped otherwise. It uses an in-memory store
  whose `installId()` returns `live-test`, so the PAT is named `Ostoja · live-test`. Against
  `https://cloud.supla.org` it:
  1. runs `SignInWithPassword` and checks the four scopes with `token-info`;
  2. runs `SignInWithPassword` again, which deletes the first PAT;
  3. opens its own session with `PasswordSignIn.signIn`, checks with `personalTokens` that exactly one
     `Ostoja · live-test` PAT remains, and deletes it.

  That makes three password POSTs, all with the right password.
- **What it sends:** no action. It prints nothing about the account.
- **Setup:** `just live` still requires `OSTOJA_LIVE_TOKEN`. `docs/development-setup.md` §8 documents the two
  optional variables in `~/.config/ostoja.env` (mode 600).

> Superseded by scenes-groups-schedules design §11 · 2026-12-06: step 1 checks the eight scopes with `token-info`.
>
> Superseded by cloud-schedules design §11 · 2026-12-08: step 1 checks the ten scopes with `token-info`.
>
> Superseded by management-token design §11 · 2026-12-23: step 1 checks the fourteen scopes of ADR-0024.
>
> Superseded by management-token design §11 · 2026-12-23: the app's live suite sends five password POSTs per run, one of
> them for the unlock test (management-token design §5.9).

### 5.8 Docs

- **CLAUDE.md:**
  - the Supla Cloud facts gain `POST /api/webapp-auth` and the PAT routes;
  - the safety rules add the password and the e-mail to what is never printed or committed;
  - the Architecture paragraph gains `PasswordSignIn`, `installId()` and `SignInWithPassword`;
  - the fake-cloud paragraph gains the new routes, the `/_control/` additions, and `serve.dart`'s e-mail and
    password lines.
- **`docs/development-setup.md`:** gains the live variables.
- **`docs/roadmap.md`:** marks M3b with the chosen route.

## 6. Architecture

Approach B, Clean Architecture (ADR-0005), with no deviation.

| Layer | Directory | New or changed |
| --- | --- | --- |
| Domain / Entities | `lib/domain/entities/` | `personal_token.dart`: `WebappSession`, `PersonalToken` |
| Domain / Repositories (ports) | `lib/domain/repositories/` | `password_sign_in.dart`: `PasswordSignIn`, `SignInRefused`, `CloudMismatch`; `access_token_store.dart`: `installId()` |
| UseCases | `lib/use_cases/` | `SignInWithPassword` (new); `parseCloudUrl` and `sameCloud` in `decode_cloud_account.dart` |
| Entry / Adapters | `lib/entry/adapters/` | `SuplaPasswordSignInClient` (new); `SecureAccessTokenStore.installId`; the shared transport-error helper |
| Entry / Framework | `lib/entry/flutter/sign_in/` | `SignInScreen` (e-mail mode), `SignInController` |
| Entry / Config | `lib/entry/config/app.dart`, `lib/main.dart` | `passwordSignInFactory`, `defaultSignInServer` |
| Tests | `test/unit`, `test/widget`, `test/integration`, `test/goldens`, `patrol_test`, `test/live` | see §8 |
| Fake cloud | `packages/supla_fake_cloud` | `webapp-auth`, PAT routes, `advertiseUrl`, controls, `serve.dart` |
| Tooling | `justfile` | the `ux` recipe passes `FAKE_CLOUD_EMAIL` and `FAKE_CLOUD_PASSWORD` |

## 7. Security-relevant surface

- **Inputs:**
  - the e-mail, password and server address typed by the user;
  - the `webapp-auth` answer (`access_token`, `target_url`);
  - the PAT list and the created PAT, all parsed defensively.
- **Trust boundaries:**
  - phone ↔ the sign-in server over HTTPS, with platform certificate validation as today;
  - sign-in server ↔ the account's cloud, which is Supla's broker forwarding the password, outside Ostoja's control;
  - phone ↔ the account's cloud for the PAT routes and `token-info`;
  - developer machine ↔ the real cloud in the opt-in live test.
- **Host confirmation (threats T2):**
  - The user sees and accepts the sign-in server before the password is sent.
  - The account's cloud is not shown. It comes from that server's HTTPS answer (`target_url`), and the app uses it
    only when it is a `*.supla.org` host (when the sign-in server is `cloud.supla.org`) and equals the URL in the minted PAT (§5.3 steps 3
    and 5).
  - The pasted-token path keeps its confirmation unchanged.
- **Secrets:**
  - **The password.** It is held in memory while the sign-in screen is open and cleared on success and dispose
    (§5.5). It is sent only in the body of one POST to the host shown on
    screen, and never stored, logged, put in an error text or put on the clipboard by the app.
  - **The e-mail.** Personal data, held like the password and never stored.
  - **The webapp token.** It has every scope but three (account, devices, client apps, PATs …) and lasts about
    20 min. It is held in memory for one sign-in, never stored, and left to expire.
  - **The PAT.** Exactly four scopes, never expires, stored as today (ADR-0015).
  - **The live suite's password.** It sits in `~/.config/ostoja.env` (mode 600) next to the token.
- **Least privilege:** during one sign-in the app holds the webapp token's broad scopes. It uses them only for the
  three PAT routes, and it keeps only the four-scope PAT.
- **Brute force and lockout:** the app adds no retry; one tap sends one attempt.
  - Whether the cloud's lock (3 failures, 1200 s) is per phone IP or shared behind Supla's broker is unresolved
    (research C7, §12). If shared, anyone could lock an account's e-mail sign-in for 20 minutes with three wrong
    passwords through `cloud.supla.org`.
  - Pasting a PAT still works during a lock. This is a lockout (denial of service) consideration for the threat
    model.
- **Network exposure:** unchanged. The app opens no ports.

> Superseded by scenes-groups-schedules design §11 · 2026-12-06: the PAT has exactly eight scopes (ADR-0016) and can
> also run scenes and act on channel groups.
> Superseded by scenes-groups-schedules design §11 · 2026-12-06: the app keeps only the eight-scope PAT.
>
> Superseded by cloud-schedules design §11 · 2026-12-08: the PAT has exactly the ten scopes of ADR-0018 and can also
> change schedules; the app keeps only that PAT.
>
> Superseded by web-build design §11 · 2026-12-14: for the web build the boundaries are browser ↔ proxy over loopback
> HTTP on the same origin and proxy ↔ the sign-in server and the account's cloud over HTTPS (web-build design §7).
>
> Superseded by management-token design §11 · 2026-12-23: the user may type the password again to unlock management; it
> then goes once to the account's own cloud, named in the prompt (management-token design §5.6).
>
> Superseded by management-token design §11 · 2026-12-23: held for one sign-in and left to expire is true for the
> sign-in's token. A management unlock holds another one in memory until it expires or is locked, then revokes it, best
> effort; after a killed app, a closed tab or a sign-in to another cloud it expires on its own (ADR-0024).
>
> Superseded by management-token design §11 · 2026-12-23: an unlock's token is also used for `token-info`, `logout` and
> management requests; the stored PAT has the fourteen scopes of ADR-0024.
- **PSP §3 data:** the PSP §3 table is still empty. This feature adds the account's e-mail (personal data) and
  password (credential).
- **PSP §2 context:** the engineer intends to share the app with other users later, which would change the security
  context from personal use. This feature does not publish the app, and the tier stays L1 unless the PSP owner
  changes it.

> Superseded by live-updates design §11 · 2026-12-10: the password is also sent once in `REGISTER_CLIENT_D` to the
> account's cloud host on port 2016 when that host passes the host rule; it is never stored (live-updates design §7).
>
> Superseded by live-updates design §11 · 2026-12-10: the e-mail is stored in secure storage for installs registered
> for live updates, and deleted at sign-out (live-updates design §7).
>
> Superseded by live-updates design §11 · 2026-12-10: the app keeps the PAT and, when registered, the live identity
> (live-updates design G4).

## 8. Testing approach

| Level | What |
| --- | --- |
| Unit | `SignInWithPassword` with in-memory fakes: step order, the PAT name, exactly the four scopes, the `*.supla.org` check (default and typed `cloud.supla.org`, not other servers), `CloudMismatch`, deleting the new PAT when save fails, deleting only same-name other-id PATs, ignored delete failures, refusals passing through; `parseCloudUrl`, `sameCloud` and the origin reduction; `SecureAccessTokenStore.installId` (created once, kept by `clear`); `SignInController`: mode defaults to e-mail, the client is closed after each attempt, the password copy is kept after a failure and cleared on success and dispose |
| Adapter edge cases (`MockClient`) | `webapp-auth` 200/401/409/429/500, a missing `target_url`, an http `target_url` with cleartext off, bodies that cannot be decoded, PAT create/list/delete bodies and statuses, no secret in any error message |
| Integration (fake cloud, `test()`) | Full sign-in against the fake: the created PAT lists channels, a second sign-in deletes the first PAT, the lock after 3 failures, 409 |
| Fake-cloud package | The new routes and controls, `advertiseUrl`, a PAT refused on the PAT routes, a deleted PAT refused |
| Widget | E-mail mode first, mode switch, button enablement, host line, "Other server" validation, each message, the footer, the token form unchanged; `app_test.dart` sign-in cases switch to token mode first |
| Accessibility | `accessibility_test.dart` checks the sign-in screen in both modes, light and dark |
| Golden | New goldens for the e-mail mode, light and dark. The token-mode goldens are regenerated for the new footer. |
| Patrol (`just ux`) | One test signs in with the fake's e-mail and password and reaches the list; the `_signIn` helper switches to token mode first |
| Live (opt-in) | §5.7 |
| Architecture | `architecture_test.dart` unchanged and passing |

> Superseded by scenes-groups-schedules design §11 · 2026-12-06: the Unit row checks exactly the eight scopes.
>
> Superseded by cloud-schedules design §11 · 2026-12-08: the Unit row checks exactly the ten scopes.
>
> Superseded by management-token design §11 · 2026-12-23: the Unit row checks exactly the fourteen scopes of ADR-0024.

The new endpoints have no recorded fixture. Their contract test is the opt-in live test (§5.6, §5.7, §11).

## 9. Open questions

None. The engineer answered the purpose, session length, approach, earlier PATs, server, live test and PAT name on
2026-12-06.

## 10. Behaviour changes and consequences

- **The sign-in screen opens in e-mail mode.**
  - Before: it asked only for a PAT.
  - Now: it opens with e-mail and password; the token form is one tap away.
  - Who relies on it: users, the Patrol `_signIn` helper, `sign_in_screen_test.dart`, `app_test.dart` (signs in
    through the screen), `accessibility_test.dart` and the sign-in goldens.
  - Consequence: the helper and the tests switch to token mode first, the accessibility test covers both modes, and
    the goldens are regenerated.
- **Host confirmation differs for e-mail sign-in (threats T2).**
  - Before: the host decoded from every token was shown and confirmed before the token's first request.
  - Now: for e-mail sign-in the user confirms the sign-in server. The account's cloud, which receives the minted PAT,
    is not shown, and is accepted only by the §5.3 checks (`*.supla.org` for `cloud.supla.org`, equal to the PAT's
    URL). The token path is unchanged.
  - Who relies on it: foundation threats T2, and foundation plan T5 and T12 (the confirm step).
  - Consequence: the threat model for this feature re-examines T2 for the e-mail path; §11 records the stale lines
    of the foundation design and threats. Plan T5 and T12 are finished task records that stay true for the token
    path, so they get no row.
- **`OstojaApp` needs a password sign-in factory.**
  - Before: it took `clientFactory`, the store and the history factory.
  - Now: it also requires `passwordSignInFactory`.
  - Who relies on it: `main.dart`, `test/widget/app_test.dart` and `patrol_test/app_test.dart`.
  - Consequence: each passes a factory; the tests pass an in-memory fake, and Patrol passes the real adapter with
    cleartext allowed.
- **The sign-in footer changes.**
  - Before: it said only how to revoke a pasted token.
  - Now: it also names the `Ostoja · <id>` token an e-mail sign-in creates, in both modes.
  - Who relies on it: the sign-in widget test that checks the revoke text.
  - Consequence: that test checks both lines.
- **E-mail sign-ins create PATs in the account.**
  - Before: the app never wrote to the account's PAT list.
  - Now: an e-mail sign-in creates `Ostoja · <install id>` and deletes the install's earlier ones.
  - Who relies on it: the user's view of Security → Personal access tokens.
  - Consequence: one entry per install. A reinstall leaves its old entry until the user revokes it, which the
    footer text explains.
- **The app stores an install id.**
  - Before: the store held only the URL and the token.
  - Now: it also holds `ostoja.installId`, which survives sign-out.
  - Who relies on it:
    - the backup exclusions (`android_config_test.dart`), which need no change: the key is in secure storage,
      already excluded from backup;
    - every implementation of `AccessTokenStore`, such as `MemoryStore` in `app_test.dart` and the use-case test
      fakes.
  - Consequence: each of those gains `installId()`.
- **The fake cloud gains routes.**
  - Before: one fixed bearer token, and no `webapp-auth` or PAT routes.
  - Now: it has the §5.6 routes and controls, and `serve.dart` also prints an e-mail and a password.
  - Who relies on it: the integration and fake-cloud tests, the `just ux` recipe and the Patrol tests.
  - Consequence: existing tests keep working, because `start(token:)` is unchanged. The `ux` recipe parses the two
    new lines and passes them as `--dart-define`s.
- **The live suite has an opt-in password test.**
  - Before: it used only the PAT.
  - Now: with the two variables set, it signs in and creates and deletes PATs on the account.
  - Who relies on it: the engineer's account and `~/.config/ostoja.env`.
  - Consequence: each run adds `Ostoja · live-test` PATs and removes them. The file now holds the account password.
    Three wrong passwords lock e-mail sign-in for 20 minutes.

## 11. Effect on existing specs

| Artifact | Section | Statement | Kind | What holds now |
| --- | --- | --- | --- | --- |
| docs/sdd/design/mobile-app-foundation.md | 2 Goals and non-goals | "Non-goals (each is a later roadmap milestone): iOS build; native SRPC protocol and live push updates; e-mail/Access ID or OAuth login" | stale | E-mail sign-in is a goal of email-sign-in (G1); Access ID and OAuth login stay later milestones |
| docs/sdd/design/mobile-app-foundation.md | 5.2 Ports and domain types | "AccessTokenStore    load() -> CloudAccount?;  save(CloudAccount);  clear()" | stale | `AccessTokenStore` also has `installId()`; a new port `PasswordSignIn` signs in with e-mail and password and manages the account's PATs (email-sign-in §5.1) |
| docs/sdd/design/mobile-app-foundation.md | 5.3 Flows, Sign in | "The user pastes a PAT." … "This happens before any request, so the screen can show the host for confirmation (threats T2)" | stale | The user signs in with e-mail and password, from which the app creates its own PAT, or pastes a PAT. For e-mail sign-in the user confirms the sign-in server; the account's cloud comes from that server's answer and must be a `*.supla.org` host (when the sign-in server is `cloud.supla.org`) and equal the URL in the minted PAT (email-sign-in §5.3, §7; ADR-0015) |
| docs/sdd/design/mobile-app-foundation.md | 5.4 Fake Supla Cloud | "It serves `/token-info`, `/channels`, `/channels/states` and `PATCH /channels/{id}` from JSON fixtures; checks the bearer token" | stale | It also serves `POST /api/webapp-auth` and the `oauth-personal-tokens` routes, built in memory, and accepts the webapp tokens and PATs it mints (email-sign-in §5.6) |
| docs/sdd/design/mobile-app-foundation.md | 6 Architecture | "`ChannelRepository`, `CloudAccountVerifier`, `AccessTokenStore`" (Domain / Repositories row); "`DecodeCloudAccount`, `SaveAccessToken`, `SignOut`, …" (UseCases row); "`SuplaCloudRestClient` (…), `SecureAccessTokenStore` (…)" (Entry / Adapters row) | stale | Also `PasswordSignIn` (port), `SignInWithPassword` (use case) and `SuplaPasswordSignInClient` (adapter) (email-sign-in §6) |
| docs/sdd/design/mobile-app-foundation.md | 7 Security-relevant surface | "**Inputs:** the pasted PAT and the cloud URL decoded from it (or typed)" | stale | Also the e-mail, the password and the sign-in server address, and the `webapp-auth` answer (email-sign-in §7) |
| docs/sdd/design/mobile-app-foundation.md | 7 Security-relevant surface | "**Secrets:** the PAT (control of the account's channels within its scopes; never expires)." | stale | Also the password, the e-mail and the short-lived webapp token, held in memory for one sign-in and never stored (email-sign-in §7) |
| docs/sdd/design/mobile-app-foundation.md | 7 Security-relevant surface | "**Least privilege:** the app requests and checks only `channels_r`, `channels_ea`, `locations_r`" | stale | During an e-mail sign-in the app holds the webapp token's broad scopes, uses them only for the PAT routes and keeps only the four-scope PAT (email-sign-in §7) |
| docs/sdd/design/mobile-app-foundation.md | 5.5 Feedback loop | "`just live` … (`OSTOJA_LIVE_TOKEN`, `OSTOJA_LIVE_SAFE_CHANNEL_ID`, …)" | stale | Optional `OSTOJA_LIVE_EMAIL` and `OSTOJA_LIVE_PASSWORD` enable the e-mail sign-in live test (email-sign-in §5.7) |
| docs/sdd/threats/mobile-app-foundation.md | Discussion (changes the plan carries) | "on sign-in, show the cloud host decoded from the token and require confirmation before the first request (T2)" | stale | Still true for a pasted token. For e-mail sign-in the sign-in server is shown and confirmed before the password is sent; the account's cloud is accepted only as described in email-sign-in §7 |
| docs/sdd/plan/mobile-app-foundation.md | T8 step 2 | "`bin/serve.dart --port <p> --advertise-url <url>` prints a test token … which is the only token it accepts" | stale | It also prints an e-mail and password, and accepts the webapp tokens and PATs minted through them (email-sign-in §5.6) |
| docs/sdd/design/ux-refresh.md | 5.5 Meter, history and sign-in screens | "Sign-in: the token field, host confirmation and errors inside one card, centred, with the app name above; texts and field labels unchanged." | stale | The card opens on e-mail, password and server, with the token form one tap away; the footer names the `Ostoja · <id>` token (email-sign-in §5.5) |
| docs/sdd/design/channel-writes.md | 2 Goals and non-goals | "Writes from the live suite. The live suite stays `STOP` on the safe shutter only." | stale | The live suite still writes nothing to channels and sends only `STOP` to the safe shutter; its opt-in e-mail test writes to the account's PAT list, creating and deleting `Ostoja · live-test` PATs (email-sign-in §5.7) |
| docs/sdd/threats/channel-writes.md | W9 | "Covered by the live suite sending no `PUT` (only the `token-info` scope check)" | stale | The live suite still sends no `PUT`; its opt-in e-mail test also creates and deletes `Ostoja · live-test` PATs, and `~/.config/ostoja.env` may hold the account password (email-sign-in §5.7) |
| docs/adr/0003-test-strategy-fake-cloud-live-suite-patrol.md | Decision | "The same contract tests, tagged `live`, run on demand against the real cloud with a token" | stale | An opt-in live test also uses the account's e-mail and password, creating and deleting a PAT (email-sign-in §5.7) (ADR, not annotated) |
| docs/adr/0003-test-strategy-fake-cloud-live-suite-patrol.md | Decision | "`packages/supla_fake_cloud`, a Dart HTTP server replaying sanitised fixtures recorded from the real cloud" | stale | The `webapp-auth` and PAT answers are built in memory from the cloud's source, not recorded (they carry live secrets) (email-sign-in §5.6) (ADR, not annotated) |
| docs/adr/0005-flutter-app-structure-and-rest-client.md | Decision | "each new endpoint is added with a fake-cloud fixture and a contract test" | stale | `webapp-auth` and the PAT routes have no recorded fixture; their contract test is the opt-in live test, skipped without the e-mail and password (email-sign-in §5.6, §5.7) (ADR, not annotated) |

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
- A PAT minted through `cloud.supla.org` carries the account's own cloud URL, a `*.supla.org` host equal to
  `target_url`, in its suffix.
- A self-hosted cloud reached through "Other server" encodes in its PATs the same scheme, host and port the user
  typed. If not, sign-in stops with `CloudMismatch` naming the address to type.
- The cloud's lock after 3 failures is per e-mail and the phone's IP. Behind Supla's broker it may instead be shared
  by every brokered sign-in, or may never fire (research C7). The app's behaviour does not depend on which.
- The webapp token expires on its own after about 20 minutes. Supla offers no logout call that the app should make.
- Supla keeps `webapp-auth` and the PAT routes open to non-browser clients. If not, e-mail sign-in fails with a
  message, and PAT sign-in still works.

> Superseded by management-token design §11 · 2026-12-23: `POST /api/3/logout` revokes the webapp token. The management
> unlock uses it; the e-mail sign-in still lets its token expire.
