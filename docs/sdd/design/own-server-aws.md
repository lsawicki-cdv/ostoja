# Design — own-server-aws

Status: approved
Approved-by: Łukasz Sawicki · 2026-12-30
Revision: 5 (revision 1 approved 2026-12-24 by Łukasz Sawicki; revision 2 keeps the server running with an Auto Scaling
group and moves the remaining manual steps into Terraform, because the setup will be made again in another account; DNS
entries are made by hand, approved 2026-12-24 by Łukasz Sawicki; revision 3 drops the stack's check for a mail sender,
which Ubuntu's version of Compose cannot read, from T1's run on arm64, approved 2026-12-24 by Łukasz Sawicki; revision 4
says what a blank disk is, from T12's first start on AWS, approved 2026-12-29 by Łukasz Sawicki; revision 5 lets the
budget count the region instead of a cost label, which this account cannot switch on)
Reads: docs/sdd/psp.md, docs/roadmap.md, docs/sdd/research/2026-12-24-self-hosted-supla/research.md,
docs/sdd/research/2026-12-24-self-hosted-supla/work-breakdown.md, docs/sdd/spikes/self-hosted-supla-local-trial.md,
docs/sdd/design/own-server-stack.md, docs/adr/0025-own-supla-server-from-official-images-behind-caddy.md,
docs/adr/0006-github-actions-ci-emulator-suite-local.md,
docs/adr/0026-own-server-on-ec2-with-snapshot-backup-in-terraform.md

## 1. Problem

The server of `own-server-stack` runs only in tests. The engineer wants it on AWS, at a public address under an own
domain, with as much as possible described in Terraform. Supla leaves operation to the owner (research K7): its own
backup does not restore, nothing leaves the disk, and nobody is told when the server stops.

The engineer chose AWS snapshots for the backup (2026-12-24). So the package `own-server-backup` is not built on its
own; this package covers it.

## 2. Goals and non-goals

Goals:

- **G1: described in Terraform, and repeatable in another account.** Every AWS resource is created and changed by
  Terraform, the store of its state included. A new account needs new input files and the same commands, no change of
  code. By hand remain the DNS entries, which Terraform prints, the two confirmation links AWS sends by e-mail and the
  steps of operation in §5.5: replacing the server on purpose, the snapshot around an update, the old data disk at a
  restore, and removing a setup.
- **G2: small public surface.** Only TCP 80, 443 and 2016 are open to the internet. There is no SSH port.
- **G3: server and data apart, and the server comes back by itself.** A server that stops, disappears or fails AWS's
  checks is replaced without anyone's action and without losing data. Terraform cannot delete the data disk.
- **G4: daily backup, kept 30 days.** At most one day of data is lost. The copies outlive the server and the data disk.
- **G5: a proven restore.** A restore from a snapshot is carried out on AWS before any port is opened. A restore brings
  back the software version that belongs to the data.
- **G6: a warning by e-mail** when a service is unhealthy or the server is gone, a disk fills up, the website's
  certificate is about to expire, the last snapshot is too old, or the month's cost passes $30.
- **G7: mail.** Supla's mail goes out through Amazon SES.
- **G8: no secret and no private name in the repository**, which is public.

Non-goals:

- Automatic deployment (a later package), registration with Supla, virtual devices, the certificate on 2016.
- Backups locked with a key that only the engineer holds, or kept outside the AWS account. The engineer chose snapshots
  knowing this.
- A second server or a second data centre: during a replacement the server is down, and a failure of the whole data
  centre is not covered, because the data disk belongs to one.
- Moving data from one account to another. The engineer starts the later account from scratch. AWS allows it if it is
  ever wanted: copy a snapshot with an own key, then share both.

## 3. Constraints

- The engineer's choices, 2026-12-24: EC2 with 2 GB of memory, daily snapshots kept 30 days, a separate data disk, no
  open login port, Amazon SES, a regular server now with a switch to spot, a warning at $30 a month, an existing AWS
  account that also holds other things, and a domain whose DNS zone is in Route 53 of another account.
- The stack is `server/stack/` as it is (ADR-0025), except for the mail sender check (§10). It needs Docker with the
  compose plugin.
- Region `eu-north-1`, as in the earlier AWS task; it is also the cheaper of the two priced.
- SES starts restricted: it sends only to confirmed addresses, 200 mails a day. That is enough for one owner.
- SES's SMTP access needs a long-lived key of an IAM user; a server role cannot be used for it.
- The engineer says yes to each `apply` after seeing its plan. What follows from it by itself, replacement servers with
  their system disks and the nightly snapshots, needs no further yes.
- The engineer, 2026-12-24, after revision 1: an Auto Scaling group with a target of one server, so that a stopped
  server is made again; the present account is only for the free hours and first tests, and the setup will later be made
  from scratch in another account, so having everything in Terraform is essential. DNS can stay outside Terraform.

## 4. Options considered

Backup (the engineer chose B):

| Option | For | Against |
| --- | --- | --- |
| A. Own scripts, encrypted with an own key, to S3 (recommended) | Unreadable without the key; restore tested on every change, on any computer | Two scripts to maintain |
| **B. Daily snapshots of the data disk (chosen)** | Almost nothing to build; also saves secrets and certificates; quick way back after a failed upgrade | Readable to whoever controls the AWS account; tied to AWS; restore can be tried only there |
| C. restic | Ready-made | Its password must be on the server |

Host (the engineer chose A):

| Option | For | Against |
| --- | --- | --- |
| **A. One EC2 server, separate data disk (chosen)** | Server replaceable without a restore; snapshots hold only data | One mount to set up |
| B. One disk for everything | Fewer parts | Replacing the server always means a restore |
| C. ECS on EC2 | Ready for automatic deployment | The tested compose file would be rewritten |

Server type and price model (the engineer first asked for spot, and chose A on 2026-12-24 after seeing the prices;
monthly totals in `eu-north-1`, with disk, snapshots, address and a DNS zone of $0.50, which revision 2 no longer
needs):

| Option | For | Against |
| --- | --- | --- |
| **A. `t4g.small`, arm64, regular price, with a switch to spot (chosen)** | About $8 while AWS's free 750 hours a month last (announced until the end of 2027), about $20 without them; AWS does not take it away | The stack was tried on x86_64 only, so CI tests arm64 first (§8) |
| B. `t3.small`, x86_64, spot, from the start | About $10; as tested so far | AWS may stop it with two minutes' notice and starts it again only when it has capacity; listed at 5-10 % interruptions a month |
| C. `t4g.small`, spot | About $10 | Listed at more than 20 % interruptions a month; the free hours seem to cover the regular price only |
| D. Regular price only | No switch | About $20 from 2028 |

Keeping the server running (the engineer chose B):

| Option | For | Against |
| --- | --- | --- |
| A. One server made by Terraform (revision 1) | Fewest parts | A stopped or deleted server stays away until someone acts |
| **B. Auto Scaling group with a target of one (chosen)** | AWS makes a new server by itself, also after a spot interruption; the group costs nothing | The server must fetch its disk and address itself, so it needs two more rights; a setup nobody watches must finish by itself |

## 5. Chosen design

Two ideas carry the design. The server is disposable: it is never repaired or moved back, only replaced. And the data
disk names the version that belongs to it: the file `release` on it holds the commit of this repository that the data
was last used with, so every snapshot carries its own version.

### 5.1 Files

All under `server/aws/`:

| File | Holds |
| --- | --- |
| `*.tf`, `.terraform.lock.hcl` | The resources of §5.2; providers pinned |
| `state/` | A small Terraform configuration of its own for the bucket that stores the state (§5.7) |
| `terraform.tfvars.example`, `backend.hcl.example` | Every input with a placeholder; the real files are ignored by git |
| `tests/` | `terraform test` files, plan only, with a mocked provider (§8) |
| `host/setup.sh`, `host/claim.py` with its test | Prepares a new server; attaches the disk and takes the address (§5.3). Terraform puts their text, compressed, into the server's user data; a test checks AWS's limit of 16 KB |
| `host/update.sh` | Brings the server to a given commit (§5.5) |
| `host/watch.py` with its unit file, timer and test | Reports the server's state every 5 minutes (§5.6) |
| `README.md` | First start, access, update, restore, removal, and the manual steps |

### 5.2 Resources

- **Network:** an own VPC with one public subnet, so nothing is shared with the rest of the account. IPv4 only (the
  sign-in lock does not count IPv6). A fixed public address (Elastic IP) that outlives the server. The subnet gives each
  new server a temporary public address, which it needs to reach AWS; the fixed one replaces it.
- **Firewall:** incoming TCP 80, 443 and 2016 from anywhere, only when the input `public` is true. It is false at
  first (§5.7).
- **Server group:** an Auto Scaling group for exactly one server, in the one subnet, because the data disk can be used
  only in its own data centre. It replaces a server that is not running or fails AWS's checks of the machine. It does
  not look at the containers: a broken stack raises the alarm (§5.6) and is not replaced, since a new server would start
  the same stack. The group is set to remove the old server before it starts a new one, and reports each start and
  removal by e-mail. The input `running`, true by default, sets the group to one server or to none. None is for a pause,
  for a restore, and to stop a server that is replaced again and again.
- **Server, from a launch template:** `t4g.small` with Ubuntu 24.04, a 20 GB encrypted system disk, and CPU credits in
  `standard` mode so that load cannot add cost. Such a server starts without credits, so its setup is slow (§5.5). The
  metadata service requires tokens and answers the host only, not containers. A newer base image or a changed `setup.sh`
  leaves the running server alone and applies to the next one. So after such a change the engineer replaces the server
  at a quiet moment (§5.5), and does not leave the first try to a failure.
- **Spot switch:** the input `spot`, false by default. When true, the launch template asks for a `t3.small` spot server
  with the x86_64 image, without a maximum price, because one makes interruptions more frequent. After the `apply` the
  server is replaced once. When AWS takes a spot server back, the group starts another as soon as AWS has capacity.
- **Data disk:** 10 GB, encrypted, `prevent_destroy`. The input `data_snapshot_id` counts only when a disk is created;
  later changes to it are ignored.
- **Backup:** a Data Lifecycle Manager policy that takes a snapshot of every disk labelled for it each night and deletes
  it after 30 days.
- **DNS, by hand:** no zone is made in this account. Terraform prints the entries, and the engineer adds them to the
  domain's zone in the other account: one `A` entry with the fixed address and SES's entries that prove the domain. They
  stay the same when the server is replaced.
- **Mail:** the domain and the owner's address as SES identities; an IAM user that may only send mail from the domain.
  Its SMTP settings, URL-encoded, go to an encrypted Parameter Store entry, which the server reads. Terraform does not
  wait for SES to confirm the domain, because the DNS entries are added only after the `apply` has printed them.
- **Warnings:** an SNS topic with the owner's address, the alarms of §5.6, and a $30 budget that also warns on the
  forecast. The budget counts everything in the account that belongs to the setup's region (the input `region`), before
  credits. The region keeps the account's other projects elsewhere out of it. A cost label would do that better, but in
  an account that belongs to an organisation only the main account can switch one on. The label `Project = ostoja` stays
  on every resource, also on the server, its system disk and the snapshots: the role's rights and the README's commands
  use it.
- **Server role:** Session Manager, the one Parameter Store entry, writing the metrics of one namespace, listing
  snapshots and disks, attaching this one data disk and taking this one public address, both only for servers labelled
  `Project = ostoja`. It may not detach or delete a disk. AWS's ready-made Session Manager policy is not used, because
  it also lets the server read every parameter in the account.

### 5.3 A new server

The group starts the server. A systemd service then runs `setup.sh` at every boot and repeats it each minute until it
succeeds, so a download that fails or a restart in the middle needs nobody. Every step can be repeated safely. It stops
for good, with the alarm, only where repeating could do harm: a disk with content it does not accept, or volumes
without `release`. The script:

1. Installs `python3-boto3` from Ubuntu, because the image brings no tool for AWS. `claim.py` then attaches the data
   disk named in the user data and repeats this until AWS allows it; AWS attaches the disk to one server at a time, and
   the script never takes it away from another. After that it takes the fixed address over, also from an old server that
   still has it, and repeats until it has it. A disk or address it already holds counts as done. A file system is
   created only when the disk is blank: `blkid` finds nothing on it, and nowhere on it is a copy of the header
   (superblock) of a file system with the label `ostoja`. What the other bytes are does not matter, because AWS gives
   out a new encrypted disk full of random-looking bytes. ext4 keeps copies of its header across the disk, so an own
   disk with a destroyed start is still recognised. The search reads the whole disk, once, and only when `blkid` finds
   nothing. Other content, or a header copy, stops setup for good (exit code 65) and leaves the disk unchanged. A
   disk that cannot be read to its end is never blank: that is an ordinary failure, and setup is repeated.
2. Mounts the disk at `/srv/ostoja` and its `volumes/` directory at `/var/lib/docker/volumes`. The mount names the
   disk's id, so a server uses only the disk it was made for. A missing disk does not stop the boot, but Docker does not
   start without the mount, so it can never run on empty volumes by accident. The rule is in place before Docker is
   installed.
3. Installs Docker and the compose plugin from Ubuntu, and turns on Ubuntu's automatic security updates, with a restart
   at 03:30 UTC when one is needed.
4. Reads the commit from `/srv/ostoja/release`. When the file is missing and Docker lists no volumes, the disk is new
   and the input `first_commit` is written there; when it is missing beside existing volumes, the script stops. It
   fetches this repository at that commit into `/opt/ostoja`.
5. Creates `/srv/ostoja/.env` with `new-env.sh` when there is none, and links it into `server/stack/`. It writes the
   mail settings on every run, so a replaced key arrives by running it again. The database passwords and the application
   secret are made on the server and never leave the data disk and its snapshots.
6. Starts the watch, then the stack. Setup is done once the containers are started; whether they are healthy is the
   watch's concern, so setup never repeats beside an update or a repair.

So the data disk holds everything that cannot be made again: all volumes, `.env` and `release`.

### 5.4 Access

`aws ssm start-session` or the browser console, with the engineer's AWS sign-in. No key pair is created. The account on
the server is created as `server/stack/README.md` says.

### 5.5 Update, restore, replace

- **Update:** take a snapshot by hand, then run `update.sh <commit>` in a session. It checks out the commit, writes it
  to `release`, starts the stack with `--force-recreate --wait` and renews the watch. The snapshot is deleted by hand
  once the update has proved itself; the 30-day rule does not cover it.
- **Replace the server:** one command of the AWS CLI, given in the README, removes the running server from the group,
  and the group makes a new one. It starts the version in `release`. The same happens by itself when a server fails.
- **Restore, also after a failed update:** an `apply` with `running = false` removes the old server, and the engineer
  waits until AWS shows the old data disk as free. By hand, that disk is taken out of Terraform's state and its backup
  label is removed; it is not deleted. An `apply` with `data_snapshot_id` and `running = true` makes a new disk from the
  snapshot and a new server for it. The README says to answer yes only to a plan that creates a data disk: with the old
  disk still in the state, Terraform would ignore the snapshot and start a server on the old data. So the two servers
  never run together, the old one, with its newer containers, never uses the restored data, and the new one starts the
  version in the snapshot's `release`. It works the same when the old server cannot be reached. The engineer deletes the
  old disk later.
- **Another account:** §5.7 is done there with new input files and an own state bucket, while the old setup keeps
  running. Nothing in the code names an account. SES's entries of the new account are added beside the old ones, which
  stay until the old setup is removed. The new setup is tried closed; then the engineer changes the `A` entry, which has
  a lifetime of five minutes, and opens it. The old setup is removed after that.
- **Remove a setup:** in this order: 1) The `A` entry is deleted or points elsewhere, and the engineer waits ten
  minutes, longer than its lifetime. AWS gives a released address to someone else, who could otherwise answer under the
  server's domain and get a certificate for it. 2) The data disk is taken out of Terraform's state. 3) Terraform
  destroys everything else. 4) The engineer deletes the disk, the snapshots, the state bucket and SES's DNS entries by
  hand, on purpose.

A replacement downloads Ubuntu's packages and the images (about 2 GB) again, on a server without CPU credits. Up to 30
minutes is acceptable; the rehearsal measures it, and if it takes longer, the design is looked at again. It needs the
download sites of Ubuntu, GitHub and Docker Hub; when one is down, setup repeats until it is back.

### 5.6 Watch

`watch.py` runs every 5 minutes and writes four values to CloudWatch:

| Value | Alarm |
| --- | --- |
| Problems: services not running or unhealthy, plus a disk or snapshot reading that failed | Above 0 for 15 minutes, or no value at all (the server is gone) |
| Fullest disk, in percent | Above 80 |
| Days left on the certificate, read over https at the public name; 0 when it cannot be read | Below 14; the alarm exists only when `public` is true |
| Hours since the newest finished snapshot of the attached data disk; the disk's own age when it has none | Above 30 |

Only the first alarm treats a missing value as bad, so a lost server raises one alarm, not four; the group's own e-mails
about the removal and the start come on top. A certificate that cannot be read is not a problem in the first value,
because before opening there is none. With `running = false` the first alarm is expected. An alarm also sends an e-mail
when all is good again. Four values and four alarms fit into CloudWatch's free allowance (10 each per account); if the
account already uses it, they cost under $2 a month. The watch does not repair anything.

### 5.7 Order of the first start

1. An `apply` in `state/` makes the state bucket (private, versioned, encrypted). Its own small state stays on the
   engineer's computer; if it is lost, the bucket is imported again. The engineer writes the private input files.
2. `apply` with `public = false`. The engineer adds the printed DNS entries and clicks the two confirmation links (SES
   and SNS). In a move to another account only SES's entries are added now, and the `A` entry is changed just before
   step 6.
3. In a session: the stack is healthy; a made-up account is created.
4. Restore rehearsal: a snapshot, a second made-up account, a restore. The first account is there, the second is not.
   Then the checks of §8 that need no open port.
5. The next day: the policy's own nightly snapshot is there.
6. `public = true`, then Caddy is restarted, because its earlier attempts to get a certificate have failed and it would
   wait longer and longer. The certificate alarm may send one e-mail until the certificate is there. Then the checks of
   §8 from outside.
7. The made-up accounts are removed and the real one is created.

The engineer says yes to each `apply` after seeing its plan.

### 5.8 Errors

| Case | Behaviour |
| --- | --- |
| Setup fails | It is repeated each minute. The server counts as healthy for the group, so it is not replaced. No values arrive, so the first alarm fires after 15 minutes. The log is read in a session |
| Snapshot taken while the database writes | It holds the state of one moment, as after a power cut; InnoDB repairs this at start. All data is on one disk, so the volumes match each other |
| Data disk missing or still held by the old server | The new server waits and tries again; Docker does not start; alarm after 15 minutes; the session still works |
| A nightly snapshot fails | Alarm after 30 hours |
| An update fails | Restore of the snapshot taken before it |
| SES refuses a mail | As in `own-server-stack` §5.7 |
| The server stops, is deleted, or its hardware fails | The group makes a new one with the same data, address and version (time: §5.5); e-mails tell of it |
| New servers fail again and again, because the image does not boot or the stack uses up the memory | The group replaces each one; the e-mails show it; `running = false` stops it |
| AWS cannot start a new server | The group keeps trying; alarm meanwhile |
| With `spot`: AWS takes the server back | Two minutes' notice, then as for a server that stops. The outage lasts until AWS has capacity. If that takes too long, an `apply` with `spot = false` makes the group start a regular server on the same disk |

ADRs: [ADR-0027](../../adr/0027-one-server-in-an-auto-scaling-group-repeatable-in-any-account.md) (accepted,
supersedes ADR-0026).

Diagrams (sources: the `.puml` files beside them):

![AWS resources](../diagrams/own-server-aws/containers.svg)

![A new server](../diagrams/own-server-aws/new-server.svg)

![Update and the way back](../diagrams/own-server-aws/update-and-restore.svg)

## 6. Architecture

The project follows approach B (Clean Architecture). This feature adds infrastructure code and four small host programs
under `server/aws/`, outside every app layer: no use cases, entities or ports. In `watch.py`, reading (Docker, disk,
certificate, AWS) is separate from deciding the values, so the decisions are tested without AWS. Nothing in `apps/` or
`packages/` changes.

## 7. Security-relevant surface

- **Inputs from the internet:** 80, 443 and 2016, as in `own-server-stack` §7, now really public.
- **Administration:** whoever can sign in to the AWS account with enough rights controls the server, the disk and all
  snapshots. The account's sign-in protection is the server's protection.
- **Trust boundaries:** internet to server; server role to the AWS account (narrow rights, §5.2; new in revision 2: it
  may attach the one data disk and take the one address); containers to the metadata service (blocked); GitHub to server
  (a fixed commit; since revision 2 also fetched when the group replaces a server by itself).
- **Secrets:**
  - On the data disk and in every snapshot: `.env`, private keys, the account data. Encrypted by AWS with the account's
    standard key.
  - In Terraform's state and Parameter Store: the SES key, which can only send mail from the domain. The state bucket is
    private and encrypted.
  - On the engineer's computer: the AWS sign-in, which controls everything, the state of `state/`, which holds no
    secret, and in ignored files the domain, the owner's address and the bucket's name.
- **DNS:** whoever can change the domain's zone in the other account can point the server's name elsewhere. An entry
  left behind after the address is released does the same (§5.5).
- **Deleting:** someone with the account's rights can delete server, disk and snapshots together. No copy exists
  elsewhere (non-goal).
- **PSP:** its data table is still empty. From this feature on, real account data, home history and access tokens are
  stored on AWS in Sweden. The Tech Lead records it.

## 8. Testing approach

| Check | Where | Proves |
| --- | --- | --- |
| `terraform fmt -check`, `validate`, and `terraform test` with a mocked provider: exact ports for `public` true and false, no SSH, encryption, 30 days, the role's rights, labels; type, image and spot settings for `spot` true and false; a group of one server, or none with `running = false`, in the disk's subnet; no account number, domain or address in the code; a search of the source for `prevent_destroy` | `just server-aws-check`, CI; no AWS access | G1 to G4, G6 |
| `watch.py`: unit tests of every value, including missing and odd input | the same | G6 |
| `setup.sh`: the decision to create a file system, on image files: blank (zeros, and random bytes), own, foreign, own with a destroyed start, and a disk whose only known content is a header copy far from the start; a read that fails; which commit is used, with and without `release` and volumes, and with only Docker's own files; a failed download is repeated, a harmful case is not | the same | G3, G5 |
| `claim.py`, with a stand-in for AWS: a disk still in use, then free; the address only after the disk; both already held | the same | G3 |
| `just server-test` on an arm64 runner, beside the existing one | CI | The stack on the server's processor |
| `just server-check` and `just server-test` with Compose 2.40.3, Ubuntu 24.04's version | Once, on the development computer | The stack with the server's Compose |
| Restore rehearsal; an update and the way back to the older commit; a refused `terraform plan -destroy` | On AWS, before opening | G3, G5 |
| The server is stopped by hand, and once deleted: a new one comes by itself with the same data and address, and the time it took is noted; a restart from inside, also during setup, does not cause a replacement and setup finishes | On AWS, before opening | G3 |
| Switching to `spot` and back; the data is kept | On AWS, before opening | G3, the switch of §5.2 |
| A nightly snapshot made by the policy | On AWS, before opening | G4 |
| A stopped service raises the alarm and the mail, and the end of it too; disk and snapshot values are right | On AWS, before opening | G6 |
| A password reset mail arrives | On AWS | G7 |
| Open ports seen from outside; the certificate and its value in the watch; three wrong passwords from outside are recorded under the caller's own IPv4 address and lock only that one | On AWS, right after opening, before the real account | G2, G6, `own-server-stack` §12 |

Not tried on AWS: a full disk, an expiring certificate, a missed snapshot and the $30 limit. Their alarms are checked
only in the Terraform tests, and that the budget shows a cost is looked at some days later.

The results on AWS are recorded in `docs/sdd/evidence/own-server-aws/` without names or addresses.

## 9. Open questions

None. The AWS account is the engineer's own.

## 10. Behaviour changes and consequences

- CI: a push that starts `server.yml` (server files, the workflow or the `justfile`) now runs the server test twice, on
  x86_64 and on arm64, and the Terraform checks. The runs are parallel, so the wait stays about the same; there are more
  results to look at.
- Development machine: `just server-aws-check` needs Terraform and Python 3. No existing recipe changes.
- Once it runs: a restart of a few minutes at 03:30 UTC when a security update needs one, and a shorter one when Docker
  itself is updated, at the time of the update. Devices and apps reconnect by themselves; a schedule due in those
  minutes may be missed.
- The server is replaced by itself at any time of day, when it fails, disappears or is stopped by hand. Until the new
  one runs, up to about 30 minutes, longer when a download site is down, devices and apps are offline and schedules may
  be missed. For a pause there is `running = false`.
- Such a replacement uses the newest applied `setup.sh` and base image, so a change that was never tried would go live
  without anyone watching. That is why the engineer replaces the server once after such a change.
- After a later switch to spot: AWS may take the server back at any time. Until a new one runs, for minutes or much
  longer, devices and apps are offline and schedules are missed.
- `server/stack/` no longer stops when `MAILER_DSN` is set without `SUPLA_MAILER_FROM`; mail then comes from `supla@<the
  server's domain>`. For this server that address is right, because SES confirms the domain. With another mail service,
  a sender it does not accept shows only when a mail is refused. The check (`x-mailer-from-check` in `compose.yml`)
  goes, because Compose before the change of January 2026, Ubuntu 24.04's 2.40.3 among them, applies it even without
  `MAILER_DSN` and refuses every start without `SUPLA_MAILER_FROM`.
- Setup makes a file system on a disk with bytes that neither `blkid` nor the search for the own header recognises.
  Until revision 4 it refused any byte that is not zero, and so every new encrypted disk. Two cases are no longer
  refused:
  - Unknown content of another kind, also a foreign file system without its header. It cannot get there by itself:
    setup touches only the disk with the id Terraform gave it, made empty or from an own snapshot.
  - An own disk that lost its header and every copy of it. Before, setup stopped and the alarm fired. Now it formats the
    disk, which overwrites what was left, and starts an empty server with `first_commit`. That server is healthy, so
    **no alarm tells that the data is gone**: the owner notices it, because no account can sign in. The way back is a
    snapshot, and the last good one is deleted after 30 days. This is very unlikely, because the copies are spread over
    more than half of the disk.
- A first start that is cut off while the file system is made is now repaired by the next run when no header was written
  yet. When a copy was written already, setup still stops, and the empty disk is wiped by hand (README).
- A failed read of the data disk does not stop setup for good. It is repeated each minute, and the alarm fires.
- The cost warning counts the whole region from the first `apply` on. Another project in that region can therefore set
  it off, and cost that belongs to no region, such as tax, is not counted. Until revision 5 it counted only what carries
  the label, and nothing before the label was switched on. The input `cost_label` is gone, and a removal
  of the setup no longer has to keep the cost label.

The app, the fake cloud and the web proxy behave as before, and so does the rest of `server/stack/`.

## 11. Effect on existing specs

| Artifact | Section | Statement | Kind | What holds now |
| --- | --- | --- | --- | --- |
| docs/sdd/research/2026-12-24-self-hosted-supla/work-breakdown.md | Opening paragraph, table and Dependency order | "M8 splits into six features"; "Proposed on that basis: Lightsail"; `own-server-backup` as a package of its own, "proved locally", before `own-server-aws` | contradiction | Five packages: the backup is part of `own-server-aws`, as daily EC2 snapshots kept 30 days, and its restore is proved on AWS before the ports open; the host is EC2 |
| docs/sdd/design/own-server-stack.md | 2 Goals and non-goals | "backup and restore (`own-server-backup`)" | stale | Backup and restore are part of `own-server-aws` |
| docs/sdd/design/own-server-stack.md | 5.2 Services | "Named volumes let `own-server-backup` find them by name." | stale | The snapshots hold all volumes of the data disk; nothing looks them up by name |
| docs/sdd/design/own-server-stack.md | 5.5 Settings and first start | "Once it is set, `SUPLA_MAILER_FROM` is required too." | contradiction | It may be left out; the sender is then `supla@<the server's domain>` |
| docs/sdd/design/own-server-stack.md | 10 Behaviour changes and consequences | "Pull requests with such changes have two results to wait for." | stale | They have more: the arm64 run and the Terraform checks are added |
| docs/adr/0025-own-supla-server-from-official-images-behind-caddy.md | Decision | "The domain and all secrets stay outside the repository, in `server/stack/.env`." | stale | They stay outside the repository. On AWS the file is on the data disk and linked there; the SES key is also in Terraform's state and Parameter Store, the domain also in the ignored input files (ADR, not annotated) |
| docs/adr/0025-own-supla-server-from-official-images-behind-caddy.md | Consequences | "The later M8 packages (backup, AWS, virtual devices, live updates)" | stale | Backup is part of the AWS package (ADR, not annotated) |
| docs/sdd/research/2026-12-24-self-hosted-supla/work-breakdown.md | Dependency order | "Every AWS resource, DNS record and account needs the engineer's yes before it is created." | contradiction | The engineer says yes to each `apply` and adds the DNS entries. Replacement servers with their system disks and the nightly snapshots follow without a further yes |
| docs/adr/0027-one-server-in-an-auto-scaling-group-repeatable-in-any-account.md | Decision | "It stops only at a disk it cannot read, or at data without a named commit." | stale | It stops at a disk with other content or with a copy of its own header, or at volumes without `release`; a failed read is repeated (ADR, not annotated) |
| docs/adr/0027-one-server-in-an-auto-scaling-group-repeatable-in-any-account.md | Decision | "Terraform makes every AWS resource, also the store of its own state and the cost label." | stale | Terraform switches no cost label on; the budget counts the setup's region (ADR, not annotated) |
| docs/sdd/plan/own-server-aws.md | Tasks, T2, Steps | "`cost_label` (false)" | contradiction | There is no input `cost_label` |
| docs/sdd/plan/own-server-aws.md | Tasks, T9, Test first and Steps | "the budget is $30, filtered by the label"; "the cost label exists only with `cost_label = true`" | contradiction | The budget is filtered by the setup's region; there is no cost label |
| docs/sdd/plan/own-server-aws.md | Tasks, T14, title and Steps | "Nightly snapshot, cost label and opening"; "`cost_label = true`." | contradiction | T14 has no such step. The new budget is applied before the opening |

`docs/roadmap.md`, `CLAUDE.md`, `server/aws/README.md` (with revision 4: Setup does not finish, and its part on an empty
disk; with revision 5: First start, Alarms and Removal), `server/stack/README.md` (its opening note and Upgrades),
`docs/development-setup.md` and `docs/sdd/pipeline-review.md` are living documents; this feature updates them.

## 12. Assumptions

- The Supla images work on arm64. They are published for it but were not run; CI shows it before anything is created.
- Ubuntu's arm64 image for AWS carries the Session Manager agent, as its documentation says for 24.04 in general.
- A new encrypted disk reads as random-looking bytes. Seen on AWS on 2026-12-29: every one of the 10,240 MiB held
  such bytes (only the first 4 KiB were zero), and `blkid` found nothing.
- Docker accepts `/var/lib/docker/volumes` as a mount of its own. The rehearsal proves it.
- The free hours of `t4g.small` apply to this account and only to the regular price. The first bill shows it; if they do
  not apply, the regular price is about $20 a month and the switch to spot is used earlier. The $30 warning would not
  show the end of the free hours, so the roadmap carries a reminder for December 2027.
- The Ubuntu image named in the launch template still exists when the group needs it. Each `apply` takes the newest one;
  if an old one is withdrawn, the new server cannot start, the alarm fires, and an `apply` repairs it.
- Almost only this setup costs money in its region. On 2026-12-30 its server and disks were the only ones in the
  account, in any region; other services of the account's other projects (§3) were not checked. The later account is
  checked for the same.
- AWS counts the setup's servers, disks, snapshots, address and mail under its region. Tax belongs to no region, so the
  warning is about $30 before tax. That the budget shows a cost is looked at some days later (§8).
- How Terraform and AWS treat a replaced server, a disk that is still attached, labels and the role's narrow rights is
  taken from their documentation and experience; the rehearsal shows it before real data is there.
- Prices are those of the research of 2026-12-24, with 20 GB of stored snapshots; spot prices and interruption rates are
  from AWS's public files of the same day and change.
