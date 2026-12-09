# ostoja-signin findings

Category: ostoja-signin (local only) · Brief question: RQ4 · Layers: Modeling, Implementation
Source: repo at HEAD bdb3d45 (branch `email-sign-in`). Paths are relative to `apps/mobile/lib` unless shown
otherwise. Gathered 2026-12-06. The gatherer returned this text to the orchestrator, which saved it here
verbatim. No token, host, e-mail, caption or id appears here.

## 1. Current sign-in flow, step by step (confidence High, code at bdb3d45)

1. Start. `OstojaApp._start` (entry/config/app.dart:102-124) calls `store.load()` (line 106). A read failure clears
   the store and shows the message "Could not read the saved sign-in. Sign in again." (108-114). No account goes to
   `_showSignIn`. An account goes to `_showList(account, checkToken: true)` (123).
2. Sign-in screen. `SignInScreen` (entry/flutter/sign_in/sign_in_screen.dart) has an obscured token field (80-89,
   `obscureText: true`, line 82). Its copy asks for a PAT and lists the scopes as "Channels: Read, Modification,
   Action execution and Locations: Read" (71-78). "Paste token" reads the clipboard, then clears it (30-40, threat
   T1). The URL field appears only when `needsUrl` is set (98-109). "Continue" calls `decode()` (111-115). The
   screen shows "Sign in to <host>?" and the full URL before "Confirm and sign in" (117-127), which is threat T2.
3. Decode. `SignInController.decode()` (entry/flutter/sign_in/sign_in_controller.dart:47-73) calls
   `DecodeCloudAccount`. No request is sent. The `SuspiciousAddress`, `UrlNeeded` and `CleartextRejected` outcomes
   map to fixed texts (58-71).
4. `DecodeCloudAccount.call` (use_cases/decode_cloud_account.dart:38-45) takes the URL from `manualUrl`, or else
   from the token's last `.` segment (57-71, base64 with URL-safe alphabet and padding fixed up, then UTF-8). It
   rejects user-info (40) and `http` unless `allowCleartext` (41-43). The result is `CloudAccount(baseUrl, token)`.
   The token is never URL-decoded or validated beyond this.
5. Confirm. `SignInController.confirm()` (sign_in_controller.dart:76-98) calls `SaveAccessToken`
   (use_cases/save_access_token.dart:108-113). That calls `verifier.verify(account)` (109), which is `GET token-info`
   through `SuplaCloudRestClient.verify` (entry/adapters/supla_cloud_rest_client.dart:46-51). The scope string is
   split on spaces (48-49). Missing scopes go to `MissingScopes` (111). The set `requiredScopes` is at
   save_access_token.dart:77-82 (the four scopes). Only then is `store.save` called (112). Any exception is turned
   into text: `MissingScopes` (88-89), `DomainError` message (90-91), and a fixed "Could not sign in" for anything
   else (92-95, the threat T1 guard).
6. Storage. `SecureAccessTokenStore` (entry/adapters/secure_access_token_store.dart) keeps two keys,
   `ostoja.baseUrl` and `ostoja.token` (115-116), in `flutter_secure_storage`. `load` returns null unless both keys
   exist (121-126). `save` writes both (129-132). `clear` deletes both (135-138). There is no expiry key, no refresh
   key, and no version key.
7. Per-account client. `restClientFactory` (entry/config/app.dart:54-63) builds one `SuplaCloudRestClient(account)`.
   Its constructor (rest_client:32-36) stores `_account` and an `http.Client`, with a default 10 s timeout (34).
   `close()` is at line 43.
8. Token injection. The only place the token goes into a request is `_send` (rest_client:601-647). The base URL is
   built as `<baseUrl>/api/3/<path>` (608-610). The header is `Authorization: Bearer <token>` (611). The token is
   taken from `account ?? _account` (608), so the token is fixed when the client is constructed, unless a caller
   passes a different `CloudAccount` (only `verify` does, via the sign-in path).
9. Error mapping. `_send` maps transport errors to `NotReachable` (617-630). It maps HTTP 401 and 403 to
   `Unauthorized` (631-634). PUT 409 becomes `Conflict`, other PUT 4xx `ActionRejected` (635-640). 5xx becomes
   `ServerError` (641). Other 4xx becomes `ActionRejected` for actions and `ServerError` for reads (642-644).
   `_read` maps any decode or parse failure to `ServerError` (587-599).
10. Session start with a saved token. `_showList(checkToken: true)` (app.dart:171-188) builds the client through
    `_pendingClient` (173) and passes `account` into `_SignedIn` (180). `_SignedInState.initState` runs
    `_checkToken` (app.dart:293-294, 297-312). That calls `CheckSavedToken` (use_cases/check_saved_token.dart:127-130),
    which re-runs `token-info` and the scope check. Outcomes: `MissingScopes` or `Unauthorized` call
    `onUnauthorized(reason)` (302-305, 311). Any other error is ignored, and the list shows its own banner (306-309).
    ADR-0014 states this same policy.
11. Sign-out and loss of access. `_leave(reason)` (app.dart:191-202) is idempotent (`_inList` guard, 192). It calls
    `SignOut` (use_cases/sign_out.dart:142-157), which clears the token and then the history (152, best effort).
    Any failure in clearing the token is rethrown after the history clear. Then it returns to the sign-in screen
    with the reason (201). `_replaceStack` (127-132) removes the whole navigation stack.
12. Polling. `PollController` (entry/flutter/poll_controller.dart) runs every 10 s (14). After 3 failures it backs
    off to 60 s (15-16, 28-29). `_run` (66-96) catches every `Exception` (79-80). `DomainError` implements
    `Exception` (domain/errors/errors.dart:189), so every domain error counts as a failure. Pause and resume are
    handled in 37-45. A covered route cancels the timer (52-55).
13. Poll refresh. `ChannelListController._refresh` (entry/flutter/channels/channel_list_controller.dart:88-111) runs
    a full `ListChannels` load on the first run or after a reload failure (91, 94). Otherwise it runs
    `RefreshChannelStates` (94). On `DomainError` it calls `_handle(e)` (104) and rethrows (106). `_handle`
    (207-219) turns `Unauthorized` into `poll.onCovered()` followed by `onUnauthorized(message)` (209-211).
    `NotReachable` and `ServerError` set banners (212-215). Icons (`_loadIconsOnce`, 169-182) and pruning (157-165)
    start after a successful poll. Both swallow errors.
14. Writes. `_write` (channel_list_controller.dart:142-153) handles `Conflict` with a reload (145-147) and
    `Unauthorized` with `_handle` (148-150). `act` (184-205) uses `_handle` for non-`ActionRejected` domain errors
    (197-200). Each action then calls `poll.refreshNow()` (204).
15. History sync. `HistoryController.start` (entry/flutter/history/history_controller.dart:75-95) reads the stored
    samples first (78). It then calls `SyncChannelHistory` (86), which catches only `DomainError` (87-89).
    `_handle` (97-109) calls `onCovered` and `onUnauthorized` for `Unauthorized` (99-101). `SyncChannelHistory.call`
    (use_cases/sync_channel_history.dart:21-50) fetches the rows after the newest stored row (35-39) with no catch,
    so a failed fetch rethrows and writes nothing (doc 19-20). The history path is wired in app.dart:360-387, with
    `onUnauthorized` at line 373 and `_controller.poll.onCovered` at 372.
16. Wiring to the list. `ChannelListController` is built in `_SignedInState` (app.dart:277-288). Its
    `onUnauthorized` is `widget.onUnauthorized` (287), which is `_leave`. Ownership of the client passes to
    `_SignedIn`, which closes it in `dispose` (app.dart:318).
17. Entry. `main.dart:10-21` builds `SecureAccessTokenStore(const FlutterSecureStorage())` (15), `restClientFactory`
    (16), `FileHistoryStore(support)` (17), and `allowCleartext: kDebugMode` (19).

## 2. Where the code assumes the token never expires (confidence High unless marked)

Each item is a point where a route with a finite token lifetime or a refresh token would change the behaviour.

- A. The store holds one token and no expiry. `SecureAccessTokenStore` (secure_access_token_store.dart:115-132).
  `load` returns null when either key is missing (124). A new key for expiry or refresh would need handling for
  installs that have only the two old keys. The same applies to the stored URL, which is parsed with `Uri.parse`
  (125).
- B. `CloudAccount` has no expiry or refresh field (cloud_account.dart:160-164). Equality and hash use the token
  (166-171). So a rotated token gives a different account. That matters in `_pendingClient` (app.dart:155-162),
  which rebuilds the client when the account changes, and in `_showList`, which reuses it only for an equal account
  (173).
- C. The client captures its token at construction. `SuplaCloudRestClient` stores `_account` (rest_client:38) and
  reads the token from it per request (608-611). Nothing in the client can receive a new token after construction.
  Any refreshed token would need a new client, a token provider, or a mutable token source. Currently the only
  per-request override is `verify`, which passes its own account (46-51).
- D. `verify` reads only `scope` (rest_client:48). token-info also returns `expiresAt`, and no code in
  `apps/mobile/lib` reads it (grep found no `expiresAt` or `expires` in the app). The live-check record says the key
  is present (docs/sdd/evidence/mobile-app-foundation/live-api-check.md, section "Scopes"), without the value. The
  fake cloud's token-info response takes `expiresAt` from a fixture, which the sanitiser fixes at 0
  (packages/supla_fake_cloud/lib/src/sanitiser.dart:100-104). The fake server returns that map and overrides only
  `scope` (server.dart:155-158). It models no expiry.
- E. Unauthorized is terminal and conflates causes. `errors.dart:198-201` documents Unauthorized as "missing,
  expired or lacks a scope". `_send` maps both 401 and 403 to it (rest_client:632-634). The app's only response is
  `_leave` (app.dart:191-202), which clears the token and the history (sign_out.dart:142-157). There is no retry, no
  refresh and no re-login without the user. Once `Unauthorized` is raised, the code cannot tell an expired access
  token from a revoked one, or from a missing scope.
- F. Re-login path. The sign-in screen starts from an empty token and no password store exists
  (sign_in_screen.dart:80-89). `_leave` returns to `_showSignIn` (app.dart:134-153), which builds a fresh
  `SignInController` with `error = reason` (143). Recovery from an expired token is therefore a full manual sign-in,
  and the user sees the reason text only.
- G. Concurrent callers share one token with no coordination. Four independent request paths use the same client:
  the poll (channel_list_controller.dart:88-111), writes (142-153), history sync (history_controller.dart:86 via
  `SyncChannelHistory`), and icons (169-182). The poll's `_running` guard (poll_controller.dart:70-74) serialises
  polls only. Writes and history run outside it. A rotating refresh token (route b, per M1 K4) would race across
  these paths unless a single-flight step is added. Evidence: the paths in the cited lines are independent; no lock
  exists in the client (rest_client:601-647).
- H. The URL comes only from the token. `DecodeCloudAccount` returns `UrlNeeded` when the token has no decodable
  suffix and no manual URL is given (decode_cloud_account.dart:47-55). The UI shows the URL field only after that
  (sign_in_controller.dart:62-67, sign_in_screen.dart:98-109). A sign-in that has no token therefore has no URL
  source in the current code. The confirmation step at sign_in_screen.dart:117-127 shows the host decoded from the
  token. The `_decodeSuffix` logic (decode_cloud_account.dart:57-71) is specific to PATs.
- I. The checked-at-start rule is the only proactive check. ADR-0014
  (docs/adr/0014-token-requires-channels-rw-checked-each-session.md:26-28, 38-40) requires `token-info` at each
  session start with a saved token. A token refused at start signs the user out. No check runs between starts,
  except when a poll or write fails with 401 or 403.
- J. Threat model and design both state the no-expiry premise. Threats T1 and the residual risk
  (docs/sdd/threats/mobile-app-foundation.md:9, 22-23): "No residual risk is accepted beyond the token never
  expiring". Design (docs/sdd/design/mobile-app-foundation.md:365): "the PAT (... never expires)". These are
  declarative (section 5).
- K. Test coverage of the terminal path. Tests that exercise `Unauthorized` and sign-out exist
  (apps/mobile/test/integration/supla_cloud_rest_client_test.dart:864-865 "401 from a revoked token is
  Unauthorized"; apps/mobile/patrol_test/app_test.dart:559-562 "revoked token returns to sign-in";
  apps/mobile/test/widget/schedule_screen_test.dart:710-714). Test-suite detail belongs to the test-safety gatherer.

## 3. Per-route change map (app side only; no design decision taken)

The route facts (lifetimes, refresh, scopes, registration) come from the web gatherers. Only the app impact is
listed here, using the lifetimes in the brief (a: 1200 s, no refresh; b: 3600 s with a rotating refresh; c: SRPC
token, lifetime open).

### Route (a): password grant (token request with username and password, no refresh, M1 K4)

- New sign-in input: the screen (sign_in_screen.dart:80-89 is the only credential field today; the obscured-field
  pattern can be reused), the controller (sign_in_controller.dart:36-98; `setToken`, `decode`, `confirm` are
  token-only), and the copy (72-78, 139-142).
- New request: the token endpoint is not under `/api/3/`. `_send` builds only `<base>/api/3/<path>`
  (rest_client:608-610), so a new method or adapter is needed. `_send` is the only place that sets the header (611).
- Credentials must not persist (the design choice is the route's); password fields need the same clipboard and
  logging rules as T1 (sign_in_screen.dart:28-40 for the clipboard; no logging call exists in lib, grep found none).
- Token storage: add expiry (1200 s) to the two keys (secure_access_token_store.dart:115-132), and handle installs
  with the old keys (124).
- Expiry handling: no refresh, so every 401 or 403 leads back to sign-in (app.dart:191-202). The password is not
  kept, so the user must re-enter it (see F).
- Domain: new failure kinds (2FA, lock, captcha, rate limit) would be new subtypes of the sealed `DomainError`
  (errors.dart:189-221). The two exhaustive `switch (e)` blocks would then need new cases:
  channel_list_controller.dart:208-218 and history_controller.dart:98-108. Sign-in maps errors to text at
  sign_in_controller.dart:88-95.
- Use cases: a new password-sign-in use case; `SaveAccessToken` (save_access_token.dart:108-113) keeps the scope
  check and store call. `CheckSavedToken` (check_saved_token.dart:127-130) is unchanged.
- Multi-server: the URL is needed before the request, and the current code takes it only from the token
  (decode_cloud_account.dart:38-39, 57-71).
- Android: no manifest change needed. Cleartext stays forbidden in release (network_security_config.xml:3-6).

### Route (b): authorization code (client registered in the cloud; 3600 s access token, rotating refresh; M1 K4)

- Browser flow: no custom scheme or app-link intent filter exists. The manifest has only the MAIN/LAUNCHER filter
  (android/app/src/main/AndroidManifest.xml:11-31; the activity is `exported="true"`, 13, `launchMode="singleTop"`,
  14). The manifest would change.
- Dependency: `apps/mobile/pubspec.yaml:11-17` has no OAuth package (`flutter_appauth` or `flutter_web_auth_2`).
  The pubspec and root `pubspec.lock` would change.
- Sign-in screen: the paste UI (sign_in_screen.dart:80-127) would be replaced or joined by a "sign in in browser"
  path. The host confirmation (117-127) would need the URL from the user or the flow.
- Store: refresh token plus expiry in addition to the URL and access token (secure_access_token_store.dart:115-132).
  `CloudAccount` gains fields (cloud_account.dart:160-164). Equality (166-171) then compares the whole account, so
  every refresh changes identity (see B).
- Client: a token provider or single-flight refresh inside `_send` (rest_client:601-647), since the token is fixed
  at construction (38, 608-611). Refresh on 401 is possible only if the client can tell expiry from revocation (see
  E).
- Concurrency: poll, write, history and icon paths share one token (see G).
- Use cases and errors: `DecodeCloudAccount` (decode_cloud_account.dart) decodes a PAT suffix and would not apply to
  this route. The new flow needs state and PKCE handling in an adapter. The exhaustive `DomainError` switches are as
  above if new errors appear.
- Tests: `architecture_test.dart` keeps `domain/` and `use_cases/` free of `package:http` and Flutter; a new adapter
  must sit under `entry/`. `android_config_test.dart` checks the manifest and network config and would need an
  update for any new intent filter.

### Route (c): SRPC e-mail registration yielding a REST token (M5 pulled forward; lifetime open)

- No SRPC or OAuth code exists in `apps/mobile/lib` or `android/app/src/main` (grep for `srpc`, `2016`, `appauth`,
  `web_auth`, `pkce`, `oauth` returned only the manifest's own intent filter). A TLS socket, framing and message set
  would be a new adapter under `entry/adapters/` and a new port in `domain/repositories/`.
- The adapter would produce a REST bearer, which then goes through the unchanged `SaveAccessToken` scope check
  (save_access_token.dart:108-113) and store. The PAT path (`DecodeCloudAccount`) can stay, as ADR-0002 and
  ADR-0014 already allow a PAT.
- Store and CloudAccount: the same expiry and refresh gap as the other routes, unless the SRPC route issues a token
  with a lifetime that is not known yet (open question, gatherer 5).
- Sign-in screen: a new e-mail and password form (as in route a), plus the server lookup, which is the multi-server
  question (gatherer 6).
- Android: the socket needs the same network rules as HTTPS; `network_security_config.xml` covers only
  `cleartextTrafficPermitted="false"` plus system trust anchors (3-6). A socket on port 2016 would need checking
  against that config.

## 4. Fact list (each with file:line and confidence)

- F1 The flow is PAT-only: paste, decode, confirm, verify, save (sections 1.1-1.5). High.
- F2 The scopes required at sign-in and at session start are the four in `requiredScopes`
  (save_access_token.dart:77-82), matching ADR-0014. High.
- F3 Saved-token check runs once per session start, alongside the list load (app.dart:293-312). High.
- F4 The token is sent only in the `Authorization` header and never in a URL (rest_client:611). High.
- F5 Logging: no `print`, `debugPrint`, `log` or `developer` call in `apps/mobile/lib` (grep). High.
- F6 `CloudAccount.toString` prints only the base URL (cloud_account.dart:173-174). High.
- F7 401 and 403 are both `Unauthorized` (rest_client:632-634). High.
- F8 `Unauthorized` leads to `_leave`, which clears the token and history (app.dart:191-202; sign_out.dart:142-157).
  High.
- F9 The poll counts every `DomainError` as a failure (poll_controller.dart:79-80), so an Unauthorized also starts
  the back-off counter before the route is left. Medium: the timer is cancelled on the covered route, so the
  back-off has no effect after `_leave`.
- F10 `needsUrl` is set to true (sign_in_controller.dart:64) and is never reset. `_reset` (100-104) clears `pending`
  and `error` only. Once the URL field appears it stays until the controller is rebuilt. Low impact. High confidence
  in the code reading.
- F11 A failed write that reports `Conflict` reloads the list (channel_list_controller.dart:145-147). Not
  token-related; noted because it is the only write path that reloads on error.
- F12 Icon and prune calls are not on the token-expiry path; they swallow errors
  (channel_list_controller.dart:157-182). High.
- F13 A history sync failure writes nothing (sync_channel_history.dart:35-39, 44-49 write only on success). High.
- F14 Store clearing on unreadable data (app.dart:106-114) is the only proactive path that clears the store other
  than sign-out. High.

## 5. Declarative Conclusions

| # | Claim | Speaker | Timestamp | Supporting Reasons (quoted) | Unsupported? |
| --- | --- | --- | --- | --- | --- |
| 1 | `[DECLARATIVE: doc]` "a PAT that never expires is a long-lived secret on the phone" / PATs "that never expire" | ADR-0002 (docs/adr/0002-mobile-app-uses-supla-cloud-rest-with-pat.md:11-12, 29), status superseded by ADR-0014 but the claim carried | 2026-11-11 | "access tokens (PATs) that never expire" (line 11-12). No reason given in the ADR. The code evidence is in M1 cloudrest-auth.md:95-98 and :198 (`expiresAt = 0`) and the DECLARATIVE docblock at SuplaAccessTokenManager.php:31-43 (M1 record :216). | Partly. The code reading (`expiresAt = 0`) supports it at the cited SHA of the M1 research. Not re-verified at bdb3d45 (no supla-cloud checkout here). Stated without a test against a live token in this repo. |
| 2 | `[DECLARATIVE: doc]` "No residual risk is accepted beyond the token never expiring, which is inherent to Supla personal access tokens" | threats mobile-app-foundation.md:22-23 | 2026-11-11 | Relies on claim 1. No further reason given. | Inherits claim 1 uncertainty. |
| 3 | `[DECLARATIVE: doc]` "Tokens have no expiration (page header text)" | control-breadth research `gaps-hvac-rename.md:182` | 2026-11-30 | UI page header text, read from the web app. | Single-source UI text. Not from the API. |
| 4 | `[DECLARATIVE: doc]` "never expires" | docs/development-setup.md:151 ("it is shown only once and never expires") | not stated | No reason given. | Stated without justification in this source. |
| 5 | `[DECLARATIVE: doc]` "the PAT (control of the account's channels within its scopes; never expires)" | design mobile-app-foundation.md:365 | 2026-11-11 | Repeats claim 1 as a secret property. | Inherits claim 1 uncertainty. |
| 6 | `[DECLARATIVE: doc]` "Access tokens approx 1 hour ... refresh tokens approx 30 days" | M1 suplaext-public-docs.md:72-73 (public docs digest) | 2026-11-11 | Docs example `expires_in: 3610`. M1 later found code values 3600 s and 60-day rotating refresh (99-verification C4, C5). | Conflicting: docs versus code. Code is the higher source. This is the M1 contradiction C4 and C5, carried over, not re-verified. |

Note: the claim that the PAT never expires is the premise of threat T1 and residual risk (claims 1-2). Any route
finding that uses "never expires" inherits this uncertainty. Claim 6 contradicts the code values; only the code
values are used in section 3.

## 6. Rejected Information

| Information | Source | Why Rejected | Re-include If |
| --- | --- | --- | --- |
| Full M1 SRPC findings (core-client-registration: 300 s SRPC token, 2016 port, `oauth_token` lifetime) | docs/sdd/research/2026-11-11-mobile-app-foundation/analysis/findings/core-client-registration.md:139 | Belongs to the SRPC web gatherer (route c). Used here only as a pointer. | Scope includes the SRPC adapter design |
| Supla cloud-side OAuth lifetimes and endpoints (300/500 s fos file, 3600 s, 1200 s config) | cloudrest-auth.md:95-98, 196-198; M1 99-verification C4, C5 | Cloud-side facts, owned by the web gatherers. Used only as the route lifetime in section 3. | Scope includes the cloud auth code path or the verification of lifetimes |
| Mill cloud JWT refresh (`POST customer/auth/refresh`, 401 triggers full re-login) | docs/sdd/research/2026-11-11-mobile-app-foundation/analysis/findings/mill-devices-and-apis.md:16-17 | Different integration (Mill, M10). Not the Supla sign-in. Shows a refresh pattern used elsewhere in the project. | Scope includes M10 Mill integration or a shared token-provider design |
| `supla-server` access-token provider and state-webhook refresh flow | docs/sdd/research/2026-11-11-mobile-app-foundation/analysis/findings/core-server-components.md:95, 129 | Server side (autodiscover, webhooks). Not the app. | Scope includes the broker or M6 notifications |
| Live check values: token-info key list (`expiresAt`, `scope`, `userShortUniqueId`) | docs/sdd/evidence/mobile-app-foundation/live-api-check.md:14 | The record keeps keys only. The value was not read in this task and must not be written down. | Scope adds reading the live `expiresAt` (needs the live-suite owner's approval; no live sign-in) |
| Patrol and test details for sign-in and revoked token | apps/mobile/patrol_test/app_test.dart:559-562; test/integration/supla_cloud_rest_client_test.dart:864-865 | Test-suite content, owned by the test-safety gatherer. | Scope includes the test plan for the chosen route |
| Channel-writes history of ADR-0014 (why `channels_rw` was added) | docs/adr/0014-token-requires-channels-rw-checked-each-session.md:9-17 | Already captured as F2 and F3. Reasons about writes, not sign-in design. | Scope includes scope-set changes |
| Clipboard clearing, sign-in host display rationale (threat T2) | sign_in_screen.dart:28-40; threats file lines 19-21 | Recorded as current behaviour (section 1). Threat design is for the threat gatherer. | Scope includes the threat review of a password form |
| Channel-list, thermostat, cover, light, meter and schedule screens | apps/mobile/lib/entry/flutter/ | Not on any token path except through `ErrorBanner` and `onUnauthorized` already listed. | Scope expands to every screen's error handling |
| Fake cloud route list (server.dart) beyond token-info and the bearer check | packages/supla_fake_cloud/lib/src/server.dart:138-171 | Test-safety gatherer's scope. Only token-info and the 401 check are used here (150-158). | Scope includes fake-cloud changes for the route |
| The `needsUrl` flag never resetting | sign_in_controller.dart:28, 64, 100-104 | Real but minor (F10); not a route fact. | Scope includes the sign-in screen rework |

## Open questions for the design (evidence gaps)

1. The app has no evidence of the real `expiresAt` value for a PAT (the code and fake cloud only show 0 via
   fixture). Only the live-check key list is recorded, not the value.
2. How a 401 caused by expiry differs from one caused by revocation or a missing scope is not visible to the app
   (F7, E). No cloud response body is parsed for that.
3. Whether the route can receive a URL without a token (multi-server by e-mail) is not answered in the app (H). That
   is the web gatherers' question.
4. No evidence in the app for single-flight or token-provider behaviour; the design would have to add it (G, C).

Confidence overall: High for the app code map (sections 1 and 2), Medium for the route touch points in section 3
(they depend on web-gatherer facts not verified here), and Medium for the declarative premise in section 5,
claims 1-2 (code-level support is from M1 research at a different SHA; not re-verified in this repo).
