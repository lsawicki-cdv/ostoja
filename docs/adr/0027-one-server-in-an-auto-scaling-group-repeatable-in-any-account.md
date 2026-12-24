# 0027. One server in an Auto Scaling group, repeatable in any account

Date: 2026-12-24
Status: proposed, supersedes ADR-0026
Feature: own-server-aws

## Context

ADR-0026 puts the own server on one EC2 instance made by Terraform, with everything worth keeping on a separate data
disk and in daily snapshots. If that instance stops or is deleted, nobody makes a new one until the engineer acts. The
engineer wants it made again by itself. The present AWS account is also only for the first tests; the setup will be
made from scratch in another one, so the steps ADR-0026 leaves to be done by hand would have to be repeated.

## Decision

Kept from ADR-0026:

- One EC2 server. Everything that cannot be made again is on one separate, encrypted data disk: the Docker volumes,
  `.env`, and the commit of this repository that the data belongs to. The server holds nothing of its own.
- The backup is a daily snapshot of that disk, kept 30 days.
- No SSH port; administration goes through AWS Session Manager.
- A regular server while AWS's free hours for it last; one input switches to a spot server later.
- Terraform's state and the real input values stay outside the repository.

Changed:

- An Auto Scaling group for one server keeps it running. It watches the machine, not the containers.
- The server attaches its data disk and takes its public address itself, and repeats its setup until it succeeds. It
  stops only at a disk it cannot read, or at data without a named commit.
- Terraform makes every AWS resource, also the store of its own state and the cost label. No account, domain or address
  is written in the code. By hand remain the DNS entries, which Terraform prints for the domain's zone in the other
  account, confirmation e-mails and steps of operation: replacing the server on purpose, the snapshot around an update,
  the old data disk at a restore, and removing a setup.

## Consequences

- A stopped, deleted or failed server is replaced with the same data, address and version, at any time and without
  anyone's yes. After a spot interruption this happens only when AWS has capacity.
- A replacement depends on the download sites of Ubuntu, GitHub and Docker Hub, and uses the newest applied setup.
- An upgrade can be undone by restoring a snapshot. Up to one day of data can be lost.
- The server role gets two more rights, limited to the one disk and the one address.
- The server stays in one data centre, because the disk does.
- Whoever controls the AWS account can read and delete the server and all backups. No copy exists elsewhere.
- A restore can be tried only on AWS, so it is rehearsed there before the server is opened, not in CI.
- The DNS entries must be changed by hand when the setup moves, and removed before its address is released.
- Later packages put new data on the data disk, or it is not backed up, and add AWS resources through Terraform.
