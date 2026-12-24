# Threats — own-server-aws

Status: approved
Approved-by: Łukasz Sawicki · 2026-12-24
Risk-accepted-by: Łukasz Sawicki · 2026-12-24
Reads: docs/sdd/design/own-server-aws.md, docs/sdd/threats/own-server-stack.md, docs/sdd/psp.md,
docs/adr/0027-one-server-in-an-auto-scaling-group-repeatable-in-any-account.md,
docs/adr/0025-own-supla-server-from-official-images-behind-caddy.md

Tier L1 threat discussion, 2026-12-24, between the engineer (Łukasz Sawicki, Tech Lead) and Claude.

The feature puts the server of `own-server-stack` at a public address, with these boundaries:

- the internet to the server (80, 443, 2016);
- the server's role to the AWS account, and the containers to the server's metadata service;
- the engineer's AWS sign-in to everything in the account;
- the domain's DNS zone, in another account, to the server's name;
- GitHub, Ubuntu and Docker Hub to a new server, which also installs itself with nobody watching.

Threats covered by the design:

- (W1) **Strangers reach a server that is not ready.** Covered by `public = false` until the checks have passed, and no
  SSH port at any time; the ports are tested in Terraform and seen from outside.
- (W2) **A break-in in a container reaches the AWS account.** Covered by a metadata service that does not answer
  containers, and a role limited to its one disk, one address, one parameter and one metrics namespace. It cannot delete
  or detach a disk, or read other parameters.
- (W3) **The mail password leaks.** It can only send mail from the server's domain. A new one is made in Terraform.
- (W4) **The domain, account number, address or a secret gets into the public repository.** Covered by ignored input
  files, a state outside the repository, a search in the tests, and gitleaks for secrets. No scan knows the domain;
  review has to catch it. GitHub's CI gets no AWS access.
- (W5) **Data deleted by mistake.** Covered by `prevent_destroy` on the data disk and snapshots kept 30 days.
- (W6) **A server starts empty, on foreign data or with the wrong version.** Covered by the disk's id, the mount Docker
  waits for, the file `release`, and a file system made only on a blank disk.
- (W7) **Two servers write the same data, or an old one writes restored data.** Covered by a disk that attaches to one
  server at a time and `running = false` before a restore.
- (W8) **Something stops and nobody notices.** Covered by the alarms, also when no value arrives, and the group's
  e-mails.
- (W9) **Unwanted code is installed.** Covered by a commit the engineer chooses and images pinned by digest. Ubuntu's
  packages are signed by Ubuntu.
- (W10) **The address is released while the DNS entry still points to it**, and its next owner answers under the
  server's name. Covered by the order of steps for removing a setup (design §5.5), which the README gives.

Risks that remain:

- Accepted: (W11) **Whoever has the engineer's AWS sign-in has everything:** the server, the data and all backups, which
  they can also delete. No copy exists outside AWS. Limited by two-step sign-in on the account and its root login, which
  the README asks for before the first `apply`. The engineer, 2026-12-24: it is on, and nobody else has access.
- Accepted: (W12) **Up to one day of data can be lost.**
- Accepted: (W13) **There is one server in one data centre.** While it is replaced, for up to about 30 minutes or longer
  when a download site is down or spot has no capacity, devices and apps are offline. A failure of the data centre lasts
  until AWS repairs it or a snapshot is restored elsewhere.
- Accepted: (W14) **A replacement runs at any time with nobody watching**, with the newest applied setup and base image.
  Limited by replacing the server on purpose after each such change.
- Accepted: (W15) **Whoever controls the DNS zone in the other account can take over the server's name**, get a
  certificate for it and read passwords. Limited by two-step sign-in there too, which the README asks for. The engineer,
  2026-12-24: it is on there as well, and nobody else has access.
- Accepted: (W16) **Deleted data stays in the snapshots for up to 30 days**, in hand-made ones until they are deleted.
- Accepted: (W17) **Security updates are uneven.** Ubuntu's and Docker's arrive by themselves and untested by us; those
  of Supla, Caddy and MariaDB only when the engineer upgrades (S11).
- Accepted: (W18) **The risks S8 to S14 of `own-server-stack` now apply to a public server:** password guessing on port
  2016, an unknown device joining while a registration window is open, a flaw in Supla or Caddy, old TLS versions and a
  self-made certificate on 2016, a password reset through the owner's mailbox, and overload. Limited as named there: a
  long random password, closed registration windows, upgrades, and virtual devices only at first.
- Accepted: (W19) **Cost can grow without a stop.** The $30 warning is an e-mail, not a limit; heavy traffic from the
  internet or servers replaced again and again cost money until the engineer acts.

The engineer added no threats. The design does not change. Three points go into the plan: the README asks for two-step
sign-in on both AWS accounts and their root logins before the first `apply` (W11, W15), gives the steps for removing a
setup in their order (W10), and repeats the points of S8, S9 and S13 for the real account (W18).
