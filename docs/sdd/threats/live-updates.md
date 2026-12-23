# Threats — live-updates

Status: approved
Approved-by: Łukasz Sawicki · 2026-12-10
Risk-accepted-by: Łukasz Sawicki · 2026-12-10
Revision: 2 (revision 1 approved, risks accepted 2026-12-10; revision 2 follows design revision 2: Supla's CA
only)
Reads: docs/sdd/design/live-updates.md, docs/sdd/spikes/live-updates-srpc-tls.md,
docs/sdd/psp.md, docs/sdd/threats/mobile-app-foundation.md,
docs/sdd/threats/email-sign-in.md, docs/adr/0019-gpl-3-licence-and-ported-supla-protocol.md,
docs/adr/0021-live-values-over-srpc-trusting-supla-ca.md, docs/sdd/research/2026-12-10-live-updates/research.md

This is the tier L1 threat discussion of 2026-12-10, between the engineer (Łukasz Sawicki, Tech Lead) and Claude.
The threats of earlier features (M1's T1–T9, email-sign-in's E1–E7 and the later features') still hold.

The feature adds:

- a new network interface and trust boundary: TLS from the phone to the account's cloud host on port 2016, carrying
  untrusted binary SRPC frames (design §5.3, §7);
- a second destination for the password, once per e-mail sign-in;
- a stored login identity: the e-mail, the SRPC host, a GUID and an AuthKey;
- one Supla client app per e-mail sign-in in the user's account.

The engineer added no threats.

Threats named:

- **(S1) A hostile server or a man in the middle on port 2016** feeds crafted frames or reads the session. Covered:
  - TLS is verified against Android's trusted CAs and the host name, never unverified (G5);

    > Superseded by live-updates design §11 · 2026-12-10: verified against `SUPLA.ORG CA` only, system roots not
    > loaded, host name checked (design revision 2, ADR-0021); a certificate that fails verification stops SRPC
    > until the next app start.

  - revision 2: TLS is verified against Supla's CA `SUPLA.ORG CA` only, shipped with the app, with the system roots
    not loaded, and the host name is checked; never unverified (G5). A certificate from any other CA, public ones
    included, is refused, so a mis-issued public certificate cannot intercept port 2016; a failed certificate check
    ends the session with `LiveProtocolError` and SRPC stays off until the next app start (no reconnect loop);
  - every frame is at most 10240 bytes and length-checked before any struct is read;
  - a bad tag, trailer, size, version or truncated struct ends the session (`LiveProtocolError`), and SRPC stays off
    until the next app start;
  - the client speaks only protocol 23; Dart's TLS minimum is 1.2, so there is no downgrade (design §3, §5.3).
- **(S2) The stored identity leaks from the phone**: the e-mail, GUID and AuthKey. Covered: secure storage, never
  logged or put in an error, off backups (`allowBackup="false"`), deleted at sign-out, with a failure reported
  (design §5.2, §5.6).

  Accepted: a leaked identity logs in as the client app and reads every channel value of the account, and the
  protocol would let it send actions (the app never does), until the user disables or deletes the client app in the
  web UI.
- **(S3) The password reaches a second host.** Covered:
  - it is sent only when the account's host passes the host rule (`*.supla.org` for the default server, exactly the
    typed host otherwise; stricter than sign-in);
  - only inside verified TLS;
  - the screen names the second destination before sending;
  - it is never stored, and its encoded bytes are zeroed after sending (design §5.2, §5.3, §5.7).

  Accepted: the password `String` stays in process memory until garbage collection, as email-sign-in E1 accepts.
- **(S4) The identity is sent to the wrong host**, for example after a later sign-in with a pasted token for another
  server. Covered: the identity carries its host; `WatchLiveValues` clears it and connects nowhere on a mismatch;
  sign-out's clear is not best effort (design §5.1, §5.2).
- **(S5) A guessable GUID or AuthKey.** Covered: 16 bytes each from `Random.secure()` (the official Android app uses a
  non-cryptographic generator, research K9) (design §5.2).
- **(S6) Client apps pile up in the account**, with one Supla e-mail per e-mail sign-in, and repeated sign-ins can
  reach the account's client limit. Covered: a refused registration only leaves the app polling (design §10).

  Accepted: earlier client apps stay until the user removes them in the web UI; the app cannot delete them.

  > Superseded by management-token design §11 · 2026-12-23: the stored PAT cannot delete them. A management unlock's
  > token could, but nothing in the app uses it for that; the acceptance stands.
- **(S7) A wrong pushed value shows a misleading state**, for example a shutter shown open while it is shut, and the
  user acts on it. Covered:
  - only the four mapped kinds and fields of design §5.4 take SRPC values;
  - the live test compares each with its REST state before merge, and a disagreeing row is dropped;
  - REST still refreshes every 60 s at most;
  - actions still go over REST with the existing confirmations for gates, locks and valves (ADR-0013).

  Accepted: if Supla later changes a value format, a covered value can be wrong for up to 60 s.
- **(S8) Battery drain or hammering the server.** Covered: SRPC runs only in the foreground; reconnects back off from
  2 s to 60 s; a refusal or protocol error stops SRPC until the next app start; pings only after half the activity
  timeout of silence (design §5.3, §5.5).
- **(S9) Test secrets leak.** Covered:
  - the live test's identity file `~/.config/ostoja-live-srpc.json` is mode 600 and outside the repository, and the
    gitleaks hook and CI scan every commit;
  - the fake's test certificate and key are generated into a temporary directory at test time and never committed;
  - the fake SRPC server binds to 127.0.0.1 only (design §5.8).

Revision 2 (2026-12-10, same participants): the spike showed the hosted certificate chains only to Supla's
private CA, so S1's trust rule changes from system CAs to that CA alone. S2–S9 and their accepted risks are
unchanged. The engineer added no threats.

Accepted (S1, revision 2): trust on port 2016 rests on Supla's CA key; whoever holds it can sign for port 2016, as
for the official Supla apps.

Accepted (S1, revision 2): an expired certificate, a replaced Supla CA, or one connection through a network that
intercepts TLS (captive portal, corporate proxy) turns SRPC off until the app restarts, or until an app update
ships a new CA; the app keeps polling. This is an availability effect; nothing is exposed.

Design changes from this discussion: none. The PSP §3 data table is still empty; this feature adds the stored e-mail
(personal data) and AuthKey (secret).
