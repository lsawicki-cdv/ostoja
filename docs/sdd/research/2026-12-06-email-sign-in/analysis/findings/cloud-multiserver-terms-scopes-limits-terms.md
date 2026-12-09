# cloud-multiserver-terms: scope tables, lifetimes, lockout/rate limits/captcha/2FA, terms, third-party evidence

Gatherer: cloud-multiserver-terms (web). Access date: 2026-12-06. Pinned SHAs (same as the multiserver file):
supla-cloud `4e2bfb5b503078f32d36f062f49fec9c7019c7d5`, supla-android `a206dd38a50d4772a1b45bae2a3793ef90b4695e`,
supla-ios `05bd9617c42e41758346bb04f01a729a3f90ea74`, supla-cloud wiki `051dc29a3dec49f2b17971632d11f10569715b48`.
No live request. No secrets or personal data. Behaviour in own words (GPL-2.0).

## S. Scope tables and token lifetimes per token kind

### S-1. All scopes the cloud knows (`OAuthScope::getAllKnownScopes`)

- Fixed names: `restapi` (deprecated, excluded from "supported"), `offline_access`, `channels_ea`, `channelgroups_ea`,
  `channels_files`, `state_webhook`, `mqtt_broker`, `scenes_ea`; plus `_r` and `_rw` for: `accessids`, `account`,
  `channels`, `channelgroups`, `clientapps`, `directlinks`, `iodevices`, `locations`, `scenes`, `schedules`.
  (`supla-cloud@4e2bfb5 src/Auth/OAuthScope.php:136-165`, `getSupportedScopes` = all minus `restapi` at `:128-130`.)
- `_rw` implies `_r` (`OAuthScope.php:72-83`); official wiki says the same, and `_ea` is separate (wiki
  `OAuth-scopes.md:1-4`). The four scopes Ostoja needs map as: `channels_r` GET `/channels/**`; `channels_rw` GET/PUT
  `/channels/**`; `channels_ea` PATCH `/channels/**`; `locations_r` GET `/locations/**` (wiki `OAuth-scopes.md:12-14,25`).
  Confidence: high (code + wiki). The wiki table is older than the code: it omits `scenes_*`, `state_webhook`,
  `mqtt_broker`, `offline_access`.

### S-2. By token kind

| Token kind | Scopes it can carry | Access lifetime | Refresh | Source |
| --- | --- | --- | --- | --- |
| Personal access token (PAT) | any supported scope the user ticks, minus `offline_access`, `state_webhook`, `mqtt_broker`; implicit `_r` added for `_rw` | none: `expiresAt` is 0, "personal" tokens never expire | none | `src/Controller/Api/OAuthController.php:158-176`; `src/Auth/SuplaOAuth2.php:163-170`; `src/Auth/OAuthScope.php:117-122`; `src/Entity/Main/OAuth/AccessToken.php:98-100,119-122,155-157`; wiki `Integrations.md:41` ("never expire") |
| Webapp token (password route, `webapp-auth` / `webapp-tokens`) | server-fixed: all supported scopes minus `offline_access`, `state_webhook`, `mqtt_broker` (so it includes `channels_r/rw/ea`, `locations_r/rw`, `account_*`, `iodevices_*` ...); the caller cannot choose | `SUPLA_TOKEN_LIFETIME_WEBAPP`, default 1200 s (dev profile 28800 s); the cloud adds up to +10 % jitter | none (the `offline_access` scope that triggers a refresh token is stripped; no `refresh` key for webapp in config) | `config/packages/supla.yaml:23,86,104-105`; `TokenController.php:99-113`; `OAuthScope.php:132-134`; `SuplaOAuth2.php:122-144,172-174` |
| Webapp token extras | also issues a second, separate `channels_files` "download token" | same lifetime | none | `SuplaOAuth2.php:149-158` |
| User-created OAuth client (type USER, authorization code) | whatever scopes the app requests and the user consents to, any known scope (incl. `offline_access`) | 3600 s (+ jitter) | refresh token 5 184 000 s = 60 days (+ jitter), issued only if `offline_access` is in the scope | `supla.yaml:84-90`; `OAuthController.php:93` (allowed grants: authorization code and refresh token only, not password); `SuplaOAuth2.php:130-144`, `OAuthScope::hasScope('offline_access')` |
| Same for CLIENT_APP / ADMIN types | as above | 3600 s | 60 days | `supla.yaml:87-88` |
| BROKER-type client (target's local copy of a public AD app) | as requested | 86 400 s (24 h) | 60 days | `supla.yaml:90`; `src/Enums/ApiClientType.php:30-39` |

- Contradiction with the official wiki: the wiki says access tokens last "approx 1 hour" and refresh tokens "approx 30
  days" (`Integrations.md:20`); the config at the SHA says 3600 s and 60 days (the M1 research K4 figures also say 60
  days). The code is newer; treat 60 days as current, 30 as stale. Confidence: high for code, wiki marked outdated.
- A user-created OAuth client is created with grant types `authorization_code` and `refresh_token` only
  (`OAuthController.php:93`), so the password grant is not available to a client a user registers; the webapp path above
  is a separate, server-held client (`TokenController.php:99-113` reads the webapp client's id and secret server-side
  and the caller never supplies them). Whether the password route may be used by third parties: T-1..T-3.
- `GET /api/token-info` returns `scope` and `expiresAt` for the presented token (`TokenController.php:136-157`); for a
  PAT `expiresAt` is 0. This is the call Ostoja's scope check (ADR-0014) already uses (carried over, not re-read here).

## L. Login lockout, rate limiting, captcha, 2FA

### L-1. Failed-login lockout (affects every password route, including the browser OAuth login)

- Config: brute-force prevention enabled by default, 3 failed attempts, 1200 s (20 min) block
  (`config/packages/supla.yaml:30,54-57`).
- Rule: the audit log is checked for the same username and the same client IP, newest N entries within the window; the
  user is "locked" only if all N latest events are failures (a success or a password reset in between clears it)
  (`src/Model/Audit/FailedAuthAttemptsUserBlocker.php:39-74`). So the lock is per (e-mail, IP), not global to the account.
- Surface: `webapp-tokens` answers 429 with `{"error":"locked", "error_description":"Your account has been blocked for a
  while."}` after a failed grant when the limit is exceeded; 409 `disabled` for an unconfirmed account; otherwise 401
  (`TokenController.php:117-133`). The browser login maps it to a "locked" message
  (`src/Controller/OAuth/AuthorizeOAuthController.php:131-136`), and the user provider throws a lock exception
  (`src/Auth/UserProvider.php:53-55`). The new internal OAuth API also returns 429 `locked` and 409 `disabled`
  (`docs/internal-oauth-authorization.md`, "Transport contract").
- The web front end whitelists 401, 409 and 429 as handled login errors (`frontend/src/stores/current-user-store.js:50`).
- Consequence (fact, no decision): three wrong passwords from one IP lock that e-mail from that IP for 20 minutes on the
  server that holds the account. On a broker the check runs on the target (the forwarded request is a new request to
  the target; the IP seen there is the broker's, not the user's: no evidence found on whether the forwarder passes the
  client IP; medium-low, inference from `TargetSuplaCloudRequestForwarder.php:44-46` sending only username and password).
  That inference would make the lock shared by all users arriving through the broker; flag for the design.
- Confidence: high for the rule (code); medium for the broker IP effect.

### L-2. API rate limit

- Defaults: enabled, non-blocking by default (`SUPLA_API_RATE_LIMIT_BLOCKING=false`), per-user 1000 requests per 3600 s,
  global 320 per 60 s (`supla.yaml:25-28,49-53`). When blocking, the cloud answers 429 JSON with `Retry-After` and
  sets rate-limit headers (`src/EventListener/ApiRateLimit/ApiRateLimitListener.php:71-95`).
- Exemptions: requests carrying a webapp token or a public-app token, and the paths `/api/server-status` and
  `/api/webapp-tokens`, are not counted (`ApiRateLimitListener.php:104-115`). `webapp-auth` (the broker entry) is not on
  the exempt list, so it is counted against the global limit (code reading; medium, not tested).
- Relevance for Ostoja (fact only): the app polls every 10 s (CLAUDE.md); one request per poll is 360 per hour per token,
  well under 1000 per hour. A user-created OAuth token or PAT is a normal rate-limited token; a webapp token is exempt.
  Confidence: high (code).

### L-3. Captcha

- reCAPTCHA exists only on account registration (`src/Controller/Api/UserController.php:390`,
  `frontend/src/register/register-form.vue:81-89,159-160`) and the front end config key `recaptchaSiteKey`
  (`src/Twig/FrontendConfig.php:59`). No captcha on `webapp-auth`, `webapp-tokens`, the OAuth login page or the new
  internal OAuth route (`TokenController.php:77-134`, `login-page-oauth.vue`). Confidence: high (code at SHA; grep for
  `captcha` over `src`, `frontend/src`, `config`).

### L-4. Two-factor authentication

- No evidence found of 2FA in supla-cloud at the SHA. Queries tried: case-insensitive search for `totp`, `two-factor`,
  `two.factor`, `2fa` over the whole repo excluding `vendor`/`node_modules` (only hits were unrelated: dependency lists,
  env docs), plus reading `TokenController`, `UserProvider`, `AuthorizeOAuthController`, `login-page-oauth.vue`. Both
  the web login and the OAuth login are password-only. Confidence: medium-high (absence; cannot rule out a gate in the
  closed autodiscover or a future branch).
- Official apps: no 2FA step in the e-mail account form read at the SHAs (`CreateAccountViewModel.kt`,
  `CreateProfileVM.swift`): not verified further (low).

## T. Terms of use, privacy policy, API terms

### T-1. Cloud regulations (the document users accept at registration)

- The text ships in the repo: `supla-cloud@4e2bfb5 public/regulations/rules/rules_en.html` (and `_pl`), shown by
  `frontend/src/common/pages/terms-page.vue`; the live page at `https://cloud.supla.org/terms` is a single-page app that
  rendered empty to the fetch tool (WebFetch digest, 2026-12-06), so the repo file is the evidence. The document has no
  version or effective date; a search digest called it old (about 1750 days, search-engine metadata, low).
- Operator: AC SOFTWARE sp. z o.o., Paczków, Poland (`rules_en.html`, definition 2.8). Registration requires an e-mail;
  it "does not serve to establish the identity" of the user.
- Clauses that could matter (all of what exists): `IV.3.1` forbids "causing disruptions in work or overloading ICT
  systems cloud.supla.org"; `IV.3.5` lets the provider restrict services without notice for security or stability
  (`rules_en.html:56-62`, `IV.3` list). The text has no clause about APIs, third-party applications, tokens, OAuth,
  automated access, nor about entering the password into other software; no ban on, and no permission for, third-party
  password sign-in. Confidence: high that the English regulations at the SHA contain none (read the whole text; filtered
  and read the paragraphs for api/third/password/token/oauth/login/integration). Polish version not read (low for
  equivalence).
- Privacy section of the same document: e-mail is the personal data stored; "Personal data will not be shared with
  anyone" except processors (`rules_en.html`, Part V, paragraph 7). Separate privacy pages exist per language
  (`public/regulations/privacy/privacy_*.html`), not read in full (see Rejected).

### T-2. supla.org public pages

- The "Integrate and build" page says REST API access "can be authorized using OAuth 2.0", API docs are OpenAPI, and the
  API can be used to "build applications or integrations around your SUPLA account"; custom apps and automations are
  listed as use cases. It states no rules, limits, tokens page or public-app process
  (`https://supla.org/get-started/integrate-and-build`, WebFetch digest, 2026-12-06, medium-low). The same page says
  source of the main components is public "under the licenses of the individual projects".
- The supla.org site privacy policy says it covers only the website, not the cloud, forum or apps (search digest of
  `https://supla.org/en/privacy-policy`, low).

### T-3. Official developer docs on who may use what (wiki, official, 2026-12-06)

- "Use OAuth Apps if you want to integrate your application with SUPLA and want to share it with others"; "For personal use
  of API (e.g. scripts or some DIY solutions), the Personal Access Tokens might be an easier choice"
  (`wiki Integrations.md:5-7`).
- Local OAuth apps: an app a user creates "is local, i.e. is accessible only on the server that you have your account
  on"; to authenticate one you point the authorize/token URLs directly at that instance (`Integrations.md:22-29`).
- Public OAuth apps: "feel free to contact us with the application details and purpose" to get listed in the catalog at
  `https://cloud.supla.org/apps`; public apps work on any official or registered private cloud (`Integrations.md:31-33`).
  The "public OAuth Client" definition is "accepted by supla.org administrator" (`OAuth-SUPLA-Broker-workflow.md:5`),
  and AD manages the list (`:7`). A forum digest from a SUPLA team post says a production OAuth app may be created
  centrally by SUPLA and its secret should not be handed to end users, so apps should use an intermediate
  infrastructure for the exchange (search digest of forum threads, 2026-12-06; thread pages returned 403 to the
  fetcher; low).
- Password sign-in by third parties: the documents say nothing allowing it and nothing forbidding it. The documented
  third-party paths are PAT (personal use) and OAuth authorization code (shareable apps). The webapp password route
  (`webapp-auth`/`webapp-tokens`) is not documented in the wiki pages read and its OpenAPI visibility was not checked
  (not found in the wiki, and the controller has no `@OA` annotation on those two actions, `TokenController.php:77-134`;
  only `/token-info` has one at `:136-157`). So: undocumented public endpoints used by the official web app. Confidence:
  high on "not documented in the wiki and not OpenAPI-annotated at the SHA", no evidence found of an API terms
  document at all.

### T-4. Home Assistant's SUPLA integration (third-party example)

- The Home Assistant "Supla" integration is configured with a server address and a PAT: "Address of the SUPLA-CLOUD
  server (either IP address or DNS name)", "An access token for REST API configuration ... obtained from the Security
  section of SUPLA-CLOUD", with Channels read and "action execution" scopes needed
  (`https://www.home-assistant.io/integrations/supla/`, WebFetch digest, 2026-12-06, medium-low). It does not use OAuth
  or e-mail and password. The same page points to MQTT as the fuller route (search digest). The task brief's
  "Home Assistant uses OAuth" is not borne out by this page; no evidence found of an HA OAuth client for SUPLA (queries
  tried: web searches for "Supla Home Assistant OAuth supla-ha client id", GitHub issue search over supla-cloud for
  "Home Assistant").
- Note for the analysis: the only third-party example found keeps the user-supplied server address plus PAT, which is
  Ostoja's current model.

### T-5. Forum and issues on third-party clients

- Forum threads on OAuth for external apps exist (search results listed `forum.supla.org/viewtopic.php?t=4579` "OAuth
  does not work", `t=3488`/`t=3655` REST API docs, `t=11110` about entering the cloud from an app without login, `t=7844`
  MQTT). All returned 403 to the fetch tool, so only search-snippet digests are available (low). Digest content:
  user registers an OAuth app in Integrations; users authorize on the SUPLA login page ("the password is not given to the
  external app"); the token ends with the server address that must be called; a test cloud exists for trying apps.
- GitHub issues in supla-cloud for password or third-party sign-in: none found (searches "third-party app login with
  e-mail and password webapp-tokens webapp-auth", "Home Assistant integration authorization OAuth token", "OAuth public
  client PKCE mobile app redirect URI"; the PKCE query returned only #259 about multiple redirect URIs, 2018).
- Confidence for this whole subsection: low.

## Summary of facts for RQ1 and RQ2 (evidence only)

- Multi-server: the account's server is found by AD from the e-mail (apps ask AD directly; the broker asks AD on the
  caller's behalf). The webapp password route does this on the broker and relays the token; the token and the response
  name the real server (M-3, M-5).
- Password route scopes are fixed and include the four Ostoja needs; access 20 min by default, no refresh (S-2).
- Auth-code route scopes are chosen by the app and consented; 1 h access, 60-day refresh with `offline_access`; local
  apps only on the creator's server; public apps need SUPLA's acceptance (S-2, T-3).
- Lockout 3 failures / 20 min per e-mail+IP; no captcha on login; no 2FA found (L-1, L-3, L-4).
- Terms: no clause on third-party apps or password entry; one clause against overloading (T-1).

## Contradictions and open points found here

1. Wiki 30-day refresh and "approx 1 hour" vs config 60 days / 3600 s (S-2). Code wins.
2. M1 K4 "no PKCE" vs code at this SHA (optional S256 PKCE) (see multiserver M-7).
3. Brief said Home Assistant uses OAuth; the HA docs page shows PAT (T-4).
4. Broker lockout IP effect unverified (L-1).

## Rejected Information

| Information | Source | Why Rejected | Re-include If |
| --- | --- | --- | --- |
| Scopes `scenes_*`, `schedules_*`, `directlinks_*`, `clientapps_*`, `accessids_*` endpoint descriptions | wiki `OAuth-scopes.md:8-28` | Only the four scopes Ostoja needs matter for sign-in; others listed once in S-1 | Ostoja adds scenes, schedules or direct links |
| `state_webhook` and `mqtt_broker` scope rules, MQTT enablement on consent | `docs/internal-oauth-authorization.md`, `OAuthScope.php` | Not available to PAT or webapp tokens and not used by the app | M-milestone for MQTT or webhooks |
| Per-user API limit tuning (`ChangeUserLimitsCommand`), user object limits | `src/Command/User/ChangeUserLimitsCommand.php` | Operator admin tooling | Rate-limit design needs per-user numbers |
| Polish regulations and the eight privacy-policy language files | `public/regulations/**` | English rules read in full; privacy pages repeat the data-processing text | Legal review of data handling for the app's own privacy notice |
| Cookie-policy acceptance, regulations checkbox on register | `register-form.vue`, `supla.yaml:11-12,20-21` | Registration UI, not sign-in | Ostoja adds in-app account creation |
| Forum threads about MQTT native support, local device API, MEW-01 REST API | search results (`t=7844`, `t=10458`, `t=6838`) | Not about third-party sign-in | A route using MQTT or device-local APIs is evaluated |
| GitHub #259 "multiple redirect URIs for OAuth app" | github.com/SUPLA/supla-cloud/issues/259 (2018, closed) | Old; redirect URI rules belong to the auth-code gatherer | Redirect URI design needs history |
| The new internal OAuth API's concurrency/locking, MQTT notification, migration notes | `docs/internal-oauth-authorization.md` | Cloud-side implementation detail | Ostoja builds a Rust cloud implementing the same contract (M8/M9) |

## Actor Relevance

Skipped: the research plan defines no actors.
