# 0018. The app's token also needs the schedule scopes

Date: 2026-12-08
Status: proposed, supersedes ADR-0016
Feature: cloud-schedules

## Context

ADR-0016 decided that the app authenticates with a personal access token (PAT) holding exactly eight scopes:
`channels_r`, `channels_rw`, `channels_ea`, `locations_r`, `scenes_r`, `scenes_ea`, `channelgroups_r` and
`channelgroups_ea`. All of them are required and checked through `GET /api/3/token-info` at sign-in and at every
session start.

Feature cloud-schedules (roadmap M4b) lists the account's cloud schedules and turns them on and off. Research
`docs/sdd/research/2026-12-06-scenes-groups-schedules/research.md` found the following:

- **Scopes.** Listing schedules needs `schedules_r`. Turning one on or off needs `schedules_rw`, which also allows
  creating, changing and deleting schedules; there is no narrower scope (K6–K8).
- **PATs.** A PAT's scopes are fixed when it is created (K8).
- **Missing scope.** A call without its scope gets 403, which the app treats as a lost sign-in (K9).

The engineer chose (2026-12-08) to require the schedule scopes from everyone, as ADR-0014 and ADR-0016 did, rather than
make schedules optional per token. `channels_r` and `channels_rw` are both required today and both reported by
`token-info`, so the schedule pair follows the same pattern.

## Decision

- **API.** The mobile app talks to Supla Cloud over the REST API, pinned to version 3 (`/api/3/`), as ADR-0015
  decided.
- **Token.** It authenticates with a PAT holding ten scopes, all required:
  - `channels_r`, `channels_rw`, `channels_ea`;
  - `locations_r`;
  - `scenes_r`, `scenes_ea`;
  - `channelgroups_r`, `channelgroups_ea`;
  - `schedules_r`, `schedules_rw`.

  They are checked through `GET /api/3/token-info` at sign-in and at every session start. A token missing one, or
  refused at start, is not used. The app signs out, clearing the token and the on-device history, and the sign-in
  screen names the missing scopes and says how to get a new token.
- **Getting the PAT.** The user gets it one of the two ways ADR-0015 decided:
  - after an e-mail and password sign-in, the app creates the PAT `Ostoja · <install id>` with exactly these ten
    scopes;
  - or the user pastes one made in the Supla Cloud web UI.
- **E-mail sign-in flow** (unchanged from ADR-0016). The app sends the e-mail and password once, to
  `POST /api/webapp-auth` on the server shown to the user: `cloud.supla.org` by default, or an https address the
  user types. It then uses the short-lived token from the answer, on the account's cloud, to do three things:
  - create the PAT;
  - after the PAT is verified and saved, delete this install's earlier PATs, which carry the same name;
  - drop the short-lived token, which then expires on its own.

  The password and the short-lived token are never stored or logged.
- **Session** (unchanged). The PAT stays until the user signs out, revokes it, or the start check fails. Sign-out
  forgets the PAT on the phone only.
- **Polling and SRPC** (unchanged). State is kept fresh by polling the REST API while a screen is visible, and native
  SRPC remains a later milestone (roadmap M5) that arrives as an additional adapter.

## Consequences

- **Every existing user signs in again once.** At the first start after the update, the start check fails and the
  app signs out. E-mail users sign in again, which replaces their PAT. Users with a pasted PAT make a new one in the
  web UI with the ten scopes.
- **What the token can do.** The token on the phone can also create, change, delete, turn on and turn off any of the
  account's schedules. The app only turns them on and off, but a leaked token is not limited by the app. A schedule
  makes the cloud move devices later, with nobody watching.
- **Live token.** The live suite's token in `~/.config/ostoja.env` must be regenerated with the ten scopes before the
  next `just live`.
- **Later features.** A later feature that needs another scope either adds it the same way, with another one-time
  sign-in, or decides on optional scopes in its own ADR.
- **Rust cloud.** The Rust cloud (M9) must implement the schedule routes and scope names compatibly.
