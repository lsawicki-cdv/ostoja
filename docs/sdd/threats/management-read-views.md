# Threats — management-read-views

Status: approved
Approved-by: Łukasz Sawicki · 2026-12-23
Risk-accepted-by: Łukasz Sawicki · 2026-12-23
Reads: docs/sdd/design/management-read-views.md, docs/sdd/psp.md, docs/sdd/threats/management-token.md,
docs/sdd/threats/web-build.md

Tier L1 threat discussion, 2026-12-23, between the engineer (Łukasz Sawicki, Tech Lead) and Claude.

The trust boundaries are unchanged: no new host, no open port and no new credential. The new screens send only GETs with
the stored PAT. What changes is the data that crosses the boundary: the account's e-mail, the IP addresses of devices
and phones, the names of phones that may connect, and who has access to what. The theme choice is stored on the device.

Threats named:

- (M1) **Passwords reach the app.** The cloud returns location and access identifier passwords as plain text when asked
  with `include=password`. Covered: the app never asks, and the fake cloud answers 400 to it, so a test would fail
  (design §3, §5.9).
- (M2) **More is kept or shown than needed.** Covered: the adapter keeps only the fields of design §5.1, in memory while
  the screen is open; nothing is logged or written to disk (design §5.3, §7).
- (M3) **Harmful text or values in the cloud's answers.** Names, comments and notification texts can come from devices
  or other people. Covered: they are shown as plain text only, and IP addresses, dates and hours that are not valid are
  dropped (design §5.3, §7).
- (M4) **Old data taken as current.** Covered: the signal is not shown for offline devices and channels, and a failed
  refresh shows a banner (design §5.5, §5.6). A list can still be up to about a minute old.
- (M5) **Real data in the repository or in test output.** Covered: the fixtures are made up, `just record-fixtures` does
  not record these routes, and a live test failure names only the view and the error's type (design §5.9).
- (M6) **A view changes something by mistake.** Covered: `ManagementRepository` has no method that writes, and only GETs
  are sent (design §7).
- Accepted: (M7) **An unattended, unlocked phone or browser tab.** Whoever holds it can read the e-mail, the IP
  addresses, and who has access and when, with no extra prompt. The phone's app switcher or a screenshot can show them
  too. This extends web-build W8 to more data.
- Accepted: (M8) **Malicious code in the browser or on the computer.** A browser extension, or a program running as the
  user, can read the same data from the page. This extends web-build W7.
- Accepted: (M9) **The theme choice stays after sign-out.** On a shared computer it shows that the app was used there
  and which theme was chosen. It holds nothing about the account.

The stored PAT could already read all this data (management-token T7, accepted); this feature adds no scope.

The engineer added no threats. No design change came from this discussion.
