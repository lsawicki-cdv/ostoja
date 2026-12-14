# Research brief: live-updates (roadmap M5)

Date: 2026-12-10 · Tier: L1 · Type: mixed

## Question

What does Ostoja's Flutter app need to know to receive live channel values and action results over Supla's native
client protocol (SRPC over TLS) instead of, or next to, REST polling, and may it implement that protocol without
becoming GPL-2.0?

Sub-questions:

1. **Transport and framing:** host/port, TLS version and certificate checks (Supla's "TLS 2016"), packet framing,
   protocol versions, keep-alive (ping), and what the server sends a client after registration.
2. **Login:** how a client registers (`REGISTER_CLIENT` variants): Access ID + password, e-mail (and whether e-mail
   registration needs the account to enable "client registration"), GUID and AuthKey per install, what the server
   returns, failure codes, and whether a PAT or the password from `email-sign-in` (ADR-0015) can be reused. Does a new
   client have to be approved in the cloud?
3. **Cloud address:** how a client finds the SRPC server for an account (autodiscover, `target_url`, the cloud URL in
   the PAT) and whether it matches the REST host.
4. **Live data:** which messages carry channel values, extended values (meters, thermostats, battery), channel and
   location lists, scenes and groups, and action/execute results; how values map to what the app shows today
   (`ChannelState` per kind, ADR-0007), and which REST data still has to come from REST.
5. **Actions over SRPC:** `EXECUTE_ACTION` / set-value and their results, versus the app's REST `PATCH` path. In scope
   to know; whether to use it is a design decision.
6. **Mobile lifecycle:** behaviour when the app goes to background, reconnect and back-off, battery cost, how the
   official Android and iOS apps handle it.
7. **Licence (roadmap open question):** Supla protocol code (`supla-common/proto.h`, `srpc.c`) is GPL-2.0, Ostoja is
   Apache-2.0. What does porting the structures mean, what makes an implementation clean-room, how have other
   third-party clients (any language) handled it, and does Supla publish a protocol specification separate from the
   code.
8. **Testing:** how to fake an SRPC server for tests (the fake cloud is a Dart `HttpServer`), and whether a live
   read-only SRPC test is possible without side effects (does registering a client create a visible client app
   record on the account?).
9. **Dart/Flutter fit:** `SecureSocket` with the needed TLS settings, byte-level parsing, isolates; any existing Dart
   or other open-source SRPC clients.

## Scope

Included: the client side of SRPC (client ↔ server), local Supla repositories under `/home/lsawicki/Projects/CDV/supla`
(`supla-core`, `supla-android`, `supla-ios`, `supla-cloud`), Ostoja's code and docs, the M1 research
(`docs/sdd/research/2026-11-11-mobile-app-foundation/`, especially `core-protocol-framing.md`,
`core-client-registration.md`, `ios-transport-auth.md`), public web sources (Supla docs, forum, GitHub, licence
guidance).

Excluded: the device side of SRPC (M11), the server side (M9), push notifications (M6), self-hosting (M8), design
choices (what to build): research gathers evidence only.

Constraints: no live SRPC connection in this phase (registering a client may change the account); never record the
token, cloud host, captions, ids, e-mail or password. Findings cite file and line for local sources and URLs for web
sources. Reading GPL code for facts is fine; no code is copied into findings beyond identifiers and numbers.

## Success criteria

- Each sub-question has an answer with a confidence level, or is listed as open.
- The licence question has the facts the engineer needs to decide (not the decision).
- The design phase gets a list of open design questions.
