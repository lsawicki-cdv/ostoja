# 0002. Mobile app uses the Supla Cloud REST API with a personal access token

Date: 2026-11-11
Status: superseded by ADR-0014
Feature: mobile-app-foundation

## Context

The official Supla apps use the native SRPC protocol for almost everything and get REST tokens over SRPC. The Supla
Cloud REST API on its own covers channel lists, states (one polling endpoint), actions, scenes, schedules and
history, with three ways to authenticate: OAuth authorization code (no PKCE), a webapp password grant, and personal
access tokens (PATs) that never expire and encode the cloud URL. There is no REST push channel. Ostoja's first app
must stay simple and must later work against a self-hosted cloud and Ostoja's own Rust cloud.

## Decision

- The mobile app talks to Supla Cloud over the REST API, pinned to version 3 (`/api/3/`).
- It authenticates with a PAT the user creates in the cloud web UI (scopes `channels_r`, `channels_ea`,
  `locations_r`), checked at sign-in through `GET /api/3/token-info`; the cloud URL comes from the token, with
  manual entry as fallback.
- State is kept fresh by polling `GET /api/3/channels/states` while a screen is visible.
- Native SRPC (live updates, e-mail login) is a later milestone (roadmap M5) and arrives as an additional adapter,
  not a replacement.

## Consequences

- Smallest client: plain HTTPS, one secret, works against any compatible cloud including the future Rust cloud.
- State lags by up to one polling interval; no notifications until SRPC/push milestones.
- A PAT that never expires is a long-lived secret on the phone: stored in Keystore-backed secure storage, revocable
  from the cloud web UI.
- The Rust cloud (M9) must implement this REST subset compatibly before the app can switch to it.
