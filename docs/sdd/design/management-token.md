# Design — management-token

Status: approved
Approved-by: Łukasz Sawicki · 2026-12-23
Reads: docs/sdd/psp.md, docs/roadmap.md, docs/sdd/research/2026-12-13-web-and-management/research.md,
docs/sdd/research/2026-12-13-web-and-management/work-breakdown.md,
docs/sdd/research/2026-12-13-web-and-management/analysis/findings/auth-scopes.md,
docs/sdd/design/email-sign-in.md, docs/sdd/threats/email-sign-in.md, docs/sdd/design/cloud-schedules.md,
docs/sdd/design/web-build.md, docs/sdd/threats/web-build.md, docs/sdd/design/cloud-proxy.md,
docs/adr/0021-live-values-over-srpc-trusting-supla-ca.md,
docs/adr/0023-web-build-keeps-session-only-state-on-one-origin.md

## 1. Problem

The next M7b features manage the account: devices, client apps, access IDs, and editing scenes, groups and locations.
The app's stored token has ten scopes, which cover none of these, and a token's scopes cannot be changed after it is
created. The app needs a token rule for management, and the means to follow it, before the first management screen.

## 2. Goals and non-goals

Goals:

- **G1: read without a prompt.** The stored PAT gains `iodevices_r`, `clientapps_r`, `accessids_r` and `account_r`, so
  the next feature's views need no further sign-in. All fourteen scopes are required.
- **G2: write after the password.** The user can unlock management with their e-mail and password. The unlock is a
  short-lived token in memory, valid until it expires (about 20 minutes).
- **G3: same account only.** An unlock is accepted only for the signed-in account on its own cloud.
- **G4: visible and revocable.** While unlocked, the home screen says so and offers "Lock". Locking revokes the token
  at the cloud.
- **G5: Android and web alike.** The same code runs in both builds.

Non-goals:

- Any management screen or management request. `management-read-views` and `renames-and-icons` add the first ones, so
  until then no screen in the app opens the unlock prompt (the engineer's choice, 2026-12-23: build it now).
- Storing the password or the short-lived token, or filling in the e-mail.
- Making some scopes optional.
- Asking for the password for what the PAT's scopes already allow (channel captions, schedules, reactions).
- Revoking the short-lived token at the end of an e-mail sign-in; that flow is unchanged.
- Confirmation rules for destructive actions; the features that add those actions decide them.

## 3. Constraints

From the research (K2–K7) and the `supla-cloud` source at 099f50f73, read and not run:

- `POST /api/webapp-auth` on the account's own cloud issues the token there for that cloud's own users. For an e-mail it
  does not know, a cloud that is part of Supla's network looks the user up and forwards the credentials to that user's
  Supla server. It answers
  `access_token`, `expires_in` and `target_url`. The token has 24 scopes and the web app's own role, lives
  1200–1320 s and has no refresh.
- `POST /api/3/logout` deletes the token it is called with (204) and needs the web app's role.
- `GET /api/3/token-info` needs no scope and returns `userShortUniqueId`, the same for every token of one user.
- Three wrong passwords lock sign-in for the e-mail for 20 minutes (429).
- `include=password` returns access-ID and location passwords in plain text to a token with the read scope.
- `PUT /accessids/{id}` checks only that the access ID is the user's, with no scope (K7; read, not probed). Any token of
  the account can change an access ID, today's PAT included.
- The web proxy already forwards all three routes; `apps/proxy` needs no code change.
- The safety rules in `CLAUDE.md` hold: live checks print no token, host, e-mail, password or id.

## 4. Options considered

**Token model** (the engineer's choice, 2026-12-23):

- **A. Read scopes in the PAT, password for writes (chosen).** Views just work, and a stolen PAT gains no new write
  scope. Costs one more sign-in for everyone and a password prompt for each 20 minutes of editing.
- **B. Password for all management.** Nothing is added to the stored PAT and nobody signs in again, but looking at the
  device list needs the password.
- **C. One broad PAT.** The simplest to build. A stolen token could delete or factory-reset devices and never expires.

**When to build the unlock** (the engineer's choice): all of it now, as the work breakdown says. The alternatives were
to build it with its first use in `renames-and-icons`, or to add one small real write here.

**How long an unlock lasts** (the engineer's choice): until the token expires. The alternatives were to end it when the
app goes to the background, or after each change.

**Where the password goes.** The account's own cloud (chosen), a host the PAT already goes to. The alternative,
`cloud.supla.org`, forwards the password for accounts on other servers and does not fit accounts on another server.

**Checking the account.** `userShortUniqueId` from `token-info` (chosen) needs no scope. The alternative,
`GET /users/current`, reads the user's personal data for the same answer.

## 5. Chosen design

ADRs: [ADR-0024](../../adr/0024-read-scopes-in-pat-password-unlock-for-management-writes.md) (supersedes
ADR-0021).

![Unlock management](../diagrams/management-token/unlock-management.svg)

Source: [unlock-management.puml](../diagrams/management-token/unlock-management.puml).

### 5.1 Scopes

- `requiredScopes` becomes the fourteen names of ADR-0024. `SaveAccessToken`, `CheckSavedToken` and
  `SignInWithPassword` use it unchanged.
- The hint on the token form adds, by the web UI's labels: "I/O Devices: Read; Client’s Apps: Read; Access Identifiers:
  Read; Account: Read".
- A saved ten-scope token fails the next start check. As today, the app signs out and names the missing scopes.

### 5.2 Domain and port

- `WebappSession` gains `expiresIn` (a `Duration?`), read from `expires_in`; null when the answer has no usable value.
  The e-mail sign-in ignores it.
- `PasswordSignIn` gains two methods:
  - `accountId(Uri cloud, String token) -> String`: the `userShortUniqueId` of the token's user.
  - `revoke(WebappSession)`: revokes the session's token.
- `WrongAccount`, an exception in the port file next to `CloudMismatch`: the credentials belong to another account.

### 5.3 `UnlockManagement` (use case)

`UnlockManagement(PasswordSignIn, CloudAccount)`; `call(email, password) -> WebappSession`:

1. Reads the account id with the PAT. If the cloud refuses the PAT (`Unauthorized`) or cannot be reached, it stops here,
   before the password is sent.
2. Signs in on the origin of the account's `baseUrl`.
3. If the session's cloud is not the account's (`sameCloud`), throws `WrongAccount`. The token is dropped without a
   revoke, because the app sends nothing to a cloud the user did not sign in to; it expires there within 22 minutes.
4. If `expiresIn` is null or 60 s or less, throws `ServerError`.
5. Reads the account id with the session's token. `Unauthorized` here becomes `ServerError`, so that `Unauthorized`
   always means the PAT. If the two ids differ, throws `WrongAccount`.
6. Returns the session.

A failure in steps 4 or 5 first revokes the session, best effort, and then rethrows.

### 5.4 Adapter

`SuplaPasswordSignInClient` implements the two methods on the origin of the given cloud:

- `accountId`: `GET /api/3/token-info`. 401 and 403 become `Unauthorized`; an empty or missing id becomes
  `ServerError`.
- `revoke`: `POST /api/3/logout`. Any status from 400 up becomes `ServerError`; the callers ignore it.

As before, no exception carries a body, header, credential or host.

### 5.5 `ManagementLock` (controller)

A `ChangeNotifier` in `entry/flutter/management/`, one per signed-in session, holding at most one `WebappSession`:

- `host`: the account's cloud host, for the prompt.
- `session`: the current session, or null when locked or past the deadline.
- `unlock(email, password)`: runs `UnlockManagement` with a new `PasswordSignIn` client and closes it. On success it
  keeps the session until `expiresIn` minus 60 s, counted from before the request was sent.
- `lock()`: drops the session first, then revokes it with a new client, best effort. Does nothing when locked.
- `dispose()`: as `lock()`. A result that arrives after dispose is revoked and not kept.
- `onUnauthorized`: called when `unlock` ends with `Unauthorized`. It is the callback the lists use, so a dead PAT signs
  the user out here too.

When Android kills the app or the browser tab closes, `dispose()` may not run. The token is then gone from memory but
stays valid at the cloud until it expires.

A timer locks at the deadline. The `session` getter also compares the time, because a timer can run late after the
phone sleeps.

Rule for later features: a management request that the cloud answers with 401 calls `lock()` and shows its error. It
does not sign the user out, because the PAT may still be valid.

### 5.6 Prompt and banner

- `ensureUnlocked(BuildContext, ManagementLock) -> Future<WebappSession?>` returns the current session, or shows
  `UnlockDialog` and returns its result; null when the user cancels or the
  session ends (`Unauthorized`).
- `UnlockDialog`: title "Unlock management", the e-mail and password fields with the sign-in screen's settings
  (obscured, no suggestions, autofill hints), the line "Your e-mail and password will be sent to `<host>`. Changes stay
  unlocked for about 20 minutes.", and "Cancel" and "Unlock".
  - "Unlock" is disabled while a field is empty. One tap sends one attempt.
  - While a request runs, all buttons are disabled and the dialog cannot be dismissed (no back, no tap outside), so a
    cancelled attempt can never unlock. The adapter's timeouts bound the wait.
  - Errors stay in the dialog. `SignInRefused` uses the sign-in screen's texts, moved to one shared function.
    `Unauthorized` closes the dialog, as the session ends (§5.5). Every other `DomainError` shows its own message, as
    on the sign-in screen. `WrongAccount` shows "These are the credentials of another account. Use the
    account you signed in with." An unexpected error shows the fixed text "Could not unlock".
  - The password field is cleared on success and when the dialog closes.
- `HomeScreen` takes the `ManagementLock`. While it is unlocked, a banner reading "Management unlocked" with a "Lock"
  button is shown above the navigation bar, or under the tabs in the wide layout. While locked the screen is unchanged.

### 5.7 Wiring

`_SignedInState` in `entry/config/app.dart` creates the lock from `liveAccount` (set after a fresh sign-in as well
as a saved one) and `passwordSignInFactory`, which `_SignedIn` now receives. It passes the lock to `HomeScreen` and
disposes it with the session. Sign-out and a refused PAT both remove that route, so both lock.
`main.dart` and `main_web.dart` do not change: the web build's factory already routes through the proxy.

### 5.8 Fake cloud

- `_scopeNames` gains `clientapps_r` and `accessids_r`. `token_info.json` and the sanitiser's scope list carry the
  fourteen.
- A webapp token may also call `GET token-info` (its own scope list, the fixture's user id) and `POST logout` (204,
  then the token is refused). Every other route still refuses it; later features open the ones they use.
- `logout` refuses the start token and PATs with 403.

### 5.9 Live suite

- `token-info` grants the fourteen scopes, in the app's test and the proxy's.
- New test, only with `OSTOJA_LIVE_EMAIL` and `OSTOJA_LIVE_PASSWORD`: `UnlockManagement` for the live token's account
  succeeds; after `revoke`, `accountId` with the session's token fails. It sends one password POST (five per run
  instead of four) and changes nothing in the account.

### 5.10 Documentation

- `CLAUDE.md`: scopes, architecture, the fake cloud, the token facts and the live suite.
- `README.md`, `apps/mobile/README.md` and `docs/development-setup.md` §8: the fourteen scopes; §8 no longer says to
  leave Account unticked.
- `docs/roadmap.md`: the M7b row.

## 6. Architecture

Approach B (Clean Architecture), as ADR-0005; no deviation.

| Layer | Directory in `apps/mobile` | New or changed |
| --- | --- | --- |
| Domain / Entities | `lib/domain/entities/` | `WebappSession.expiresIn` |
| Domain / Repositories (ports) | `lib/domain/repositories/` | `PasswordSignIn.accountId`, `.revoke`; `WrongAccount` |
| UseCases | `lib/use_cases/` | `UnlockManagement`; `requiredScopes` (fourteen) |
| Entry / adapters | `lib/entry/adapters/` | `SuplaPasswordSignInClient` |
| Entry / flutter | `lib/entry/flutter/management/`, `home/`, `sign_in/` | `ManagementLock`, `UnlockDialog`, `ensureUnlocked`; banner in `HomeScreen`; hint and shared refusal texts |
| Entry / config | `lib/entry/config/app.dart` | wiring |

Outside the app: `packages/supla_fake_cloud`, and tests in `apps/proxy/test/integration` and
`apps/proxy/test/live`.

## 7. Security-relevant surface

- **Inputs.** The e-mail and password typed in the prompt; the cloud's answers to `webapp-auth`, `token-info` and
  `logout`.
- **Trust boundaries.** No new host. The password goes to the account's own cloud over HTTPS, where the PAT already
  goes and, on Android, the SRPC registration. On the web it passes through the local proxy, as at sign-in. If the user
  types another account's e-mail, that cloud may forward the credentials to that account's Supla server (§3).
- **Secrets.**
  - The short-lived token can change or delete almost anything in the account, including PATs. It used to live for one
    sign-in; it can now live in memory for about 20 minutes. It is never stored or logged and stays a separate type
    from `CloudAccount`, so it cannot reach the token store.
  - The password is held by the dialog's field and the running request only.
  - The PAT gains read access to devices, client apps, access IDs with their passwords, and the account's details,
    among them its e-mail and the sign-in audit.
- **Authorisation.** An unlock counts only for the same cloud and user id. The lock is a guard in the app, not a
  security boundary: the cloud enforces the scopes.
- **A route without a scope check.** `PUT /accessids/{id}` accepts any token of the account (§3). A stolen PAT could
  already change an access ID; with `accessids_r` it can also list them and read their passwords. Leaving the scope out
  would not close the route.
- **Unattended device.** While unlocked, whoever holds the phone or browser tab can make management changes, once such
  screens exist. Limits: the banner, "Lock", and the expiry. After a killed app or closed tab
  the token is out of reach but not revoked (§5.5).
- **Lockout.** Wrong passwords in the prompt count toward the cloud's lock of three. The app never retries.
- **Network exposure.** None added; the app opens no port.
- **PSP.** The §3 table is still empty. This feature touches the credentials, the tokens and the account's personal
  data. The §2 context does not change.

## 8. Testing approach

| Level | What |
| --- | --- |
| Unit | `requiredScopes` is the fourteen and `SignInWithPassword` mints them. `UnlockManagement`: order of calls, server used, a refused PAT stops before the password is sent, other cloud (no revoke), other id, missing or short `expiresIn`, revoke on failure, a failing revoke does not hide the first error. `ManagementLock`: expiry by timer and by clock, lock, late result after dispose, `onUnauthorized`, client always closed |
| Adapter (`MockClient`) | `accountId` and `revoke`: request, statuses, bad bodies, no secret in errors; `expires_in` present, missing and not positive; `ProxyRoutingClient` rewrites both new requests |
| Integration (fake cloud, `test()`) | Unlock with the fake's credentials; the token is refused after `revoke`; a ten-scope token is refused at sign-in |
| Proxy (`apps/proxy/test/integration/`) | `webapp-auth`, `token-info` with the webapp token and `logout` (no body, 204) pass through the proxy to the fake cloud |
| Web (`just check-web`) | The web build compiles and its Chrome tests pass |
| Fake cloud package | New scope names, webapp token on `token-info` and `logout`, still refused elsewhere |
| Widget | Dialog: host line, disabled states, each error text, cancel, no dismissal while a request runs, password cleared. `HomeScreen`: banner only while unlocked, both layouts, "Lock". App: sign-out locks. Token hint |
| Golden | Unlock dialog; home with the banner, narrow and wide. Existing images change only where the hint is shown |
| Live (manual) | §5.9 |
| Patrol (`just ux`) | The existing suite, before merging |

## 9. Open questions

None. The engineer settled the token model, the scope of this feature and the unlock's length on 2026-12-23.

## 10. Behaviour changes and consequences

- **Every saved token fails the start check once.**
  - Before: ten scopes were enough. Now: fourteen are needed.
  - Relied on by every signed-in user. Consequences: they are signed out and sign in again or make a new token; the
    phone's stored history and SRPC identity are cleared; an e-mail sign-in registers a new client app, so Supla sends
    one e-mail and the old client app stays in the account until the user removes it.
- **The stored token can read more.**
  - Before: channels, locations, scenes, groups and schedules. Now: also devices, client apps, access IDs with
    passwords, and the account.
  - Relied on by the threat models of the phone's store and the browser's session storage. Consequence: a stolen token
    reveals more; it gains no new write scope.
- **The token form's hint names fourteen scopes.** Before: ten. Users who paste a token follow it. Consequence: they
  tick four more boxes.
- **`PasswordSignIn` has two more methods.** Every test fake of the port gains them. `WebappSession.expiresIn` is
  optional, so existing uses stay as they are.
- **`HomeScreen` needs a `ManagementLock`.** Every widget test and golden that builds it passes one.
- **Ending a session while unlocked sends one more request.** Before: sign-out sent nothing. Now: a best-effort
  `POST /api/3/logout` when an unlock is active. Sign-out does not wait for it, so it works offline as before.
- **The fake cloud's default scopes and webapp routes.** `start(token:)` without `scopes:` reports fourteen; a webapp
  token gets `token-info` and `logout`. Tests that expect ten, or a refusal on `token-info`, change.
- **The live token and `just record-fixtures`.** Both need a fourteen-scope token. The engineer makes a new one before
  the next `just live`, which now sends five password POSTs.

The unlock itself changes nothing the user can see yet: no screen opens the prompt (§2).

## 11. Effect on existing specs

"Notes" are earlier `> Superseded by` notes that name the ten scopes; each gets a new note after it.

| Artifact | Section | Statement | Kind | What holds now |
| --- | --- | --- | --- | --- |
| docs/sdd/design/cloud-schedules.md | 2 Goals and non-goals, G4 | "The token needs ten scopes: today's eight plus `schedules_r` and `schedules_rw`, all required (ADR-0018). E-mail sign-in creates the PAT with all ten." | stale | The fourteen scopes of ADR-0024 (management-token §5.1), all required |
| docs/sdd/design/cloud-schedules.md | 4 Options considered, Scopes | "chosen: all ten required, ADR-0018" | stale | The fourteen scopes of ADR-0024 (management-token §5.1) |
| docs/sdd/design/cloud-schedules.md | 5.1 Domain, Scopes | "`requiredScopes` becomes the ten names of ADR-0018." | stale | The fourteen scopes of ADR-0024 (management-token §5.1) |
| docs/sdd/design/cloud-schedules.md | 5.5, Token hint and E-mail sign-in | "The sign-in hint names the ten scopes by their web-app labels"; the PAT is created "with the ten scopes" | stale | Both use the fourteen scopes of ADR-0024 |
| docs/sdd/design/cloud-schedules.md | 5.6 Fake cloud | "`token_info.json` and the sanitiser's scope list carry the ten"; a recording needs the ten | stale | Both carry, and a recording needs, the fourteen |
| docs/sdd/design/cloud-schedules.md | 5.7 Live suite | "`token-info` grants the ten scopes"; the live token is regenerated with the ten | stale | It grants the fourteen, and the live token needs them; the suite also unlocks and revokes once (management-token §5.9) |
| docs/sdd/design/cloud-schedules.md | 5.9 Docs | `README.md`, `CLAUDE.md` and development-setup §8 name the ten scopes | stale | They name the fourteen |
| docs/sdd/design/cloud-schedules.md | 6 Architecture | "`requiredScopes` (ten)" | stale | `requiredScopes` holds fourteen names |
| docs/sdd/design/cloud-schedules.md | 8 Testing approach | Unit, Integration, Widget and Live rows for the ten scopes | stale | They hold for the fourteen |
| docs/sdd/design/cloud-schedules.md | 9 Open questions | "all ten scopes required" | stale | All fourteen are required |
| docs/sdd/design/cloud-schedules.md | 10 Behaviour changes | Start check, e-mail PAT, hint, fake and recording entries: ten scopes | stale | Fourteen (management-token §10) |
| docs/sdd/threats/cloud-schedules.md | Introduction and S10 | The token gains `schedules_r` and `schedules_rw` (ADR-0018); "the hint names exactly the ten scopes … e-mail sign-in mints exactly the ten" | stale | The hint names, and sign-in mints, the fourteen of ADR-0024 |
| docs/sdd/plan/cloud-schedules.md | Summary | "The token needs ten scopes (ADR-0018)" | stale | The fourteen scopes of ADR-0024 (management-token §5.1) |
| docs/sdd/design/scenes-groups-schedules.md | 2 (G4), 5.1, 5.7, 5.8, 5.10, 5.11, 6, 8, 9 and 10, notes | Notes: the ten scopes of ADR-0018 | stale | The fourteen scopes of ADR-0024 (management-token §5.1) |
| docs/sdd/threats/scenes-groups-schedules.md | G7, note | "the hint names, and e-mail sign-in mints, the ten scopes of ADR-0018" | stale | The fourteen scopes of ADR-0024 (management-token §5.1) |
| docs/sdd/plan/scenes-groups-schedules.md | Summary, note | The token needs "the ten scopes of ADR-0018" | stale | The fourteen scopes of ADR-0024 (management-token §5.1) |
| docs/sdd/design/channel-writes.md | 5.1, 5.8 and 8, notes | Notes: `requiredScopes`, the hint and the live test have the ten scopes | stale | The fourteen scopes of ADR-0024 (management-token §5.1) |
| docs/sdd/threats/channel-writes.md | W6 and Accepted W6, notes | "the sign-in hint names the ten scopes"; "more scopes than the ten required" | stale | The fourteen scopes of ADR-0024 (management-token §5.1); the acceptance stands |
| docs/sdd/design/email-sign-in.md | 2 (G3), 4, 5.3 step 6, 5.4, 5.7 and 8, notes | Notes: the PAT and its checks have the ten scopes of ADR-0018 | stale | The fourteen scopes of ADR-0024 (management-token §5.1) |
| docs/sdd/design/email-sign-in.md | 5.1 Domain | "`WebappSession(baseUrl, token)`" and the `PasswordSignIn` method list | stale | `WebappSession` also has `expiresIn`; the port also has `accountId` and `revoke` (management-token §5.2) |
| docs/sdd/design/email-sign-in.md | 2 Non-goals | "**Revoking the PAT at sign-out**, because the app holds no token that may delete it." | assumption | During an unlock the app holds a token that could; the decision stands, sign-out leaves the PAT in the account (ADR-0024) |
| docs/sdd/design/email-sign-in.md | 5.4 Adapter, `signIn` | "200 with `access_token` and `target_url`: `WebappSession(target_url, access_token)`" | stale | The session also carries `expires_in` when the answer has a usable one; only the management unlock needs it (management-token §5.2, §5.3) |
| docs/sdd/design/email-sign-in.md | 5.7 Live suite | "That makes three password POSTs, all with the right password." | stale | The app's live suite sends five per run, one of them for the unlock test (management-token §5.9) |
| docs/sdd/design/email-sign-in.md | 7 Security-relevant surface, Secrets, The password | "sent only in the body of one POST to the host shown on screen" | stale | The user may type it again to unlock management; it then goes once to the account's own cloud, named in the prompt (management-token §5.6) |
| docs/sdd/design/email-sign-in.md | 7 Security-relevant surface, Secrets, The webapp token | "It is held in memory for one sign-in, never stored, and left to expire." | contradiction | True for the sign-in's token. A management unlock holds another one in memory until it expires or is locked, then revokes it, best effort; after a killed app, a closed tab or a sign-in to another cloud it expires on its own (ADR-0024) |
| docs/sdd/design/email-sign-in.md | 7 Security-relevant surface, Least privilege, and note | "It uses them only for the three PAT routes, and it keeps only the four-scope PAT."; note: "exactly the ten scopes of ADR-0018" | contradiction | An unlock's token is also used for `token-info`, `logout` and management requests; the stored PAT has the fourteen scopes |
| docs/sdd/design/email-sign-in.md | 12 Assumptions | "Supla offers no logout call that the app should make." | contradiction | `POST /api/3/logout` revokes the token; the management unlock uses it, the e-mail sign-in still lets its token expire |
| docs/sdd/threats/email-sign-in.md | E4 | "it is held in memory for one sign-in"; "it is used only for the three PAT routes"; "It is not revoked; it expires on its own" | contradiction | Holds for the sign-in's token. The management unlock's token is covered by the management-token threat model |
| docs/sdd/plan/email-sign-in.md | Summary, note | "the PAT has the ten scopes of ADR-0018" | stale | The fourteen scopes of ADR-0024 (management-token §5.1) |
| docs/sdd/design/mobile-app-foundation.md | 3, 5.3 and 7, notes | Notes: the token needs the ten scopes of ADR-0018; the webapp token is "held in memory for one sign-in" | stale | The fourteen scopes of ADR-0024 (management-token §5.1); an unlock holds a webapp token for up to about 20 minutes |
| docs/sdd/design/sensors-meters-icons.md | 3 Constraints, note | "the token needs the ten scopes of ADR-0018" | stale | The fourteen scopes of ADR-0024 (management-token §5.1) |
| docs/sdd/design/cover-controls.md | 3 Constraints, note | "the token needs the ten scopes of ADR-0018" | stale | The fourteen scopes of ADR-0024 (management-token §5.1) |
| docs/sdd/design/lighting-controls.md | 3 Constraints, note | "the token needs the ten scopes of ADR-0018" | stale | The fourteen scopes of ADR-0024 (management-token §5.1) |
| docs/sdd/design/open-close-controls.md | 3 Constraints, note | "the token needs the ten scopes of ADR-0018" | stale | The fourteen scopes of ADR-0024 (management-token §5.1) |
| docs/sdd/threats/open-close-controls.md | O10, note | "the token holds the ten scopes of ADR-0018" | stale | The fourteen scopes of ADR-0024 (management-token §5.1); the four new ones only read |
| docs/sdd/design/live-updates.md | 2 Non-goals | "Deleting the client app from the account at sign-out (the ten-scope token cannot)." | stale | The fourteen-scope token cannot either; an unlock's token could, but sign-out does not use it |
| docs/sdd/threats/live-updates.md | S6 (accepted) | "the app cannot delete them" (client apps) | stale | The stored PAT cannot. An unlock's token could, but nothing in the app uses it for that; the acceptance stands |
| docs/sdd/design/web-build.md | 7 Security-relevant surface | "The PAT (ten scopes) sits in session storage." | stale | It has fourteen scopes and can also read devices, client apps, access IDs with passwords, and the account |
| docs/sdd/design/web-build.md | 7 Security-relevant surface, Password | "sent once to `/cloud/cloud.supla.org/api/webapp-auth`" | stale | Also sent once per management unlock, to the account's own cloud through the proxy |
| docs/sdd/threats/web-build.md | W9 (accepted) | "The app never stores it and, unlike the phone, sends it only once, to the sign-in server through the proxy." | contradiction | True for the sign-in. Each management unlock sends it once more, to the account's own cloud through the proxy; still never stored |
| docs/sdd/design/cloud-proxy.md | 7 Security-relevant surface, Secrets in transit | "the 1200 s webapp token and the PAT it creates (`oauth-personal-tokens`)" | stale | The webapp token also passes for `token-info` and `logout`, and later for management requests; still not stored or logged |
| docs/sdd/plan/cloud-proxy.md | T7 | The live test checks a `scope` that "lists the ten required scopes" | stale | It checks the fourteen |
| docs/adr/0022-web-build-through-local-same-origin-proxy.md | Consequences | "The proxy sees the token, the password at sign-in and all data in transit" | stale | It also sees the password at each management unlock (ADR, not annotated) |

ADR-0021's token decision changes: ADR-0024 supersedes it (§5). ADR-0023 stands; its references to ADR-0021 now lead to
ADR-0024. The approved work breakdown stays true.

## 12. Assumptions

- `webapp-auth` on the account's own cloud accepts the account's credentials directly and returns that cloud as
  `target_url`. Read in the source, not run; the live test checks it.
- `logout` revokes the token at once, and a PAT's `token-info` returns the same `userShortUniqueId` as a webapp
  token's. Same source, same live test.
- The web UI's scope labels are those in the `supla-cloud` source; the engineer sees them when making the live token.
