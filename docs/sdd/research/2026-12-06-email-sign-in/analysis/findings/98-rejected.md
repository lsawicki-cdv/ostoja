# Rejected Information

Research question: which route lets Ostoja sign in with e-mail and password (password route, OAuth authorization
code, SRPC token); see `../../planning/research-brief.md`.
Scope: in: Ostoja repo, M1 research, supla-cloud/core/android/ios at pinned SHAs, Supla docs, wiki, forum,
Flutter OAuth packages. Out: design decisions, code, live sign-in, copying GPL-2.0 code.

Merged from the "Rejected Information" tables of all ten findings files; duplicates folded (noted in the Source
column).

## Out of scope (different module or component)

| # | Information | Source | Why Rejected | Re-include If |
| --- | --- | --- | --- | --- |
| 1 | Target-cloud registration/removal flows, AD registration tokens, public-client catalog JSON and caching | auth-code; multiserver | Operator flows of a private cloud, not a sign-in path | M8/M9 broker design |
| 2 | Broker hardening: trusted-peer DNS pinning, SSRF guards, capability checker internals, mapped-client race and migration SQL | multiserver; scopes-limits; gaps-code; auth-code | Cloud-side implementation | Ostoja's Rust cloud implements the broker contract (M8/M9) |
| 3 | AD endpoints for device unlock, weather, energy prices, ESP updates | multiserver | Unrelated to sign-in | Never for this feature |
| 4 | SRPC channel/location/scene packs, live-update and action calls (`EXECUTE_ACTION`, `CS_CALL_SET_VALUE`) | srpc #1, #3 | Token acquisition needs none of them | A route sending actions over SRPC (M5) |
| 5 | SRPC device registration (calls 60–76), push-token call 1120, OCR, MQTT/Alexa/Google server config | srpc #2, #5, #6 | Other actors or features | Rust devices, notifications, OCR milestones |
| 6 | Mill cloud JWT refresh pattern | signin | Different integration (M10) | Shared token-provider design |
| 7 | `supla-server` access-token provider, state-webhook refresh | signin | Server side | Broker or M6 notifications |
| 8 | MQTT enablement on consent, `state_webhook`/`mqtt_broker` scope rules | scopes-limits; gaps-code | Scopes the app does not request | MQTT or webhook milestone |
| 9 | Password hashing/md5 migration, password reset and e-mail flows, registration UI and cookie/regulations checkbox | test-safety-rules #1–2; scopes-limits | Account lifecycle, not sign-in | In-app "forgot password" or account creation |
| 10 | Channel-list, thermostat, cover, light, meter, schedule screens | signin | Not on the token path beyond `onUnauthorized` | Every screen's error handling is reworked |
| 11 | flutter_appauth iOS/macOS, flutter_web_auth_2 desktop features | gaps-code | Android only today | iOS or desktop target (M7) |
| 12 | Unrelated search hits (Google, Roblox, Supabase, dify, other vendors' OAuth docs, unrelated Supla forum threads on MQTT, local API, MEW-01) | deployment; scopes-limits | Different products or topics | Comparison with other vendors added |

## Out of scope (different information layer or owner)

| # | Information | Source | Why Rejected | Re-include If |
| --- | --- | --- | --- | --- |
| 13 | Webapp grant details in the auth-code file; auth-code details in the password file; per-client lifetimes | auth-code; password-grant | Owned by the other route's gatherer; merged in 00-summary | — (merged) |
| 14 | PAT creation endpoints and limits | auth-code; password-grant | Current route | A hybrid "sign in, then mint a PAT" route is considered (now relevant: see research.md K9) |
| 15 | `download_token` / `channels_files` in webapp token response | gaps-code; password-grant | Not needed for sign-in | Design needs file download tokens |
| 16 | Deprecated `restapi` scope, legacy `api_N` usernames | gaps-code | Legacy compatibility | Old API v1 clients |
| 17 | AppAuth/Custom Tabs internals; RFC 6749/7636/8252 text | auth-code | Facts taken from code | Implementation spike or conformance question |
| 18 | Test-harness details: `serve.dart` prints the test token, recorder reads the live token, sanitiser and smoke tests not read, Android config tests, Patrol sign-in call count, live STOP-only rule | test-safety-tests #1–7; test-safety-rules #7–8; signin | Harness or standing rules, not route facts | The chosen route changes the UX suite, recorder or live suite |
| 19 | ADR-0014 history, `needsUrl` flag never reset (minor UI bug), clipboard/host rationale | signin | Already captured or minor | Sign-in screen rework (the `needsUrl` flag is worth fixing then) |
| 20 | Per-user API limit tuning command, server throttling constants (50 concurrent registrations, authkey cache 2000) | scopes-limits; srpc #4 | Operator tuning | Rate-limit design needs numbers |
| 21 | Full `server-info` config object (limits, retention, reCAPTCHA site-key field) | deployment | Not authentication | Captcha on password login becomes a question |
| 22 | Commits between v26.11.01 and v26.11.02 (annotations, lint) | deployment | Do not touch OAuth | A token or client change is suspected |
| 23 | Live `token-info` values for the engineer's PAT | signin | Values must not be written down | Live-suite owner approves reading `expiresAt` |

## Insufficient evidence

| # | Information | Source | Why Rejected | Re-include If |
| --- | --- | --- | --- | --- |
| 24 | Contact mailbox for public-app approval (2022 forum snippet) | deployment | Snippet only, thread unreadable | Forum readable or Supla confirms |
| 25 | Old GitHub issues (#109, #243, #245, #259, #494) | multiserver; scopes-limits | Historical, superseded by code at SHA | A contradiction needs history |
| 26 | M1 Android status-screen authorisation not traced | test-safety-rules #6 | M1 gap | SRPC route chosen |
| 27 | Android relaxed TrustManager for non-`.supla.org` hosts | gaps-code; test-safety-rules #5 | Official-app security note, kept as one fact under K16 | Ostoja copies the official app's TLS handling |
| 28 | Unexamined Dart auth packages (`solid_auth`, `keycloak_client`, …) | gaps-code | Not opened | Loopback listener needed and none of the examined ones fit |

## Summary

- Findings files: 10 (8 gatherers).
- Rejected rows before folding: 74; after folding: 28 groups.
