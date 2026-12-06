# 0015. E-mail sign-in creates the app's own personal access token

Date: 2026-12-06
Status: proposed, supersedes ADR-0014
Feature: email-sign-in

## Context

ADR-0014 decided that the mobile app authenticates with a personal access token (PAT) that the user creates in the
Supla Cloud web UI. The PAT needs `channels_r`, `channels_rw`, `channels_ea` and `locations_r`, checked through
`GET /api/3/token-info` at sign-in and at every session start. The engineer wants Ostoja to replace the official
Supla app for other users later (2026-12-06), so a user should be able to sign in with their Supla e-mail and
password and stay signed in until they sign out, as in the official app.

Research `docs/sdd/research/2026-12-06-email-sign-in/research.md` compared the routes:

- **The cloud's password route.** `POST /api/webapp-auth` takes only the e-mail and password, finds the account's
  cloud through autodiscover, and returns a token. That token covers every scope, lasts about 1200 s and has no
  refresh (K1, K2). It is undocumented for third parties, but not forbidden (K3).
- **OAuth authorization code.** It needs either a client per user and per cloud, or a public client approved by
  Supla with its secret embedded in the app, plus refresh handling (K5, K6).
- **The SRPC token.** It cannot send actions (K8).
- **Creating a PAT.** A token from the password route can create a PAT through `oauth-personal-tokens` (K9).

## Decision

- **API.** The mobile app talks to Supla Cloud over the REST API, pinned to version 3 (`/api/3/`), as ADR-0014
  decided.
- **Token.** It authenticates with a PAT holding `channels_r`, `channels_rw`, `channels_ea` and `locations_r`, all
  four required and checked as ADR-0014 decided. The user gets the PAT one of two ways:
  - The app creates it after an e-mail and password sign-in, which is the default on the sign-in screen.
  - The user pastes one made in the Supla Cloud web UI, with the cloud URL taken from the token or typed, as before.
- **E-mail sign-in flow.** The app sends the e-mail and password once, to `POST /api/webapp-auth` on the server shown
  to the user. That server is `cloud.supla.org` by default, or an https address the user types. The app then uses
  the short-lived token from the answer, on the account's cloud, to do three things:
  - create a PAT named `Ostoja · <install id>` with exactly the four scopes;
  - after the PAT is verified and saved, delete this install's earlier PATs, which carry the same name;
  - drop the short-lived token, which then expires on its own.

  The password and the short-lived token are never stored or logged.
- **Session.** The PAT stays until the user signs out, revokes it, or the start check fails, as ADR-0014 decided.
  Sign-out forgets the PAT on the phone only: the app holds no token that could delete it.
- **Polling and SRPC.** State is kept fresh by polling `GET /api/3/channels/states`, and native SRPC remains a later
  milestone (roadmap M5) that arrives as an additional adapter, both as ADR-0014 decided.

## Consequences

- **Staying signed in.** Users stay signed in the way they do today. The token on the phone never expires and has
  exactly the four scopes, never the password route's broader set.
- **Reliance on an undocumented route.** The app depends on `POST /api/webapp-auth` and on the PAT routes, which
  Supla does not document for third parties. If Supla changes or closes them, e-mail sign-in fails, and users can
  still sign in with a token made in the web UI. The opt-in live test shows such a change.
- **Visible PATs.** The user's Supla account lists one `Ostoja · <install id>` PAT per signed-in install. A
  reinstall gets a new install id, so its earlier PAT stays until the user revokes it in the web UI.
- **Password handling.** The password crosses the phone once per sign-in, to the server shown on screen. With
  `cloud.supla.org`, Supla's broker forwards it to the account's own cloud.
- **Live suite.** It gains an opt-in test that signs in with an e-mail and password from `~/.config/ostoja.env`,
  creates a PAT and deletes it.
- **Rust cloud.** It (M9) must implement `webapp-auth` and the PAT routes compatibly, if it is to support e-mail
  sign-in.
