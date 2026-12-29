# Evidence — own-server-aws T12: first start on AWS, closed

Date: 2026-12-29, times in UTC. Run by the coordinator with the engineer, who said yes to each changing step. No domain,
address, account number, resource id or e-mail is named here.

## Making it

- Before the first `apply` the account held nothing labelled `Project = ostoja` in the region.
- `state/`: 4 added. The bucket blocks public access in all four ways, is versioned and encrypted.
- Main `apply`, 13:30:32 to 13:31:07: 31 added, 0 changed, 0 destroyed, with `public = false`.
- The DNS entries answer as printed (one `A`, three `CNAME`, no `AAAA`). SES confirmed the domain; the engineer
  confirmed the address and the subscription to the warnings.

## First server: setup refused the disk

- Setup ended with 65 after 35 s: "the data disk holds something unknown". A new encrypted disk reads as random-looking
  bytes, not zeros. Design revision 4 and T16 fixed it. The problems alarm went off at 13:31:24, as it should.
- With the fix the template was changed (0 added, 1 changed, 0 destroyed) and the server deleted at 13:54:13.

## Second server

| Check | Result |
| --- | --- |
| Setup finishes by itself | yes: launched 13:54:21, setup 13:54:43 to 13:58:46, no repeat, exit 0 |
| From deleting the old server to a finished setup | about 4.5 minutes; the problems alarm was quiet at 14:01:24 |
| Containers | four running; the three that have a health check are healthy (Caddy has none) |
| Version | `release` and the checkout name `first_commit` |
| `.env` | mode 600, owned by root |
| Disks | 20 GB system and 10 GB data, both encrypted; the data disk also holds Docker's volumes |
| `Problems` | 0 |
| `DiskUsedPercent` | 29.02; `df`: system disk 29 to 30 %, data disk 2 % |
| `SnapshotAgeHours` | 0.49, the age of the data disk (no snapshot yet) |
| `CertificateDaysLeft` | 0, expected: a closed server has no certificate, and the alarm for it exists only when open |
| Ports from outside | 22, 80, 443, 2015, 2016, 3306 and 8080 closed |
| Metadata service from a container | no token (the request times out), so no AWS rights; without a token 401. Tried in the Caddy, cloud and device server containers, not in the database's |
| Second `terraform plan` | no changes |
| `terraform plan -destroy` | refused by the data disk's `prevent_destroy` |

## Warnings

- The device server was stopped at 16:13:58. The problems alarm went off at 16:26:24, after about 12.5 minutes, and the
  engineer received its e-mail.
- It was started at 16:26:59 and healthy at 16:27:05. The alarm cleared at 16:31:24, and the
  engineer received the all-clear.
- The group's own messages work: when the server was replaced, the topic delivered two messages while no alarm sent
  any. No delivery had failed by 16:30.
- Not measured here: how long a lost server takes to raise the alarm (T13).

## Mail

- A made-up account was created with the owner's address. The engineer received an e-mail from the server's domain
  after asking for a password reset.
