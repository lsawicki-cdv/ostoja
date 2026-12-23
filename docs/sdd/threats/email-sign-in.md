# Threats — email-sign-in

Status: approved
Approved-by: Łukasz Sawicki · 2026-12-06
Risk-accepted-by: Łukasz Sawicki · 2026-12-06
Reads: docs/sdd/design/email-sign-in.md, docs/sdd/psp.md, docs/sdd/threats/mobile-app-foundation.md,
docs/sdd/threats/channel-writes.md, docs/adr/0015-email-sign-in-creates-own-pat.md,
docs/sdd/research/2026-12-06-email-sign-in/research.md

This is the tier L1 threat discussion of 2026-12-06, between the engineer (Łukasz Sawicki, Tech Lead) and Claude.
M1's T1–T9 and the later features' threats still hold.

The feature adds:

- the first credential the user types: their Supla e-mail and password;
- a short-lived webapp token with nearly every scope, held during one sign-in;
- writes to the account's PAT list.

It also adds one trust boundary: the sign-in server, `cloud.supla.org` or a typed https address, which forwards the
password through Supla's broker to the account's own cloud (design §7). The engineer added no threats.

Threats named:

- **(E1) The password leaks on the phone** through logs, error texts, the clipboard or storage. Covered:
  - the password is never stored or logged, and no request, body or token appears in an exception message;
  - unexpected errors show a fixed text;
  - the field is obscured with no suggestions, and has no paste button, so the app never reads the clipboard;
  - the controller's copy and the field are cleared on success and when the screen closes (design §5.4, §5.5).

  It stays in process memory until garbage collection.
- **(E2) The password goes to the wrong server**, through a typo or a phishing address under "Other server".
  Covered:
  - the field takes https only, with no user info;
  - "Your e-mail and password will be sent to `<host>`" is shown before sending. That line is hidden, and "Sign in"
    disabled, while a typed address does not parse (threats T2; design §5.5).

  A user who deliberately types an attacker's address still sends the password there.

  > Superseded by live-updates design §11 · 2026-12-10: the line also names the account's Supla server as a
  > destination of the password; that destination must pass the sign-in host rule (live-updates design §5.2, §5.7).
- **(E3) A hostile or compromised sign-in server sends the session token or the PAT elsewhere**, through
  `target_url`. Covered:
  - with `cloud.supla.org` the account's cloud must be a `*.supla.org` host;
  - the PAT's own URL must equal `target_url` (`sameCloud`, `CloudMismatch`);
  - nothing is sent to a host that fails either check (design §5.3 steps 3 and 5).

  With "Other server", the typed server is already trusted with the password.
- **(E4) The webapp token leaks.** For about 20 minutes it can change the account, devices, client apps and PATs.
  Covered:
  - it is held in memory for one sign-in, never stored or logged;
  - it is a separate type from `CloudAccount`, so it cannot be saved;
  - it is used only for the three PAT routes.

  It is not revoked; it expires on its own (design §12).

  > Superseded by management-token design §11 · 2026-12-23: this holds for the sign-in's token. The management unlock's
  > token is covered by the management-token threat model.
- **(E5) Anyone can lock an account's e-mail sign-in.** If Supla's lock is shared behind its broker (research C7),
  three wrong passwords for someone's e-mail through `cloud.supla.org` block that account's e-mail sign-in for
  20 minutes. Covered:
  - the app never retries;
  - the message names the lock;
  - pasting a PAT still works during a lock (design §7).
- **(E6) The app is used to brute-force a password.** Covered by the cloud's lock after 3 failures and by one tap
  sending one attempt; the app has no retry loop.
- **(E7) Never-expiring PATs pile up in the account.** Covered:
  - each e-mail sign-in deletes this install's earlier `Ostoja · <install id>` PATs;
  - a PAT created but not saved is deleted at once;
  - the footer names the PAT and where to revoke it (design §5.3, §5.5).

  A reinstall gets a new install id, so the old install's PAT stays until the user revokes it. So does the PAT of
  an uninstalled app.
- **(E8) The wrong PAT is deleted.** Deletion matches the exact name `Ostoja · <8 hex>` and skips the new PAT's id,
  so only a PAT the user named the same by hand, or another install with the same 32-bit id, could be removed.
- **(E9) Supla changes or closes `webapp-auth` or the PAT routes**, or objects to third-party use of the
  undocumented route. Covered:
  - e-mail sign-in fails with a message, and pasting a PAT keeps working;
  - the opt-in live test shows a change before a release (design §12).

  The dependence remains.
- **(E10) Users learn to type their Supla password into third-party apps.** This matters once the app is shared
  with other users (design §7, PSP §2). Covered for now by the app being personal (tier L1) and by showing the
  server the password goes to. Publishing the app is a separate decision that revisits this.
- **(E11) The live suite's password.** `OSTOJA_LIVE_PASSWORD` sits in `~/.config/ostoja.env` (mode 600) next to
  the token. Covered:
  - the test is opt-in and skipped without the variables;
  - it never prints the e-mail, the password, the tokens or the host;
  - it never runs in CI;
  - gitleaks runs in pre-commit and CI (design §5.7).

  Three wrong passwords lock the engineer's e-mail sign-in for 20 minutes.
- **(E12) The fake cloud's test credentials.** They are made up and random per `serve.dart` run, the server binds
  to 127.0.0.1 only, and it is not part of the release app (design §5.6).

The design does not change.

Accepted: E5 — a third party who knows a user's e-mail may lock that account's e-mail sign-in for 20 minutes.
Accepted: E7 — after a reinstall or uninstall, the earlier install's PAT stays in the account until the user revokes
it.
Accepted: E8 — a hand-made PAT named exactly `Ostoja · <install id>`, or one from a colliding install id, is deleted
at the next e-mail sign-in.
Accepted: E9 — e-mail sign-in depends on undocumented Supla routes that may change or be closed.
Accepted: E10 — the app asks for the Supla password, which teaches users to enter it into a third-party app.
