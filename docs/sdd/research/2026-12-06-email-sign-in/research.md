# Research: email-sign-in

Status: draft
Feature: email-sign-in (roadmap M3b) · Tier: L1 (`docs/sdd/psp.md`) · Type: mixed · Date: 2026-12-06
Reads: `planning/research-brief.md`, `planning/research-plan.md`, `planning/sources.md`, `analysis/findings/*`

## Question

Which route lets the Ostoja app sign in with the Supla account's e-mail and password, with the personal access token
(PAT) kept as an option? The candidates are:

- **(a) Password route:** the cloud's webapp password grant, `/api/webapp-auth`.
- **(b) Authorization code:** OAuth with a client registered in the cloud.
- **(c) SRPC token:** the e-mail registration the official apps use to get a REST token.

For each route the research gathers the endpoints, token lifetimes, refresh, scopes, client registration, how the
right cloud is found from the e-mail, third-party usability, the impact on the app, and testing and safety.

## Scope

- **In:**
  - The Ostoja repository at `bdb3d45`.
  - The M1 research findings.
  - SUPLA/supla-cloud `4e2bfb5b` (v26.11.02), supla-core `18abf34c`, supla-android `a206dd38` and supla-ios
    `05bd9617`, all read raw at those SHAs.
  - The supla-cloud wiki, the Supla API docs and the regulations, plus forum search snippets.
  - pub.dev and the source of `flutter_appauth` 13.2.0 and `flutter_web_auth_2` 6.1.0.
  - Unauthenticated read-only GETs to public `cloud.supla.org` and `svrN.supla.org` endpoints, used only to read
    the deployed version.
  - Access date for all of these: 2026-12-06.
- **Out:**
  - Design decisions and code.
  - Any sign-in or POST to a Supla server, and any autodiscover lookup with a real e-mail.
  - Copying GPL-2.0 code.

## Sources consulted

There are ten findings files in `analysis/findings/`, from eight gatherers: six planned and two filling gaps the
engineer asked about after the first pass. `00-summary.md` merges them by route. `98-rejected.md` lists 74
rejected items in 28 groups, and `99-verification.md` holds 8 local checks, 11 agreements and 8 contradictions.

The orchestrator replaced the numbered Supla host names with `svrN` before committing, because one of them may be
the engineer's own cloud host.

## Key findings

| # | Finding | Confidence | Evidence |
| --- | --- | --- | --- |
| K1 | **Route (a) works for a native app as the code stands.** `POST /api/webapp-auth` takes only `username` (e-mail) and `password`. The server injects the webapp client, so the app needs no secret. No Origin, CSRF or cookie check blocks a non-browser caller. The route asks autodiscover for the user's cloud and forwards the request there, so the app needs no server address. The public paths are `/api/webapp-auth` and `/api/<d.d.d>/webapp-auth`, not `/api/3/`. | High (code), not run | password-grant; gaps-code Q2; multiserver |
| K2 | **The route (a) token is broader and shorter-lived than the PAT.** Its form is `<random>.<base64 cloud url>`, which `DecodeCloudAccount` already reads. It carries every scope except `offline_access`, `state_webhook` and `mqtt_broker`, so it includes the four Ostoja needs plus `account_rw`, `clientapps_rw` and others, and the caller cannot narrow them. It lasts 1200 s by default, plus up to 10 % random jitter, and has **no refresh**. | High | password-grant; scopes-limits; 99 G1–G2 |
| K3 | **Route (a) is undocumented, but not forbidden.** It has no OpenAPI annotation and appears in neither the wiki nor the API docs, which point integrators to a PAT or OAuth. The EN and PL regulations do not mention third-party software or entering the password elsewhere. No statement from Supla staff was found, but the forum could not be read. Two open-source self-hosted tools use the route, and one uses the password once to mint a PAT or OAuth app and then keeps only that. | Medium | deployment §2–4; password-grant |
| K4 | **Lockout and abuse controls on route (a).** Three failures for the same e-mail and IP block that pair for 1200 s (429 `locked`). An unconfirmed account gets 409 `disabled`, and anything else gets 401. Neither captcha nor 2FA exists in the code. Behind a broker the target sees the broker's IP, and every probed production host is a broker. The lock may therefore be shared by all brokered sign-ins, or may never fire; this is unresolved. | High (code) / Medium (broker effect) | password-grant; gaps-code Q3; 99 C7 |
| K5 | **Route (b) with a client the user creates works only on that user's cloud.** The user makes the client in the web app. Its grants are fixed to authorization code plus refresh, and its redirect URIs must be http or https; no custom scheme is accepted. The token exchange needs the client secret, so a shipped app would have to embed it. Every user, or Ostoja for each cloud, would need their own client. | High | auth-code; gaps-code Q4–Q5 |
| K6 | **Route (b) with a public client works on every cloud, but only after Supla approves it.** Supla lists such clients in autodiscover on request, with no published criteria. Access tokens last 3600 s. A 60-day rotating refresh is issued only with `offline_access`, and reuse detection is off. Optional S256 PKCE was added on 2026-10-20 and is deployed. | High (code) / Medium (process) | auth-code; deployment 1.4–1.6; 99 G8–G9 |
| K7 | **An in-app password authorisation exists for public clients.** The broker endpoint `POST /api/oauth/authorize` takes `username`, `password`, `client_id`, `redirect_uri`, `scope` and `decision=approve`, with optional PKCE, and returns a `redirectUrl` holding a code that lasts 30 s. That code is exchanged at `/oauth/v2/token` and can include `offline_access`, which gives refresh. It works only for clients that autodiscover maps, and only on a broker. It is routed in production (GET returns 405 `Allow: POST`), and the code calls it "dormant" because no UI uses it. It was not called. | High (code, routing) / Unknown (behaviour) | gaps-code Q1; deployment 1.7–1.10 |
| K8 | **Route (c) cannot serve Ostoja's REST needs.** The SRPC token's scope is only `channels_r channels_files`, with no `channels_rw`, `channels_ea` or `locations_r`. It lasts 300 s by default with no refresh. The official apps send actions over SRPC and use REST only for history, icons and photos. Using route (c) means the full M5 SRPC client: TLS on 2016, framing, registration (call 87) with GUID and AuthKey, then calls 340/350, then actions over SRPC. That client must be written clean-room, because all four repos are GPL-2.0(-or-later). | High | srpc F1–F9; 99 C3 |
| K9 | **The webapp token can create a PAT.** `oauth-personal-tokens` is reachable only with a webapp token, so the cloud's own web UI creates PATs with this same token. The evidence therefore also supports a variant of (a): sign in with the password once, create a PAT with exactly the four scopes, store only that, and discard the short-lived token. One third-party tool already does this. This is an observation for the design, not a decision. | High (code) / not run | password-grant; deployment §4; 98 #14 |
| K10 | **App impact.** Today's flow is PAT-only: paste the token, decode the URL from it, confirm the host, check scopes with `token-info`, then store the URL and token. Several things assume the token never expires: the two-key store has no expiry, the client is fixed to one token, `expiresAt` is never read, and 401 and 403 both mean `Unauthorized`, which signs the user out and clears history. Four request paths (poll, writes, history, icons) share the token with no single-flight guard. A finite or rotating token touches the store, `CloudAccount`, the REST client, the error mapping and `app.dart`. A PAT-producing flow leaves all of these unchanged. | High | signin §1–3; 99 V1–V7 |
| K11 | **Testing and safety gaps.** The fake cloud has one fixed bearer token, `expiresAt` 0, and no token, OAuth or webapp routes. The live suite holds only a PAT, with no password variable, so no live test can cover password sign-in. The PSP rows for password storage, logging and rate limits are blank, and threat T1 assumes a token that never expires. No rule anywhere covers a typed password. | High | test-safety-tests; test-safety-rules |
| K12 | **How the official apps find the server.** Both call `GET https://autodiscover.supla.org/users/<e-mail>` with no auth, which returns `email` and `server`, and use the result only as the SRPC host. Both take the REST base URL from the token's suffix. Autodiscover is closed source. | Medium-High | multiserver; gaps-code Q6; srpc F7 |
| K13 | **Flutter packages for route (b) on Android.** `flutter_appauth` sends S256 PKCE by default and can pass a client secret, but on Android it documents only custom-scheme redirects, which Supla refuses. `flutter_web_auth_2` supports https App Link callbacks (Digital Asset Links), but does no PKCE or token exchange itself. No maintained Android loopback-listener package exists. | Medium | auth-code; gaps-code Q7 |

## Route comparison (evidence only; the design decides)

| Aspect | (a) password route | (a′) password once, then mint a PAT (K9) | (b) auth code, user's own client | (b) public client via browser or K7 | (c) SRPC |
| --- | --- | --- | --- | --- | --- |
| User enters | e-mail and password in the app | e-mail and password in the app | e-mail and password in the cloud's web page | web page, or in the app (K7) | e-mail and password in the app |
| Works on every Supla cloud | yes (autodiscover) | yes | no, only the client's own cloud | yes | yes (autodiscover) |
| Needs Supla's approval | no | no | no | **yes** | no |
| Scopes | all but 3, cannot be narrowed | exactly the four (PAT) | as requested at consent | as requested | `channels_r channels_files` only |
| Lifetime and refresh | about 1200 s, none | the PAT never expires | 3600 s, 60-day rotating | 3600 s, 60-day rotating | 300 s, none |
| App changes beyond the sign-in screen | expiry handling and re-login | none to the store or client | expiry, refresh, single-flight, redirect setup | as (b), plus a public client id and secret | full M5 SRPC client |
| Documented for third parties | no | no (the PAT part is) | yes | yes | no |

## Contradictions

Detail is in `analysis/findings/99-verification.md`.

- **C1:** the refresh token lasts 60 days in the code but about 30 days in the wiki. The code wins.
- **C2:** M1's "no PKCE" claim is outdated. S256 PKCE was added and is deployed.
- **C3:** M1's K2 still holds, but the SRPC token it describes is a read and files token.
- **C4:** Home Assistant's SUPLA integration uses a PAT, not OAuth.
- **C5:** `design/mobile-app-foundation.md` lists three required scopes, while ADR-0014 and the code require four.
- **C6:** production runs v26.11.01, but the gatherers read v26.11.02. The difference does not touch OAuth.
- **C7:** the lockout's behaviour behind a broker is unresolved.
- **C8:** the broker endpoint has been deployed since v26.11.01 and is not newer.

## Open questions for the design

1. Which route, or which combination, should the design use? The comparison table above gives the evidence. The
   design decides.
2. Is an undocumented endpoint acceptable (K3)? Should Supla be asked first, about `webapp-auth` use or about
   listing Ostoja as a public client (K6, K7)? A public client would also mean embedding its secret in the app.
3. If the token is short-lived (a, b), how does the app react to expiry? The options are silent re-login (which
   would need the password stored, and no rule covers that yet), a re-login prompt, or refresh with single-flight
   (K10).
4. If a PAT is created (a′), what name and description should it get in the user's token list? What happens to the
   PATs left behind by earlier sign-ins on other phones or reinstalls? Is the short-lived webapp token revoked or
   simply left to expire?
5. Should the app show the cloud host it resolved before the user confirms, as it does today (threat T2)?
   Autodiscover runs on the server side in (a).
6. How should the app handle lockout (429), a disabled account (409) and a wrong password (401), and how should it
   tell the user that the lock covers 20 minutes per e-mail and IP (K4)?
7. What should the PSP and threat model say about a typed password? Candidates: it is never stored, never logged
   and not copyable to the clipboard. Threat T1's residual risk, a token that never expires, also needs a decision
   if the token kind changes (K11).
8. Which tests are needed? The fake cloud would need a `webapp-auth` or token route with failure and lock controls
   (K11). The live suite cannot sign in with a password unless the engineer allows a password variable.
9. Should the stale scope list in `design/mobile-app-foundation.md` be fixed? It would need a note in the new
   design, not a rewrite (C5).

## Next

Research for one feature: hand over to wizzdev-brainstorming, which reads this file.
