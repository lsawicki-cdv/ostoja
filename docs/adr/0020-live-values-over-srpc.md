# 0020. Live channel values over SRPC, registered at e-mail sign-in

Date: 2026-12-10
Status: accepted, supersedes ADR-0018
Feature: live-updates

## Context

ADR-0018 decided the app's API, its ten-scope personal access token (PAT), the e-mail sign-in flow (the password is
sent once, to `POST /api/webapp-auth` on the server shown to the user) and that state is kept fresh by polling, with
native SRPC a later milestone arriving as an additional adapter. Live updates (roadmap M5) is that milestone. Research
2026-12-10 found:

- a PAT cannot log in over SRPC;
- an install registers as a client app with e-mail, a client-made GUID and AuthKey, and optionally the account
  password, which adds the client even when the account's registration window is closed;
- each new client makes Supla send one e-mail;
- SRPC carries channel values but not `possibleActions`, history, schedules or icons, and its action results mean
  "dispatched";
- Supla's C client verifies no certificate;
- the cloud's own SRPC server is on its own host at port 2016.

## Decision

Carried forward from ADR-0018 unchanged:

- **API.** REST, pinned to version 3 (`/api/3/`), for everything except the live values below.
- **Token.** A PAT holding exactly the ten scopes `channels_r`, `channels_rw`, `channels_ea`, `locations_r`,
  `scenes_r`, `scenes_ea`, `channelgroups_r`, `channelgroups_ea`, `schedules_r` and `schedules_rw`, all required and
  checked through `GET /api/3/token-info` at sign-in and at every session start. A token missing one, or refused at
  start, is not used: the app signs out and the sign-in screen names the missing scopes.
- **Getting the PAT.** After an e-mail and password sign-in the app creates `Ostoja · <install id>` with exactly these
  scopes, or the user pastes one made in the web UI.
- **Session.** The PAT stays until the user signs out, revokes it, or the start check fails.

Changed or new:

- **E-mail sign-in flow.** The app sends the e-mail and password to `POST /api/webapp-auth` on the server shown to the
  user, creates the PAT, deletes the install's earlier PATs and drops the short-lived token, as before. Then it sends
  the password once more, to register the install over SRPC (variant D), to the account's cloud host on port 2016,
  only when that host passes the host rule: `*.supla.org` for the default sign-in server, and exactly the typed host
  for another server (stricter than sign-in itself). The screen names both destinations. The
  password and the short-lived token are never stored or logged.
- **Live values.** SRPC brings channel values only, for the kinds and fields live-updates design §5.4 covers; other
  fields and kinds stay on REST.
- **What the phone keeps.** The PAT; and, for installs registered over SRPC, the SRPC host, the e-mail, a GUID and an
  AuthKey (16 bytes each from a CSPRNG) in secure storage. Later SRPC sessions log in with e-mail and AuthKey, only
  to the stored host. Installs signed in with a pasted PAT do not use SRPC.
- **Trust.** TLS to the account's cloud host, port 2016, verified against the system's trusted CAs and the host name,
  never unverified.
- **Lifecycle and fallback.** SRPC is connected only while the app is in the foreground, reconnecting with a back-off
  from 2 s to 60 s; a refused login or a protocol error stops it until the next app start. REST polling continues:
  every 60 s while SRPC is connected and every listed channel is covered, otherwise every 10 s.
- **Sign-out.** Forgets the PAT and the SRPC identity on the phone; the PAT and the client app stay in the account.

## Consequences

- Covered values show as the cloud pushes them; REST traffic drops while SRPC is connected.
- The password reaches a second host; the phone stores the account e-mail (personal data) and a login secret
  (AuthKey) for registered installs.
- Each e-mail sign-in adds a client app to the account and triggers one Supla e-mail; old ones stay until the user
  removes them in the web UI.
- If the hosted certificate does not pass system verification, SRPC never connects and the app keeps polling.
- Two transports per account to keep working; the fake cloud gains an SRPC server and the live suite an opt-in test
  that registers once.
- ADR-0018's consequences on the ten scopes still hold.
- The Rust cloud (M9) must serve SRPC compatibly for live updates to work against it.
