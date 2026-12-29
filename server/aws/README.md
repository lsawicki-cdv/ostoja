# Own server on AWS

Terraform for the server of [`server/stack/`](../stack/README.md) on AWS
([design](../../docs/sdd/design/own-server-aws.md),
[ADR-0027](../../docs/adr/0027-one-server-in-an-auto-scaling-group-repeatable-in-any-account.md)). One server, a data
disk that holds everything (accounts, `.env`, the file `release` with the version in use), a snapshot each night kept 30
days, and warnings by e-mail. The server is never repaired or moved back: it is replaced.

[First start](#first-start) · [Restore](#restore) · [Access](#access) · [Alarms](#alarms) ·
[Setup does not finish](#setup-does-not-finish) · [Update](#update) · [Replace](#replace-the-server) ·
[Mail key](#new-mail-key) · [Accounts](#accounts) · [Pause](#pause) · [Spot](#spot) ·
[Another account](#another-account) · [Removal](#removal)

## Before anything

Turn on two-step sign-in for the AWS account you use **and its root login**, and the same for the account that holds the
domain's DNS zone. Whoever signs in to the first has the server and every backup; whoever controls the zone can take
over the server's name and read passwords.

On your computer you need Terraform 1.16, the AWS CLI, and a sign-in to the AWS account that both use. In every new
terminal, anywhere in the repository:

```bash
cd "$(git rev-parse --show-toplevel)/server/aws"
export AWS_REGION=eu-north-1        # the region of terraform.tfvars
aws sts get-caller-identity         # check that this is the account you mean
```

Commands run there unless a step says "in a session" (on the server, see [Access](#access)).

- Answer `yes` to an `apply` only after reading its plan.
- `terraform apply` puts the files of `host/` **of your checkout** into the setup of new servers: apply from a clean,
  current checkout.
- **After any apply whose plan changes `aws_launch_template.server`, [replace the server](#replace-the-server)** at a
  quiet moment. The running server does not change by itself, and the new setup must not be tried first by a failure.
- `terraform.tfvars`, `backend.hcl`, state files and saved plans hold private values and are ignored by git. A saved
  plan also holds the mail password: if you save one, name it `tfplan` and delete it after use. Do not print the state.
- `terraform state rm` also writes a copy of the whole state, the mail password included, into the current directory
  (`terraform.tfstate.<time>.backup`). The steps below delete it at once.

## First start

### 1. The bucket for the state

```bash
cd state
cp terraform.tfvars.example terraform.tfvars    # set bucket: a name nobody else on AWS has
terraform init
terraform apply                                 # 4 to add
cd ..
```

Keep `state/terraform.tfstate`. If it is lost, the bucket has to be imported again.

### 2. The server, closed

```bash
cp terraform.tfvars.example terraform.tfvars    # set domain, owner_email, first_commit; leave public = false
cp backend.hcl.example backend.hcl              # set the same bucket and region
aws ec2 get-ebs-default-kms-key-id              # must answer alias/aws/ebs
```

Another key: stop. The server's rights do not cover a key of your own, so it could not attach its disk.

`first_commit` is the full id of a commit that is pushed to GitHub and holds `server/aws/`; `git rev-parse origin/main`
after `git fetch` prints the newest one of `main`. New servers download the version in use from GitHub, so never remove
it there.

```bash
terraform init -backend-config=backend.hcl
terraform apply                                 # 0 to destroy
terraform output dns_entries
```

Then:

1. **Compare the three `CNAME` entries with SES's own page** (SES console, the domain under Identities, DKIM records).
   If they differ, use SES's.
2. Add the four entries to the domain's zone: the `A` entry and the `CNAME`s. No `AAAA` entry. In a
   [move to another account](#another-account), add only the `CNAME`s now.
3. Click the link in both e-mails to `owner_email`: SES's and SNS's. **No warning arrives before SNS's link is
   clicked.**

The DNS part is confirmed (it can take a while) when this prints `SUCCESS`, and the warnings when the second command
prints an ARN and not `PendingConfirmation`:

```bash
aws sesv2 get-email-identity --email-identity supla.example.org --query 'DkimAttributes.[Status]' --output text   # your domain
aws sns list-subscriptions --query "Subscriptions[?Protocol=='email'].SubscriptionArn" --output text
```

### 3. Check the server

Open a session on the server ([Access](#access)). Setup takes long, because the server starts with no CPU credits. In
the session:

```bash
sudo journalctl -u ostoja-setup -f                              # Ctrl-C stops following, not setup
systemctl show ostoja-setup -p ActiveState -p ExecMainStatus    # done: inactive and 0
```

Done is `ActiveState=inactive` with `ExecMainStatus=0`. `activating` means it is running or about to repeat. Anything
else after a long time: [Setup does not finish](#setup-does-not-finish). A problem alarm can arrive before the first
start is finished.

```bash
cd /opt/ostoja/server/stack
sudo docker compose ps          # caddy, supla-cloud, supla-db, supla-server: running, three of them healthy
lsblk -o NAME,SIZE,MOUNTPOINTS  # one 20G disk for /, the 10G disk at /srv/ostoja; loop lines are Ubuntu's snaps
```

`caddy` has no health check, and while the ports are closed it cannot get a certificate. A `supla-server` that is
unhealthy long after the others: `sudo docker compose restart supla-server`.

On your computer, the disk must be encrypted (`True` for both), and after some minutes the newest `Problems` value
must be `0.0`:

```bash
aws ec2 describe-volumes --filters Name=tag:Project,Values=ostoja Name=status,Values=in-use \
  --query 'Volumes[].[Size,Encrypted]' --output text
aws cloudwatch get-metric-statistics --namespace Ostoja --metric-name Problems --statistics Maximum --period 300 \
  --start-time "$(date -u -d '-30 min' +%FT%TZ)" --end-time "$(date -u +%FT%TZ)" \
  --query 'sort_by(Datapoints,&Timestamp)[].[Timestamp,Maximum]' --output text
```

In the session, make the first made-up account under your `owner_email` address (SES, while it is restricted, sends
only there), with a made-up password at the prompt. Then ask for a password reset mail:

```bash
sudo docker compose exec -u www-data supla-cloud php bin/console supla:user:create you@example.org
sudo docker compose exec supla-cloud curl -s -o /dev/null -w '%{http_code}\n' -X POST \
  -H 'X-Forwarded-Proto: https' -H 'Content-Type: application/json' \
  -d '{"email":"you@example.org"}' http://127.0.0.1/api/forgotten-password      # 200, and the mail arrives
```

No mail: [New mail key](#new-mail-key) has a test that shows the error. SES's refusals are not reported anywhere else.

### 4. Rehearse a restore

On your computer, take a snapshot:

```bash
VOL=$(aws ec2 describe-volumes --filters Name=tag:Backup,Values=ostoja --query 'Volumes[].VolumeId' --output text)
SNAP=$(aws ec2 create-snapshot --volume-id "$VOL" --description 'ostoja rehearsal' \
  --tag-specifications 'ResourceType=snapshot,Tags=[{Key=Project,Value=ostoja}]' --query SnapshotId --output text)
aws ec2 wait snapshot-completed --snapshot-ids "$SNAP"     # if it gives up, run it again
echo "$SNAP"
```

In a session, make a second account:

```bash
cd /opt/ostoja/server/stack
sudo docker compose exec -u www-data supla-cloud php bin/console supla:user:create second@example.org
```

Now do [Restore](#restore) with this snapshot. Afterwards, in a session in `/opt/ostoja/server/stack`, the first account
is there and the second is not. The snapshot goes with the old disk's in step 6 of Restore.

```bash
sudo docker compose exec -u www-data supla-cloud php bin/console supla:user:info you@example.org
sudo docker compose exec -u www-data supla-cloud php bin/console supla:user:info second@example.org   # does not exist
```

### 5. The next day

The policy takes its snapshot around 01:00 UTC. It must be listed, and the policy `ENABLED`, not `ERROR`:

```bash
VOL=$(aws ec2 describe-volumes --filters Name=tag:Backup,Values=ostoja --query 'Volumes[].VolumeId' --output text)
aws ec2 describe-snapshots --owner-ids self --filters Name=volume-id,Values="$VOL" \
  --query 'sort_by(Snapshots,&StartTime)[].[SnapshotId,StartTime,State,Description]' --output table
aws dlm get-lifecycle-policies --query 'Policies[].[PolicyId,State]' --output text
```

Then set `cost_label = true` and `terraform apply` (1 to add). Until then the budget counts nothing. If AWS does not
know the label yet, apply again a day later. An account inside an organisation cannot switch it on.

### 6. Open

Set `public = true` and `terraform apply`: three incoming rules and the certificate alarm are added. Then in a session,
because Caddy's earlier attempts failed and it now waits long:

```bash
cd /opt/ostoja/server/stack && sudo docker compose restart caddy
```

The certificate alarm may send one e-mail before the certificate is there. Then check from **outside** AWS, with your
own domain:

```bash
curl -s -o /dev/null -w '%{http_code}\n' https://supla.example.org/api/server-info    # 200, certificate accepted
```

Only TCP 80, 443 and 2016 may answer. From outside, try every port (about a quarter of an hour):

```bash
seq 65535 | xargs -P 200 -I{} sh -c 'nc -z -w 2 supla.example.org {} && echo {}' | sort -n    # 80, 443, 2016 only
```

Enter three wrong passwords on the website for a made-up account: that locks your own address, and the account still
signs in from another network.

### 7. The real account

In a session, remove the made-up accounts (the command shows each one and asks `[y/N]`):

```bash
cd /opt/ostoja/server/stack
sudo docker compose exec -u www-data supla-cloud php bin/console supla:user:delete you@example.org
sudo docker compose exec -u www-data supla-cloud php bin/console supla:user:delete second@example.org   # if it is there
```

For the real account, use an address that SES may send to: while SES is restricted, a password reset mail reaches only
confirmed addresses, such as `owner_email`.

Make a random password of 32 characters in your password manager: port 2016 has no lock on wrong passwords, so only a
long random password stops guessing. Create the real account and paste the password at the prompt, never into the
command:

```bash
sudo docker compose exec -u www-data supla-cloud php bin/console supla:user:create you@example.org
```

Then close **both** registration windows on the website, the one for devices and the one for client apps (open for a
week by default; while open, an unknown device or app gets in with the account's e-mail address alone). Turn on two-step
sign-in on that mailbox: whoever reads it can reset the password.

After day 31, look once that the oldest nightly snapshot is gone and the policy is not in `ERROR` (the commands of
step 5).

## Restore

Use this to go back to a snapshot, also after a failed update. It works when the old server cannot be reached.
Everything saved after the snapshot is gone. The new server runs the version that the snapshot's `release` names. Keep
one terminal for steps 1 to 5, prepared as in [Before anything](#before-anything).

**1. Choose the snapshot.** State `completed`; after a failed update, the one you took before it.

```bash
OLD=$(aws ec2 describe-volumes --filters Name=tag:Backup,Values=ostoja --query 'Volumes[].VolumeId' --output text)
echo "$OLD"             # exactly one id, the disk in use now; write it down
aws ec2 describe-snapshots --owner-ids self --filters Name=volume-id,Values="$OLD" \
  --query 'sort_by(Snapshots,&StartTime)[].[SnapshotId,StartTime,State,Description]' --output table
```

After an earlier restore, the snapshots of older disks are not in this list. All of this setup's, each with its disk:

```bash
aws ec2 describe-snapshots --owner-ids self --filters Name=tag:Project,Values=ostoja \
  --query 'sort_by(Snapshots,&StartTime)[].[SnapshotId,VolumeId,StartTime,State,Description]' --output table
```

**2. Remove the server.** Set `running = false` in `terraform.tfvars`, then `terraform apply` (0 to destroy). Wait until
the old disk is free:

```bash
aws ec2 describe-volumes --volume-ids "$OLD" --query 'Volumes[].State' --output text     # available
```

Meanwhile the group has no server, the fixed address stays yours and the DNS entry stays right. An e-mail tells of the
removal at once, and the problem alarm follows: both are expected.

**3. Take the old disk out of Terraform and of the backup.** This does not delete it.

```bash
terraform state rm aws_ebs_volume.data
rm -f terraform.tfstate.*.backup        # the copy of the state, with the mail password
aws ec2 delete-tags --resources "$OLD" --tags Key=Backup        # changes: removes the backup label
```

**4. New disk from the snapshot, new server.** In `terraform.tfvars` set `data_snapshot_id = "snap-..."` (your choice)
and `running = true`, then:

```bash
terraform apply
```

**Read the plan before `yes`.**

- It must say `aws_ebs_volume.data will be created`, with `snapshot_id` set to **your** snapshot.
- The group, the launch template and the server's role policy are updated in place.
- **Answer `no`** if no data disk is created (Terraform would start a server on the old data: repeat step 3), if the
  `snapshot_id` is another one, or if anything is to be destroyed or replaced.

**5. Check.** Setup runs on the new server and takes long. Open a session ([Access](#access)).

In the session:

```bash
sudo journalctl -u ostoja-setup -f                  # Ctrl-C stops following, not setup
systemctl show ostoja-setup -p ActiveState -p ExecMainStatus    # done: inactive and 0
sudo cat /srv/ostoja/release                        # the commit of the snapshot's time
cd /opt/ostoja/server/stack && sudo docker compose ps    # four running, supla-cloud, supla-db, supla-server healthy
```

If setup does not finish, see [Setup does not finish](#setup-does-not-finish).

If the snapshot is from before you closed the registration windows, close them again. `data_snapshot_id` may stay in the
file; it counts only when a disk is created.

**6. Later, when the restored server has proved itself and has a nightly snapshot of its own.** The old disk still costs
money, and **the policy no longer deletes the old disk's snapshots**, about 30 of them. Delete them and the disk, both
for good. In a terminal prepared as in [Before anything](#before-anything), put in the old disk's id that you wrote down
in step 1. This lists what will go, and only for a free disk that is not the one in use:

```bash
OLD=vol-...             # the old disk
old_disk_is_free() {
  [[ $OLD =~ ^vol-[0-9a-f]{8,}$ ]] && [ "$(aws ec2 describe-volumes --volume-ids "$OLD" --output text \
    --query "Volumes[].[State, Tags[?Key=='Project'] | [0].Value, Tags[?Key=='Backup'] | [0].Value]")" \
    = $'available\tostoja\tNone' ]
}
if old_disk_is_free; then
  aws ec2 describe-snapshots --owner-ids self --filters Name=volume-id,Values="$OLD" \
    --query 'sort_by(Snapshots,&StartTime)[].[SnapshotId,StartTime,Description]' --output table
else
  echo "Stop: '$OLD' is not a free old disk of this setup."
fi
```

Read the list. Then, in the same terminal:

```bash
if old_disk_is_free && SNAPS=$(aws ec2 describe-snapshots --owner-ids self --filters Name=volume-id,Values="$OLD" \
  --query 'Snapshots[].SnapshotId' --output text); then
  KEPT=
  for SNAP in $SNAPS; do aws ec2 delete-snapshot --snapshot-id "$SNAP" || KEPT=yes; done
  [ -n "$KEPT" ] || aws ec2 delete-volume --volume-id "$OLD"     # the disk stays while a snapshot is left
else
  echo "Nothing was deleted."
fi
```

If a snapshot could not be deleted, fix the cause and run the second block again.

## Access

There is no SSH. Use Session Manager, in the browser (EC2 console, the running instance, Connect, Session Manager) or,
with the Session Manager plugin installed:

```bash
ID=$(aws ec2 describe-instances --filters Name=tag:Project,Values=ostoja Name=instance-state-name,Values=running \
  --query 'Reservations[].Instances[].InstanceId' --output text)
aws ssm start-session --target "$ID"
```

You are `ssm-user`, with `sudo`. A new server takes some minutes to appear. An idle session ends after 20 minutes.
Run compose commands in `/opt/ostoja/server/stack`.

A container stopped by hand stays stopped only until the server starts again, also at its 03:30 UTC restart for
security updates: every start of the server starts all four.

## Alarms

```bash
aws cloudwatch describe-alarms --alarm-name-prefix ostoja- \
  --query 'MetricAlarms[].[AlarmName,StateValue]' --output table
aws autoscaling describe-scaling-activities --auto-scaling-group-name ostoja-server --max-items 5 \
  --query 'Activities[].[StartTime,StatusCode,Description]' --output table
```

| E-mail | Means | Do first |
| --- | --- | --- |
| `ostoja-problems` | A service is not running or not healthy, the disk or snapshot reading failed, or no value arrives: server gone, setup not finished, or watch not running | Is there a server (commands above)? In a session: `sudo docker compose ps`, then `logs <service>`; `journalctl -u ostoja-setup` and `-u ostoja-watch` (with `sudo`) |
| `ostoja-disk` | The system disk or the data disk is over 80% full | `df -h / /srv/ostoja`. System disk: `sudo docker image prune -a` removes unused images. Data disk: find what grows with `sudo sh -c 'du -sh /srv/ostoja/volumes/*'`; a bigger disk is a change of `size` in `data.tf` and its test, an apply, and `sudo resize2fs "$(findmnt -no SOURCE /srv/ostoja)"` |
| `ostoja-certificate` | The website's certificate has less than 14 days, or cannot be read (only when `public = true`) | `sudo docker compose logs caddy`; check the `A` entry; `sudo docker compose restart caddy` |
| `ostoja-snapshot` | The newest finished snapshot of the data disk is over 30 hours old | The policy's state and the list ([step 5](#5-the-next-day)); take a snapshot by hand ([Update](#update)) |
| Auto Scaling launch or termination | The group started or removed a server | Expected after your own action or a failure. Again and again: set `running = false`, apply, and find the cause |
| Budget `ostoja` | The month's cost, or its forecast, is over $30 (AWS credits not counted) | Look at the group's activities and the bill; `running = false` stops the server |

For a stopped or unhealthy service: `sudo docker compose start <service>`, or `restart <service>`. A device server that
gave up during a slow first start: `sudo docker compose restart supla-server`.

What to expect:

- A lost server raises the alarm after about 25 minutes; the group's e-mail comes at once. A new server comes by itself.
- A slow replacement can send a problem warning or a false certificate warning, followed by an all-clear.
- All-clear e-mails also arrive when values return or arrive for the first time.
- A snapshot taken by hand hides a failing nightly policy for 30 hours.
- Nothing checks the server from outside, and mail that SES refuses is not reported.

## Setup does not finish

Setup repeats every minute until it succeeds, so a download site that is down needs nothing. Read why in a session:

```bash
sudo journalctl -u ostoja-setup -n 50
```

- A commit that cannot be fetched at the very first start: correct `first_commit`, apply, replace the server.
- `there are volumes but no /srv/ostoja/release` (ends with status 65): do not touch the disk; [restore](#restore).
- `the data disk holds something else` (status 65): `blkid` knows what is on the disk, and it is not the server's own
  file system; [restore](#restore).
- `the data disk holds a copy of an ostoja file system's header` (status 65): `blkid` finds nothing, but somewhere on
  the disk is a header of the server's own file system, which may be damaged; [restore](#restore), except in the one
  case below.
- `the data disk cannot be read` (repeated, so the alarm fires): a read failed, and nothing was written. If it does not
  pass, [restore](#restore).

### An empty disk left by a cut first start

If the server died while setup made the file system on a **new** disk, the next run makes it again when no header was
written yet. When a copy was written already, setup says `the data disk holds a copy of an ostoja file system's header`,
and Terraform will not replace the disk (`prevent_destroy`).

**This is only for a server whose setup has not finished a single time.** The copy may be real data: a damaged file
system that lost its start gives the same message. All of this must be true; if one is not, do not wipe,
[restore](#restore):

- It is your first start: the disk was made by your first `apply` (`CreateTime` below), with `data_snapshot_id = null`.
- Nobody ever signed in on the server's website, and no account was ever made.
- The disk has no snapshot. Only a failed first start that stood over 01:00 UTC may have one, from after the failure.

On your computer:

```bash
VOL=$(aws ec2 describe-volumes --filters Name=tag:Backup,Values=ostoja --query 'Volumes[].VolumeId' --output text)
aws ec2 describe-volumes --volume-ids "$VOL" --query 'Volumes[].CreateTime' --output text
aws ec2 describe-snapshots --owner-ids self --filters Name=volume-id,Values="$VOL" \
  --query 'Snapshots[].[SnapshotId,StartTime]' --output text
```

Then in a session, look at the disk:

```bash
. /etc/ostoja/server.env
DISK=/dev/disk/by-id/nvme-Amazon_Elastic_Block_Store_$(echo "$DATA_VOLUME_ID" | tr -d -)
findmnt /srv/ostoja          # must print nothing
sudo blkid -p "$DISK"        # must print nothing
```

Only if both printed nothing and the list above holds, wipe it, in the same session. The command checks the disk once
more:

```bash
if [ -n "$DATA_VOLUME_ID" ] && [ -b "$DISK" ] && ! findmnt /srv/ostoja && ! findmnt --source "$DISK" &&
  { sudo blkid -p "$DISK"; [ $? -eq 2 ]; }      # 2: blkid knows nothing on it
then
  sudo dd if=/dev/zero of="$DISK" bs=4M count=2560 status=progress &&    # destroys the 10 GB disk's content
    sudo systemctl start --no-block ostoja-setup
else
  echo "Nothing was wiped."
fi
```

## Update

First pin and test the new version ([Upgrades](../stack/README.md#upgrades)) and push it. A new required setting must
be added to `/srv/ostoja/.env` first, else the update stops at the download. Versions from before `server/aws/` are
refused.

Take a snapshot, on your computer; it is the only way back:

```bash
VOL=$(aws ec2 describe-volumes --filters Name=tag:Backup,Values=ostoja --query 'Volumes[].VolumeId' --output text)
SNAP=$(aws ec2 create-snapshot --volume-id "$VOL" --description 'ostoja before update' \
  --tag-specifications 'ResourceType=snapshot,Tags=[{Key=Project,Value=ostoja}]' --query SnapshotId --output text)
aws ec2 wait snapshot-completed --snapshot-ids "$SNAP"     # if it gives up, run it again
echo "$SNAP"
```

Then in a session, with the full 40-digit commit id. It runs apart from the session, so it goes on if the session ends:

```bash
sudo systemd-run --unit=ostoja-update --collect --setenv=HOME=/root \
  /opt/ostoja/server/aws/host/update.sh <commit>
sudo journalctl -u ostoja-update -f
```

It ends with `update.sh: the server runs <commit>`, after up to about 15 minutes plus the download. The stack is down
for a part of that. If it failed or was cut off:

- `nothing was changed`: fix the cause and run it again.
- Cut off, or the checkout or the watch failed: run the same commit again.
- `the stack did not turn healthy`: [restore](#restore) the snapshot. **Never run `update.sh` with an older commit:**
  the database may already be migrated, and only a restore goes back.

An update changes the running version only. Changes of `host/setup.sh`, `host/claim.py` or
`host/ostoja-setup.service` reach a server only through `terraform apply` and a new server.

When the update has proved itself, delete the snapshot; the 30-day rule does not cover it:

```bash
aws ec2 delete-snapshot --snapshot-id snap-...
```

## Replace the server

The new server gets the same disk, address and version. It is down up to about 30 minutes.

```bash
ID=$(aws ec2 describe-instances --filters Name=tag:Project,Values=ostoja Name=instance-state-name,Values=running \
  --query 'Reservations[].Instances[].InstanceId' --output text)
aws autoscaling terminate-instance-in-auto-scaling-group --instance-id "$ID" \
  --no-should-decrement-desired-capacity        # changes: removes this server, the group makes a new one
```

Then check it as in [step 3](#3-check-the-server).

## New mail key

If the mail password may have leaked, or to change it. The old key stops working at the apply, so no mail leaves until
setup has run.

```bash
terraform apply -replace=aws_iam_access_key.mail     # a new key; the server's mail setting changes
```

Then in a session:

```bash
sudo systemctl start ostoja-setup
```

This runs the whole setup again: it installs newer Ubuntu packages if there are any (a new Docker restarts all
containers), writes the mail settings, makes `supla-cloud` anew (website down for about a minute) and starts every
container, also one you stopped. Then test; the command asks for the recipient and shows SES's error:

```bash
cd /opt/ostoja/server/stack
sudo docker compose exec -u www-data supla-cloud php bin/console supla:debug:mailer
```

## Accounts

In a session, in `/opt/ostoja/server/stack`. Remove an account with all its data (it cannot be undone except by a
restore):

```bash
sudo docker compose exec -u www-data supla-cloud php bin/console supla:user:delete you@example.org
```

It shows the account and the number of its devices and channels, then asks
`Are you absolutely sure you want to delete this account along with its data? [y/N]`. Enter alone cancels.

Create one as in [step 7](#7-the-real-account), which also says what to do after it.

## Pause

Set `running = false` and `terraform apply`; `running = true` brings the server back. The disk, the address and the
snapshots stay and still cost money. The problem alarm fires once, as expected.

## Spot

A spot server is cheaper, and AWS may take it back at any time. Set `spot = true` (or `false` to return), `terraform
apply`, then [replace the server](#replace-the-server); the data stays. If AWS took a spot server back and has none to
give for too long, apply `spot = false`: the group then starts a regular server on the same disk.

## Another account

No data moves: the new setup starts empty. The old one keeps running until the end.

1. Do [Before anything](#before-anything) for the new account. Use a **second clone** of the repository, so that the old
   setup's files and state stay as they are.
2. In it, do the [first start](#first-start) steps 1 to 5 with new input files and a new bucket name. Add only SES's
   `CNAME` entries, beside the old ones; leave the `A` entry.
3. Point the `A` entry (lifetime 5 minutes) to the new address, wait ten minutes, then open the new setup
   ([step 6](#6-open)) and create the accounts ([step 7](#7-the-real-account)).
4. Remove the old setup (below), from the old clone, signed in to the old account. The `A` entry stays: it points to the
   new server, so step 1 of Removal is already done. Keep the new account's `CNAME`s.

## Removal

In this order:

1. **Delete the `A` entry or point it elsewhere, then wait ten minutes.** AWS gives a released address to someone else,
   who could otherwise answer under your domain and get a certificate for it.
2. Take what must survive `destroy` out of the state. The cost label stays on, because removing it would switch it off
   for the whole account:

   ```bash
   terraform state list        # the label is listed only if cost_label was true
   terraform state rm aws_ebs_volume.data 'aws_ce_cost_allocation_tag.project[0]'
   rm -f terraform.tfstate.*.backup    # the copy of the state, with the mail password
   ```

   Without the label in the list, give only `aws_ebs_volume.data`.
3. Destroy the rest. The data disk must not be in the plan:

   ```bash
   terraform destroy
   ```

4. By hand, on purpose, what is left. This deletes all data and all backups for good:

   ```bash
   aws ec2 describe-volumes --filters Name=tag:Project,Values=ostoja --query 'Volumes[].[VolumeId,State]' --output text
   aws ec2 describe-snapshots --owner-ids self --filters Name=tag:Project,Values=ostoja \
     --query 'Snapshots[].[SnapshotId,StartTime,Description]' --output text
   aws ec2 delete-volume --volume-id vol-...
   aws ec2 delete-snapshot --snapshot-id snap-...
   ```

   Then empty and delete the state bucket (S3 console: Empty, which removes all versions, then Delete), remove this
   setup's SES `CNAME` entries from the zone, and delete the local `terraform.tfvars`, `backend.hcl` and state files.
