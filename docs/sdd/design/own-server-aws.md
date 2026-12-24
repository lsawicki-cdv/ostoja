# Design — own-server-aws

Status: draft
Reads: docs/sdd/psp.md, docs/roadmap.md, docs/sdd/research/2026-12-24-self-hosted-supla/research.md,
docs/sdd/research/2026-12-24-self-hosted-supla/work-breakdown.md, docs/sdd/spikes/self-hosted-supla-local-trial.md,
docs/sdd/design/own-server-stack.md, docs/adr/0025-own-supla-server-from-official-images-behind-caddy.md,
docs/adr/0006-github-actions-ci-emulator-suite-local.md

## 1. Problem

The server of `own-server-stack` runs only in tests. The engineer wants it on AWS, at a public address under an own
domain, with as much as possible described in Terraform. Supla leaves operation to the owner (research K7): its own
backup does not restore, nothing leaves the disk, and nobody is told when the server stops.

The engineer chose AWS snapshots for the backup (2026-12-24). So the package `own-server-backup` is not built on its
own; this package covers it.

## 2. Goals and non-goals

Goals:

- **G1: described in Terraform.** Every AWS resource except the store of Terraform's own state is created, changed and
  removed by Terraform. What must be done by hand is listed in one place.
- **G2: small public surface.** Only TCP 80, 443 and 2016 are open to the internet. There is no SSH port.
- **G3: server and data apart.** The server can be replaced without losing data, and Terraform cannot delete the data
  disk.
- **G4: daily backup, kept 30 days.** At most one day of data is lost. The copies outlive the server and the data disk.
- **G5: a proven restore.** A restore from a snapshot is carried out on AWS before any port is opened.
- **G6: a warning by e-mail** when a service is unhealthy or the server is gone, a disk fills up, the website's
  certificate is about to expire, the last snapshot is too old, or the month's cost passes $30.
- **G7: mail.** Supla's mail goes out through Amazon SES.
- **G8: no secret and no private name in the repository**, which is public.

Non-goals:

- Automatic deployment (a later package), registration with Supla, virtual devices, the certificate on 2016.
- Backups locked with a key that only the engineer holds, or kept outside the AWS account. The engineer chose snapshots
  knowing this.
- A second server or a second data centre: while AWS repairs or restarts the server, it is down.

## 3. Constraints

- The engineer's choices, 2026-12-24: EC2 with 2 GB of memory, daily snapshots kept 30 days, a separate data disk, no
  open login port, Amazon SES, a warning at $30 a month, an existing AWS account that also holds other things, and a
  domain whose DNS zone is in Route 53 of another account.
- The stack is `server/stack/` as it is (ADR-0025). It needs Docker with the compose plugin.
- Region `eu-north-1`, as in the earlier AWS task; it is also the cheaper of the two priced.
- SES starts restricted: it sends only to confirmed addresses, 200 mails a day. That is enough for one owner.
- SES's SMTP access needs a long-lived key of an IAM user; a server role cannot be used for it.
- Every creation of an AWS resource or DNS entry needs the engineer's yes at that moment.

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

Processor:

| Option | For | Against |
| --- | --- | --- |
| **A. `t4g.small`, arm64 (chosen)** | About $20 a month; AWS announces 750 free hours a month until the end of 2027 | The stack was tried on x86_64 only, so CI tests arm64 first (§8) |
| B. `t3.small`, x86_64 | As tested so far | About $23 a month, no free trial |

## 5. Chosen design

### 5.1 Files

All under `server/aws/`:

| File | Holds |
| --- | --- |
| `*.tf`, `.terraform.lock.hcl` | The resources of §5.2; providers pinned |
| `terraform.tfvars.example`, `backend.hcl.example` | Every input with a placeholder; the real files are ignored by git |
| `tests/` | `terraform test` files with a mocked provider (§8) |
| `host/setup.sh` | Prepares the server at its first start (§5.3) |
| `host/update.sh` | Brings the server to a given commit of this repository |
| `host/watch.py` with its unit file, timer and test | Reports the server's state every 5 minutes (§5.6) |
| `README.md` | First start, access, update, restore, removal, and the list of manual steps |

### 5.2 Resources

- **Network:** an own VPC with one public subnet, so nothing is shared with the rest of the account. IPv4 only (the
  sign-in lock does not count IPv6). A fixed public address (Elastic IP).
- **Firewall:** incoming TCP 80, 443 and 2016 from anywhere, only when the input `public` is true. It is false at
  first (§5.7).
- **Server:** `t4g.small` with Ubuntu 24.04, a 20 GB encrypted system disk, protection against termination, CPU credits
  in `standard` mode so that load cannot add cost, and AWS's automatic recovery, which is on by default. The metadata
  service requires tokens and answers the host only, not containers. A newer base image does not replace a running
  server.
- **Data disk:** 10 GB, encrypted, `prevent_destroy`.
- **Backup:** a Data Lifecycle Manager policy that takes a snapshot of the data disk every night and deletes it after
  30 days.
- **DNS:** a zone for the server's domain with one `A` record and SES's records. The parent zone, in the other account,
  gets one `NS` entry by hand.
- **Mail:** the domain and the owner's address as SES identities; an IAM user that may only send mail from the domain.
  Its SMTP settings go to a Parameter Store entry (encrypted), which the server reads.
- **Warnings:** an SNS topic with the owner's address, the alarms of §5.6, and a $30 budget that also warns on the
  forecast. The budget counts only resources labelled `Project = ostoja`.
- **Server role:** Session Manager, the one Parameter Store entry, writing the metrics of one namespace, and listing
  snapshots. AWS's ready-made Session Manager policy is not used, because it also lets the server read every parameter
  in the account.

### 5.3 First start of a server

`setup.sh` runs once, from the server's user data, and is safe to run again:

1. Waits for the data disk. It creates a file system only when the disk is completely blank; anything unreadable stops
   the script.
2. Mounts the disk by its label at `/srv/ostoja` and mounts its `volumes/` directory at `/var/lib/docker/volumes`.
   Docker does not start without that mount, so it can never run on empty volumes by accident.
3. Installs Docker and the compose plugin from Ubuntu, and turns on Ubuntu's automatic security updates with a restart
   at 03:30 UTC when one is needed.
4. Fetches this repository at the commit given as input into `/opt/ostoja`.
5. Creates `/srv/ostoja/.env` with `new-env.sh` when there is none, adds the mail settings, and links it into
   `server/stack/`. The database passwords and the application secret are made on the server and never leave its disk
   and snapshots.
6. Starts the stack and the watch timer.

So the data disk holds everything that cannot be made again: all volumes and `.env`.

### 5.4 Access

`aws ssm start-session` or the browser console, with the engineer's AWS sign-in. No key pair is created. The account on
the server is created as `server/stack/README.md` says.

### 5.5 Update and restore

- **Update:** take a snapshot by hand, then run `update.sh <commit>` in a session. It checks out the commit and starts
  the stack with `--force-recreate --wait`. Going back after a failed database migration is a restore of that snapshot
  with the old commit.
- **Restore:** the old data disk is taken out of Terraform's state, not deleted. The input `data_snapshot_id` names the
  snapshot; Terraform makes a new disk from it and attaches it in place of the old one, with the server stopped. After
  the start the stack comes up on the restored data. The engineer deletes the old disk later.
- **Server lost, disk intact:** Terraform makes a new server and attaches the existing disk.

### 5.6 Watch

`watch.py` runs every 5 minutes and writes four values to CloudWatch:

| Value | Alarm |
| --- | --- |
| Services that are not running or unhealthy | Above 0 for 15 minutes, or no value at all (the server is gone) |
| Fullest disk, in percent | Above 80 |
| Days left on the certificate, read over https at the public name | Below 14, or no value for a day; exists only when `public` is true |
| Age of the newest finished snapshot, in hours | Above 30 |

A changed state sends one e-mail, also when it is good again. Four values and four alarms stay within CloudWatch's free
allowance (10 each). The watch does not repair anything.

### 5.7 Order of the first start

1. By hand: the state bucket (private, versioned, encrypted), the two private input files.
2. `terraform apply` with `public = false`. The engineer clicks the two confirmation links (SES and SNS).
3. The engineer adds the `NS` entry in the other account.
4. In a session: the stack is healthy; a made-up account is created.
5. Restore rehearsal: snapshot, a change after the snapshot, restore (§5.5). The account is there and the later change
   is not. The made-up account is then removed.
6. `public = true`: Caddy gets the certificate. The real account is created.

The engineer says yes to each `apply` after seeing its plan.

### 5.8 Errors

| Case | Behaviour |
| --- | --- |
| Setup fails | The watch never reports, so the first alarm fires; the log is in the session (`cloud-init`) |
| Snapshot taken while the database writes | It holds the state of one moment, as after a power cut; InnoDB repairs this at start. All data is on one disk, so the volumes match each other |
| Data disk missing at boot | Docker does not start; alarm; the session still works |
| A nightly snapshot fails | Alarm after 30 hours |
| SES refuses a mail | As in `own-server-stack` §5.7 |
| The server's hardware fails | AWS moves it to other hardware by itself; alarm meanwhile |

ADRs: [ADR-0026](../../adr/0026-own-server-on-ec2-with-snapshot-backup-in-terraform.md) (proposed).

Diagrams (sources: the `.puml` files beside them):

![AWS resources](../diagrams/own-server-aws/containers.svg)

![Restore](../diagrams/own-server-aws/restore.svg)

## 6. Architecture

The project follows approach B (Clean Architecture). This feature adds infrastructure code and three small host
programs under `server/aws/`, outside every app layer: no use cases, entities or ports. In `watch.py`, reading
(Docker, disk, certificate, AWS) is separate from deciding the values, so the decisions are tested without AWS.
Nothing in `apps/` or `packages/` changes.

## 7. Security-relevant surface

- **Inputs from the internet:** 80, 443 and 2016, as in `own-server-stack` §7, now really public.
- **Administration:** whoever can sign in to the AWS account with enough rights controls the server, the disk and all
  snapshots. The account's sign-in protection is the server's protection.
- **Trust boundaries:** internet to server; server role to the AWS account (narrow rights, §5.2); containers to the
  metadata service (blocked); GitHub to server (a fixed commit, fetched only on the engineer's command).
- **Secrets:**
  - On the data disk and in every snapshot: `.env`, private keys, the account data. Encrypted by AWS with the account's
    standard key.
  - In Terraform's state and Parameter Store: the SES key, which can only send mail from the domain. The state bucket is
    private and encrypted.
  - In ignored files on the engineer's computer: domain, owner's address, bucket name.
- **Deleting:** someone with the account's rights can delete server, disk and snapshots together. No copy exists
  elsewhere (non-goal).
- **PSP:** its data table is still empty. From this feature on, real account data, home history and access tokens are
  stored on AWS in Sweden. The Tech Lead records it.

## 8. Testing approach

| Check | Where | Proves |
| --- | --- | --- |
| `terraform fmt -check`, `validate`, and `terraform test` with a mocked provider: exact ports for `public` true and false, no SSH, encryption, `prevent_destroy`'s disk apart from the server, 30 days, the role's rights, labels | `just server-aws-check`, CI; no AWS access | G1 to G4, G6 |
| `watch.py`: unit tests of every value, including missing and odd input | the same | G6 |
| `setup.sh`: the decision to create a file system, on image files: blank, labelled, foreign and damaged | the same | G3 |
| `just server-test` on an arm64 runner, beside the existing one | CI | The stack on the server's processor |
| Restore rehearsal, replacing the server while keeping the disk, a stopped service raises the alarm and the mail, a password reset mail arrives, open ports seen from outside | On AWS, by hand with a checklist, before use | G2, G3, G5, G6, G7 |

The results on AWS are recorded in `docs/sdd/evidence/own-server-aws/` without names or addresses.

## 9. Open questions

- Is the AWS account part of an organisation? Then only its main account can switch on cost by label, which the $30
  warning needs. If it cannot be switched on, the budget covers the whole account and its limit is agreed again. The
  engineer answers this before the first `apply`.

## 10. Behaviour changes and consequences

- CI: a push that changes the server's files now runs the server test twice, on x86_64 and on arm64, and the Terraform
  checks. The runs are parallel, so the wait stays about the same; there are more results to look at.
- Development machine: `just server-aws-check` needs Terraform and Python 3. No existing recipe changes.
- Once it runs: a restart of a few minutes at 03:30 UTC when a security update needs one. Devices and apps reconnect by
  themselves; a schedule due in those minutes may be missed.

The app, the fake cloud, the web proxy and `server/stack/` behave as before.

## 11. Effect on existing specs

| Artifact | Section | Statement | Kind | What holds now |
| --- | --- | --- | --- | --- |
| docs/sdd/research/2026-12-24-self-hosted-supla/work-breakdown.md | Table and Dependency order | `own-server-backup` as a package of its own, "proved locally"; `own-server-aws` on "Lightsail", after `own-server-backup` | contradiction | Five packages: the backup is part of `own-server-aws`, as daily EC2 snapshots kept 30 days, and its restore is proved on AWS before the ports open; the host is EC2 |
| docs/sdd/design/own-server-stack.md | 2 Goals and non-goals | "backup and restore (`own-server-backup`)" | stale | Backup and restore are part of `own-server-aws` |
| docs/sdd/design/own-server-stack.md | 5.2 Services | "Named volumes let `own-server-backup` find them by name." | stale | The snapshots hold all volumes of the data disk; nothing looks them up by name |
| docs/sdd/design/own-server-stack.md | 5.6 Commands and CI | "`.github/workflows/server.yml` runs both on a push" | stale | The workflow also runs the test on arm64 and `just server-aws-check` |
| docs/adr/0025-own-supla-server-from-official-images-behind-caddy.md | Consequences | "The later M8 packages (backup, AWS, virtual devices, live updates)" | stale | Backup is part of the AWS package (ADR, not annotated) |

`docs/roadmap.md`, `CLAUDE.md`, `server/stack/README.md` (Upgrades), `docs/development-setup.md` and
`docs/sdd/pipeline-review.md` are living documents; this feature updates them.

## 12. Assumptions

- The Supla images work on arm64. They are published for it but were not run; CI shows it before anything is created.
- Ubuntu's arm64 image for AWS carries the Session Manager agent, as its documentation says for 24.04 in general.
- Docker accepts `/var/lib/docker/volumes` as a mount of its own. The rehearsal proves it.
- The free hours of `t4g.small` apply to this account. If not, the cost is about $20 a month.
- Prices are those of the research of 2026-12-24, with 20 GB of stored snapshots.
