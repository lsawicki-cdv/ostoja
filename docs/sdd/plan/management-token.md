# Plan — management-token

Status: approved
Approved-by: Łukasz Sawicki · 2026-12-23
Reads: docs/sdd/design/management-token.md, docs/sdd/threats/management-token.md,
docs/adr/0024-read-scopes-in-pat-password-unlock-for-management-writes.md, docs/sdd/pipeline-review.md

## Summary

**Context.** The next M7b features manage the account, and the app's ten-scope token covers none of that. This plan
gives the stored PAT four more read scopes and builds the password unlock for writes: a webapp token, in memory only,
for about 20 minutes. No screen opens the unlock prompt yet (design §2).

Nine tasks, each with its failing test first. The fake cloud comes first (T1), because the app's integration tests mint
PATs there with the scopes that T2 requires. Then the port and adapter (T3), the use case (T4), the controller (T5), the
prompt (T6), the banner and wiring (T7), the live test (T8) and the docs (T9). ADR-0024 is accepted. Threats T1–T6 are
covered by the tasks that trace them; T7–T13 are accepted. "Threat T<n>" below always means the threat model's number,
not a task. The superseded notes of design §11 were written when the design was approved.

**Local checks** (`docs/sdd/pipeline-review.md` §2):

- Every task runs `just check` before its commit. T2, T3, T6 and T7 also run `just check-web`, because the web build
  compiles the same code.
- `just goldens` regenerates images; they are committed with the task that changed them (T2, T6, T7).
- gitleaks runs on every commit.
- Before merging: `just ux` on the emulator, and `(source ~/.config/ostoja.env; just live)` once the engineer has made
  a fourteen-scope token. Both results go in the PR. From T2 on, `just live` fails with the old token.

**Conventions:**

- Tests that open real sockets use `test()`; widget tests and goldens use in-memory fakes with made-up data.
- No test, failure text or output prints a token, host, e-mail, password, id or caption of the real account.
- Commits follow CLAUDE.md: subject starts with `NO_TICKET`, at most 72 characters, no attribution trailers,
  `git commit` in its own shell call. The branch is pushed after each task and the CI result reported.

## Tasks

- [x] **T1: Fake cloud: fourteen scopes, `token-info` and `logout` for webapp tokens**
  - Traces: design §5.8 Fake cloud; §8 Testing approach (Proxy, Fake cloud package); §10 (fake cloud's defaults)
  - Files: `packages/supla_fake_cloud/lib/src/server.dart`, `packages/supla_fake_cloud/lib/src/sanitiser.dart`,
    `packages/supla_fake_cloud/fixtures/token_info.json`, `packages/supla_fake_cloud/test/server_test.dart`,
    `packages/supla_fake_cloud/test/sanitiser_test.dart`, `packages/supla_fake_cloud/README.md`,
    `apps/proxy/test/integration/fake_cloud_flow_test.dart`.
  - Test first:
    - **Scopes:** a PAT may carry the fourteen scopes of ADR-0024; `start(token:)` without `scopes:` reports the
      fourteen; the sanitiser writes the fourteen (the three tests that name ten today).
    - **`token-info`:** a webapp token gets 200 with its own scope list, `_scopeNames` without `offline_access` (a
      subset of the real 24 is enough; it holds `iodevices_rw`, which the PAT's list does not), and the same
      `userShortUniqueId` as the start token.
    - **`logout`:** `POST /api/3/logout` with a webapp token gives 204 and an empty body; the token then gets 401 on
      `token-info` and on `oauth-personal-tokens`, while a second webapp token still works. The start token and a
      minted PAT get 403 and keep working. An unknown token gets 401.
    - A webapp token still gets 401 on `GET channels`.
    - **Proxy:** `webapp-auth`, `token-info` with the webapp token (200), `logout` (204, no body) and `token-info`
      again (401) through the proxy.
  - Steps:
    1. Write the tests.
    2. Add `clientapps_r` and `accessids_r` to `_scopeNames`; put the fourteen in `token_info.json` and in the
       sanitiser's `_scope`.
    3. In `_api`, before `if (webapp) throw Rejected(401)`, handle `POST logout` (403 unless webapp; else remove the
       token, 204) and `GET token-info` for a webapp token.
    4. Update the package README's route list.
  - Done when: the tests pass and `just check` is green (the app still asks for ten scopes, a subset).

- [x] **T2: The app requires fourteen scopes**
  - Traces: design §5.1 Scopes; §5.9 Live suite (first item); §8 Testing approach (Unit, Integration, Widget, Golden);
    §10 (start check, stored token, hint); G1; threat T7
  - Files: `apps/mobile/lib/use_cases/save_access_token.dart`,
    `apps/mobile/lib/entry/flutter/sign_in/sign_in_screen.dart` (hint), the tests
    `apps/mobile/test/unit/use_cases/save_access_token_test.dart`, `check_saved_token_test.dart` and
    `sign_in_with_password_test.dart` (same directory), `apps/mobile/test/widget/sign_in_screen_test.dart`,
    `apps/mobile/test/widget/app_test.dart` if it names scopes,
    `apps/mobile/test/integration/sign_in_with_password_test.dart`,
    `apps/mobile/test/live/supla_cloud_live_test.dart` and `apps/proxy/test/live/proxy_live_test.dart` (fourteen
    names), golden images that show the hint.
  - Test first:
    - `requiredScopes` equals the fourteen names of ADR-0024; `SignInWithPassword` mints exactly those.
    - `SaveAccessToken` and `CheckSavedToken` with the ten old scopes throw `MissingScopes` naming the four new ones.
    - Integration: against a fake started with the ten old `scopes:`, saving the token throws `MissingScopes` and
      stores nothing; e-mail sign-in against the fake succeeds with the fourteen.
    - The token form's hint contains "I/O Devices: Read; Client’s Apps: Read; Access Identifiers: Read; Account: Read".
  - Steps: write the tests; change `requiredScopes` and the hint; update both live tests' names and counts; run
    `just goldens`, and check in the new images that the "’" is drawn (UI text keeps to Roboto's glyphs).
  - Done when: `just check` and `just check-web` are green; only images that show the hint changed.

- [x] **T3: `PasswordSignIn.accountId` and `revoke`, `WebappSession.expiresIn`**
  - Traces: design §5.2 Domain and port; §5.4 Adapter; §8 Testing approach (Adapter, Integration); §10
    (`PasswordSignIn`); threats T1, T4
  - Files: `apps/mobile/lib/domain/entities/personal_token.dart` (`WebappSession`),
    `apps/mobile/lib/domain/repositories/password_sign_in.dart` (two methods, `WrongAccount`),
    `apps/mobile/lib/entry/adapters/supla_password_sign_in_client.dart`,
    `apps/mobile/test/unit/use_cases/fake_password_sign_in.dart`,
    `apps/mobile/test/unit/domain/personal_token_test.dart`,
    `apps/mobile/test/integration/supla_password_sign_in_client_test.dart` (holds the adapter's tests today),
    `apps/mobile/test/unit/entry/proxy_routing_client_test.dart`.
  - Test first:
    - **`expires_in`** (`MockClient`): 1200 gives `Duration(seconds: 1200)`; missing, 0, negative and a non-integer give
      null, and the sign-in still succeeds.
    - **`accountId`** (`MockClient`): sends `GET <origin>/api/3/token-info` with the given token as bearer, also when
      the cloud URI has a path; returns `userShortUniqueId`; 401 and 403 give `Unauthorized` with the text
      `SuplaCloudRestClient` uses, "The cloud refused the token (HTTP <status>)."; a missing, empty or non-string id
      and a bad body give `ServerError`; 500 gives `ServerError`; no connection gives `NotReachable`.
    - **`revoke`** (`MockClient`): sends `POST <origin>/api/3/logout` with the session's token and no body; 204
      completes; 401, 403 and 500 give `ServerError`.
    - No error's text contains the token, the host or the answer's body. `WebappSession.toString()` stays
      `WebappSession`, and `WrongAccount.toString()` names no host or id.
    - **Fake cloud:** sign in, `accountId` with the session's token equals `accountId` with the start token, `revoke`,
      then `accountId` with the session's token throws `Unauthorized`.
    - **`ProxyRoutingClient`:** `token-info` and `logout` sent by the adapter through it reach
      `<page origin>/cloud/<host>/api/3/...`.
  - Steps:
    1. Write the tests; script `FakePasswordSignIn` for the new methods (an id per token, errors per call, the
       `server` of each `signIn`, revoked tokens).
    2. Add `expiresIn` (optional, `Duration?`), the port methods, and `WrongAccount` with the message of design §5.6.
    3. Implement both in the adapter with `_send` and `_check`; `_pat` is unchanged.
  - Done when: the tests pass; `just check` and `just check-web` are green.

- [x] **T4: `UnlockManagement` use case**
  - Traces: design §5.3 `UnlockManagement` (use case); §8 Testing approach (Unit); G2, G3; threats T2, T3
  - Files: `apps/mobile/lib/use_cases/unlock_management.dart`,
    `apps/mobile/test/unit/use_cases/unlock_management_test.dart`,
    `apps/mobile/test/integration/unlock_management_test.dart`.
  - Test first, with `FakePasswordSignIn`:
    - Success calls, in order, `accountId` (PAT), `signIn` (origin of the account's `baseUrl`), `accountId` (session's
      token), and returns the session with no revoke.
    - `Unauthorized` or `NotReachable` from the first `accountId` is rethrown and `signIn` is never called.
    - `SignInRefused` is rethrown.
    - A session on another cloud throws `WrongAccount`; neither `accountId` nor `revoke` is called with its token.
    - `expiresIn` null, 59 s and 60 s throw `ServerError` and revoke; 61 s succeeds.
    - A different account id throws `WrongAccount` and revokes; `Unauthorized` from the second `accountId` becomes
      `ServerError` and revokes; `NotReachable` there is rethrown after a revoke.
    - A failing `revoke` does not hide the first error.
    - Integration, on the fake cloud with the real adapter: an unlock with the fake's credentials returns a session;
      a wrong password throws `SignInRefused`.
  - Steps: write the tests, then the use case with `origin` and `sameCloud` from `decode_cloud_account.dart`.
  - Done when: the tests pass, `architecture_test.dart` passes and `just check` is green.

- [x] **T5: `ManagementLock` controller**
  - Traces: design §5.5 `ManagementLock` (controller); §8 Testing approach (Unit); G2, G4; threats T4, T5, T9
  - Files: `apps/mobile/lib/entry/flutter/management/management_lock.dart`,
    `apps/mobile/test/unit/entry/management_lock_test.dart`.
  - Interface: `ManagementLock({required CloudAccount account, required PasswordSignIn Function() signInFactory,
    required void Function(String reason) onUnauthorized, DateTime Function() now = DateTime.now})`; `String host`;
    `WebappSession? session`; `Future<WebappSession?> unlock(String email, String password)` (null when the lock was
    disposed meanwhile); `void lock()`.
  - Test first (the clock is injected; timers run in a fake-async zone):
    - `unlock` keeps and returns the session and notifies; `host` is the account's cloud host.
    - **Timer:** with `expiresIn` 1200 s the session is there at 1139 s and gone at 1140 s, counted from before the
      request even when the request took 5 s; the token is revoked and listeners are notified.
    - **Clock:** when `now` is past the deadline and the timer has not fired, `session` is null; a new `unlock` then
      drops the stale session and its timer, so the old timer cannot end the new session.
    - **`lock()`:** `session` is null before the revoke request ends; a failing revoke throws nothing; when locked it
      sends nothing.
    - **`dispose()`:** revokes an active session and notifies nobody; an `unlock` that finishes after `dispose` is
      revoked, returns null and is not kept.
    - **Errors:** `Unauthorized` calls `onUnauthorized` once with its message and is rethrown, but not after `dispose`;
      other errors are rethrown without that call, and `session` stays null.
    - Every client the factory made is closed, after success, failure, `lock` and `dispose`.
  - Steps: write the tests, then the class. It holds no password.
  - Done when: the tests pass and `just check` is green.

- [x] **T6: `UnlockDialog` and `ensureUnlocked`**
  - Traces: design §5.6 Prompt and banner (`ensureUnlocked`, `UnlockDialog`); §7 (Secrets, Lockout); §8 Testing
    approach (Widget, Golden); G2, G5; threats T1, T2, T5, T6
  - Files: `apps/mobile/lib/entry/flutter/management/unlock_dialog.dart` (both),
    `apps/mobile/lib/entry/flutter/sign_in/sign_in_texts.dart` (`signInRefusedText(SignInRefused)`),
    `apps/mobile/lib/entry/flutter/sign_in/sign_in_controller.dart` (uses it),
    `apps/mobile/test/widget/unlock_dialog_test.dart`, `apps/mobile/test/goldens/screens_golden_test.dart` and its new
    image.
  - Test first:
    - `ensureUnlocked` returns the current session without a dialog; otherwise it shows the dialog and returns the new
      session after "Unlock", or null after "Cancel".
    - The title, the line with `<host>` and "about 20 minutes", and the field settings (password obscured, no
      suggestions or autocorrect, autofill hints) are as design §5.6 says.
    - "Unlock" is disabled while either field is empty. The e-mail is sent trimmed, the password as typed.
    - While a request runs: both buttons are disabled, and the back button and a tap outside do not close the dialog.
      One tap sends one attempt.
    - Each error text: the three `SignInRefused` reasons (same text as the sign-in screen), `NotReachable`'s own
      message, `WrongAccount`, and "Could not unlock" for an unexpected error whose text carries the password. The
      dialog stays open and can be used again.
    - `Unauthorized` closes the dialog and returns null. When the session's end has already replaced the route stack,
      the dialog pops nothing, so the sign-in screen stays.
    - The password field is cleared whenever the dialog closes: success, "Cancel", the back button and a tap outside.
    - Golden: the dialog, light and dark, with a made-up host.
  - Steps:
    1. Write the tests; move the three refusal texts to the shared function (the sign-in tests pass unchanged).
    2. Write the dialog, following `ui/rename_dialog.dart`: an `AlertDialog` with `scrollable: true`, inside a
       `PopScope` with `canPop` false while busy. Close it only if its route is still the current one.
    3. Run `just goldens`.
  - Done when: the tests pass; `just check` and `just check-web` are green; no existing image changed.

- [x] **T7: Banner on the home screen and wiring**
  - Traces: design §5.6 Prompt and banner (`HomeScreen`); §5.7 Wiring; §8 Testing approach (Widget, Golden); §10
    (`HomeScreen`, ending a session); G4, G5; threats T5, T8
  - Files: `apps/mobile/lib/entry/flutter/home/home_screen.dart` (a required `management` parameter),
    `apps/mobile/lib/entry/flutter/management/management_banner.dart`, `apps/mobile/lib/entry/config/app.dart`,
    `apps/mobile/test/widget/home_screen_test.dart`, `accessibility_test.dart` and `app_test.dart` (same directory),
    `apps/mobile/test/goldens/screens_golden_test.dart` and its images.
  - Test first:
    - **`HomeScreen`:** no banner while locked. While unlocked, "Management unlocked" and "Lock" show above the
      `NavigationBar` at 839 dp and under the tabs at 840 dp. "Lock" removes the banner and revokes. The banner goes
      away when the unlock expires.
    - A tab's state (such as its scroll position) survives the banner appearing and going, in both layouts.
    - **App** (in-memory fakes; the test takes the lock from the `HomeScreen` widget): after a saved start and after a
      fresh e-mail sign-in, `unlock` uses `passwordSignInFactory` and the account's own cloud. Sign-out while unlocked
      revokes the session's token and reaches the sign-in screen even when the revoke never answers. A PAT refused
      during `unlock` ends at the sign-in screen with the reason, and a PAT refused by a list also locks.
    - Golden: home with the banner, narrow and wide.
  - Steps:
    1. Write the tests; pass a `ManagementLock` in every test that builds `HomeScreen`.
    2. Add the banner in both layouts. The tabs keep their place in the widget tree whether or not it is shown.
    3. In `app.dart`, pass `passwordSignInFactory` to `_SignedIn`; `_SignedInState` creates the lock from
       `liveAccount` and `onUnauthorized`, passes it to `HomeScreen` and disposes it.
    4. Run `just goldens`.
  - Done when: the tests pass; `just check` and `just check-web` are green; `main.dart` and `main_web.dart` are
    unchanged; existing images are unchanged.

- [x] **T8: Live unlock test**
  - Traces: design §5.9 Live suite (new test); §12 Assumptions; threats T1, T9
  - Files: `apps/mobile/test/live/supla_cloud_live_test.dart`.
  - Test first: the test is the deliverable. With `OSTOJA_LIVE_EMAIL` and `OSTOJA_LIVE_PASSWORD` (otherwise
    `markTestSkipped`), `UnlockManagement` for the live token's account succeeds; after `revoke`, `accountId` with the
    session's token throws `Unauthorized`. One password POST, and no change to the account. A failure shows only the
    error's type. The session is revoked in a tear-down too if a check fails first.
  - Steps: write the test in the style of the e-mail sign-in test in the same file. Running it needs the engineer's
    fourteen-scope token; if that is not there yet, record in the review file that the test has not run.
  - Done when: `just check` is green (it analyses the file and skips the test). The `just live` run itself is a
    before-merge check.

- [x] **T9: Documentation**
  - Traces: design §5.10 Documentation; §5.5 (rule for later features); G1, G2
  - Files: `CLAUDE.md`, `README.md`, `apps/mobile/README.md`, `docs/development-setup.md` (§8), `docs/roadmap.md`
    (M7b row).
  - Test first: no code changes, so the check is two greps over the four files with scope text (`CLAUDE.md`,
    `README.md`, `apps/mobile/README.md`, `docs/development-setup.md`), run before and after:
    - **Stale:** `grep -niE "\bten\b|eight[- ]scope|eight scopes|four (password|times)|particular Account|ADR-0018"`
      finds the stale places before, and after only text that is still true.
    - **Present:** each file names `iodevices_r`, `clientapps_r`, `accessids_r` and `account_r`; none does before.
  - Steps:
    1. `CLAUDE.md`: the fourteen scopes (ADR-0024) and "fewer than fourteen fails the start check"; `just
       record-fixtures` needs a fourteen-scope token; five password POSTs per live run; the two new port methods;
       `UnlockManagement`, `ManagementLock`, `ensureUnlocked` and the banner; the rule that a management 401 calls
       `lock()` and does not sign out; the fake cloud's `token-info` and `logout`; the facts on `logout`,
       `token-info` and `PUT /accessids/{id}`.
    2. `README.md` and development-setup §8: the fourteen scopes by web-UI label and name; `apps/mobile/README.md`:
       the fourteen names. In §8 also: "Fourteen scopes in all"; an older token, with ten or fewer, must be regenerated;
       Account is no longer on the leave-unticked list; each live run signs in five times (the unlock test is the
       fifth).
    3. Roadmap M7b row: `management-token` implemented; its open point on wider token scopes is resolved by ADR-0024.
  - Done when: both greps give the results above, `just check` is green, and the docs hold no real host, id or
    credential.

- [x] **T10: True comments on the password client, one 60 s limit**
  - Traces: feature review
  - Files: `apps/mobile/lib/entry/adapters/supla_password_sign_in_client.dart`, `apps/mobile/lib/entry/config/app.dart`, `apps/mobile/lib/use_cases/unlock_management.dart`, `apps/mobile/lib/entry/flutter/management/management_lock.dart`
  - Test first: none new, as the behaviour does not change. `unlock_management_test.dart` (60 s refused, 61 s accepted)
    and `management_lock_test.dart` (gone at 1140 s of 1200 s) already hold both uses of the limit and must stay green.
  - Steps:
    1. `supla_password_sign_in_client.dart:11`: "One instance serves one sign-in, unlock or revoke."
       `app.dart:127`: "Builds a client for one e-mail sign-in, management unlock or revoke."
    2. Make the 60 s limit one public constant in `unlock_management.dart`, with a comment that says a session with
       that much time left or less is refused; `ManagementLock` uses it for its deadline in place of `_margin`.
  - Done when: `just check` is green, and no test or image changed.

- [x] **T11: Note in the e-mail sign-in design: one client per sign-in, unlock or revoke**
  - Traces: consistency review
  - Files: `docs/sdd/design/email-sign-in.md`
  - Test first: none, as only a note is added. The check is that `git diff` shows added lines only.
  - Steps:
    1. The statement in §5.4 Adapter `SuplaPasswordSignInClient`, Construction: "One instance serves one sign-in
       attempt. `close()` releases its `http.Client`, and `SignInController` calls it when the attempt ends."
    2. What holds now: one instance serves one e-mail sign-in, one management unlock or one revoke; `ManagementLock`
       also creates instances through `passwordSignInFactory` and closes them (management-token design §5.5).
    3. Add the plan-task note of `references/templates/common.md`, "Superseded statements" (`> Superseded by
       management-token plan T11 · 2026-12-23: …`), with the other notes under §5.4. Write it with the Edit or Write
       tool, never a shell command. If the claim guard refuses the write, stop and report it; do not retry or get
       around it.
  - Done when: the note is there, the approved text is unchanged, and no line is over 120 characters.

Feature review: PASS — e53df26bd7e2b1d0f670c346ffba104f62ef9c6b
Consistency review: PASS — e53df26bd7e2b1d0f670c346ffba104f62ef9c6b

## Verification

1. `just check` and `just check-web` are green on the branch, and CI is green after the last push.
2. `just ux` on the emulator passes: sign-in and the existing flows work with the fourteen scopes.
3. `just live` with the new token passes, including the unlock test, which confirms design §12's assumptions. It sends
   only `STOP` to the safe channel, as before.
4. No screen opens the prompt yet, so widget tests, goldens and the live test are the evidence for the unlock itself.
