# 0026. Own server on EC2, in Terraform, backed up by snapshots

Date: 2026-12-24
Status: superseded by ADR-0027
Feature: own-server-aws

## Context

The own Supla server (ADR-0025) needs a host, a backup and a way to manage both. The work breakdown planned a package
with own backup scripts and a Lightsail host. The engineer wants as much as possible in Terraform and chose AWS
snapshots over own scripts. Lightsail's automatic snapshots are kept for seven days and are deleted with the server.

## Decision

- The server runs on one EC2 instance. AWS resources, DNS entries and alarms are described in Terraform in
  `server/aws/`. Made by hand are only the store of Terraform's state, the entry in the parent DNS zone, the cost
  label's activation, snapshots taken before an update, and what a restore does with the old data disk.
- The server is a regular one while AWS's free hours for it last. One input switches it to a spot server later.
- Everything that cannot be made again is on one separate, encrypted data disk: the Docker volumes, `.env`, and the
  commit of this repository that the data belongs to.
- The server holds nothing of its own. A restore or a repair replaces it, and the new one starts the commit named on the
  disk.
- The backup is a daily snapshot of that disk, kept 30 days.
- There is no SSH port. Administration goes through AWS Session Manager.
- Terraform's state and the real input values stay outside the repository.

## Consequences

- The server can be replaced without a restore, and an upgrade can be undone by restoring a snapshot.
- Up to one day of data can be lost.
- After a switch to spot, AWS can stop the server with two minutes' notice, and it returns only when AWS has capacity.
- Whoever controls the AWS account can read and delete the server and all backups. No copy exists elsewhere.
- A restore can be tried only on AWS, so it is rehearsed there before the server is opened, not in CI.
- Later packages put new data on the data disk, or it is not backed up, and add AWS resources through Terraform.
