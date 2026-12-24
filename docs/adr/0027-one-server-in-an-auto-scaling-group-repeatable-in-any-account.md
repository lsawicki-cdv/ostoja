# 0027. One server in an Auto Scaling group, repeatable in any account

Date: 2026-12-24
Status: proposed
Feature: own-server-aws

## Context

ADR-0026 puts the own server on one EC2 instance made by Terraform, with everything worth keeping on a separate data
disk. If that instance stops or is deleted, nobody makes a new one until the engineer acts. The engineer wants it made
again by itself. The present AWS account is also only for the first tests; the setup will be made from scratch in
another one.

## Decision

- An Auto Scaling group with a target of one keeps the server running. ADR-0026 stays in force: one server, one data
  disk, nothing of its own on the server.
- The server attaches its data disk and takes its public address itself. The disk is the lock: only the server that
  holds it takes the address, and no server takes it away from another.
- The group watches the machine, not the containers. A broken stack raises an alarm.
- Terraform also makes the store of its own state, the entry in the parent DNS zone and the cost label. No account,
  domain or address is written in the code; they are inputs.

## Consequences

- A stopped, deleted or failed server is replaced in some minutes with the same data, address and version, also after a
  spot interruption.
- A server cannot be stopped for a while; the group replaces it.
- The server role gets two more rights, limited to the one disk and the one address.
- A replacement can happen at any time, so it must work without anyone's help, and it depends on the download sites of
  Ubuntu, GitHub and Docker Hub.
- The server stays in one data centre, because the disk does.
- Terraform needs a second AWS sign-in for the parent DNS zone.
