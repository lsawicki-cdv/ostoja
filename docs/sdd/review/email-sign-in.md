# Review — email-sign-in

Status: open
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

## Findings

- T1 code review 1 · Minor 1 — `parseCloudUrl` returns the URL as typed, path included (design §5.2); callers in later tasks must apply `origin()` (apps/mobile/lib/use_cases/decode_cloud_account.dart) — noted, not fixed: by design, T3 and T4 apply origin
- T3 code review 1 · Minor 1 — the "failing delete or personalTokens is ignored" test checks only that the call does not throw, not that the delete was attempted (apps/mobile/test/unit/use_cases/sign_in_with_password_test.dart) — noted, not fixed: the T6 integration test covers the cleanup end to end
- T3 code review 1 · Minor 2 — no test throws from the step-7 best-effort delete while the original error propagates; the code rethrows the original correctly (apps/mobile/lib/use_cases/sign_in_with_password.dart) — noted, not fixed: behaviour verified by review
- T3 code review 1 · Minor 3 — the step-3 host string repeats the host of `suplaCloud` (apps/mobile/lib/use_cases/sign_in_with_password.dart) — noted, not fixed: harmless

## Summary

—
