# 0014. The app's token also needs channels_rw, checked at every session start

Date: 2026-12-03
Status: accepted, supersedes ADR-0002
Feature: channel-writes

## Context

ADR-0002 chose the Supla Cloud REST API v3 with a personal access token (PAT) holding `channels_r`, `channels_ea` and
`locations_r`, checked once at sign-in through `GET /api/3/token-info`. Feature channel-writes adds renaming a channel
and editing a thermostat's weekly schedule, both `PUT /api/3/channels/{id}`, which the cloud allows only with
`channels_rw` (research `docs/sdd/research/2026-11-30-control-breadth/research.md` K9, K10). A PAT's scopes cannot be
edited: a user who needs a new scope generates a new token in the Supla web app and revokes the old one. The cloud
answers 403 to a `PUT` without the scope, and the app treats every 401/403 as a lost sign-in. A token saved before
this change is never checked again, because the app verifies scopes only at sign-in.

The engineer chose (2026-12-03) to require the scope from everyone rather than enable writes only for tokens that
have it.

## Decision

- The mobile app talks to Supla Cloud over the REST API, pinned to version 3 (`/api/3/`), as ADR-0002 decided.
- It authenticates with a PAT the user creates in the cloud web UI, with scopes `channels_r`, `channels_rw`,
  `channels_ea` and `locations_r`, all four required. The cloud URL comes from the token, with manual entry as
  fallback, as before.
- The scopes are checked through `GET /api/3/token-info` at sign-in and again at every session start with a saved
  token. A token missing a required scope, or refused at start, is not used: the app signs out (the token and the
  on-device history are cleared, as on any loss of access) and the sign-in screen names the missing scopes and how to
  make a new token.
- State is kept fresh by polling `GET /api/3/channels/states` while a screen is visible, as ADR-0002 decided.
- Native SRPC is a later milestone (roadmap M5) and arrives as an additional adapter, as ADR-0002 decided.

## Consequences

- Every existing user must generate a new token once; the app tells them at the next start, before anything fails.
- The token on the phone can now change channel captions and configuration, not only read and act; it stays in
  Keystore-backed secure storage, never logged, revocable from the cloud web UI.
- One extra `GET token-info` per session start, run alongside the first list load so it never delays the list. When
  it cannot complete (no network, 5xx), the list stays and the check runs again at the next start; a write refused
  with 403 then signs the user out, as any 401/403 does.
- The live suite's token needs `channels_rw` too; the live suite still sends no `PUT`.
- The Rust cloud (M9) must implement `token-info` and the scope names compatibly, as ADR-0002 already required for the
  REST subset.
