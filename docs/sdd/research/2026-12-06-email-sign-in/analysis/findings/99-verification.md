# Cross-source verification

Done inline by the orchestrator on 2026-12-06 against the Ostoja repo at `bdb3d45` and the findings files.

## Local checks (run by the orchestrator)

| # | Claim | Check | Result |
| --- | --- | --- | --- |
| V1 | The token goes only in `Authorization: Bearer` (signin F4) | `grep Authorization supla_cloud_rest_client.dart` | Confirmed, line 611 |
| V2 | 401 and 403 both map to `Unauthorized` (signin F7) | grep in the client | Confirmed, line 632 |
| V3 | No app code reads `expiresAt` (signin D) | `grep -rn 'expiresAt\|expires' apps/mobile/lib` | Confirmed, no hits |
| V4 | Store keeps two keys, `ostoja.baseUrl` and `ostoja.token` (signin 1.6) | grep in the store | Confirmed, but at lines 10–11, not 115–116 |
| V5 | Four required scopes (signin F2) | grep in `save_access_token.dart` | Confirmed, but at lines 6–9, not 77–82 |
| V6 | Fake cloud has no webapp or OAuth routes (test-safety F1) | `grep 'webapp\|oauth' server.dart` | Confirmed, no hits |
| V7 | Manifest has only the launcher intent filter; no OAuth package in pubspec (signin route b) | grep | Confirmed: one `<intent-filter>` at lines 28–31; no `appauth`/`web_auth` |
| V8 | No numbered Supla host in any findings file | `grep -rE 'svr[0-9]+'` after masking | Confirmed; the orchestrator masked eight host numbers in `gaps-deployment-forum.md` (one may be the engineer's host) |

**Line-number note.** `ostoja-signin-findings.md` cites correct lines for the large files (`app.dart`,
`sign_in_screen.dart`, the REST client, `decode_cloud_account.dart`). For the small files (`cloud_account.dart`
17 lines, `sign_out.dart` 27, `check_saved_token.dart` 17, `save_access_token.dart`,
`secure_access_token_store.dart`, `errors.dart`) its line numbers are offset (they look like positions in a
concatenated read). The facts checked (V4, V5) hold; treat those small-file line numbers as approximate.

## Agreements across independent sources

| # | Fact | Sources that agree |
| --- | --- | --- |
| G1 | Webapp token: 1200 s default, no refresh | password-grant (code + integration test); multiserver/scopes (config); M1 K4 |
| G2 | Webapp token covers the four Ostoja scopes and more; server-fixed | password-grant; scopes-limits; gaps-code Q2 |
| G3 | Lockout 3 failures / 1200 s, 429 `locked`, 409 `disabled` | password-grant; scopes-limits; gaps-code Q1 (shared blocker); M1 cloudrest-auth |
| G4 | No captcha or 2FA on login | password-grant; scopes-limits (searches + login code) |
| G5 | Token format `<random>.<base64 url>` | password-grant; multiserver; srpc F5; gaps-code Q6 (official apps parse it) |
| G6 | User OAuth clients: code + refresh only, local to one cloud | auth-code; multiserver; gaps-code Q5 |
| G7 | Redirect URIs http/https only | auth-code; gaps-code Q4 (same `Assertion::url`) |
| G8 | Access 3600 s, refresh 60 days, rotation, reuse detection off | auth-code; multiserver; M1 K4 |
| G9 | Optional S256 PKCE exists and is deployed | auth-code (commit e6aa9f6c); gaps-code Q1; deployment 1.4 (tag contains it) |
| G10 | Autodiscover lookup by e-mail, no auth, fields `email`/`server` | multiserver (Android + iOS code); srpc F7 (iOS) |
| G11 | Public OAuth apps need Supla admin acceptance | auth-code; multiserver; deployment 2.2–2.3 (wiki) |

## Contradictions

| # | Contradiction | Sides | Resolution |
| --- | --- | --- | --- |
| C1 | Refresh token lifetime | Code: 60 days (`supla.yaml`) / wiki: ~30 days | Code is the deployed behaviour (same as M1 C4). High for 60 days. |
| C2 | PKCE | M1 K4: "no PKCE" / now: optional S256 | M1 was right at its SHA; PKCE added 2026-10-20 and deployed in v26.11.01. K4 is outdated on this point. |
| C3 | What the SRPC token is | M1 K2: "apps get their REST bearer token over SRPC" (implied: general REST token) / srpc F1: scope `channels_r channels_files` only | Both true: the apps do get it over SRPC, but it is a read/files token. Route (c) cannot give Ostoja actions. High. |
| C4 | Home Assistant | Brief: "uses OAuth" / scopes-limits: server address + PAT | The brief's example was wrong (Medium-Low, docs digest). |
| C5 | Required scopes | `design/mobile-app-foundation.md:368-369` lists three / ADR-0014 and code require four | Code and ADR-0014 win; the design is stale (approved artifact, not rewritten; note for the next design). |
| C6 | Production version vs read SHA | Gatherers read v26.11.02 / production runs v26.11.01 | Diff v26.11.01..v26.11.02 does not touch OAuth (deployment); the broker authorize route is live in both. Low impact. |
| C8 | When `POST /api/oauth/authorize` arrived | multiserver: "new (commit 4e2bfb5, 2026-11-23)" / deployment 1.6: it came with `e6aa9f6c` (2026-10-20), contained in v26.11.01 | `4e2bfb5` is only the pinned SHA. The endpoint is in production since v26.11.01 (live 405 `Allow: POST`). High. |
| C7 | Brute-force lock behind a broker | Code intends per-user-IP lock / gaps-code Q3: target sees broker IP, or stored vs queried IP differ on broker targets | Unresolved without a live test. All probed hosts are brokers (deployment 1.3), so the lock may not fire, or may be shared. Medium. |

## Unverified or low confidence

- Forum content (403 to fetch; snippets only): Supla's stance on third-party password sign-in. Low.
- Behaviour of `POST /api/oauth/authorize` in production: routed, not called. Unknown.
- Production lifetimes (webapp 1200 s, SRPC 300 s) are code defaults; env overrides not visible.
- Autodiscover behaviour for unknown e-mails, its rate limit: closed source. Unknown.
- flutter_appauth with an https App Link on Android: undocumented. Medium-Low.
- Whether `nonce` (always sent by AppAuth) is ignored by Supla: unverified.
