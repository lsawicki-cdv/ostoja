# Threats — cloud-schedules

Status: approved
Approved-by: Łukasz Sawicki · 2026-12-08
Risk-accepted-by: Łukasz Sawicki · 2026-12-08
Reads: docs/sdd/design/cloud-schedules.md, docs/adr/0018-token-requires-schedule-scopes.md, docs/sdd/psp.md,
docs/sdd/threats/scenes-groups-schedules.md, docs/sdd/threats/channel-writes.md,
docs/sdd/research/2026-12-06-scenes-groups-schedules/analysis/findings/cloud-schedules.md

Tier L1 threat discussion, 2026-12-08, between the engineer (Łukasz Sawicki, Tech Lead) and Claude. The trust
boundaries (phone ↔ Supla Cloud over HTTPS, repository, live suite) are unchanged, and the earlier features' threats
still hold. The feature adds a fourth tab that lists the cloud's schedules and turns them on and off, the scopes
`schedules_r` and `schedules_rw` (ADR-0018), and a full-replace PUT on the user's schedules. Threats named:

- **(S1) A leaked token can plant schedules.** With `schedules_rw`, a token taken from the phone or from
  `~/.config/ostoja.env` can create or change a schedule, for example to open a gate or a valve at night, and such a
  schedule keeps acting after the token is revoked. Covered: the token is stored, never logged and revocable as
  before (M1 T1); the app never creates or edits schedules. Revoking the token does not remove what was planted.
- **(S2) A stray tap turns a schedule on,** and the cloud then moves devices later, with nobody watching. Covered: a
  confirmation naming the schedule and its target and saying the cloud will act by itself; the repeat guard gives
  one dialog and one request per tap. Turning off is not confirmed, because it only stops future actions.
- **(S3) Turning a schedule off corrupts it.** The PUT is a full replace: a reset field, a parameter that does not
  round-trip, or a web-UI edit made just before could be lost. Covered: a fresh read right before the PUT; exactly
  the eight keys the cloud reads, copied unchanged; fake-cloud round-trip tests; the one-time manual check. A web-UI
  edit in the milliseconds between the read and the PUT can still be lost, and the real round trip is unverified
  until the manual check.
- **(S4) A schedule cannot be turned off from the app.** The cloud re-validates the whole schedule on the PUT and may
  refuse it (an action the target no longer offers, no run within 5 days). Covered: the card says to turn it off in
  Supla Cloud. Until the user does, the schedule keeps acting.
- **(S5) Turning on fails silently.** The cloud answers success and leaves the schedule off when it has no future
  run. Covered: the use case reads it back and the card says so.
- **(S6) A schedule deleted elsewhere signs the user out,** if the cloud answers 403 rather than 404 for it.
  Covered: the live `GET schedules/0` test; a 403 there means the design is revised before release.
- **(S7) Untrusted list data.** Covered: captions shown only through `Text`; `crontab` never parsed; unknown target
  kinds and malformed entries dropped; an unreadable body is `ServerError`.
- **(S8) The live suite or the manual check harms the real account.** Covered: the live suite only reads the list
  and an unknown id; the manual check uses a harmless target, never the safe shutter or a gate, lock, valve or cover
  a person relies on, keeps run times outside the check, and ends with the schedule off and deleted; nothing about a
  schedule is printed.
- **(S9) The fake cloud differs from the real one** in the PUT's validation and the next-run time format. Covered:
  the live list read and the manual check. A mismatch shows as an error message on the card or a missing next run.
- **(S10) The one-time sign-out.** Every user makes a new token or signs in again, and may tick every scope in the
  web UI. Covered: the hint names exactly the ten scopes, the message names the missing ones, and e-mail sign-in
  mints exactly the ten. An over-scoped pasted token still works, as channel-writes W6 accepted.

  > Superseded by management-token design §11 · 2026-12-23: the token has, the hint names and e-mail sign-in mints the
  > fourteen scopes of ADR-0024.

The engineer added no threats. The design does not change.

Accepted: S1 — a leaked token can plant schedules that keep acting after it is revoked; the app adds no guard beyond
token handling.
Accepted: S3 — a web-UI edit in the milliseconds between the fresh read and the disable PUT can be lost, and the
parameter round trip rests on code reading until the manual check.
Accepted: S4 — a schedule the cloud would no longer accept as it stands cannot be turned off from the app; the user
turns it off in Supla Cloud.
Accepted: S9 — the fake's PUT validation and next-run format are unchecked against the real cloud beyond the live
list read and the manual check.
