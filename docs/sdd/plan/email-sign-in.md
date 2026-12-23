# Plan — email-sign-in

Status: approved
Approved-by: Łukasz Sawicki · 2026-12-06
Reads: docs/sdd/design/email-sign-in.md, docs/sdd/threats/email-sign-in.md,
docs/adr/0015-email-sign-in-creates-own-pat.md, docs/adr/0005-flutter-app-structure-and-rest-client.md,
docs/adr/0010-ostoja-ui-kit-and-theme.md, docs/adr/0011-golden-tests-with-alchemist.md, docs/sdd/pipeline-review.md

## Summary

This plan builds the approved e-mail sign-in (roadmap M3b, ADR-0015). The user signs in with e-mail and password at
`cloud.supla.org` or an https "Other server". `POST /api/webapp-auth` returns a short-lived webapp token. With it the
app creates its own PAT, `Ostoja · <install id>`, with exactly the four scopes. It then checks and saves the PAT as
today, deletes the install's earlier PATs, and drops the password and the webapp token. The PAT path stays one tap
away. The threat model changes nothing in the design (E5, E7, E8, E9 and E10 accepted).

> Superseded by scenes-groups-schedules design §11 · 2026-12-06: the PAT has the eight scopes of ADR-0016.
>
> Superseded by cloud-schedules design §11 · 2026-12-08: the PAT has the ten scopes of ADR-0018.
>
> Superseded by management-token design §11 · 2026-12-23: the PAT has the fourteen scopes of ADR-0024.

**Local checks** come from `docs/sdd/pipeline-review.md` §2. Every task runs `just check` before its commit: format,
`flutter analyze`, `just lint-ci`, the unit, widget, integration, golden and fake-cloud tests, and
`architecture_test.dart`. Beyond that:

- T9 also runs `just ux`;
- T10 runs `just live`, with the e-mail test when the engineer has set the variables;
- gitleaks runs on every commit.

**Order:**

1. URL helpers, domain types and the store.
2. The use case, then the adapter, then the fake cloud and the end-to-end integration test.
3. The controller and wiring, then the screen.
4. Patrol, live and docs last.

No UI reaches the cloud before its use case, adapter and fake exist.

**Conventions for every task:**

- **Fakes, not HTTP:** widget tests and goldens use in-memory fakes with made-up e-mails, passwords and tokens, never
  HTTP or fixtures. Adapter edge cases use `package:http/testing.dart` `MockClient`. Tests that open sockets use
  `test()`, not `testWidgets()`.
- **Goldens:** a task that changes how a widget with a golden looks runs `just goldens` and commits the images with
  the code (ADR-0011).
- **Theme:** colours and text styles come only from the theme (ADR-0010).
- **Secrets in messages:** no test, log or error message prints a real e-mail, password, token or the account's
  cloud host.
- **Commits** follow CLAUDE.md: the subject starts with `NO_TICKET` and has at most 72 characters, and `git commit`
  runs in its own shell call.

## Tasks

- [x] **T1: URL helpers `parseCloudUrl`, `sameCloud`, origin reduction, `suplaCloud`**
  - Traces: design §5.2 URLs; §5.3 step 3 and step 5; threats E2, E3
  - Files: `apps/mobile/lib/use_cases/decode_cloud_account.dart`,
    `apps/mobile/test/unit/use_cases/decode_cloud_account_test.dart`
  - Test first (in `decode_cloud_account_test.dart`):
    - `parseCloudUrl`:
      - accepts `https://h` and `https://h:8443/x/`;
      - throws `UrlNeeded` for `ftp://h`, `https://` and empty text;
      - throws `CleartextRejected` for `http://h` with cleartext off, and accepts it with cleartext on;
      - throws `SuspiciousAddress` for `https://u@h`.
    - `sameCloud`:
      - true for `https://H.example` vs `https://h.example:443/`;
      - false across scheme, host or port.
    - `origin(Uri)` drops path, query and trailing slash.
    - `suplaCloud == Uri.parse('https://cloud.supla.org')`.
    - The existing `DecodeCloudAccount` tests stay green unchanged.
  - Steps:
    1. Add the top-level `parseCloudUrl(String, {required bool allowCleartext})`, `sameCloud(Uri, Uri)`,
       `origin(Uri)` and `const`/`final suplaCloud`.
    2. `DecodeCloudAccount.call` uses `parseCloudUrl` for its URL rules; its behaviour is unchanged.
  - Done when: `just check` passes.

- [x] **T2: Domain types and `installId()` in the store**
  - Traces: design §5.1 Domain; §10 "The app stores an install id"; threats E4 (a separate type, never stored)
  - Files:
    - new: `apps/mobile/lib/domain/entities/personal_token.dart` (`WebappSession`, `PersonalToken`),
      `apps/mobile/lib/domain/repositories/password_sign_in.dart` (`PasswordSignIn`, `SignInRefused` with an enum
      `SignInRefusal { wrongCredentials, locked, notConfirmed }`, `CloudMismatch(host)` with its message);
    - changed: `apps/mobile/lib/domain/repositories/access_token_store.dart` (`installId()`),
      `apps/mobile/lib/entry/adapters/secure_access_token_store.dart`;
    - the store fakes gaining `installId()`: `MemoryStore` in `apps/mobile/test/widget/app_test.dart`, and the fakes
      in `apps/mobile/test/unit/use_cases/save_access_token_test.dart` and
      `apps/mobile/test/unit/use_cases/sign_out_test.dart`;
    - tests: `apps/mobile/test/unit/entry/secure_access_token_store_test.dart`,
      new `apps/mobile/test/unit/domain/personal_token_test.dart`.
  - Test first:
    - `installId()` is 8 lowercase hex characters, the same on a second call, kept after `clear()`, and stored under
      `ostoja.installId`. This uses the storage mock the existing store test uses.
    - `WebappSession.toString()` contains neither the token nor the host.
    - `CloudMismatch('h.example').message` is "The server reports its address as h.example. Enter h.example as the
      server."
    - `SignInRefused` is not a `DomainError`.
  - Steps:
    1. Entities and the port file, with no Flutter or `http` imports (architecture test).
    2. `installId()`: read the key, or else create 4 random bytes from `Random.secure()`, hex-encode them, write them
       and return them. `clear()` still deletes only the URL and token keys.
    3. Update the store fakes.
  - Done when: `just check` passes, `architecture_test.dart` included.

- [x] **T3: Use case `SignInWithPassword`**
  - Traces: design §5.3 (steps 1–9); §5.2; threats E3, E4, E7, E8
  - Files: new `apps/mobile/lib/use_cases/sign_in_with_password.dart`, new
    `apps/mobile/test/unit/use_cases/fake_password_sign_in.dart` (it records calls and is scriptable per method), new
    `apps/mobile/test/unit/use_cases/sign_in_with_password_test.dart`
  - Test first (in-memory fakes for `PasswordSignIn`, `AccessTokenStore` and `CloudAccountVerifier`; a real
    `DecodeCloudAccount` and `SaveAccessToken`):
    - **Happy path:** the call order is `installId`, `signIn`, `createPersonalToken`, `verify`, `save`,
      `personalTokens`, then `deletePersonalToken`. The PAT name is `Ostoja · <id>`, and the scopes are exactly
      `requiredScopes`. The saved and returned account is the PAT, with the URL decoded from it.
    - **Cleanup of earlier PATs:**
      - only entries with the same name and a different id are deleted;
      - a PAT named otherwise is kept;
      - a failing delete is ignored and the call still succeeds;
      - a failing `personalTokens` call is ignored and the call still succeeds.
    - **The `*.supla.org` check** (step 3):
      - `server` = `suplaCloud` with a session at `https://evil.example`, `https://evilsupla.org`,
        or `https://supla.org.evil.example` gives `ServerError`, with no
        `createPersonalToken` call;
      - a session at `https://svr9.supla.org` passes;
      - a typed server `https://CLOUD.supla.org/` (not the constant) goes through the same check: a session at
        `https://evil.example` is refused;
      - `server` = `https://my.cloud` with a session at `https://my.cloud` passes.
    - **Step 5:**
      - a PAT whose suffix decodes to another host gives `CloudMismatch(host)`, and the new id is deleted;
      - a PAT with no URL suffix gives `ServerError`, and the new id is deleted.
    - **Save failures:** `verify` missing `channels_rw` gives `MissingScopes`; `verify` throwing `NotReachable` passes
      it through. In both cases the new id is deleted and nothing is saved.
    - **Refusals:** `SignInRefused(locked)` from `signIn` passes through, and nothing else is called.
  - Steps:
    1. Implement steps 1–9 of design §5.3, with the session origin compared through `origin`/`sameCloud`.
    2. The cleanup delete in step 7 is in a `try` around steps 5 and 6. It rethrows the original error after the
       best-effort delete.
  - Done when: `just check` passes.

- [x] **T4: Shared transport mapping and `SuplaPasswordSignInClient`**
  - Traces: design §5.4; §3 Supla endpoints; ADR-0005 (an undecodable 2xx becomes `ServerError`); threats E1, E4
  - Files: new `apps/mobile/lib/entry/adapters/http_errors.dart` (a public top-level function `sendMapped`, used by
    both adapters, mapping timeout, socket, client and handshake errors to `NotReachable` with today's texts),
    `apps/mobile/lib/entry/adapters/supla_cloud_rest_client.dart` (`_send` uses it), new
    `apps/mobile/lib/entry/adapters/supla_password_sign_in_client.dart`, new
    `apps/mobile/test/integration/supla_password_sign_in_client_test.dart` (`MockClient`)
  - Test first (`MockClient`):
    - **`signIn` request:** `POST https://h/api/webapp-auth` with the JSON body
      `{"username":"a@b.example","password":"p"}`, built from the origin even when the server is
      `https://h/some/path/`.
    - **`signIn` answers:**
      - 200 with `target_url` gives a `WebappSession` at that origin;
      - 200 without `target_url` gives a session at the server;
      - an `http://` `target_url` with `allowCleartext: false` gives `ServerError`;
      - 401, 429 and 409 give `SignInRefused` with the matching reason;
      - 500 gives `ServerError`, a timeout gives `NotReachable`, and an undecodable 200 gives `ServerError`.
    - **PAT routes:**
      - create sends `POST https://svr/api/3/oauth-personal-tokens` with a bearer and the body
        `{"name":"Ostoja · 0a1b2c3d","scope":"channels_r channels_rw channels_ea locations_r"}`, and reads
        `{id, token}`;
      - list reads `id` and `name`;
      - delete sends `DELETE …/oauth-personal-tokens/12`;
      - 401 or 403 on any of them gives `ServerError('The cloud refused to create a token.')`, never `Unauthorized`.
    - **No secrets in errors:** no exception's `toString` contains the e-mail, the password, the webapp token or
      the PAT.
    - **Existing behaviour:** the existing `SuplaCloudRestClient` transport-error tests stay green unchanged.
  - Steps:
    1. Extract the helper and switch `_send` to it.
    2. The adapter: constructor `({required bool allowCleartext, Duration timeout = const Duration(seconds: 10),
       http.Client? httpClient})`, plus `close()`. Its four port methods use `origin`, and `parseCloudUrl` for
       `target_url`.
  - Done when: `just check` passes.

- [x] **T5: Fake cloud: `advertiseUrl`, `webapp-auth`, PAT routes, controls, `serve.dart`**
  - Traces: design §5.6; §10 "The fake cloud gains routes"; threats E12
  - Files: `packages/supla_fake_cloud/lib/src/server.dart`, `packages/supla_fake_cloud/lib/src/state.dart` (the
    credential, lock, disabled flag and minted-token state, cleared by `reset()`),
    `packages/supla_fake_cloud/bin/serve.dart`,
    `packages/supla_fake_cloud/test/server_test.dart`
  - Test first (in `server_test.dart`):
    - **Start parameters:** `start(token:, email:, password:)` with no `advertiseUrl` mints tokens whose suffix
      decodes to `cloud.url`; with `advertiseUrl` set, tokens and `target_url` use it.
    - **`webapp-auth`:**
      - the right credentials give 200 with `access_token`, `expires_in` 1200 and `target_url`;
      - a wrong password gives 401; the third consecutive failure and any attempt after it give 429
        `{"error":"locked"}` until `POST /_control/reset`, which also clears the minted tokens and the disabled
        flag;
      - `POST /_control/account-disabled` makes the right credentials give 409;
      - without `email`/`password` at start, the route is 404.
    - **PAT routes:**
      - a webapp token can create, list and delete PATs;
      - the start token and a minted PAT get 403 on them;
      - `POST` with an empty `name` or an unknown scope gives 400;
      - a created PAT passes the bearer check, and `token-info` returns its scopes;
      - after `DELETE` it gets 401.
    - **Controls:** `GET /_control/personal-tokens` lists `{id, name}`.
    - **Unchanged:** existing tests stay green, because `start(token:)` behaves as before.
  - Steps:
    1. `advertiseUrl` (defaulting to `url`), the credential and lock state, the token minting.
    2. The routes and controls.
    3. `serve.dart` passes `--advertise-url` as `advertiseUrl`, generates a random password, uses the made-up
       e-mail `ux@ostoja.test`, and prints `email:` and `password:` lines after `token:`.
  - Done when: `just check` passes.

- [x] **T6: End-to-end sign-in against the fake cloud**
  - Traces: design §8 Integration row; §5.3; §5.4; §5.6
  - Files: new `apps/mobile/test/integration/sign_in_with_password_test.dart` (it defines its own small in-memory
    `AccessTokenStore` with a fixed install id). A mismatch found here is fixed in this task's commit, only in
    `sign_in_with_password.dart`, `supla_password_sign_in_client.dart`, `server.dart` or `state.dart`, with a
    covering test added to that task's test file.
  - Test first (`test()`, a real fake cloud started with `email`/`password`, `SuplaPasswordSignInClient(allowCleartext:
    true)`, the store above):
    - **Full sign-in:** it succeeds, the saved PAT lists channels through `SuplaCloudRestClient`, and
      `/_control/personal-tokens` shows exactly one `Ostoja · <id>`.
    - **Second sign-in:** a second sign-in leaves exactly one PAT, with a new id, and the first PAT now gets 401.
    - **Lock:** three wrong passwords give `wrongCredentials` twice, then `locked`.
    - **Disabled account:** `account-disabled` gives `notConfirmed`.
  - Steps: 1. Write the tests; fix any mismatch as Files says.
  - Done when: `just check` passes.

- [x] **T7: `SignInController` e-mail mode and `OstojaApp` wiring**
  - Traces: design §5.5 (controller, messages, wiring); §10 "`OstojaApp` needs a password sign-in factory"; threats
    E1, E6
  - Files: `apps/mobile/lib/entry/flutter/sign_in/sign_in_controller.dart`, `apps/mobile/lib/entry/config/app.dart`
    (`passwordSignInFactory` required, `defaultSignInServer = suplaCloud`, passed into `SignInController` with the
    store), `apps/mobile/lib/main.dart`, `apps/mobile/test/widget/app_test.dart` (passes a fake factory),
    `apps/mobile/patrol_test/app_test.dart` (passes `SuplaPasswordSignInClient(allowCleartext: true)`), the three
    tests that build `SignInController` directly and gain a fake store and factory:
    `apps/mobile/test/widget/sign_in_screen_test.dart`, `apps/mobile/test/widget/accessibility_test.dart`,
    `apps/mobile/test/goldens/screens_golden_test.dart`; new
    `apps/mobile/test/unit/entry/sign_in_controller_test.dart`
  - Wiring: `OstojaApp` builds `SignInWithPassword` with `SaveAccessToken(verifier, widget.store)` over the same
    `_PerAccountVerifier` the token path uses (so `_showList` reuses the verified client), and
    `DecodeCloudAccount(allowCleartext: widget.allowCleartext)` (so Patrol's `http://10.0.2.2` PAT decodes).
  - Test first (`sign_in_controller_test.dart`, with fake factories):
    - **Defaults:** `mode` defaults to `email`.
    - **When a sign-in can start:**
      - it cannot start with an empty e-mail or password;
      - with "Other server" open, an unparseable address gives no host and cannot start, and a valid one gives its
        host;
      - one call sends one attempt: a second call while `busy` does nothing.
    - **Messages:** each outcome maps to its §5.5 message: `wrongCredentials`, `locked`, `notConfirmed`,
      `CloudMismatch`, `MissingScopes` (the e-mail-mode text), `NotReachable`, and an unexpected `StateError` giving
      "Could not sign in".
    - **Client lifecycle:** the client from the factory is closed after success and after failure.
    - **Password copy:**
      - after a failure the password copy is kept, so a retry sends it again;
      - after success, and after `dispose`, it is cleared;
      - `onSignedIn` receives the saved account.
    - **Footer id:** the footer id is loaded from the store.
    - **E-mail not kept (G3):** after a sign-in and sign-out, a new controller starts with an empty e-mail, and the
      store holds no e-mail.
    - **Unchanged:** `app_test.dart` stays green with the factory added.
  - Steps:
    1. Controller fields, `setEmail`/`setPassword`/`setServer`/`showOtherServer`, `signInWithPassword()`, the
       message mapping and `installId` loading.
    2. `OstojaApp` and `main.dart` wiring.
    3. Pass the factory in both test entry points.
  - Done when: `just check` passes.

- [x] **T8: Sign-in screen e-mail mode, footer, tests and goldens**
  - Traces: design §5.5 (fields, host line, mode switch, footer); §8 Widget, Accessibility and Golden rows; §10
    sign-in screen and footer entries, and the Patrol `_signIn` helper; threats E1, E2
  - Files: `apps/mobile/lib/entry/flutter/sign_in/sign_in_screen.dart`,
    `apps/mobile/test/widget/sign_in_screen_test.dart`, `apps/mobile/test/widget/app_test.dart` (sign-in cases
    switch to token mode first), `apps/mobile/test/widget/accessibility_test.dart` (both modes, light and dark),
    `apps/mobile/test/goldens/screens_golden_test.dart` (e-mail mode goldens added, token mode regenerated), the
    golden images, `apps/mobile/patrol_test/app_test.dart` (the `_signIn` helper first taps "Sign in with an access
    token instead", so `just ux` keeps working on this commit)
  - Test first (widget):
    - **E-mail mode:**
      - the screen opens in e-mail mode with E-mail, Password and "Server: cloud.supla.org";
      - the e-mail field has `keyboardType: emailAddress`, no autocorrect and the `email` autofill hint;
      - the password field is obscured, with no suggestions and no autocorrect, and has the `password` autofill hint;
      - there is no paste button, and the clipboard is untouched by typing.
    - **Host line and button:**
      - "Your e-mail and password will be sent to cloud.supla.org." is shown;
      - "Other server" shows the URL field;
      - an invalid entry hides the host line, disables "Sign in" and shows the §5.5 error texts;
      - a valid one shows its host;
      - "Sign in" is disabled until both fields are filled, and while a request is in flight.
    - **Messages and retry:** each controller message is shown, and the fields keep their text after a failure.
    - **Password cleared (E1):** after a successful sign-in the password field is empty; after the screen is
      replaced (disposed), the controller's password copy is empty.
    - **Mode switch:**
      - "Sign in with an access token instead" shows today's token form;
      - "Sign in with e-mail instead" goes back;
      - all existing token-form tests pass after switching.
    - **Footer:** it names `Ostoja · <id>` in both modes, and the pasted-token revoke line stays.
  - Steps:
    1. The screen.
    2. Update the tests.
    3. `just goldens`, and review and commit the images.
  - Done when: `just check` passes, with the new goldens committed.

- [x] **T9: Patrol: e-mail sign-in, `just ux` passes the fake's credentials**
  - Traces: design §5.5 wiring (dart-defines); §8 Patrol row; §10 the `ux` recipe
  - Files: `justfile` (`ux` recipe: parse `email:` and `password:` and add
    `--dart-define=FAKE_CLOUD_EMAIL`/`FAKE_CLOUD_PASSWORD`), `apps/mobile/patrol_test/app_test.dart`, new
    `docs/sdd/evidence/email-sign-in/ux.md`
  - Test first: a Patrol test signs in with `FAKE_CLOUD_EMAIL`/`FAKE_CLOUD_PASSWORD` and the fake's address as the
    default server (`defaultSignInServer` = `FAKE_CLOUD_CONTROL_URL`), then reaches the channel list. It fails
    before the recipe passes the credentials.
  - Steps:
    1. The recipe.
    2. Patrol `OstojaApp` gets `defaultSignInServer` from the dart-define.
    3. The new test.
    4. Run `just ux` on the emulator and record the result in `docs/sdd/evidence/email-sign-in/ux.md`: date, pass or
       fail, test count.
  - Done when: `just check` passes and `just ux` passes.

- [x] **T10: Opt-in live e-mail sign-in test**
  - Traces: design §5.7; §10 "The live suite has an opt-in password test"; threats E9, E11
  - Files: `apps/mobile/test/live/supla_cloud_live_test.dart`, `docs/development-setup.md` (§8: the optional
    `OSTOJA_LIVE_EMAIL` and `OSTOJA_LIVE_PASSWORD` in `~/.config/ostoja.env`, mode 600), new
    `docs/sdd/evidence/email-sign-in/live.md`
  - Test first: a `live`-tagged test, skipped unless both variables are set. Against `suplaCloud` with an in-memory
    store whose `installId()` is `live-test`:
    1. `SignInWithPassword` succeeds and `token-info` has the four scopes;
    2. a second `SignInWithPassword` succeeds;
    3. a third `PasswordSignIn.signIn` session lists exactly one `Ostoja · live-test` PAT, and deletes it.

    It prints nothing about the account and sends no action.
  - Steps:
    1. The test.
    2. The docs.
    3. Run `just live`. If the engineer has set the variables, record that the e-mail test passed (date and count
       only) in `docs/sdd/evidence/email-sign-in/live.md`; otherwise record that it was skipped.
  - Done when: `just check` passes, and `just live` passes, or skips the e-mail test without the variables.

- [x] **T11: Docs: CLAUDE.md and roadmap**
  - Traces: design §5.8 Docs
  - Files: `CLAUDE.md`, `docs/roadmap.md`
  - Test first: none (docs only). The check is `just check` staying green, plus gitleaks.
  - Steps:
    1. CLAUDE.md:
       - Supla Cloud facts: `POST /api/webapp-auth` (public at `/api/`, `username`/`password`, 401/409/429, a token
         of about 1200 s with no refresh, `target_url`) and `/api/3/oauth-personal-tokens` (webapp token only);
       - Architecture: `PasswordSignIn`, `installId()`, `SignInWithPassword`, `SuplaPasswordSignInClient`;
       - Fake cloud: `webapp-auth`, the PAT routes, `advertiseUrl`, `/_control/account-disabled` and
         `personal-tokens`, and `serve.dart`'s e-mail and password lines;
       - Commands: `just live`'s optional e-mail variables;
       - Safety rules: never print or commit the e-mail or the password.
    2. Roadmap: M3b marked done on this branch with the route (password once, then the app's own PAT; ADR-0015), and
       M5's note that e-mail login moved to M3b kept.
  - Done when: `just check` passes.

- [x] **T12: CLAUDE.md: the webapp token's real scope and the sign-in order**
  - Traces: feature review
  - Files: `CLAUDE.md`
  - Test first: none (docs only); `just check` stays green.
  - Steps:
    1. Replace "That token works only for `/api/3/oauth-personal-tokens`" with the real-cloud fact (design §3, threats
       E4): the webapp token has every scope except `offline_access`, `state_webhook` and `mqtt_broker`; the app uses
       it only for `/api/3/oauth-personal-tokens`. Say that only the fake cloud refuses it elsewhere.
    2. Reorder the `SignInWithPassword` sentence to design §5.3's order: the `*.supla.org` check, then create the PAT,
       decode and compare it with the session (`CloudMismatch`), save, then delete the install's earlier PATs.
  - Done when: `just check` passes.

- [x] **T13: Sign-in comments made stale by the feature**
  - Traces: feature review
  - Files: `apps/mobile/lib/entry/flutter/sign_in/sign_in_controller.dart`, `apps/mobile/lib/entry/flutter/sign_in/sign_in_screen.dart`
  - Test first: none (comments, and removal of a no-op line); `just check` stays green.
  - Steps:
    1. Controller: the class doc covers both modes (e-mail sign-in by default, token form one tap away); `busy`
       covers the e-mail sign-in too; `error` never contains the token or the password.
    2. Screen: remove `_password.clear()` just before `_password.dispose()` and the comment above it.
  - Done when: `just check` passes.

Feature review: PASS — 4a411cf
Consistency review: PASS — 90554ec
