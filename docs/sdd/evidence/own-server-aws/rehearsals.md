# Evidence — own-server-aws T13: rehearsals on AWS

Date: 2026-12-29, times in UTC, server still closed. Run by the coordinator with the engineer, who said yes to each
changing step. No domain, address, account number, resource id or e-mail is named here. "Healthy" is the first check
that saw it, so the real time is somewhat shorter.

## Preparation

- One made-up account existed. A snapshot of the data disk was taken at 16:43:53 (encrypted, done in about a minute).
- Then the engineer made a second made-up account.

## The server comes back

| Rehearsal | Start | Setup finished | Healthy | Result |
| --- | --- | --- | --- | --- |
| Restart from inside | 16:46:14 | 16:47:27 | 16:47:28 | same server, both accounts |
| Restart during setup | 16:48:08 | 16:48:57 | 16:49:16 | same server, both accounts; setup began again and finished |
| Server stopped from AWS | 16:51:24 | 16:57:50 | 16:58:34 | new server, both accounts |
| Spot server (server deleted) | 17:24:57 | 17:30:02 | 17:30:48 | new `t3.small` spot server, account kept |
| Back to regular (server deleted) | 17:41:33 | 17:45:14 | 17:46:12 | new `t4g.small`, account kept |

- Address and version stayed the same every time. The longest replacement took under 7.5 minutes; the limit is 30.
- For the restart during setup, setup was started by hand and the restart came 6 s later, while Ubuntu's package lists
  were read: after a normal restart setup takes only 20 to 30 s.
- The group noticed the stopped server after 1 min 42 s.
- A server was deleted only with the first account in place, since the restore came before. Both accounts were kept
  when the server was stopped, which also ends with a new server on the same disk.
- The spot switch needed an `apply` (0 added, 1 changed, 0 destroyed) and a replacement by hand, as the README says. The
  same data disk worked on both processor types.

## Update and restore

- Update with `update.sh` to a newer commit of the branch: 54 s, services healthy, both accounts there, `release` names
  the newer commit, the watch goes on.
- Restore with the README's commands: server removed (0 added, 1 changed, 0 destroyed), old disk free after about half
  a minute, taken out of the state and its backup label removed. The second plan gave a new disk with the chosen
  snapshot and changed the group, the template and the role in place (1 added, 3 changed, 0 destroyed).
- Applied at 17:17:46, setup finished at 17:22:03. The first account is there, the second "does not exist", and
  `release` names the older commit. A further `terraform plan` shows no changes.

## Warnings

- No alarm went off during the two restarts and the replacement after the stop.
- With no server at all, from 17:05:07, the problems alarm went off at 17:16:24. This is not the time for a healthy
  server that is lost: the reading of 17:00 was taken in the middle of the update and already counted as a problem.
  That time was not measured; the README's estimate of about 25 minutes stays.
- After the restore the alarm cleared only at 17:36:24, because the next replacement came before a reading with all
  services running. Replacing a server twice in a row keeps the alarm on.

## Clean-up

- 2026-12-30, 19:39, with the engineer's yes: the old data disk and the hand-made snapshot were deleted with the README's
  commands (Restore, step 6). A further `terraform plan` shows no changes.
- Before that, the disk in use had its own nightly snapshot (01:20:39, complete), and the restored server had run for 26
  hours with its account, three healthy services and no reading with a problem.
