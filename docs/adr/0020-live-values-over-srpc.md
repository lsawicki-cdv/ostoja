# 0020. Live channel values over SRPC, with REST polling as fallback

Date: 2026-12-10
Status: proposed
Feature: live-updates

## Context

The app keeps channel states fresh by polling the REST API every 10 s while a screen is visible (ADR-0002,
ADR-0018), which both decided that native SRPC would come later as an additional adapter. Research 2026-12-10 found:
a PAT cannot log in over SRPC; an install registers as a client app with e-mail, a client-made GUID and AuthKey, and
optionally the account password, which adds the client even when the account's registration window is closed; each
new client makes Supla send one e-mail; SRPC carries channel values but not `possibleActions`, history, schedules or
icons; SRPC action results mean "dispatched"; Supla's C client verifies no certificate; the cloud's own SRPC server
is on its own host at port 2016.

## Decision

- **Scope.** SRPC brings channel values only. Lists, captions, icons, `possibleActions`, actions, history, schedules,
  scenes and groups stay on REST.
- **Login.** An e-mail sign-in registers the install once over SRPC (variant D) with the password the user typed,
  named `Ostoja · <install id>`. The phone keeps the e-mail, a GUID and an AuthKey (16 bytes each from a CSPRNG) in
  secure storage; later sessions log in with e-mail and AuthKey. The password is never stored. Installs signed in with
  a pasted PAT do not use SRPC.
- **Server and trust.** TLS to the host of the account's cloud (from the PAT), port 2016, verified against the
  system's trusted CAs and the host name, never unverified.
- **Lifecycle.** Connected only while the app is in the foreground; reconnect with a back-off from 2 s to 60 s; a
  refused login or a protocol error stops SRPC until the next app start.
- **Fallback.** REST polling continues: every 60 s while SRPC is connected and only kinds SRPC fully covers are shown,
  otherwise every 10 s as before.
- **Sign-out.** Deletes the e-mail, GUID and AuthKey from the phone; the client app stays in the account.

## Consequences

- Covered values show as the cloud pushes them; REST traffic drops while SRPC is connected.
- The phone stores the account e-mail (personal data) and a login secret (AuthKey) for registered installs.
- Each e-mail sign-in adds a client app to the account and triggers one Supla e-mail; old ones stay until the user
  removes them in the web UI.
- If the hosted certificate does not pass system verification, SRPC never connects and the app keeps polling.
- Two transports per account to keep working; the fake cloud gains an SRPC server and the live suite an opt-in test
  that registers once.
- The Rust cloud (M9) must serve SRPC compatibly for live updates to work against it.
