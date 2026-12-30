# Plan — own-server-aws

Status: approved
Approved-by: Łukasz Sawicki · 2026-12-24
Reads: docs/sdd/design/own-server-aws.md (revision 2), docs/sdd/threats/own-server-aws.md,
docs/adr/0027-one-server-in-an-auto-scaling-group-repeatable-in-any-account.md, docs/sdd/pipeline-review.md,
docs/sdd/design/own-server-stack.md

## Summary

**Context.** The engineer wants the own Supla server (M8) on AWS, at a public address, described in Terraform, able to
come back by itself and to be made again in another account. `server/stack/` is finished. This plan adds `server/aws/`
and then proves it on AWS before the server is opened.

**Two parts.** T1 to T11 write and test everything on a computer and in CI; they create nothing on AWS and need no AWS
sign-in. T12 to T15 happen on AWS, with the engineer.

**Accepting this plan does not approve anything on AWS.** In T12 to T15 the engineer sees the plan of each `apply` and
says yes to it at that moment. Each other step that changes something there (a snapshot, stopping or deleting a server,
taking the disk out of the state, deleting an old disk) is named and asked for as well. The engineer signs in to AWS,
adds the DNS entries, clicks the confirmation links and enters every password. No implementer agent works on AWS: these
tasks are run by the coordinator with the engineer, and a code change they need goes back through implementer and
reviewer.

**Downloads.** Accepting the plan includes Terraform's AWS provider 6.75.0 (178 MB, from HashiCorp) on this computer.
The AWS Session Manager plugin is asked for separately in T12; the browser console works without it.

**Local checks** (`docs/sdd/pipeline-review.md` §2): `just lint-ci` and `just server-check` in every task; from T2 on
also `just server-aws-check`; `just server-test` where `server/stack/` or the workflow changes; `just check` once in
T11. gitleaks runs on every commit.

**Conventions:**

- Only made-up values in the repository: `supla.example.org`, `owner@example.org`, `example-bucket`. The evidence files
  name no domain, address, account number, resource id or e-mail.
- Every resource carries `Project = ostoja` through the provider's `default_tags`; what the group makes itself (server,
  system disk, network interface) gets it from the launch template.
- Terraform tests are plan only, with `mock_provider "aws" { override_during = plan }`. They set every input themselves,
  so a real `terraform.tfvars` on the engineer's computer does not reach them. Policies are written with `jsonencode`,
  so the tests can read them.
- Commits follow CLAUDE.md. The branch is pushed after each task and the CI result reported.

**Names the tasks share** (a test in T9 compares both sides of the metrics; one in T8 the settings):

| What | Name |
| --- | --- |
| Settings of the server, `KEY=value`, no secret, mode 644 | `/etc/ostoja/server.env` with `REGION`, `DATA_VOLUME_ID`, `ADDRESS_ID`, `MAIL_PARAMETER`, `DOMAIN`, `FIRST_COMMIT` |
| Host programs before the repository is there | `/usr/local/lib/ostoja/setup.sh`, `/usr/local/lib/ostoja/claim.py` |
| Calls | `claim.py claim` (disk, then address), `claim.py parameter` (the mail settings, on standard output) |
| Mail parameter | `/ostoja/mail`, two lines: `MAILER_DSN=…` and `SUPLA_MAILER_FROM=…` |
| Units | `ostoja-setup.service`, `ostoja-watch.service`, `ostoja-watch.timer` |
| Lock of setup and update | `/run/ostoja.lock`, with `flock` |
| Metrics, namespace `Ostoja`, no dimensions | `Problems`, `DiskUsedPercent`, `CertificateDaysLeft`, `SnapshotAgeHours` |

## Tasks

- [x] **T1: Server test on arm64**
  - Traces: design §8 Testing approach (`just server-test` on arm64); §10 Behaviour changes and consequences (CI); §12
    Assumptions (images on arm64)
  - Files: `.github/workflows/server.yml`
  - Test first: the run for the branch has one job, on x86_64, before; after the push it has two, and the arm64 one runs
    the whole of `just server-test`.
  - Steps: 1. Run the job on a matrix of `ubuntu-latest` and `ubuntu-24.04-arm`, `fail-fast: false`. 2. Raise the time
    limit only if arm64 needs it. If an image does not run on arm64, stop and report: the design's server type depends
    on it.
  - Done when: both jobs are green; their run times are reported.

- [x] **T2: Terraform base, network and firewall, `just server-aws-check`**
  - Traces: design §5.1 Files; §5.2 Resources (Network, Firewall); §8 Testing approach (first row); G1, G2, G8; threats
    W1, W4
  - Files: `server/aws/versions.tf`, `server/aws/variables.tf`, `server/aws/network.tf`,
    `server/aws/.terraform.lock.hcl`, `server/aws/terraform.tfvars.example`, `server/aws/backend.hcl.example`,
    `server/aws/tests/network.tftest.hcl`, `server/aws/tests/source.sh`, `.gitignore`, `justfile`,
    `.github/workflows/server.yml`
  - Test first:
    - `network.tftest.hcl`: with `public = false` no incoming rule exists; with `true` exactly TCP 80, 443 and 2016 from
      `0.0.0.0/0`, never 22, and none for IPv6. Outgoing is open. One subnet, in the input `availability_zone`, gives
      temporary public addresses. There is one fixed address.
    - Odd inputs are refused: a domain with a scheme or port, an e-mail without `@`, a commit that is not 40 hex digits.
    - `source.sh`: no 12-digit number, no e-mail or domain outside the allowed examples and AWS's own, no public IPv4
      address in the files under `server/aws/` that git tracks or would add; `git check-ignore` covers
      `terraform.tfvars`, `backend.hcl`, state files, saved plans and `.terraform*/`, but not the examples and the lock
      file.
  - Steps:
    1. Write the tests, then the files. Terraform `~> 1.16`, provider pinned; backend `s3` without values, with
       `use_lockfile`. Inputs: `domain`, `owner_email`, `first_commit`, `public` (false), `running` (true), `spot`
       (false), `cost_label` (false), `data_snapshot_id` (null), `region` (`eu-north-1`), `availability_zone`
       (`eu-north-1a`). The zone is an input, because a changing list would try to move the data disk.
    2. `just server-aws-check`: `terraform fmt -check -recursive`, then `init -backend=false -lockfile=readonly`,
       `validate` and `test`, then `source.sh`. It uses an own `TF_DATA_DIR`, so it never touches a real setup's
       directory, and it unsets AWS and `TF_VAR_` variables.
    3. A second job in `server.yml` runs it, with `hashicorp/setup-terraform` pinned by SHA and no AWS access.
  - Done when: `just server-aws-check` and `just lint-ci` pass here and in CI.

> Superseded by own-server-aws design §11 · 2026-12-30: there is no input `cost_label`.

- [x] **T3: The bucket for the state**
  - Traces: design §5.1 Files (`state/`); §5.7 Order of the first start (step 1); §7 Security-relevant surface
    (Secrets); G1
  - Files: `server/aws/state/main.tf`, `server/aws/state/.terraform.lock.hcl`,
    `server/aws/state/terraform.tfvars.example`, `server/aws/state/tests/state.tftest.hcl`, `justfile`
  - Test first: the bucket blocks public access in all four ways, is versioned and encrypted, and its name comes from an
    input; `source.sh` finds `prevent_destroy` on it.
  - Steps: write the test and the configuration; add the directory to `just server-aws-check`.
  - Done when: the check passes.

- [x] **T4: Data disk and nightly snapshots**
  - Traces: design §5.2 Resources (Data disk, Backup); G3, G4; threats W5, W6
  - Files: `server/aws/data.tf`, `server/aws/tests/data.tftest.hcl`, `server/aws/tests/source.sh`
  - Test first: 10 GB, encrypted, in the subnet's zone, with the backup label; the policy takes one snapshot a day of
    what has this label, keeps it 30 days and copies the labels; `data_snapshot_id` reaches the disk. `source.sh` finds
    `prevent_destroy` and `ignore_changes = [snapshot_id]` in the disk's block.
  - Steps: write the tests; write the disk, the lifecycle policy and its role.
  - Done when: the check passes.

- [x] **T5: Mail and the printed DNS entries**
  - Traces: design §5.2 Resources (Mail, DNS); G1, G7, G8; threats W3, W10
  - Files: `server/aws/mail.tf`, `server/aws/outputs.tf`, `server/aws/tests/mail.tftest.hcl`
  - Test first: the domain and the owner's address are identities; the user may only send, only from addresses of the
    domain; the parameter is encrypted and holds a DSN with user and password URL-encoded and a sender of the domain;
    the outputs give one `A` entry with a lifetime of 300 s and SES's three `CNAME` entries, and no secret; no resource
    waits for SES's confirmation.
  - Steps: write the test; write the files. While SES is restricted, its rights check may also cover the receiver, so
    the user's right names both identities and the sender is limited by a condition.
  - Done when: the check passes.

- [x] **T6: `claim.py`: the disk, then the address**
  - Traces: design §5.1 Files; §5.3 A new server (step 1, step 5 mail settings); §8 Testing approach (`claim.py`); G3;
    threat W7
  - Files: `server/aws/host/claim.py`, `server/aws/host/test_claim.py`, `justfile`
  - Test first (`unittest`, with a stand-in for AWS and for the clock):
    - a disk in use by another server is tried again until it is free; no detach is ever sent;
    - the address is asked for only once this server holds the disk, and again after a refusal;
    - a disk and an address already held count as done, without a further request;
    - a refusal that repeating cannot help, such as a disk that does not exist, is reported by name and ends with an
      error, so systemd repeats the whole setup;
    - `claim.py parameter` gives the one Parameter Store value; no log line holds it.
  - Steps: write the tests, then the script. `boto3` is loaded only when AWS is really called, so the tests need nothing
    installed. Add `python3 -m unittest` to the check.
  - Done when: the check passes.

- [x] **T7: `setup.sh` and its service**
  - Traces: design §5.3 A new server; §5.8 Errors (setup fails, disk missing); §8 Testing approach (`setup.sh`); G3, G5;
    threats W6, W9
  - Files: `server/aws/host/setup.sh`, `server/aws/host/ostoja-setup.service`, `server/aws/host/test_setup.sh`,
    `server/stack/test/checks/60-empty-start.sh`, `justfile`
  - Test first (`test_setup.sh`, on image files and with stand-ins on `PATH`; no root, no change to the computer):
    - blank disk (all zeros): a file system is made. Own one: used as it is. Foreign, and own with a destroyed start:
      refused with exit code 65, and the file is unchanged.
    - Commit: `release` is used when present; missing with no volumes, or only Docker's own files, `first_commit` is
      taken, and written only after it was fetched; missing beside volumes ends with 65.
    - A failed download ends with another code than 65. The service repeats every 60 s without a limit, except after 65;
      `systemd-analyze verify` accepts it (the test checks a copy whose program is one that exists on the computer).
    - `.env` is made once and its secrets stay on a second run; the mail lines are replaced, not added twice; mode 600;
      no secret is printed.
    - `60-empty-start.sh`, the last check of `just server-test`: it first removes the test project with its volumes;
      then containers made with `up --no-start` and started all at once with `docker start` turn healthy by themselves
      within 10 minutes. If they do not, stop and report: the design's step 6 depends on it.
  - Steps:
    1. Write the tests, then the script as functions with a `main`, in the order of design §5.3.
    2. Disk: found under `/dev/disk/by-id/` by its AWS id; `fstab` with `nofail`; the bind mount of `volumes/` after it.
       Before Docker is installed, a drop-in for `docker.service` requires the mount (`RequiresMountsFor`) and checks it
       (`AssertPathIsMountPoint`).
    3. Packages from Ubuntu: `python3-boto3` first, later `docker.io` and `docker-compose-v2`; wait for the package lock
       and finish an interrupted installation first. Automatic restart at 03:30 UTC.
    4. Repository: fetch exactly the commit into `/opt/ostoja`. Write `release` only after the fetch has worked, so a
       wrong commit never stays on the disk. Start the watch, then the stack without waiting for health: `docker compose
       up --no-start`, then `docker start` for all four containers. Then setup is done, as the design says, and does not
       start a container again that someone stops for a repair, until the next restart of the server.
    5. `setup.sh` and `update.sh` (T10) hold the same lock, so they never work at the same time.
  - Done when: `just server-aws-check` and `just server-test` pass, the latter also in CI on arm64 within the workflow's
    time limit, which is raised if needed.

- [x] **T8: Server role, launch template and group**
  - Traces: design §5.2 Resources (Server group, Server, Spot switch, Server role); §5.4 Access; §8 Testing approach
    (first row); G1, G2, G3; threats W2, W7, W14
  - Files: `server/aws/role.tf`, `server/aws/server.tf`, `server/aws/cloud-init.yaml.tftpl`,
    `server/aws/tests/server.tftest.hcl`, `server/aws/tests/role.tftest.hcl`
  - Test first:
    - Role: exactly the rights of design §5.2. Attaching names this one disk, taking names this one address, both only
      for servers labelled `Project = ostoja`; metrics only in the namespace `Ostoja`; one parameter by name; no detach,
      delete, or `*` action.
    - Template: `spot = false` gives `t4g.small`, the arm64 image and no market option; `true` gives `t3.small`, the
      amd64 image, spot, no maximum price. In both: `standard` credits, encrypted 20 GB system disk, tokens required,
      hop limit 1, no key pair, labels on server, disk and network interface.
    - Group: one server, or none with `running = false`, in the disk's subnet; checks by EC2; the old server goes first
      (minimum 0 %, maximum 100 %); no automatic refresh; it uses the newest version of the template.
    - The user data stays under 16 KB, holds no secret, and its settings file has exactly the keys of the table above,
      each of which `setup.sh` or `claim.py` reads.
  - Steps: write the tests; write the files. The image comes from Canonical's public parameter. The user data is
    compressed and places `setup.sh`, `claim.py`, the service and a settings file, then starts the service.
  - Done when: the check passes.

- [x] **T9: Watch and warnings**
  - Traces: design §5.2 Resources (Warnings); §5.6 Watch; §8 Testing approach (`watch.py`); G6; threats W8, W19
  - Files: `server/aws/host/watch.py`, `server/aws/host/test_watch.py`, `server/aws/host/ostoja-watch.service`,
    `server/aws/host/ostoja-watch.timer`, `server/aws/warnings.tf`, `server/aws/tests/warnings.tftest.hcl`, `justfile`
  - Test first:
    - `test_watch.py`: each of the four values, from given readings: a missing, stopped and unhealthy service; Docker
      not answering; the fuller of two disks; a certificate that is valid, expired or unreadable (0, and no problem);
      newest finished snapshot, an unfinished one, none (the disk's age), a failed reading (a problem, and the value
      left out). One failed reading does not stop the other values. The two units pass the same check as in T7.
    - `warnings.tftest.hcl`: the four limits and times of design §5.6; only the first alarm treats a missing value as
      bad; the certificate's exists only with `public`; each reports the end too; the group reports starts and removals;
      the budget is $30, filtered by the label, and warns on the actual and the forecast cost; the cost label exists
      only with `cost_label = true`. The budget writes to the owner's address directly, not through the topic, so it
      needs no right to publish there.
    - Names: `watch.py` and the alarms use the same namespace and the same four metric names, and no dimensions.
  - Steps: write the tests; write `watch.py` with reading apart from deciding; the timer, every 5 minutes; the topic,
    the owner's subscription, alarms, group notification, budget and cost label.
  - Done when: the check passes.

> Superseded by own-server-aws design §11 · 2026-12-30: the budget is filtered by the setup's region; there is no cost
> label.

- [x] **T10: `update.sh`**
  - Traces: design §5.1 Files; §5.5 Update, restore, replace (Update); §8 Testing approach; G5; threat W9
  - Files: `server/aws/host/update.sh`, `server/aws/host/test_update.sh`, `justfile`
  - Test first (stand-ins for `docker` and `systemctl`, a local git repository as the source): only 40 hex digits are
    accepted; a commit that cannot be fetched changes nothing; `release` is written before the new version starts; the
    stack starts with `--force-recreate --wait` and the watch is renewed; a stack that does not turn healthy ends with
    an error that names the restore; it waits for setup's lock. The script survives being replaced by its own checkout.
  - Steps: write the test, then the script.
  - Done when: the check passes.

- [x] **T11: Documents**
  - Traces: design §5.4 Access; §5.5 Update, restore, replace; §5.7 Order of the first start; §5.8 Errors; §10 Behaviour
    changes and consequences; §11 Effect on existing specs (living documents); §12 Assumptions; threats W3, W10, W11,
    W14, W15, W17, W18
  - Files: `server/aws/README.md`, `server/stack/README.md`, `README.md`, `docs/development-setup.md`,
    `docs/roadmap.md`, `CLAUDE.md`, `docs/sdd/pipeline-review.md`
  - Test first: a grep before and after: `server-aws-check` in `CLAUDE.md`, `docs/development-setup.md` and
    `docs/sdd/pipeline-review.md`, `server/aws` in `README.md`; none before.
  - Steps:
    1. `server/aws/README.md`: two-step sign-in on both accounts and their root logins first; the first start in the
       order of §5.7 as commands; access; update; deleting the hand-made snapshot afterwards; replacing on purpose, also
       after each change of the setup; a new mail key (W3); restore, with the rule for reading its plan; pause; spot;
       another account; removal in its order; what each alarm means, with `docker compose restart supla-server` for a
       device server that gave up during a slow first start; that a container stopped by hand starts again with the
       server, also at 03:30 UTC; removing an account with `supla:user:delete`, tried on the local test stack first; a
       random password of 32 characters, closing the registration windows, two-step sign-in on the mailbox.
    2. `server/stack/README.md`: its opening note and Upgrades point to `server/aws/`.
    3. The other documents: the new command, directory and CI jobs; the roadmap: five packages, DNS by hand, the
       reminder for December 2027 (end of the free hours), the later account, `own-server-aws` in progress.
  - Done when: the greps give the results above, every command in the README names files and inputs that exist, and
    `just check` passes.

- [x] **T16: What a blank disk is (before T12 goes on)**
  - Traces: design revision 4 §5.3 A new server (step 1); §8 Testing approach (`setup.sh`); §10 Behaviour changes and
    consequences; §11 Effect on existing specs (`server/aws/README.md`); G3, G5; threat W6; found in T12's first start
  - Files: `server/aws/host/setup.sh`, `server/aws/host/test_setup.sh`, `server/aws/README.md`
  - Test first (`test_setup.sh`, image files):
    - a disk of random bytes, its first 4 KiB zero, gets a file system; so does the present `end` image, which ended
      with 65 until now;
    - refused with 65 and unchanged: foreign, swap, own with a destroyed start, and a disk whose only known content is
      one header copy far from the start; the same with the header across the border of two read chunks;
    - a read that fails, also part way through, ends with another code than 65, and makes no file system.
  - Steps:
    1. Write the tests, see them fail, then change `prepare_disk`: after `blkid` finds nothing, search the whole disk
       for an ext4 header with the label `ostoja` (the magic number and the full 16-byte label field at their places in
       it). The read chunks overlap. The whole disk is read to its end before it counts as blank.
    2. `server/aws/README.md`, "Setup does not finish" and "An empty disk left by a cut first start": the new messages,
       when they appear, and that a header copy may be real data, so the conditions before the wipe stay strict. The
       wipe must still work on such a disk.
  - Done when: `just server-aws-check` and `just server-check` pass here and in CI.

- [x] **T12: First start on AWS, closed**
  - Traces: design §5.7 Order of the first start (steps 1 to 3); §8 Testing approach (alarm, mail, refused destroy); §12
    Assumptions; G1, G2, G6, G7
  - Files: `docs/sdd/evidence/own-server-aws/first-start.md`
  - Test first: before the first `apply` the account holds nothing labelled `Project = ostoja`.
  - Steps (coordinator with the engineer):
    1. The engineer signs in to AWS and writes the input files. Ask about the Session Manager plugin.
    2. `apply` in `state/`, then the main one with `public = false` and `first_commit` set to a pushed commit of this
       branch that holds everything up to T11. The engineer adds the DNS entries and clicks the two links.
    3. Check: setup finishes by itself, and how long it takes; four healthy containers; all four values arrive under the
       names the alarms use; the disk value agrees with `df` and the snapshot value with the disk's age; no open port
       from outside; a container gets no answer from the metadata service; `terraform plan -destroy` is refused; a
       second `plan` shows no change.
    4. A stopped service raises the alarm and its e-mail, and so does its return. A made-up account with the owner's
       address gets a password reset mail.
  - Done when: each check has its result in the evidence file. A failure is fixed in the code by a new task first.

- [x] **T13: Rehearsals on AWS**
  - Traces: design §5.5 Update, restore, replace; §5.7 Order of the first start (step 4); §8 Testing approach; G3, G5;
    threats W5, W6, W7, W14
  - Files: `docs/sdd/evidence/own-server-aws/rehearsals.md`
  - Test first: a first made-up account exists; a snapshot is taken; then a second made-up account is created.
  - Steps (coordinator with the engineer; the README's commands are used as written, so they are tested too):
    1. Stop the server, later delete one: a new one comes with both accounts, the same address and version. Note the
       time; above 30 minutes, stop and return to the design. Restart from inside, once during setup: no replacement.
    2. Update to a newer commit of the branch, then the way back by restoring the snapshot: the first account is there,
       the second is not, and `release` names the older commit.
    3. Switch to `spot` and back; the data is kept.
    4. The old data disk and the hand-made snapshot are deleted after the engineer's yes.
  - Done when: every row of design §8 that needs no open port, except the nightly snapshot, has its result.

- [x] **T17: The budget counts the region (before T14)**
  - Traces: design revision 5 §5.2 Resources (Warnings); §5.5 Update, restore, replace (Remove a setup); §5.7 Order of
    the first start (step 5); §10 Behaviour changes and consequences; §11 Effect on existing specs
    (`server/aws/README.md`); G1, G6; threat W19
  - Files: `server/aws/warnings.tf`, `server/aws/variables.tf`, `server/aws/terraform.tfvars.example`, `server/aws/README.md`, `server/aws/tests/warnings.tftest.hcl`, `server/aws/tests/data.tftest.hcl`, `server/aws/tests/mail.tftest.hcl`, `server/aws/tests/network.tftest.hcl`, `server/aws/tests/role.tftest.hcl`, `server/aws/tests/server.tftest.hcl`
  - Test first (`warnings.tftest.hcl`): the budget's only filter is `Region` with the input `region`, also when the input
    is another region; the rest of the budget stays as tested today. The run and the check for the cost label go.
  - Steps:
    1. Write the test, see it fail, then change the filter and remove `cost_label` and its resource everywhere,
       the example input file and the test inputs included.
    2. `server/aws/README.md`: the step after the nightly snapshot no longer sets a label; the budget's row under Alarms
       says that it counts everything in the region, before tax and credits; Removal takes only the data disk out of the
       state.
    3. The coordinator removes the line from the private input file, shows the engineer the plan (one change in place:
       the budget) and applies it after a yes.
  - Done when: `just server-aws-check` passes here and in CI, no `cost_label` is left under `server/`, and the new budget
    is in place on AWS.

- [ ] **T14: Nightly snapshot, cost label and opening**
  - Traces: design §5.7 Order of the first start (steps 5 to 7); §8 Testing approach (nightly snapshot, open ports,
    lock); G2, G4, G6; threats W1, W18
  - Files: `docs/sdd/evidence/own-server-aws/opening.md`
  - Test first: the morning after T13 the policy's own snapshot of the disk now in use is there, and the ports are still
    closed from outside.
  - Steps (coordinator with the engineer):
    1. `cost_label = true`.
    2. The engineer says yes to opening: `public = true`, restart Caddy.
    3. From outside: only 80, 443 and 2016 answer; the certificate is trusted, and its days appear in the watch. The
       engineer enters three wrong passwords for a made-up account; they are recorded under the engineer's own IPv4
       address, and the account still signs in from another network.
    4. The made-up accounts are removed with Supla's own delete command in the cloud container, which T11 tries on
       the local test stack; it needs no mail. The engineer creates the real account and closes both registration
       windows. No device is connected; virtual devices are the next package.
  - Done when: each check has its result in the evidence file, and all alarms are quiet.

> Superseded by own-server-aws design §11 · 2026-12-30: this task has no step for a cost label. The new budget (T17) is
> applied before the opening.

- [ ] **T15: Close**
  - Traces: design §11 Effect on existing specs (living documents); §12 Assumptions (free hours, cost label)
  - Files: `docs/roadmap.md`, `server/aws/README.md`
  - Test first: the roadmap still says `own-server-aws` in progress.
  - Steps: record it as implemented, with what is looked at later: the budget shows a cost after some days, and the
    first bill shows whether the free hours apply. Correct the README where the rehearsals differed from it. Remind the
    engineer that the PSP's data table is the Tech Lead's to fill in.
  - Done when: the roadmap and README agree with the evidence files.

## Verification

1. `just check`, `just server-check`, `just server-aws-check` and `just server-test` pass on this computer; `ci.yml` and
   `server.yml` are green, on x86_64 and arm64.
2. Every row of design §8 has a result: in a test, or in `docs/sdd/evidence/own-server-aws/`.
3. The other Supla installation on this computer is unchanged after `just server-test`.
4. `just ux` and `just live` are not needed: nothing in the app, the fake cloud or the proxy changes.
