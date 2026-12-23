# Threats — management-token

Status: approved
Approved-by: Łukasz Sawicki · 2026-12-23
Risk-accepted-by: Łukasz Sawicki · 2026-12-23
Reads: docs/sdd/design/management-token.md,
docs/adr/0024-read-scopes-in-pat-password-unlock-for-management-writes.md, docs/sdd/psp.md,
docs/sdd/threats/email-sign-in.md, docs/sdd/threats/web-build.md, docs/sdd/threats/cloud-proxy.md

Tier L1 threat discussion, 2026-12-23, between the engineer (Łukasz Sawicki, Tech Lead) and Claude.

The trust boundaries are unchanged: no new host and no open port. What changes is what crosses them and what the app
holds:

- the stored PAT gains four read scopes (`iodevices_r`, `clientapps_r`, `accessids_r`, `account_r`);
- the password can be typed again, in the unlock prompt, and goes to the account's own cloud;
- a webapp token that can change almost anything in the account lives in memory for about 20 minutes.

No screen opens the prompt yet, so the threats about an unlock (T1–T6, T8–T13) become real with the first management
feature that uses it. T7 is real as soon as this feature ships.

Threats named:

- (T1) **The password leaks from the app.** Covered: only the dialog's field and the running request hold it; it is
  never stored or logged, no exception carries it, and the field is cleared on success and when the dialog closes
  (design §5.4, §5.6).
- (T2) **The password goes to the wrong server.** Covered: the app sends it only to the account's own cloud, which the
  prompt names, over HTTPS (on the web through the local proxy). The PAT is checked there first, so a cloud that
  refuses it or cannot be reached never gets the password (design §5.3). T12 is the exception.
- (T3) **An unlock for another account.** Covered: the session's cloud and user id must both match the signed-in
  account's; otherwise the token is dropped and never used for management (design §5.3).
- (T4) **The webapp token is stored by mistake.** Covered: it is a separate type from `CloudAccount`, which is all the
  token store accepts, and only `ManagementLock` holds it (design §5.5, §7).
- (T5) **A cancelled or late unlock stays active.** Covered: the prompt cannot be dismissed while a request runs, and a
  result that arrives after the session ended is revoked and not kept (design §5.5, §5.6).
- (T6) **The app is used to guess passwords.** Covered: one tap sends one attempt with no retry, and the cloud locks
  sign-in after three wrong passwords.
- Accepted: (T7) **A stolen PAT reads more.** It can now read devices, client apps, the account's details (its e-mail
  and sign-in audit among them) and the access IDs with their passwords, which may let someone connect to the
  installation. Together with the cloud's missing scope check on `PUT /accessids/{id}`, which today's PAT can already
  use, a thief could list the access IDs and change them. The PAT does not expire; the user revokes it in the Supla web
  UI. This is the price of management views that open without a prompt.
- Accepted: (T8) **An unattended, unlocked phone or tab.** For about 20 minutes, whoever holds it can make management
  changes. Limited by the banner, "Lock" and the expiry. This extends web-build W8.
- Accepted: (T9) **The token outlives the app.** After a killed app, a closed tab, a failed revoke or a sign-in to
  another cloud, the token stays valid at the cloud for up to 22 minutes. The app keeps no stored copy.
- Accepted: (T10) **Malicious code during an unlock.** A browser extension, or a program running as the user, could take
  the webapp token or the password from memory. The token can change or delete almost anything in the account, so the
  loss is greater than in web-build W7, which this extends.
- Accepted: (T11) **Lockout.** Three wrong passwords lock password sign-in for that e-mail for 20 minutes. The stored
  PAT keeps working, so the rest of the app is not affected.
- Accepted: (T12) **Another Supla user's e-mail typed by mistake.** The account's cloud may forward what was typed,
  password included, to that user's Supla server. The app cannot tell before sending. The unlock is then refused (T3).
- Accepted: (T13) **Users get used to typing their Supla password into the app.** This extends email-sign-in E10,
  accepted for the sign-in, to a prompt that returns for each 20 minutes of editing.

The engineer added no threats. No design change came from this discussion.
