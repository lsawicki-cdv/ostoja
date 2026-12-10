# 0021. Live channel values over SRPC, trusting only Supla's CA

Date: 2026-12-10
Status: proposed, supersedes ADR-0020
Feature: live-updates

## Context

ADR-0020 (which superseded ADR-0018) decided the app's REST API and ten-scope PAT, the e-mail sign-in flow with SRPC
registration, and live channel values over SRPC with REST polling as fallback. It required the SRPC connection to be
verified against the system's trusted CAs and the host name.

Spike `docs/sdd/spikes/live-updates-srpc-tls.md` (2026-12-10) found that the hosted cloud's port-2016 certificate is
issued by Supla's private CA `SUPLA.ORG CA` and sent without a chain. Android's system trust store refuses it, on any
phone, so ADR-0020's trust rule would leave SRPC unusable. Verified against that CA, which the official Android app
ships (self-signed, `CA:TRUE`, valid until 2042-07-31), the certificate and host name pass over TLS 1.3, and Dart
refuses the same certificate under a wrong name.

## Decision

Everything ADR-0020 decided stays, except trust:

- **API.** REST, pinned to version 3 (`/api/3/`), for everything except the live values below.
- **Token.** A PAT holding exactly the ten scopes `channels_r`, `channels_rw`, `channels_ea`, `locations_r`,
  `scenes_r`, `scenes_ea`, `channelgroups_r`, `channelgroups_ea`, `schedules_r` and `schedules_rw`, all required and
  checked through `GET /api/3/token-info` at sign-in and at every session start; a token missing one, or refused at
  start, is not used: the app signs out and the sign-in screen names the missing scopes.
- **Getting the PAT.** After an e-mail and password sign-in the app creates `Ostoja · <install id>` with exactly these
  scopes, or the user pastes one made in the web UI.
- **Session.** The PAT stays until the user signs out, revokes it, or the start check fails.
- **E-mail sign-in flow.** The e-mail and password go to `POST /api/webapp-auth` on the server shown to the user; the
  app creates the PAT, deletes the install's earlier PATs and drops the short-lived token. Then it sends the password
  once more, to register the install over SRPC (variant D), to the account's cloud host on port 2016, only when that
  host passes the host rule: `*.supla.org` for the default sign-in server, exactly the typed host for another server.
  The screen names both destinations. The password and the short-lived token are never stored or logged.
- **Live values.** SRPC brings channel values only, for the kinds and fields live-updates design §5.4 covers; other
  fields and kinds stay on REST.
- **What the phone keeps.** The PAT; and, for registered installs, the SRPC host, the e-mail, a GUID and an AuthKey
  (16 bytes each from a CSPRNG) in secure storage. Later SRPC sessions log in with e-mail and AuthKey, only to the
  stored host. Installs signed in with a pasted PAT do not use SRPC.
- **Trust (changed).** TLS to the account's cloud host, port 2016, verified against Supla's CA `SUPLA.ORG CA` only,
  shipped as an app asset, with the system roots not loaded, and the host name checked; never unverified.
- **Lifecycle and fallback.** Foreground only; reconnect with a back-off from 2 s to 60 s; a refused login or a
  protocol error stops SRPC until the next app start. REST polling every 60 s while SRPC is connected and every listed
  channel is covered, otherwise every 10 s.
- **Sign-out.** Forgets the PAT and the SRPC identity on the phone; the PAT and the client app stay in the account.

## Consequences

- SRPC works against the hosted cloud, and only a certificate signed by Supla's CA is accepted on port 2016: a public
  CA cannot sign for it.
- The app ships Supla's CA certificate (from the GPL-2.0-or-later official app, used under ADR-0019). If Supla changes
  its CA, SRPC stops (the app polls) until an app update ships the new one.
- A self-hosted server (M8) with its own CA does not get SRPC under this rule; that milestone decides its own trust.
- The other consequences of ADR-0020 hold: covered values show as pushed; the password reaches a second host; the
  phone stores the e-mail and AuthKey; each e-mail sign-in adds a client app and one Supla e-mail; two transports to
  keep working; the Rust cloud (M9) must serve SRPC compatibly.
