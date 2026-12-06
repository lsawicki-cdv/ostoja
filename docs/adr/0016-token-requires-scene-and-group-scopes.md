# 0016. The app's token also needs the scene and channel-group scopes

Date: 2026-12-06
Status: proposed, supersedes ADR-0015
Feature: scenes-groups-schedules

## Context

ADR-0015 decided that the app authenticates with a personal access token (PAT) holding exactly `channels_r`,
`channels_rw`, `channels_ea` and `locations_r`, all four required and checked through `GET /api/3/token-info` at
sign-in and at every session start. The user gets the PAT by e-mail sign-in, which makes the app create it, or by
pasting one made in the Supla Cloud web UI.

Feature scenes-groups-schedules (roadmap M4) adds scenes and channel groups. Research
`docs/sdd/research/2026-12-06-scenes-groups-schedules/research.md` found the following:

- **Scopes.** Listing scenes needs `scenes_r` and running or stopping them needs `scenes_ea`. Listing groups needs
  `channelgroups_r` and acting on them needs `channelgroups_ea`. An `_ea` scope does not imply `_r` (K8).
- **PATs.** A PAT can carry these scopes, but its scopes are fixed when it is created, because there is no edit route
  (K8).
- **Missing scope.** A call without its scope gets 403, which the app treats as a lost sign-in (K9).

The engineer chose (2026-12-06) to require the new scopes from everyone, as ADR-0014 did for `channels_rw`, rather
than make scenes and groups optional per token.

## Decision

- **API.** The mobile app talks to Supla Cloud over the REST API, pinned to version 3 (`/api/3/`), as ADR-0015
  decided.
- **Token.** It authenticates with a PAT holding eight scopes, all required:
  - `channels_r`, `channels_rw`, `channels_ea`;
  - `locations_r`;
  - `scenes_r`, `scenes_ea`;
  - `channelgroups_r`, `channelgroups_ea`.

  They are checked through `GET /api/3/token-info` at sign-in and at every session start. A token missing one, or
  refused at start, is not used. The app signs out, clearing the token and the on-device history, and the sign-in
  screen names the missing scopes and says how to get a new token.
- **Getting the PAT.** The user gets it one of the two ways ADR-0015 decided:
  - after an e-mail and password sign-in, the app creates the PAT `Ostoja · <install id>` with exactly these eight
    scopes;
  - or the user pastes one made in the Supla Cloud web UI.

- **E-mail sign-in flow** (unchanged from ADR-0015). The app sends the e-mail and password once, to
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
  web UI with the eight scopes.
- **What the token can do.** The token on the phone can also run and stop any scene and act on any channel group.
  This moves real devices, as `channels_ea` already does. It cannot create, change or delete scenes, groups or
  schedules.
- **Live token.** The live suite's token in `~/.config/ostoja.env` must be regenerated with the eight scopes before
  the next `just live`.
- **Later features.** A later feature that needs another scope, such as schedules, either adds it the same way, with
  another one-time sign-in, or decides on optional scopes in its own ADR.
- **Rust cloud.** The Rust cloud (M9) must implement the scene and channel-group routes and scope names
  compatibly.
