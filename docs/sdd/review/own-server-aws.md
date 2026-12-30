# Review — own-server-aws

Status: open
Reads: docs/sdd/plan/own-server-aws.md

## Departures

- T1
  - Planned: "Files: `.github/workflows/server.yml`" and "If an image does not run on arm64, stop and report".
  - Done: the arm64 job failed in `just server-check`, not on an image: Compose 2.40.3 applies the mail sender check
          without `MAILER_DSN`. The check is dropped (design revision 3), and `server/stack/test/config.sh`, written
          first, now expects a mail service without a sender to resolve to `supla@<domain>`. `just server-check` and
          `just server-test` were also run once with Compose 2.40.3 on the development computer.
  - Why: Ubuntu 24.04, which the server gets, has Compose 2.40.3, so the stack would not start without a sender.
  - Files: `server/stack/compose.yml`, `server/stack/test/config.sh`, `server/stack/.env.example`, `server/stack/README.md`
- T2
  - Planned: "`source.sh`: no 12-digit number, no e-mail or domain outside the allowed examples and AWS's own, no public
          IPv4 address".
  - Done: it also allows `registry.terraform.io`. It looks for domains with any ending only in `*.example`, `*.hcl`,
          `*.md` and the strings, comments and heredoc bodies of Terraform code, leaving out file names and instance
          types; elsewhere, the `*.sh` and `*.py` files included, only under a list of common endings. It fails when that
          first search finds no `example.org` in the text files or in the Terraform code. It fails on a binary file,
          searches the tree for the `domain` and `owner_email` of a real `terraform.tfvars` (`CLAUDE.md` left out for
          `owner_email`), and checks that `*.tf` declares incoming rules only once, as
          `aws_vpc_security_group_ingress_rule.public`.
  - Why: the lock file names the registry; a pattern for every ending would match references and names in code; a match
          that stops working would pass silently; a saved plan is a zip, which a text search skips; `CLAUDE.md` names
          the commit author's address on purpose; `terraform test` sees only the rules it names, so another rule
          resource would pass it.
          The commit hook reads only the first line of the task's `Files:` entry, so the task's other files are listed
          here.
  - Files: `server/aws/.terraform.lock.hcl`, `server/aws/terraform.tfvars.example`, `server/aws/backend.hcl.example`, `server/aws/tests/network.tftest.hcl`, `server/aws/tests/source.sh`, `.gitignore`, `justfile`, `.github/workflows/server.yml`
- T3
  - Planned: "Files: `server/aws/state/main.tf`, `server/aws/state/.terraform.lock.hcl`,
          `server/aws/state/terraform.tfvars.example`, `server/aws/state/tests/state.tftest.hcl`, `justfile`".
  - Done: `server/aws/tests/source.sh` changed too: its new `in_block` check fails when the bucket's block has no
          `prevent_destroy = true`.
  - Why: the task's test names `source.sh` for `prevent_destroy`, which `terraform test` does not see. The commit hook
          reads only the first line of the task's `Files:` entry, so the task's other files are listed here.
  - Files: `server/aws/state/terraform.tfvars.example`, `server/aws/state/tests/state.tftest.hcl`, `server/aws/tests/source.sh`, `justfile`
- T5
  - Planned: "Files: `server/aws/mail.tf`, `server/aws/outputs.tf`, `server/aws/tests/mail.tftest.hcl`".
  - Done: `server/aws/tests/source.sh` changed too: it fails on another output than `dns_entries` or on
          `nonsensitive(`, on another right of an IAM user than the mail policy, and on a resource that waits for SES's
          confirmation.
  - Why: `terraform test` sees only the outputs and resources it names, so an added one would pass it. The commit hook
          reads only the first line of the task's `Files:` entry, so the task's other files are listed here.
  - Files: `server/aws/outputs.tf`, `server/aws/tests/mail.tftest.hcl`, `server/aws/tests/source.sh`
- T6
  - Planned: "Files: `server/aws/host/claim.py`, `server/aws/host/test_claim.py`, `justfile`".
  - Done: `.gitignore` changed too: it ignores `__pycache__/`, and the check runs `python3 -m unittest` without `-B`.
  - Why: running the tests by hand leaves `__pycache__/`, which git would add.
  - Files: `.gitignore`
- T7
  - Planned: "Files: `server/aws/host/setup.sh`, `server/aws/host/ostoja-setup.service`, `server/aws/host/test_setup.sh`,
          `server/stack/test/checks/60-empty-start.sh`, `justfile`".
  - Done: `server/aws/tests/source.sh` changed too: it also allows `github.com`, where the server fetches the repository
          from, and `docker.io`, the name of Ubuntu's Docker package. A failed read of the disk ends with 1 and is
          repeated, although design §5.3 lets setup stop for good on a disk it cannot read. A server that dies during the
          very first `mkfs` leaves an empty disk that ends with 65 and has to be wiped by hand (T11's README says how).
  - Why: the source check takes both for private domains. The commit hook reads only the first line of the task's
          `Files:` entry, so the task's other files are listed here. A failed read is repeated because the error may pass.
  - Files: `server/aws/tests/source.sh`, `server/stack/test/checks/60-empty-start.sh`, `justfile`
- T8
  - Planned: "Files: `server/aws/role.tf`, `server/aws/server.tf`, `server/aws/cloud-init.yaml.tftpl`,
          `server/aws/tests/server.tftest.hcl`, `server/aws/tests/role.tftest.hcl`".
  - Done: `server/aws/tests/source.sh` changed too: it fails on another right of a role than the two policies, on
          `tftpl` files it looks for domains with any ending, and it takes `*.tftpl` and `*.env` for file names.
  - Why: `terraform test` sees only the policies it names, so an attached ready-made policy would pass it; the new
          template would otherwise be searched only for common endings, and its file name was taken for a domain. The
          commit hook reads only the first line of the task's `Files:` entry, so the task's other files are listed here.
  - Files: `server/aws/tests/server.tftest.hcl`, `server/aws/tests/role.tftest.hcl`, `server/aws/tests/source.sh`
- T9
  - Planned: "Files: `server/aws/host/watch.py`, `server/aws/host/test_watch.py`, `server/aws/host/ostoja-watch.service`,".
  - Done: the task's other listed files are changed as planned: the timer, `warnings.tf` and its test. `justfile` needed
          no change. `watch.py` counts a service whose health is `starting` as not up, although design §5.6 says "not
          running or unhealthy". The budget leaves AWS credits out of the cost.
  - Why: the commit hook reads only the first line of the task's `Files:` entry, so the other files are listed here.
          `server-aws-check` already runs every host test and Terraform test. Docker resets the health at each restart,
          so a service in a crash loop is mostly seen as `starting`; credits would show a cost of about $0 until they run
          out.
  - Files: `server/aws/host/ostoja-watch.timer`, `server/aws/warnings.tf`, `server/aws/tests/warnings.tftest.hcl`
- T10
  - Planned: "Files: `server/aws/host/update.sh`, `server/aws/host/test_update.sh`, `justfile`".
  - Done: `server/aws/host/test_setup.sh` changed too: it unsets `DOCKER_CONTEXT` and sets `DOCKER_HOST` to a socket that
          does not exist, as `test_update.sh` does.
  - Why: its stand-in for `docker` on `PATH` was the only guard, so a call that passed it by would have reached the
          development computer's Docker.
  - Files: `server/aws/host/test_setup.sh`
- T11
  - Planned: "Files: `server/aws/README.md`, `server/stack/README.md`, `README.md`, `docs/development-setup.md`,".
  - Done: the files of the entry's second line are changed as planned. `supla:user:delete` was tried on the local test
          stack before the README named it: it shows the account with its counts and asks `[y/N]`; Enter cancels, `y`
          deletes; an unknown address ends with 1.
  - Why: the commit hook reads only the first line of the task's `Files:` entry, so the other files are listed here.
  - Files: `docs/roadmap.md`, `CLAUDE.md`, `docs/sdd/pipeline-review.md`
- T13
  - Planned: no merge of `main`.
  - Done: `main` (`c41a774`, the merged `ostoja-branding`) is merged into this branch on 2026-12-29, as the engineer
          asked. The one conflict, in `docs/sdd/pipeline-review.md`, keeps both sides with this branch's line numbers.
  - Why: the branch stays current with `main`. The files below are `main`'s and are not work of this feature.
  - Files: `CLAUDE.md`, `README.md`, `apps/mobile/README.md`, `apps/mobile/android/app/src/main/res/mipmap-anydpi-v26/ic_launcher.xml`, `apps/mobile/android/app/src/main/res/mipmap-hdpi/ic_launcher.png`, `apps/mobile/android/app/src/main/res/mipmap-hdpi/ic_launcher_foreground.png`, `apps/mobile/android/app/src/main/res/mipmap-mdpi/ic_launcher.png`, `apps/mobile/android/app/src/main/res/mipmap-mdpi/ic_launcher_foreground.png`, `apps/mobile/android/app/src/main/res/mipmap-xhdpi/ic_launcher.png`, `apps/mobile/android/app/src/main/res/mipmap-xhdpi/ic_launcher_foreground.png`, `apps/mobile/android/app/src/main/res/mipmap-xxhdpi/ic_launcher.png`, `apps/mobile/android/app/src/main/res/mipmap-xxhdpi/ic_launcher_foreground.png`, `apps/mobile/android/app/src/main/res/mipmap-xxxhdpi/ic_launcher.png`, `apps/mobile/android/app/src/main/res/mipmap-xxxhdpi/ic_launcher_foreground.png`, `apps/mobile/android/app/src/main/res/values/ic_launcher_background.xml`, `apps/mobile/assets/branding/2.0x/mark.png`, `apps/mobile/assets/branding/2.0x/mark_reversed.png`, `apps/mobile/assets/branding/3.0x/mark.png`, `apps/mobile/assets/branding/3.0x/mark_reversed.png`, `apps/mobile/assets/branding/4.0x/mark.png`, `apps/mobile/assets/branding/4.0x/mark_reversed.png`, `apps/mobile/assets/branding/mark.png`, `apps/mobile/assets/branding/mark_reversed.png`, `apps/mobile/assets/fonts/Inter-Medium.ttf`, `apps/mobile/assets/fonts/Inter-Regular.ttf`, `apps/mobile/assets/fonts/Inter_LICENSE.txt`, `apps/mobile/assets/fonts/README.md`, `apps/mobile/assets/fonts/Roboto-Bold.ttf`, `apps/mobile/assets/fonts/Roboto-Medium.ttf`, `apps/mobile/assets/fonts/SpaceGrotesk-Bold.ttf`, `apps/mobile/assets/fonts/SpaceGrotesk-Medium.ttf`, `apps/mobile/assets/fonts/SpaceGrotesk_LICENSE.txt`, `apps/mobile/branding/icons.sh`, `apps/mobile/branding/mark.svg`, `apps/mobile/lib/entry/flutter/about/about_screen.dart`, `apps/mobile/lib/entry/flutter/about/font_licence.dart`, `apps/mobile/lib/entry/flutter/error_banner.dart`, `apps/mobile/lib/entry/flutter/home/home_screen.dart`, `apps/mobile/lib/entry/flutter/sign_in/sign_in_screen.dart`, `apps/mobile/lib/entry/flutter/thermostat/schedule_screen.dart`, `apps/mobile/lib/entry/flutter/ui/hue_track.dart`, `apps/mobile/lib/entry/flutter/ui/ostoja_logo.dart`, `apps/mobile/lib/entry/flutter/ui/theme.dart`, `apps/mobile/pubspec.yaml`, `apps/mobile/test/app_fonts.dart`, `apps/mobile/test/contrast.dart`, `apps/mobile/test/goldens/goldens/ci/about.png`, `apps/mobile/test/goldens/goldens/ci/confirm_dialog.png`, `apps/mobile/test/goldens/goldens/ci/cover.png`, `apps/mobile/test/goldens/goldens/ci/error_banner.png`, `apps/mobile/test/goldens/goldens/ci/group_card.png`, `apps/mobile/test/goldens/goldens/ci/groups.png`, `apps/mobile/test/goldens/goldens/ci/history.png`, `apps/mobile/test/goldens/goldens/ci/history_chart.png`, `apps/mobile/test/goldens/goldens/ci/home_channels.png`, `apps/mobile/test/goldens/goldens/ci/home_groups.png`, `apps/mobile/test/goldens/goldens/ci/home_scenes.png`, `apps/mobile/test/goldens/goldens/ci/home_schedules.png`, `apps/mobile/test/goldens/goldens/ci/home_unlocked.png`, `apps/mobile/test/goldens/goldens/ci/home_unlocked_wide.png`, `apps/mobile/test/goldens/goldens/ci/home_wide.png`, `apps/mobile/test/goldens/goldens/ci/light.png`, `apps/mobile/test/goldens/goldens/ci/list.png`, `apps/mobile/test/goldens/goldens/ci/manage.png`, `apps/mobile/test/goldens/goldens/ci/manage_access_id.png`, `apps/mobile/test/goldens/goldens/ci/manage_account.png`, `apps/mobile/test/goldens/goldens/ci/manage_device.png`, `apps/mobile/test/goldens/goldens/ci/manage_devices.png`, `apps/mobile/test/goldens/goldens/ci/meter.png`, `apps/mobile/test/goldens/goldens/ci/open_close.png`, `apps/mobile/test/goldens/goldens/ci/rename_dialog.png`, `apps/mobile/test/goldens/goldens/ci/scene_card.png`, `apps/mobile/test/goldens/goldens/ci/scenes.png`, `apps/mobile/test/goldens/goldens/ci/schedule.png`, `apps/mobile/test/goldens/goldens/ci/schedule_card.png`, `apps/mobile/test/goldens/goldens/ci/schedules.png`, `apps/mobile/test/goldens/goldens/ci/set_hours_dialog.png`, `apps/mobile/test/goldens/goldens/ci/setpoint_dialog.png`, `apps/mobile/test/goldens/goldens/ci/settings.png`, `apps/mobile/test/goldens/goldens/ci/sign_in.png`, `apps/mobile/test/goldens/goldens/ci/sign_in_email.png`, `apps/mobile/test/goldens/goldens/ci/signal_card.png`, `apps/mobile/test/goldens/goldens/ci/thermostat.png`, `apps/mobile/test/goldens/goldens/ci/thermostat_card.png`, `apps/mobile/test/goldens/goldens/ci/unlock_dialog.png`, `apps/mobile/test/goldens/screens_golden_test.dart`, `apps/mobile/test/unit/entry/temperature_tint_test.dart`, `apps/mobile/test/unit/entry/theme_test.dart`, `apps/mobile/test/unit/font_asset_test.dart`, `apps/mobile/test/unit/icon_asset_test.dart`, `apps/mobile/test/widget/about_screen_test.dart`, `apps/mobile/test/widget/app_test.dart`, `apps/mobile/test/widget/channel_card_test.dart`, `apps/mobile/test/widget/home_screen_test.dart`, `apps/mobile/test/widget/ostoja_logo_test.dart`, `apps/mobile/test/widget/schedule_screen_test.dart`, `apps/mobile/test/widget/sign_in_screen_test.dart`, `apps/mobile/web/favicon.png`, `apps/mobile/web/icons/Icon-192.png`, `apps/mobile/web/icons/Icon-512.png`, `apps/mobile/web/icons/Icon-maskable-192.png`, `apps/mobile/web/icons/Icon-maskable-512.png`, `apps/mobile/web/index.html`, `apps/mobile/web/manifest.json`, `docs/adr/0010-ostoja-ui-kit-and-theme.md`, `docs/adr/0028-house-o-brand-in-the-ui-kit.md`, `docs/development-setup.md`, `docs/roadmap.md`, `justfile`

## Findings

- T2 code review 1 · Important 1 — common names of input files and saved plans are not ignored, and a binary plan passes the source check (.gitignore:28) — fixed in T2
- T2 code review 1 · Minor 1 — domains are found only under a list of common endings (server/aws/tests/source.sh:24) — fixed in T2
- T2 code review 1 · Minor 2 — a change to `.gitignore` alone does not start the workflow (.github/workflows/server.yml:4) — noted, not fixed: the engineer kept design §10, see code review 2 · Important 1
- T2 code review 2 · Important 1 — design change: `.gitignore` starts the workflow, which design §10 does not list (.github/workflows/server.yml:8) — fixed in T2: the engineer kept design §10, the trigger is removed
- T2 code review 2 · Minor 1 — block comments and heredocs in Terraform code are not matched with any ending, and the departure says more (server/aws/tests/source.sh:47) — fixed in T2
- T2 code review 2 · Minor 2 — nothing fails when the any-ending match stops matching (server/aws/tests/source.sh:47) — fixed in T2
- T2 code review 2 · Minor 3 — the check always fails when `owner_email` is the commit author's address, which `CLAUDE.md` names (server/aws/tests/source.sh:53) — fixed in T2
- T2 code review 3 · Minor 1 — nothing fails when block comments and heredocs alone stop being matched (server/aws/tests/source.sh:80) — noted, not fixed: no Terraform file has one yet; the first task that adds one checks it
- T3 code review 1 · Important 1 — the test cannot tell the bucket's input from a hard-coded name (server/aws/state/tests/state.tftest.hcl:27) — fixed in T3
- T3 code review 1 · Minor 1 — `prevent_destroy = true` inside a block comment would still count (server/aws/tests/source.sh:109) — noted, not fixed: unlikely, and a review would see it
- T4 code review 1 · Minor 1 — after a restore the policy no longer deletes the old disk's snapshots, because the label that selects the disk is removed (design §5.5; server/aws/data.tf:9) — carried to T11: the restore steps in `server/aws/README.md` say to delete them by hand
- T4 code review 1 · Minor 2 — no task shows that snapshots are deleted after 30 days, and the role lacks `ec2:DescribeAvailabilityZones`, which AWS's own policy has for Local Zones (server/aws/data.tf:40) — carried to T14 and T15: T14 shows that the policy works, T15 adds the look after day 31
- T5 code review 1 · Important 1 — wrong mail DNS entries are printed without an error in 17 regions that have their own DKIM domain (server/aws/outputs.tf:9) — fixed in T5; T11's README also says to compare the entries with SES's own page
- T5 code review 1 · Important 2 — the comment on the DKIM block is wrong: only the plan tests need the block (server/aws/mail.tf:5) — fixed in T5
- T6 code review 1 · Minor 1 — reading the error code crashes on botocore errors whose `response` is None (server/aws/host/claim.py:16) — fixed in T6
- T6 code review 1 · Minor 2 — the metadata request would use a proxy from the environment (server/aws/host/claim.py:70) — fixed in T6
- T6 code review 1 · Minor 3 — running the tests by hand leaves a `__pycache__` that git would add (.gitignore) — fixed in T6
- T6 code review 1 · Minor 4 — no test repeats after `IncorrectState`, a disk still being created (server/aws/host/test_claim.py:119) — fixed in T6
- T6 code review 1 · Minor 5 — two functions lack a return annotation, and test methods lack docstrings (server/aws/host/claim.py:14) — annotations fixed in T6; docstrings noted, not fixed: the test names say it
- T6 code review 2 · Minor 1 — a comment says all of botocore's connection errors have the empty attribute, but only some do (server/aws/host/claim.py:17) — noted, not fixed: the code handles both
- T6 code review 2 · Minor 2 — test methods lack docstrings (server/aws/host/test_claim.py) — noted, not fixed: as in review 1
- T7 code review 1 · Important 1 — any dpkg message with "lock" in it counts as the package lock, so a real failure can repeat for good without a word (server/aws/host/setup.sh:40) — fixed in T7
- T7 code review 1 · Important 2 — an installation cut before a dependency was unpacked is not repaired (server/aws/host/setup.sh:37) — fixed in T7
- T7 code review 1 · Minor 1 — a hung step is never repeated (server/aws/host/ostoja-setup.service:10) — fixed in T7 for the download; no time limit for the whole setup, which would cut the wait for the disk
- T7 code review 1 · Minor 2 — a server that dies during the first `mkfs` leaves a disk that setup refuses, and a failed read is repeated instead of ending for good (server/aws/host/setup.sh:65) — recorded as a departure; carried to T11: the README says how to wipe the empty disk
- T7 code review 1 · Minor 3 — the empty start's check shows no output of a failed command (server/stack/test/checks/60-empty-start.sh:5) — fixed in T7
- T7 code review 2 · Minor 1 — the package repair may remove a package that the script does not name (server/aws/host/setup.sh:44) — noted, not fixed: unlikely, and apt's lines are in the journal
- T8 code review 1 · Minor 1 — the names of the settings are written both in the map and in the template (server/aws/cloud-init.yaml.tftpl:17) — noted, not fixed: a test compares the file with the exact list
- T8 code review 1 · Minor 2 — the test that a script reads every setting depends on the scripts' layout (server/aws/tests/server.tftest.hcl) — noted, not fixed: it can only fail too early, never pass wrongly
- T9 code review 1 · Important 1 — a service in a crash loop is sampled as running and starting, so no alarm reports it (server/aws/host/watch.py:67) — fixed in T9
- T9 code review 1 · Minor 1 — a lost server raises the alarm after about 25 minutes, not 15, because CloudWatch looks further back when values are missing (server/aws/warnings.tf:42) — carried to T11 (README) and T12 (measured)
- T9 code review 1 · Minor 2 — three alarms send an all-clear also when values return or arrive for the first time (server/aws/warnings.tf:88) — carried to T11: the README says so
- T9 code review 1 · Minor 3 — a slow replacement can send a false certificate warning, and also a false problem warning, because the watch starts before the images are there (server/aws/warnings.tf:56) — carried to T11 and T13: the README says so, the rehearsal shows it
- T9 code review 1 · Minor 4 — two deliberate breaks pass all tests (server/aws/host/test_watch.py) — fixed in T9
- T9 code review 1 · Minor 5 — the group probably sends its messages with its own role, so the topic's right for it may be unneeded (server/aws/warnings.tf:17) — carried to T12: the group's e-mail has to arrive
- T9 code review 1 · Minor 6 — the budget subtracts AWS credits, so it warns only after they are used up (server/aws/warnings.tf:94) — fixed in T9
- T9 code review 2 · Minor 1 — no test notices when the timer loses `AccuracySec` (server/aws/host/ostoja-watch.timer) — noted, not fixed: the default of one minute does no harm
- T10 code review 1 · Important 1 — an update to a commit without `server/aws/` is reported as a success, although the watch and the update script are then missing (server/aws/host/update.sh:49) — fixed in T10
- T10 code review 1 · Minor 1 — a failed checkout or a failed write of `release` does not say what state is left (server/aws/host/update.sh:64) — fixed in T10
- T10 code review 1 · Minor 2 — a question from compose would stop the update until its time limit (server/aws/host/update.sh:41) — fixed in T10
- T10 code review 2 · Minor 1 — no test notices when a failed write of `release` no longer stops the rename (server/aws/host/update.sh:36) — noted, not fixed: the code is right, and the case needs a full disk at that moment
- T11 code review 1 · Important 1 — following Restore step 6 again selects the live disk's snapshots for deletion (server/aws/README.md:307) — fixed in T11
- T11 code review 1 · Important 2 — the checks before wiping an empty disk do not stop the wipe (server/aws/README.md:386) — fixed in T11
- T11 code review 1 · Important 3 — `terraform state rm` leaves a copy of the state with the mail secret, and the README does not say so (server/aws/README.md:266) — fixed in T11
- T11 code review 1 · Minor 1 — an older disk's snapshots are not listed for a second restore (server/aws/README.md:244) — fixed in T11
- T11 code review 1 · Minor 2 — a command cannot read the volumes directory as the normal user (server/aws/README.md:347) — fixed in T11
- T11 code review 1 · Minor 3 — the text reads as if the update took the snapshot by itself (server/stack/README.md:92) — fixed in T11
- T11 code review 1 · Minor 4 — after a move, removal would delete the `A` entry of the new server (server/aws/README.md:514) — fixed in T11
- T11 code review 1 · Minor 5 — it is not said which address the real account takes while SES is restricted (server/aws/README.md:207) — fixed in T11
- T11 code review 1 · Minor 6 — a `cd` fails for a reader who is already there (server/aws/README.md:239) — fixed in T11
- T11 code review 1 · Minor 7 — repeated and confusing passages (server/aws/README.md:238) — fixed in T11
- T11 code review 1 · Minor 8 — no command checks the open ports from outside (server/aws/README.md:188) — fixed in T11
- T11 code review 2 · Minor 1 — the full port scan takes a quarter of an hour and proves less than it seems; a short list serves better (server/aws/README.md:195) — carried to T14 and T15: T14 uses the short list, T15 corrects the README
- T12 first start on AWS, 2026-12-29 — setup refuses the new encrypted data disk, because AWS gives it out full of random-looking bytes and not zeros (server/aws/host/setup.sh:67) — design revision 4, added as T16
- T16 code review 1 · Minor 1 — the comment on exit code 65 does not name a disk with only a copy of the own header (server/aws/host/setup.sh:3) — left: a comment only; corrected with the next change of the file
- T16 code review 1 · Minor 2 — `label` in the inline script would be `LABEL` after PEP 8 (server/aws/host/setup.sh:72) — left: style only
- T12, carried points — the group's messages reach the topic's subscriber (T9 review 1, Minor 5): confirmed by the topic's delivery counts; the time until a lost server raises the alarm (T9 review 1, Minor 1) — not measured in T12, carried to T13
- T17 code review 1 · Minor 1 — the comment says an account in an organisation cannot switch a cost label on, but the organisation's main account can (server/aws/warnings.tf:93) — noted, not fixed: wording only, the design says it exactly

## Summary

—
