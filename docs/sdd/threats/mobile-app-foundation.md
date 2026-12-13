# Threats — mobile-app-foundation

Status: approved
Approved-by: Łukasz Sawicki · 2026-11-11
Reads: docs/sdd/design/mobile-app-foundation.md, docs/sdd/psp.md

Tier L1 threat discussion, 2026-11-11, between the engineer (Łukasz Sawicki, Tech Lead and author of the design) and
Claude, along the design's trust boundaries: phone ↔ Supla Cloud, the stored token, repository and CI, and the live
suite against the engineer's home. Threats named: (T1) leak of the never-expiring personal access token from the
phone (backup, logs, clipboard); (T2) the token sent to a wrong host, because the cloud URL comes from the token's own
suffix or is typed by hand; (T3) man-in-the-middle on the phone ↔ cloud link, covered by platform TLS validation and
cleartext only in debug builds to the emulator alias; (T4) personal data or secrets reaching the repository through
recorded fixtures, covered by the sanitising recorder, review of the diff and gitleaks (the repository stays
private, which lowers this risk); (T5) the live suite acting on real heating or shutters, limited to one designated
safe channel whose state is restored and never run in CI; (T6) supply-chain compromise through pub packages or
GitHub Actions, covered by Trivy; (T7) the fake cloud exposed on the LAN, covered by binding to 127.0.0.1; (T8)
account rate limiting or lockout from polling or retry storms; (T9) malformed or hostile cloud responses, covered by
defensive parsing. The engineer added no threats. Changes the plan carries beyond the approved design: on sign-in,
show the cloud host decoded from the token and require confirmation before the first request (T2); exclude secure
storage from Android auto-backup, clear the clipboard after the token is pasted, and tell the user how to revoke the
token in the cloud web UI (T1); pin third-party GitHub Actions to commit SHAs and commit `pubspec.lock` (T6); after
consecutive poll errors back off to 60 s until a request succeeds (T8). No residual risk is accepted beyond the token
never expiring, which is inherent to Supla personal access tokens and is limited by revocation in the cloud.

> Superseded by mobile-app-foundation design §11 · 2026-11-11: T5's safe channel is a roller shutter that only
> receives `STOP`, never run in CI; nothing is restored.
>
> Superseded by email-sign-in design §11 · 2026-12-06: the host confirmation still holds for a pasted token. For
> e-mail sign-in the sign-in server is shown and confirmed before the password is sent; the account's cloud is
> accepted only as described in email-sign-in design §7.

> Superseded by live-updates plan T26 · 2026-12-10: T3's platform TLS validation covers the HTTPS link only. A second
> link, TLS on port 2016, is verified against the bundled `SUPLA.ORG CA` only, with system roots not loaded and the
> host name still checked (live-updates threats S1, ADR-0021).
