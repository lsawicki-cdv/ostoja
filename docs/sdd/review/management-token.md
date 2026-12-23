# Review — management-token

Status: done
Reads: docs/sdd/plan/management-token.md

## Departures

- T1
  - Planned: "Files:" as listed in T1; the list wraps over four lines.
  - Done: the same files, none added. The five below are in T1's list, after its first line.
  - Why: plan-sync reads only the first line of a wrapped `Files:` list and denied the commit.
  - Files: `apps/proxy/test/integration/fake_cloud_flow_test.dart`, `packages/supla_fake_cloud/README.md`, `packages/supla_fake_cloud/fixtures/token_info.json`, `packages/supla_fake_cloud/test/sanitiser_test.dart`, `packages/supla_fake_cloud/test/server_test.dart`
- T2
  - Planned: "run `just goldens`, and check in the new images that the "’" is drawn".
  - Done: the "’" was checked in a temporary, uncommitted render of the hint with the bundled Roboto.
  - Why: the CI goldens (the only ones enabled) paint text as blocks, so no glyph can be seen in them.
- T2
  - Planned: "write the tests", the widget tests changing only what names scopes or the hint.
  - Done: `sign_in_screen_test.dart` pumps an 800x900 view, and the sign-in helper of `app_test.dart` scrolls to
    "Confirm and sign in" before the tap.
  - Why: the longer hint pushes the button below the default 800x600 test view; the screen scrolls.
- T2
  - Planned: "Files:" as listed in T2; the list wraps over several lines.
  - Done: the same files, plus the golden image the task names only as "golden images that show the hint".
  - Why: plan-sync reads only the first line of a wrapped `Files:` list and denied the commit.
  - Files: `apps/mobile/lib/entry/flutter/sign_in/sign_in_screen.dart`, `apps/mobile/test/goldens/goldens/ci/sign_in.png`, `apps/mobile/test/integration/sign_in_with_password_test.dart`, `apps/mobile/test/live/supla_cloud_live_test.dart`, `apps/mobile/test/unit/use_cases/check_saved_token_test.dart`, `apps/mobile/test/unit/use_cases/save_access_token_test.dart`, `apps/mobile/test/unit/use_cases/sign_in_with_password_test.dart`, `apps/mobile/test/widget/app_test.dart`, `apps/mobile/test/widget/sign_in_screen_test.dart`, `apps/proxy/test/live/proxy_live_test.dart`
- T3
  - Planned: "Files:" as listed in T3; the list wraps over several lines.
  - Done: the same files, none added. The six below are in T3's list, after its first line.
  - Why: plan-sync reads only the first line of a wrapped `Files:` list and denied the commit.
  - Files: `apps/mobile/lib/domain/repositories/password_sign_in.dart`, `apps/mobile/lib/entry/adapters/supla_password_sign_in_client.dart`, `apps/mobile/test/integration/supla_password_sign_in_client_test.dart`, `apps/mobile/test/unit/domain/personal_token_test.dart`, `apps/mobile/test/unit/entry/proxy_routing_client_test.dart`, `apps/mobile/test/unit/use_cases/fake_password_sign_in.dart`
- T4
  - Planned: "Files:" as listed in T4; the list wraps over three lines.
  - Done: the same files, none added. The two below are in T4's list, after its first line.
  - Why: plan-sync reads only the first line of a wrapped `Files:` list and denied the commit.
  - Files: `apps/mobile/test/integration/unlock_management_test.dart`, `apps/mobile/test/unit/use_cases/unlock_management_test.dart`
- T5
  - Planned: "Files:" as listed in T5; the list wraps over two lines.
  - Done: the same files, none added. The one below is in T5's list, after its first line.
  - Why: plan-sync reads only the first line of a wrapped `Files:` list and denied the commit.
  - Files: `apps/mobile/test/unit/entry/management_lock_test.dart`
- T6
  - Planned: "Files:" as listed in T6; the list wraps over several lines.
  - Done: the same files, plus the golden image the task names only as "its new image". The rest below are in T6's
    list, after its first line.
  - Why: plan-sync reads only the first line of a wrapped `Files:` list and denied the commit.
  - Files: `apps/mobile/lib/entry/flutter/sign_in/sign_in_controller.dart`, `apps/mobile/lib/entry/flutter/sign_in/sign_in_texts.dart`, `apps/mobile/test/goldens/goldens/ci/unlock_dialog.png`, `apps/mobile/test/goldens/screens_golden_test.dart`, `apps/mobile/test/widget/unlock_dialog_test.dart`
- T7
  - Planned: "Files:" as listed in T7; the list wraps over several lines.
  - Done: the same files, plus the two golden images the task names only as "its images". The rest below are in T7's
    list, after its first line.
  - Why: plan-sync reads only the first line of a wrapped `Files:` list and denied the commit.
  - Files: `apps/mobile/lib/entry/config/app.dart`, `apps/mobile/lib/entry/flutter/management/management_banner.dart`, `apps/mobile/test/goldens/goldens/ci/home_unlocked.png`, `apps/mobile/test/goldens/goldens/ci/home_unlocked_wide.png`, `apps/mobile/test/widget/accessibility_test.dart`, `apps/mobile/test/widget/home_screen_test.dart`
- T8
  - Planned: "Test first: the test is the deliverable."
  - Done: the test is written, analysed and skipped by `just check`; it has not run against the cloud. Running it with
    `just live` is a before-merge check.
  - Why: `just live` needs the engineer's fourteen-scope token, which is not there yet.

## Findings

- T1 code review 1 · Minor 1 — the `logout` row of the fake cloud's README says other routes give a webapp token 401 and does not name `token-info` as an exception (packages/supla_fake_cloud/README.md:34) — noted, not fixed: the row above states the exception
- T2 code review 1 · Minor 1 — two test names, "an eight-scope token misses the schedule scopes", are only partly true now that the four new scopes are missing too (apps/mobile/test/unit/use_cases/save_access_token_test.dart:85, check_saved_token_test.dart:70) — noted, not fixed: the assertions are right, only the names lag
- T4 code review 1 · Minor 1 — `_unexpected` duplicates the private constant of sign_in_with_password.dart:8 (apps/mobile/lib/use_cases/unlock_management.dart:7) — noted, not fixed: one line, and sharing it would touch a file outside T4
- T4 code review 1 · Minor 2 — the comment says "less left than this is of no use", but exactly 60 s is refused too (apps/mobile/lib/use_cases/unlock_management.dart:9) — added as T10
- T5 code review 1 · Important 1 — the test for "the old timer cannot end the new session" stopped before the old timer was due, so it passed even without the cancel (apps/mobile/test/unit/entry/management_lock_test.dart:142) — fixed in T5
- T6 code review 1 · Important 1 — the comment "As the app ends a session: it replaces the whole stack." stood over a callback that does nothing (apps/mobile/test/widget/unlock_dialog_test.dart:56) — fixed in T6
- T7 code review 1 · Important 1 — design change: in the wide layout the `SafeArea` around the banner also pads while locked, so a locked home screen loses the bottom system inset, and the tabs apply it a second time; design §5.6 says the locked screen is unchanged and §10 does not declare it (apps/mobile/lib/entry/flutter/home/home_screen.dart:101) — old behaviour kept, fixed in T7
- T7 code review 1 · Minor 1 — `fakeSignIn([FakePasswordSignIn? fake])` has a parameter no caller passes (apps/mobile/test/widget/app_test.dart, group "management lock") — fixed in T7
- T7 code review 1 · Minor 2 — the banner has no horizontal safe area, so in the narrow layout with a side cutout the icon or "Lock" can sit under it (apps/mobile/lib/entry/flutter/management/management_banner.dart:19) — fixed in T7
- T8 code review 1 · Minor 1 — with a wrong `OSTOJA_LIVE_PASSWORD` one `just live` run now sends three wrong password POSTs, which locks sign-in for 20 minutes (apps/mobile/test/live/supla_cloud_live_test.dart:360) — noted, not fixed: it follows from design §5.9, and T9 documents it
- T9 code review 1 · Minor 1 — the "Scenes" and "Channel groups" bullets of §8 give labels but not the four scope names (docs/development-setup.md:151) — noted, not fixed: README.md names all fourteen
- T9 code review 1 · Minor 2 — "Live updates (SRPC, ADR-0020 and ADR-0021)" cites an ADR that ADR-0024 supersedes (CLAUDE.md:183) — noted, not fixed: ADR-0021 links to its successor
- T9 code review 1 · Minor 3 — the wrong-password warning repeats "lock sign-in for 20 minutes" (CLAUDE.md:32, docs/development-setup.md:192) — noted, not fixed: true, only wordy
- T9 code review 1 · Minor 4 — the class comment still says one instance serves one sign-in attempt, but it now also serves an unlock or a revoke (apps/mobile/lib/entry/adapters/supla_password_sign_in_client.dart:11) — added as T10
- feature review 1 · Important 1 — two comments say the password client serves one e-mail sign-in attempt, but each unlock and revoke uses one too (apps/mobile/lib/entry/adapters/supla_password_sign_in_client.dart:11, apps/mobile/lib/entry/config/app.dart:127) — added as T10
- feature review 1 · Minor 1 — the same 60 s limit is defined twice with nothing linking the two (apps/mobile/lib/use_cases/unlock_management.dart:10, apps/mobile/lib/entry/flutter/management/management_lock.dart:22) — added as T10
- branch check 1 · Important 1 — the e-mail sign-in design says "One instance serves one sign-in attempt" and that `SignInController` closes it, with no note, but `ManagementLock` now also creates and closes instances (docs/sdd/design/email-sign-in.md §5.4, line 210) — added as T11
- branch check 1 · Minor 1 — a §7 note says an unlock's token is held "until it expires or is locked", while the code drops it 60 s earlier (docs/sdd/design/email-sign-in.md:439) — noted, not fixed: the substance is right, and management-token design §5.5 gives the exact time

## Summary

The stored token now needs fourteen scopes, four of them new and read-only, so every user signs in once more. Management
writes get a password unlock: `UnlockManagement` checks the stored token, signs in on the account's own cloud and
accepts the session only for the same account; `ManagementLock` keeps it in memory for about 20 minutes and revokes it;
the home screen shows a banner with "Lock". No screen opens the prompt yet.

Look first at `use_cases/unlock_management.dart` (the order of calls and what is revoked when), then at
`entry/flutter/management/management_lock.dart` (deadline, late results, dispose) and `unlock_dialog.dart`.

Not run yet, and needed before merging: `just ux`, and `just live` with a fourteen-scope token. The live unlock test is
the only check of the design §12 assumptions about the real cloud.
