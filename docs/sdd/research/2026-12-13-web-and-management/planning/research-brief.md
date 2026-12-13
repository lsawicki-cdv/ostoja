# Research brief: web and management (M7b, issue #27)

Date: 2026-12-13 · Tier: L1 · Type: mixed

## Question

What does the Supla Cloud web UI let a user do, through which REST API v3 calls and token scopes? What would a web
build of Ostoja need: browser access to the cloud (CORS), web-ready dependencies, and a token-scope strategy?
GitHub issue #27, part of #24 (roadmap M7b).

Sub-questions:

1. **Feature inventory.** What does the web UI (cloud.supla.org) offer, grouped as: devices, channels, locations,
   access IDs, client apps, schedules, scenes, channel groups, reactions, notifications, direct links, icons,
   history export, account, integrations (for example OAuth apps, MQTT, webhooks, Alexa or Google Home)?
2. **Per feature:**
   - the REST v3 endpoint or endpoints, and the HTTP method;
   - the required scopes;
   - the request and response shape, as far as a design needs it;
   - destructive or hard-to-undo effects, such as deleting a device, resetting counters or deleting history;
   - whether a personal access token can do it, or whether it is limited to the web app's own token
     (`webapp-auth`) or to some other auth.
3. **Mobile gap.** Which of these features does the official Supla Android app (`supla-android`) lack? Which of
   them are worth adding to Ostoja's mobile build? Answer that with evidence on effort and risk, not a decision.
4. **CORS.** Does the cloud (`svr*.supla.org` and the default cloud host) send CORS headers for `/api/3/*` and for
   `POST /api/webapp-auth` to a browser origin? What does `supla-cloud`'s configuration say, and what does a
   read-only preflight or GET show? If CORS is missing, what are the options: a proxy and what it would see, a
   self-hosted cloud (M8), or other?
5. **Flutter web readiness.**
   - Does each dependency in `apps/mobile/pubspec.yaml` support the web target?
   - Where does `lib/` use `dart:io`, `File`, `Socket` or `SecureSocket`, for example the history store, SRPC and
     `main.dart`?
   - What replaces them on the web, and what has no web equivalent, such as SRPC over raw TLS?
   - Where would a token be stored in the browser?
6. **Token scopes.** Which scopes does each management feature need? Compare one broad PAT, several PATs, and
   re-authentication, with what the cloud allows (scope list, PAT creation, `webapp-auth` scopes and lifetime).
   This is input to an ADR superseding ADR-0018 (ten-scope token).

## Scope

Included:

- the `supla-cloud` checkout (Symfony controllers, routes, scopes, CORS configuration, and the Vue frontend for the
  feature list);
- `supla-core` where the cloud relays to devices;
- `supla-android`, `supla-ios` for the mobile gap;
- all under `/home/lsawicki/Projects/CDV/supla/` (read-only);
- Ostoja's app code, `pubspec.yaml`, ADRs (0015, 0016, 0018, 0020, 0021) and SDD artifacts;
- public Supla documentation (API docs, Swagger, forum);
- Flutter and pub.dev pages for web support.

Excluded:

- design decisions: which features to build, UI and architecture;
- M8 and M9 beyond what the CORS options need;
- iOS build details.

Constraints:

- **Live probes are read-only.** Allowed: GET and an OPTIONS preflight to the account's cloud, with the token from
  `~/.config/ostoja.env`. No POST, PUT, PATCH or DELETE, and nothing on the safe channel but `STOP`; no live write
  is needed for this research. `POST /api/webapp-auth` is not called (three wrong passwords lock sign-in); its CORS is
  read from code, or from an OPTIONS preflight only.
- **Never record secrets or identifiers:** the token, host, captions, ids, e-mail, password, GUIDs, IPs, MACs.
  Findings name the cloud as "the account's cloud".
- **No GPL code copied** into Ostoja; findings cite file and line.

## Success criteria

- An inventory table: feature group, endpoints, scopes, PAT or webapp-only, destructive effects, and a source for each
  row.
- A CORS answer with evidence from code and a read-only probe, and the options if it is missing.
- A per-dependency web-support list and the `dart:io` places in `lib/`.
- A token-scope comparison, as input to the ADR.
- A proposed order of management features with reasons (effort, risk, value), and the open design questions.
