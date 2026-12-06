# Review — email-sign-in

Status: done
Reads: docs/sdd/plan/email-sign-in.md

## Departures

- T1: the test file is listed in the plan, on the wrapped second line of `Files:`, which plan-sync did not read.
  - Planned: `Files:` names `decode_cloud_account.dart` and `decode_cloud_account_test.dart`.
  - Done: both changed as planned; no other file.
  - Why: plan-sync denied the commit, reading only the first line of the wrapped `Files:` entry.
  - Files: `apps/mobile/test/unit/use_cases/decode_cloud_account_test.dart`

- T2: the plan lists these files on wrapped lines of `Files:`, which plan-sync did not read.
  - Planned: `Files:` names the entities and port files, the store and its adapter, the three store fakes and two tests.
  - Done: all changed as planned; no other file.
  - Why: plan-sync denied the commit, reading only the first path of the wrapped `Files:` entry.
  - Files: `apps/mobile/lib/domain/entities/personal_token.dart`, `apps/mobile/lib/domain/repositories/password_sign_in.dart`, `apps/mobile/lib/domain/repositories/access_token_store.dart`, `apps/mobile/lib/entry/adapters/secure_access_token_store.dart`, `apps/mobile/test/widget/app_test.dart`, `apps/mobile/test/unit/use_cases/save_access_token_test.dart`, `apps/mobile/test/unit/use_cases/sign_out_test.dart`, `apps/mobile/test/unit/entry/secure_access_token_store_test.dart`, `apps/mobile/test/unit/domain/personal_token_test.dart`

- T3: the plan lists these files on wrapped lines of `Files:`, which plan-sync did not read.
  - Planned: `Files:` names `sign_in_with_password.dart`, `fake_password_sign_in.dart` and `sign_in_with_password_test.dart`.
  - Done: all three added as planned; no other file.
  - Why: plan-sync reads only the first path of the wrapped `Files:` entry.
  - Files: `apps/mobile/lib/use_cases/sign_in_with_password.dart`, `apps/mobile/test/unit/use_cases/fake_password_sign_in.dart`, `apps/mobile/test/unit/use_cases/sign_in_with_password_test.dart`

- T4: the plan lists these files on wrapped lines of `Files:`, which plan-sync did not read.
  - Planned: `Files:` names `http_errors.dart`, `supla_cloud_rest_client.dart`, `supla_password_sign_in_client.dart` and `supla_password_sign_in_client_test.dart`.
  - Done: all four changed or added as planned; no other file.
  - Why: plan-sync reads only the first path of the wrapped `Files:` entry.
  - Files: `apps/mobile/lib/entry/adapters/http_errors.dart`, `apps/mobile/lib/entry/adapters/supla_cloud_rest_client.dart`, `apps/mobile/lib/entry/adapters/supla_password_sign_in_client.dart`, `apps/mobile/test/integration/supla_password_sign_in_client_test.dart`

- T7: the port gains `close()`, which the plan's `Files:` does not list.
  - Planned: `Files:` names the controller, `app.dart`, `main.dart`, the Patrol and widget tests and the new controller test.
  - Done: those changed as planned, and `void close()` was added to the `PasswordSignIn` port and its implementers.
  - Why: design §5.5 has the controller close a client that the factory types as the port.
  - Files: `apps/mobile/lib/domain/repositories/password_sign_in.dart`, `apps/mobile/lib/entry/adapters/supla_password_sign_in_client.dart`, `apps/mobile/test/unit/use_cases/fake_password_sign_in.dart`

- T7 (hook): the plan lists these files on wrapped lines of `Files:`, which plan-sync did not read.
  - Planned: the T7 `Files:` line, wrapped over several lines, lists these files.
  - Done: all of them changed as planned; none is outside the plan.
  - Why: plan-sync reads only the first line of a wrapped `Files:` entry (engineer's decision, 2026-12-06).
  - Files: `apps/mobile/lib/main.dart`, `apps/mobile/patrol_test/app_test.dart`, `apps/mobile/test/goldens/screens_golden_test.dart`, `apps/mobile/test/unit/entry/sign_in_controller_test.dart`, `apps/mobile/test/widget/accessibility_test.dart`, `apps/mobile/test/widget/sign_in_screen_test.dart`

- T8 (hook): the plan lists these files on wrapped lines of `Files:`, which plan-sync did not read.
  - Planned: the T8 `Files:` line, wrapped over several lines, lists these files.
  - Done: all of them changed as planned; none is outside the plan.
  - Why: plan-sync reads only the first line of a wrapped `Files:` entry (engineer's decision, 2026-12-06).
  - Files: `apps/mobile/test/widget/sign_in_screen_test.dart`, `apps/mobile/test/widget/app_test.dart`, `apps/mobile/test/widget/accessibility_test.dart`, `apps/mobile/test/goldens/screens_golden_test.dart`, `apps/mobile/test/goldens/goldens/ci/sign_in.png`, `apps/mobile/test/goldens/goldens/ci/sign_in_email.png`, `apps/mobile/patrol_test/app_test.dart`

- T9 (hook): the plan lists these files on wrapped lines of `Files:`, which plan-sync did not read.
  - Planned: the T9 `Files:` line, wrapped over several lines, lists these files.
  - Done: all of them changed as planned; none is outside the plan.
  - Why: plan-sync reads only the first line of a wrapped `Files:` entry (engineer's decision, 2026-12-06).
  - Files: `justfile`, `apps/mobile/patrol_test/app_test.dart`, `docs/sdd/evidence/email-sign-in/ux.md`

- T10
  - Planned: design §5.7, "That makes three password POSTs" per live run.
  - Done: a teardown opens a fourth session to delete every `Ostoja · live-test` PAT, so a run makes four password POSTs.
  - Why: the T10 code review found PATs left in the real account when a step failed; the teardown cleans them up on every path.

- T13
  - Planned: design §5.5 and threats E1, "the screen clears the field, on success and when the screen is disposed".
  - Done: the field is cleared on success; on dispose the screen only disposes its text controller, and the
    `SignInController` clears its own password copy.
  - Why: feature review 1 found the `clear()` before `dispose()` a no-op, since the disposed text controller is
    unreachable; plan T13 removed it.

## Findings

- T1 code review 1 · Minor 1 — `parseCloudUrl` returns the URL as typed, path included (design §5.2); callers in later tasks must apply `origin()` (apps/mobile/lib/use_cases/decode_cloud_account.dart) — noted, not fixed: by design, T3 and T4 apply origin
- T3 code review 1 · Minor 1 — the "failing delete or personalTokens is ignored" test checks only that the call does not throw, not that the delete was attempted (apps/mobile/test/unit/use_cases/sign_in_with_password_test.dart) — noted, not fixed: the T6 integration test covers the cleanup end to end
- T3 code review 1 · Minor 2 — no test throws from the step-7 best-effort delete while the original error propagates; the code rethrows the original correctly (apps/mobile/lib/use_cases/sign_in_with_password.dart) — noted, not fixed: behaviour verified by review
- T3 code review 1 · Minor 3 — the step-3 host string repeats the host of `suplaCloud` (apps/mobile/lib/use_cases/sign_in_with_password.dart) — noted, not fixed: harmless
- T4 code review 1 · Minor 1 — `close()` has no test, and the tests were written after the adapter, so none was seen failing first (apps/mobile/test/integration/supla_password_sign_in_client_test.dart) — noted, not fixed: every planned case is covered; T7's controller test checks that the client is closed
- T4 code review 1 · Minor 2 — `close()` is not on the `PasswordSignIn` port, while design §5.5 types the factory as `PasswordSignIn Function()` and has the controller call `close()` (apps/mobile/lib/entry/adapters/supla_password_sign_in_client.dart) — noted, not fixed: handed to T7 to settle
- T4 code review 1 · Minor 3 — design §5.4 says "library-private helper"; the plan asks for a public `sendMapped`, which the code follows because both adapters share it (apps/mobile/lib/entry/adapters/http_errors.dart) — noted, not fixed: the approved plan settles it
- T5 code review 1 · Minor 1 — the T5 Departures bullet recorded a departure that did not happen: plan-sync did not deny the commit and only planned files changed (docs/sdd/review/email-sign-in.md) — fixed in T5
- T5 code review 1 · Minor 2 — a webapp token gets 401 on every route outside `oauth-personal-tokens`, which design §5.6 does not state and no test pins (packages/supla_fake_cloud/lib/src/server.dart) — noted, not fixed: the stricter choice; it does not affect the app, which sends webapp tokens only to the PAT routes
- T5 code review 1 · Minor 3 — the `personal-tokens` control and the PAT list route build the same `{id, name}` list (packages/supla_fake_cloud/lib/src/server.dart) — noted, not fixed: two short lines
- T5 code review 1 · Minor 4 — `_scopeNames` has 10 names; design §5.6 says only "the cloud's scope names", so six of them cannot be checked against the design (packages/supla_fake_cloud/lib/src/server.dart) — noted, not fixed: the four the app requires are present
- T5 code review 1 · Minor 5 — no test for `DELETE` of an unknown id (404) or a webapp token on a non-PAT route (401) (packages/supla_fake_cloud/test/server_test.dart) — noted, not fixed: both outside the planned test list
- T6 code review 1 · Important 1 — a T6 Departures bullet recorded a plan-sync denial as a departure, with a guessed cause, although the commit changed only the planned file (docs/sdd/review/email-sign-in.md) — fixed in T6
- T6 code review 1 · Important 2 — the T6 commit also rewrote the T1 Departures `Why:` line, an unrelated edit (docs/sdd/review/email-sign-in.md) — fixed in T6
- T6 code review 1 · Minor 1 — the `SuplaCloudRestClient` instances and default-client `http.get` calls in the test are never closed (apps/mobile/test/integration/sign_in_with_password_test.dart:63) — noted, not fixed: harmless in a test
- T6 code review 1 · Minor 2 — the happy-path test checks the PAT name but not its scopes; `SaveAccessToken` covers the scope check (apps/mobile/test/integration/sign_in_with_password_test.dart:80) — noted, not fixed: covered elsewhere
- T7 code review 1 · Minor 1 — `onSignedIn(account)` runs inside the `try`, so a throw from it after a successful sign-in shows "Could not sign in"; the token path has the same shape (apps/mobile/lib/entry/flutter/sign_in/sign_in_controller.dart) — noted, not fixed: matches the existing token path, low risk
- T7 code review 1 · Minor 2 — `defaultSignInServer ?? suplaCloud` is defaulted in both `OstojaApp` and `SignInController` (apps/mobile/lib/entry/config/app.dart) — noted, not fixed: harmless duplication
- T7 code review 1 · Minor 3 — `OstojaApp` is no longer `const` because of that default (apps/mobile/lib/entry/config/app.dart) — noted, not fixed: no caller needs `const`
- T7 code review 1 · Minor 4 — the "e-mail is not kept" test's `store.toString()` assertion proves little; the saved-value check and the empty e-mail suffice (apps/mobile/test/unit/entry/sign_in_controller_test.dart) — noted, not fixed: the meaningful checks are present
- T7 code review 1 · Minor 5 — `setMode` is not named in the task's steps; the design needs it (apps/mobile/lib/entry/flutter/sign_in/sign_in_controller.dart) — noted, not fixed: required by design §5.5
- T8 code review 1 · Minor 1 — the "T8 (hook)" entry lists all 7 paths on wrapped `Files:` lines, though only the two golden PNGs were denied on the attempt (docs/sdd/review/email-sign-in.md) — noted, not fixed: plan-sync cannot read any path on a wrapped line, so the entry names every such path, as T7 (hook) does
- T8 code review 1 · Minor 2 — before the install id loads, the footer says "named Ostoja" instead of design §5.5's `Ostoja · <id>`, and that case is untested (apps/mobile/lib/entry/flutter/sign_in/sign_in_screen.dart) — noted, not fixed: the id loads from secure storage at once; the gap lasts one frame
- T8 code review 1 · Minor 3 — `_serverError` re-parses with `parseCloudUrl`, while the controller's `_serverUri` catches any `Exception`; an unknown exception would disable "Sign in" with no error text (apps/mobile/lib/entry/flutter/sign_in/sign_in_screen.dart) — noted, not fixed: agrees with the controller for every exception `parseCloudUrl` throws
- T8 code review 1 · Minor 4 — the screen's `_password.clear()` before `dispose()` does nothing useful, and the dispose test checks the controller copy, not the screen (apps/mobile/lib/entry/flutter/sign_in/sign_in_screen.dart) — noted, not fixed: the controller copy is what E1 requires cleared
- T8 code review 1 · Minor 5 — the `sign_in_email` golden is cropped at 640 px, so the form's lower part and the footer are not visible (apps/mobile/test/goldens/goldens/ci/sign_in_email.png) — noted, not fixed: the widget tests cover the footer
- T9 code review 1 · Minor 1 — the new Patrol test was not run before the recipe change, so its failing first is unverified; without the dart-defines "Sign in" stays disabled and it would time out (apps/mobile/patrol_test/app_test.dart) — noted, not fixed: the final state is correct and `just ux` passes 23/23
- T9 code review 1 · Minor 2 — the new test picks the e-mail and password fields by `TextField` order (apps/mobile/patrol_test/app_test.dart:166) — noted, not fixed: stable while "Other server" is collapsed by default
- T10 code review 1 · Important 1 — `Ostoja · live-test` PATs stay in the real account when step 1's assertion, step 2 or the third sign-in fails; the delete ran only around the final assertion (apps/mobile/test/live/supla_cloud_live_test.dart:232) — fixed in T10
- T10 code review 1 · Important 2 — a "T10 (hook)" Departures entry recorded a plan-sync denial that did not happen (docs/sdd/review/email-sign-in.md) — fixed in T10
- T10 code review 1 · Minor 1 — a failing call could surface `CloudMismatch`, whose message names a cloud host, in the test output (apps/mobile/test/live/supla_cloud_live_test.dart) — fixed in T10
- T10 code review 1 · Minor 2 — under `--run-skipped` the `markTestSkipped` path reports the test as passed, not skipped (apps/mobile/test/live/supla_cloud_live_test.dart) — noted, not fixed: the comment explains it and the skip reason is printed
- T10 code review 2 · Minor 1 — the cleanup teardown makes a fourth password POST per run where design §5.7 says three, and development-setup still says "signs in three times" (docs/development-setup.md) — fixed in T10
- T11 code review 1 · Minor 1 — the roadmap intro line still says "Next after M3: M3b…", stale now that M3b is done on the branch (docs/roadmap.md:15) — noted, not fixed: outside the task's steps; to settle at merge
- T11 code review 1 · Minor 2 — the rewrap of the `use_cases/` bullet breaks one line early and runs the next past 120 columns (CLAUDE.md) — noted, not fixed: whitespace only
- T11 code review 1 · Minor 3 — the `SignInWithPassword` description reads as if the PAT is created before the cloud check (CLAUDE.md) — fixed in T12
- feature review 1 · Important 1 — CLAUDE.md says the webapp token "works only for `/api/3/oauth-personal-tokens`", a fake-cloud limit copied into the real-cloud facts; the real token has nearly every scope (design §3, threats E4), and the `SignInWithPassword` sentence misorders the checks (CLAUDE.md:136) — fixed in T12
- feature review 1 · Important 2 — controller comments made stale by the feature (class doc, `busy`, `error`), and the screen's comment above a no-op `_password.clear()` before `dispose()` (apps/mobile/lib/entry/flutter/sign_in/sign_in_controller.dart:13) — fixed in T13
- feature review 1 · Minor 1 — step 8 wraps the whole delete loop in one `try`, so the first failed delete leaves the remaining same-name PATs; design §5.3 says each failure is ignored (apps/mobile/lib/use_cases/sign_in_with_password.dart:55) — noted, not fixed: the next sign-in deletes the rest; accepted E7 covers leftovers
- feature review 1 · Minor 2 — the live e-mail test has never run against the real cloud, so design §12's assumptions are unverified (docs/sdd/evidence/email-sign-in/live.md) — noted, not fixed: needs OSTOJA_LIVE_EMAIL/PASSWORD from the engineer; run `just live` before release
- feature review 1 · Minor 3 — the "Other server" address is parsed in the screen for the error text and in the controller for the button, with different catch sets (apps/mobile/lib/entry/flutter/sign_in/sign_in_screen.dart:62) — noted, not fixed: they agree for every exception `parseCloudUrl` throws
- feature review 1 · Minor 4 — `origin(...)` around `sameCloud`'s arguments and on an already-reduced session URL does nothing (apps/mobile/lib/use_cases/sign_in_with_password.dart:44) — noted, not fixed: harmless
- feature review 1 · Minor 5 — the "Unexpected answer from the cloud." `ServerError` is repeated in the adapter and the use case (apps/mobile/lib/entry/adapters/supla_password_sign_in_client.dart) — noted, not fixed: harmless duplication
- feature review 1 · Minor 6 — token minting is duplicated in `serve.dart` and the fake server (packages/supla_fake_cloud/bin/serve.dart:28) — noted, not fixed: test tooling only
- feature review 1 · Minor 7 — `AccessTokenStore` fakes with a fixed `installId` are copied across seven test files (apps/mobile/test/widget/sign_in_screen_test.dart) — noted, not fixed: test-only duplication
- feature review 1 · Minor 8 — no CI-run widget test signs in with e-mail through `OstojaApp` to the list; only Patrol covers the wiring (apps/mobile/test/widget/app_test.dart) — noted, not fixed: `just ux` passed 23/23 with that test
- feature review 1 · Minor 9 — the e-mail path's comment cites "threats T1", copied from design §5.5, while this feature's password threat is E1 (apps/mobile/lib/entry/flutter/sign_in/sign_in_controller.dart:139) — noted, not fixed: follows the approved design text
- feature review 1 · Minor 10 — commit subjects are noun phrases, not imperative (commits.md) — noted, not fixed: pushed history is not rewritten
- feature review 1 · Minor 11 — still open at merge: roadmap "Next after M3: M3b" (T11 Minor 1), and the footer's "named Ostoja" without the id until it loads, or for good if `installId()` throws (apps/mobile/lib/entry/flutter/sign_in/sign_in_controller.dart) — noted, not fixed: as logged for T8 and T11
- T13 code review 1 · Minor 1 — the new class doc joins the two modes with a colon and reads muddled (apps/mobile/lib/entry/flutter/sign_in/sign_in_controller.dart:13) — noted, not fixed: style only
- feature review 2 · Minor 1 — the "signs in four times" line added by the T10 fix runs to about 140 columns (docs/development-setup.md:177) — noted, not fixed: whitespace only
- feature review 2 · Minor 2 — CLAUDE.md says the `*.supla.org` check applies to "the default cloud's session", narrower than design §5.3, which applies it whenever the server is `cloud.supla.org`, typed or default (CLAUDE.md:59) — noted, not fixed: wording only; the code follows the design
- feature review 2 · Minor 3 — the subjects of the T12 and T13 commits are noun phrases, not imperative (commits.md) — noted, not fixed: pushed history is not rewritten
- branch check 1 · Minor 1 — T13 removed the screen's password `clear()` on dispose, which design §5.5 and threats E1 still describe (apps/mobile/lib/entry/flutter/sign_in/sign_in_screen.dart:26) — noted, not fixed: recorded as a T13 departure; nothing observable changes
- branch check 1 · Minor 2 — design §5.4 calls the transport helper library-private; the code has the public `sendMapped` the plan asks for (apps/mobile/lib/entry/adapters/http_errors.dart) — noted, not fixed: as T4 Minor 3
- branch check 1 · Minor 3 — design §5.6 does not say how the fake answers a webapp token outside the PAT routes; it answers 401 (packages/supla_fake_cloud/lib/src/server.dart) — noted, not fixed: as T5 Minor 2

## Summary

E-mail sign-in (roadmap M3b, ADR-0015). The sign-in screen opens on e-mail, password and server
(`cloud.supla.org` or an https "Other server"). The app posts once to `/api/webapp-auth`, uses the short-lived
webapp token to create its own four-scope PAT `Ostoja · <install id>`, checks and saves it as before, deletes the
install's earlier PATs, and drops the password and the webapp token. The token form stays one tap away. The fake
cloud gained `webapp-auth`, the PAT routes and controls; Patrol signs in by e-mail (`just ux` 23/23); an opt-in live
test exists but has not yet run against the real cloud (needs `OSTOJA_LIVE_EMAIL`/`OSTOJA_LIVE_PASSWORD`).

Look first at `use_cases/sign_in_with_password.dart` (the `*.supla.org` check, `CloudMismatch`, cleanup of the new
PAT on failure and of earlier PATs), `entry/adapters/supla_password_sign_in_client.dart` (status mapping, no secrets
in errors) and `PasswordSignIn.close()` added to the port (T7 departure). Departures T1–T4 and the "(hook)" entries
record a plan-sync limitation with wrapped `Files:` lines, not changes to the plan.
