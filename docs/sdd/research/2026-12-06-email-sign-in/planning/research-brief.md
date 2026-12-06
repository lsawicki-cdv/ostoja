# Research brief: email-sign-in

Status: draft
Feature: email-sign-in (roadmap M3b) · Tier: L1 (docs/sdd/psp.md) · Branch: `email-sign-in` (from `main` at
bdb3d45)
Research type: **mixed**. Internal sources: the Ostoja sign-in flow, token store, `DecodeCloudAccount`, ADR-0002,
ADR-0014 and the M1 research (K2, K4, K16). External sources: Supla Cloud OAuth/auth endpoints, supla-cloud,
supla-core and supla-android source, Supla docs and forum.

Classification self-check: the route has to be chosen from how an external product (Supla Cloud and the official
Supla apps) authenticates clients. Answering that needs current public sources, so the type is mixed.

## Goal

Gather the evidence to design sign-in with the Supla account's e-mail and password, with the personal access token
(PAT) kept as an option. Compare three candidate routes:

- **(a) Password grant.** The webapp's OAuth `password` grant: 1200 s token, no refresh (M1 research K4).
- **(b) Authorization code.** OAuth with a client registered in the cloud: 3600 s token, 60-day rotating refresh,
  no PKCE (K4).
- **(c) SRPC.** The official apps' e-mail registration over SRPC, which yields a REST bearer token (K2). This would
  pull part of M5 forward.

## Research questions

1. **Password grant (a).** Endpoint, request fields and client credentials (is a public webapp client id/secret
   needed, and can a third party use it?). Token lifetime, scopes granted (does it cover `channels_r`,
   `channels_rw`, `channels_ea`, `locations_r`?) and whether refresh exists. Behaviour with two-factor auth, account
   lock, captcha and rate limits. How a multi-server account is handled: the autodiscover / target cloud lookup by
   e-mail. Terms or policy that forbid third-party use.
2. **Authorization code (b).** How a client is registered: per user in the web app, or public/official. Redirect
   URI rules for a mobile app (custom scheme, app link, loopback). PKCE support today, refresh token rotation and
   lifetimes. Scopes, consent screen and revocation. Behaviour on `cloud.supla.org` versus self-hosted and
   broker/target clouds (ties to M8/M9). Usable with Flutter packages such as `flutter_appauth` or
   `flutter_web_auth_2`?
3. **SRPC e-mail registration (c).** The message sequence the official apps use (registration by e-mail, the
   superuser authorisation by password, the request that returns the REST token: `oauth_token` request), the
   protocol version needed, TLS and the port (2016), the token's lifetime and scopes, and whether the device/client
   registration must first be enabled in the web app. What part of M5 (Dart SRPC client) it would need. GPL-2.0
   implications (clean-room only).
4. **Current app.** How sign-in, `DecodeCloudAccount` (token to URL), `SaveAccessToken`, `CheckSavedToken`, the
   scope check (ADR-0014), `SecureAccessTokenStore`, the per-account HTTP client, sign-out and error mapping are
   built, and what each route would change, including handling of an expiring token (re-login, refresh during polling,
   history sync).
5. **Testing and safety.** What the fake cloud would need for each route (token endpoint, refresh, SRPC server?), what
   a live test could cover without storing a password, and how the password is handled (never stored, never logged).
   Threat-relevant facts: phishing surface of an in-app password form versus a browser flow, token storage.

## Scope

- In: the Ostoja repository (`apps/mobile`, `packages/supla_fake_cloud`, `docs/`), the M1 research findings
  (`docs/sdd/research/2026-11-11-mobile-app-foundation/analysis/findings/cloudrest-auth.md`,
  `android-findings.md`, `core-client-registration.md`, `ios-transport-auth.md`), public supla-cloud, supla-core
  and supla-android / supla-ios repos (read for behaviour, not copied), Supla docs and forum, Flutter OAuth packages.
- Out: design decisions, code, any live request that signs in with a password or changes the account, copying
  GPL-2.0 Supla code.

## Constraints

- Every finding cites a URL (with access date and, for source code, a commit SHA) or `file:line`.
- No token, password, e-mail, cloud host, captions or ids in any file.
- No live sign-in; live reads only with the existing PAT, if any.

## Success criteria

- Each route has: endpoints or messages, lifetimes, refresh, scopes, client registration needs, multi-server
  handling, third-party usability, and a confidence level per fact; contradictions listed.
- A list of app files, tests and fake-cloud parts each route touches.
- The open questions the design must decide.
