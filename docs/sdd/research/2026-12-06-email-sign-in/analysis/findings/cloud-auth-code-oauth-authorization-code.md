# Findings: cloud-auth-code (route b, OAuth authorization code), RQ2

Category: `cloud-auth-code` (web). Layers: Modeling, Implementation.
Repo read: SUPLA/supla-cloud, default branch HEAD **`4e2bfb5b503078f32d36f062f49fec9c7019c7d5`** ("Deduplicate public client ids
before migration", 2026-11-23). Every `path:line` below is at this SHA unless another ref is named. Source was read through
the GitHub MCP file tools and a shallow clone at the same SHA (for line numbers). Tags `v26.11` (2026-11-13), `v26.11.01`,
`v26.11.02` (2026-11-23) are all ahead of the PKCE commit (compare API, access 2026-12-06).
Vendor code read at lock versions (`composer.lock`): `klapaudius/oauth2-php` 1.10.0 (`lib/OAuth2.php`), `beberlei/assert`
v3.3.4 (`lib/Assert/Assertion.php`). Both are libraries under supla-cloud, read at their tags.
Access date for all web sources: 2026-12-06. Source code is GPL-2.0: behaviour is described, only identifiers are quoted.
No registration, sign-in or account change was made. Host, tokens, ids not recorded.

Confidence scale: High = two agreeing sources at a SHA; Medium = one authoritative source; Low = forum/digest/inference.

## 1. Client registration

| # | Finding | Source | Confidence |
| --- | --- | --- | --- |
| 1.1 | Any cloud user can create their own OAuth client in the web app: `POST /api/oauth-clients`, `PUT /api/oauth-clients/{client}`, `DELETE ...`, `GET /api/oauth-clients[/{client}]`. All require a webapp-session token (`ROLE_WEBAPP`), so a PAT cannot create one. The server fixes the allowed grants to authorization code and refresh token only. | `src/Controller/Api/OAuthController.php:66-122` (grants at `:93`, role checks at `:67,:86,:100,:113`); UI `frontend/src/account/integrations/oauth-apps/my-oauth-app-details.vue:117,124,135` | High |
| 1.2 | The client is private to the creating user and to that cloud ("local app ... accessible only on the server that you have your account on"). Create form takes name, description, redirect URIs (one per line); the secret is returned by `GET /oauth-clients/{id}?include=secret`. | `my-oauth-app-details.vue:32,99,110`; `OAuthController.php:76-82`; wiki Integrations digest (below) | High |
| 1.3 | Per-user cap: `limit_oauth_client`, default 20, 50 in a second preset; creation fails with "OAuth clients limit has been exceeded". | `src/Entity/Main/User.php:184-186,366,384,685-687`; `OAuthController.php:92` | High |
| 1.4 | Client type for these clients is `USER` (4). Other types: `WEBAPP` 1, `CLIENT_APP` 2, `ADMIN` 3 (dev CLI), `BROKER` 5 (public client mirrored from Autodiscover). `CLIENT_APP` ("smartphones") has a token lifetime entry but no creation path found. | `src/Enums/ApiClientType.php:31-39` (constants confirmed at this SHA); `config/packages/supla.yaml:87-90` | Medium (creation path for `CLIENT_APP` not traced) |
| 1.5 | A **public** (official) app exists as a separate mechanism: Autodiscover keeps a catalog of public clients that work on any registered cloud. It is administered at supla.org; a developer must contact SUPLA with the app's details and purpose. The cloud only mirrors them (`BROKER` client, mapped id). No public API or form to self-register a public client exists in supla-cloud. The catalog is shown at `cloud.supla.org/apps`. | wiki Integrations digest and OAuth-SUPLA-Broker-workflow digest (see 9); `src/Controller/OAuth/AuthorizeOAuthController.php:106-109,198-210` (`fetchClientFromAutodiscover`); `OAuthController.php:208-218` (`GET /api/public-oauth-apps`); `frontend/.../catalog/public-apps-catalog-not-registered-message.vue` | Medium (rules for being listed are not in the repo; wiki mirror dated 2018) |
| 1.6 | Answer to "can a public app be registered at all": only by SUPLA's administrator through Autodiscover, outside the public source. Not self-service. | as 1.5 | Medium |

## 2. Authorize and token endpoints

| # | Finding | Source | Confidence |
| --- | --- | --- | --- |
| 2.1 | Authorization endpoint: `GET`/`POST /oauth/v2/auth` (browser; login form then consent page). | `src/Controller/OAuth/BrokerAuthorizeController.php:53` | High |
| 2.2 | Token endpoint: `GET`/`POST /oauth/v2/token`, also `/api/oauth/v2/token` and `/api/{version}/oauth/v2/token`. | `src/Controller/OAuth/BrokerTokenController.php:67-69` | High |
| 2.3 | The token endpoint requires the **client secret** for the code and refresh grants: client credentials are read from Basic header or body, `getClient` then `checkClientCredentials`; a failure gives `invalid_client`. A native app has to ship or hold the secret (not confidential in practice). For a mirrored public client the check only requires a non-empty secret on the broker side. | `klapaudius/oauth2-php@1.10.0 lib/OAuth2.php:731-742,1007-1009`; `src/Auth/SuplaOAuthStorage.php:199-209` | High |
| 2.4 | `redirect_uri` is enforced on input for both steps (`CONFIG_ENFORCE_INPUT_REDIRECT` default true). The authorization code lifetime is the library default (`DEFAULT_AUTH_CODE_LIFETIME`); the wiki digest says about 30 s. Exact constant not read. | `oauth2-php lib/OAuth2.php:427,433,829-832,847-850`; wiki digest | Medium |
| 2.5 | `state` is not enforced by the server (`CONFIG_ENFORCE_STATE` false); the client must generate and check it. | `oauth2-php lib/OAuth2.php:434,1097` | Medium |
| 2.6 | A token response contains `target_url` (the issuing cloud address); access token strings end in `.<base64 cloud address>`. This is how the issuing cloud is identified. | `src/Auth/SuplaOAuth2.php:72-74,159`; M1 carried over the same claim (`cloudrest-auth.md` 3.4) | High |

## 3. Redirect URI validation (mobile app)

| # | Finding | Source | Confidence |
| --- | --- | --- | --- |
| 3.1 | **Registration accepts only `http://` and `https://` URLs.** The create/update body is run through `Assertion::url`, whose protocol list is `['http','https']`; other schemes fail with "Invalid redirect URI". A custom scheme such as `com.example.app:/cb` cannot be registered through the web app/API. The `//` after the scheme is required by the pattern, so `scheme://host` custom forms also fail. | `src/ParamConverter/ApiClientParamConverter.php:18-29` (`Assertion::url` at `:21`); `beberlei/assert v3.3.4 lib/Assert/Assertion.php:1729-1765` (protocols at `:1733`) | High |
| 3.2 | Same pattern allows IP addresses, `localhost`-style host names, an optional port, a path and query. So `http://127.0.0.1:<port>/path` and `http://localhost:<port>/path` pass registration (loopback), as do `https://<host>/<path>` (Android App Link). Pattern read, not executed against samples. | `Assertion.php:1735-1751` | Medium (static reading) |
| 3.3 | **Matching at authorize time is a prefix match**: the supplied URI must start with a registered URI (case-insensitive), with equal host and equal port; paths with `.`/`..` segments are rejected. The port is compared as written, so a registered loopback URI with a fixed port does not match another port (no RFC 8252 any-port loopback rule). | `oauth2-php lib/OAuth2.php:1427-1460`; `docs/internal-oauth-authorization.md:142-143` ("FOS matches callback prefixes") | High |
| 3.4 | Code redemption: the token request `redirect_uri` is checked with the same function against the one stored on the code (`validateRedirectUri`). When the code carries a PKCE challenge the exact string must also equal the stored one. | `oauth2-php lib/OAuth2.php:834-841`; `src/Auth/SuplaOAuth2.php:176-190` | High |
| 3.5 | Clients made by the dev/admin CLI (`supla:dev:create-client`) may take other redirect strings; not relevant to a user of cloud.supla.org. Not read at this SHA. | M1 `cloudrest-auth.md` 3.1 (carried over, not re-verified) | Low |
| 3.6 | The cloud sends the browser to the registered redirect URI; it never needs to be reachable by the cloud. Nothing in supla-cloud checks the host is publicly resolvable. | inference from `validateRedirectUri` (no network call) | Low |

## 4. PKCE

| # | Finding | Source | Confidence |
| --- | --- | --- | --- |
| 4.1 | **M1 "no PKCE" no longer holds.** supla-cloud now has optional, S256-only PKCE. `OAuthPkce` validates `code_challenge` (43 base64url chars, decodes to 32 bytes) with `code_challenge_method=S256` (`plain` and any other method rejected as `invalid_request`), and verifies `code_verifier` (43-128 chars from the RFC unreserved set) against the stored challenge at code exchange (mismatch is `invalid_grant`). A verifier sent for a code that had no challenge is `invalid_request`. | `src/Auth/OAuthPkce.php:19-83`; `src/Auth/SuplaOAuth2.php:176-194`; `BrokerAuthorizeController.php:60-66` | High (code at SHA + design doc) |
| 4.2 | PKCE is **optional for every client**; it is not mandatory for any client class. A client that omits `code_challenge` still works as before. | `docs/internal-oauth-authorization.md:33-34` ("PKCE is optional for every client"); `OAuthPkce.php:32-34` | High |
| 4.3 | The `code_verifier` must be in the POST body of the token request: a verifier in the query is refused with `invalid_request` (GET or POST). | `src/Controller/OAuth/BrokerTokenController.php:72`; `docs/internal-oauth-authorization.md:184-187` | High |
| 4.4 | Origin: one commit, "Endpoints for future OAuth changes, PKCE challenge", authored 2026-10-20, committed 2026-10-23 (`e6aa9f6c90b26ca25b8b2adda699151a8ca1c583`), the only commit touching `OAuthPkce.php`. It is contained in tags `v26.11`, `v26.11.01`, `v26.11.02`. Release notes of those tags do not mention PKCE (they list other features), so the public changelog is silent. | commit list for `src/Auth/OAuthPkce.php`; releases API; compare API (tags "ahead" of the commit) | High for code, Medium for "deployed on cloud.supla.org" (no evidence which version runs there) |
| 4.5 | PKCE also works through the broker: the verifier is forwarded unchanged in the request body to the target cloud, which verifies it. | `docs/internal-oauth-authorization.md:172-187` | Medium (design doc, one source; integration tests named in the doc not read) |
| 4.6 | The same doc says the legacy consent form carries hidden challenge/method fields so the browser flow works with PKCE. No test of the consent form with PKCE read. | `docs/internal-oauth-authorization.md:138-141` | Medium |
| 4.7 | No issue about PKCE found in supla-cloud (semantic issue search "PKCE OAuth authorization code mobile app public client": one result, #415 "Check unauthorization of OAuth apps", closed 2021, not about PKCE). | `mcp__github__search_issues` on SUPLA/supla-cloud | Medium (search is semantic, not exhaustive) |
| 4.8 | A new internal API `POST /api/oauth/authorize` (broker, with `SUPLA-Broker-Token`, takes username and password) exists as a "dormant backend operation" for brokers. It is not a browser API and not a client password grant. | `docs/internal-oauth-authorization.md:3-13,209-236`; `src/Controller/Api/InternalOAuthAuthorizationController.php` (listed, not read) | Medium |

## 5. Refresh token

| # | Finding | Source | Confidence |
| --- | --- | --- | --- |
| 5.1 | A refresh token is issued only if the granted scope contains `offline_access` (the flag passed as `issueRefreshToken`). | `src/Auth/SuplaOAuth2.php:142` | High |
| 5.2 | Lifetimes by client type (seconds): `user` access 3600, refresh 5184000 (60 days); `admin`, `client_app` the same; `broker` access 86400, refresh 5184000; `webapp` access only. A random 0 to +10 % is added to each (`lifetime + floor(lifetime*0.001*random(1..100))`). | `config/packages/supla.yaml:84-90`; `src/Auth/SuplaOAuth2.php:131,143,172-174` | High |
| 5.3 | **Rotation**: on a refresh grant the old refresh token is remembered, a new access and refresh token are issued, and the old refresh token is deleted (`unsetRefreshToken`). The new access token is linked to the consumed refresh token. A refresh response therefore returns a new refresh token that must be stored. | `oauth2-php lib/OAuth2.php:925-956,1274-1283`; `SuplaOAuth2.php:133-147` | High |
| 5.4 | **Reuse detection is disabled** (the call to `refreshTokenReuseDetected` is commented out), so replay of an already-rotated refresh token yields `invalid_grant` only, with no chain revocation. | `src/Auth/SuplaOAuth2.php:243-255` (call at `:252`) | High |
| 5.5 | Failure mode of an expired/consumed refresh token: `invalid_grant` ("Invalid refresh token" / "Refresh token has expired"), HTTP 400. The refresh grant needs the client secret too. | `oauth2-php lib/OAuth2.php:931-945` | High |
| 5.6 | Contradiction: the wiki says refresh tokens are valid about 30 days and the access token about 1 hour (sample `expires_in` 3610). Code gives 60 days. The wiki is older. | wiki Integrations digest vs `supla.yaml:89` | High for code; wiki is Low |
| 5.7 | Window detail: `fos_oauth_server.yaml` declares 300 s / 500 s defaults, overridden by the explicit per-type lifetimes; M1 flagged the same. | `config/packages/fos_oauth_server.yaml:10-12`; `SuplaOAuth2.php:131,143` | High |

## 6. Scopes, consent, revocation

| # | Finding | Source | Confidence |
| --- | --- | --- | --- |
| 6.1 | Supported scopes are the known set (M1 list, not re-read); the four Ostoja needs are `channels_r`, `channels_rw`, `channels_ea`, `locations_r`, plus `offline_access` for refresh. Scope checking at authorize time uses the known-scope list; an unsupported scope redirects with `invalid_scope`. `channels_ea` is not implied by `channels_rw` (M1 carried over). | `src/Auth/SuplaOAuth2.php:108-110` (`checkScope`, redirect on `ERROR_INVALID_SCOPE`); M1 `cloudrest-auth.md` 5.2 | Medium |
| 6.2 | No restriction was found limiting which scopes a user-created client may request (the scope filter `removeNonWebappScopes` is applied to personal tokens only). Not exhaustively traced. | `OAuthController.php:158-171` (personal tokens only) | Low |
| 6.3 | Consent page: shows the client name, one block per requested scope with its permission suffixes, an info line "you can always remove it ... in your account settings", and **Decline / Grant access** buttons; the form posts the scope as a hidden field (the user cannot narrow it). A scope change makes the user re-consent; unchanged scopes redirect straight back (wiki digest). | `frontend/src/login/oauth-authorize-form.vue:1-45`; `templates/oauth/authorize.html.twig:1-40`; wiki digest | High (UI), Medium (re-consent) |
| 6.4 | The login step is the cloud's own web form (username and password, lockout, optional reCAPTCHA on registration routes); the app never sees the password. | `src/Controller/OAuth/AuthorizeOAuthController.php:90-143` (login action, `locked` at `:134`); `docs/internal-oauth-authorization.md:109-113` | High |
| 6.5 | The user can see and revoke authorizations: `GET /api/oauth-authorized-clients`, `DELETE /api/oauth-authorized-clients/{id}` (webapp role); UI `frontend/src/account/safety/authorized-oauth-apps.vue:65,74`. Active access tokens are listed with `GET /api/access-tokens` and can be deleted. Deleting the OAuth client invalidates its tokens via cascade (not verified for tokens). | `OAuthController.php:125-146,223-239`; `authorized-oauth-apps.vue:65-74` | High |
| 6.6 | Effect on a revoked token at runtime: M1 describes `GET /token-info` and 401; the REST client in Ostoja already maps 401 to `Unauthorized`. No new evidence for what a refresh returns after revocation (expected `invalid_grant`). | inference | Low |

## 7. cloud.supla.org vs other clouds vs self-hosted

| # | Finding | Source | Confidence |
| --- | --- | --- | --- |
| 7.1 | A client created in the web app of cloud.supla.org is **local to that server**. It does not work for an account that lives on another cloud (private/self-hosted or another Supla server): the authorize call for an unknown `client_id` ends in `404` or Autodiscover lookup, there is no cross-cloud lookup of user clients. | wiki digest ("accessible only on the server that you have your account on"); `AuthorizeOAuthController.php:100-111` (unknown id leads to Autodiscover lookup of a *public* client only) | Medium |
| 7.2 | A user on a private cloud creates the client in their own cloud's web app ("My OAuth apps") and the app must point to that cloud's host (authorize/token URLs use the instance address). Ostoja already derives the host from the PAT suffix; with authorization code the user has to supply the host (or e-mail lookup, owned by the multiserver gatherer). | wiki Integrations digest; `OAuthController.php:86-96` | Medium |
| 7.3 | Public apps (broker flow): the user logs in on the broker (cloud.supla.org), the broker finds the user's target cloud through Autodiscover (by username, or a user-typed custom cloud host), redirects the browser to the target with a **mapped client id**, the code and refresh tokens embed the target address, and the token request goes to the broker, which forwards to the target with the mapped secret. This is the only route by which one client id works across clouds. | `AuthorizeOAuthController.php:104-105,152-196` (`handleBrokerAuth`); `SuplaOAuth2.php:258-290` (`forwardIssueTokenRequestIfBroker`, as listed by grep); wiki OAuth-SUPLA-Broker-workflow digest | High (code), Medium (digest) |
| 7.4 | Broker token lifetimes: access 86400 s, refresh 5184000 s (for a `BROKER` client mirrored on the target). | `config/packages/supla.yaml:90` | High |
| 7.5 | "Self-hosted" here means a private SUPLA Cloud instance; to join the public clients mechanism it must be registered at `cloud.supla.org/register-cloud` (brokered by Autodiscover; domain may not contain "supla"; version >= 2.3.0 required). Unregistered private clouds only have local (private) clients. | `AuthorizeOAuthController.php:219-253` (domain and version checks); wiki digest; `public-apps-catalog-not-registered-message.vue` | High |
| 7.6 | Autodiscover URL default `https://autodiscover.supla.org`; for an unknown client the cloud calls out to it even when not a broker. | `config/packages/supla.yaml:17`; `AuthorizeOAuthController.php:100-111` | High |
| 7.7 | A recent mapping change: a UNIQUE constraint on `public_client_id` and deduplication notes for private instances (2026-11-23). Affects only public/mirrored clients. | `src/Entity/Main/OAuth/ApiClient.php:34-36,78-81`; `docs/internal-oauth-authorization.md:75-107`; release `v26.11.02` | High |

## 8. Flutter side

Sources: pub.dev pages and package READMEs (digest, WebFetch, 2026-12-06): treat as Low-Medium; version numbers are as reported by the digest.

| # | Finding | Source | Confidence |
| --- | --- | --- | --- |
| 8.1 | `flutter_appauth` 13.2.0 (publisher dexterx.dev, repo MaikuB/flutter_appauth, page said "published 36 hours ago"). Wraps native AppAuth. Android setup: set manifest placeholder `appAuthRedirectScheme` (lowercase) in `defaultConfig` (Kotlin: `manifestPlaceholders.putAll(...)`; Groovy `+=`), or add an intent filter for AppAuth's `RedirectUriReceiverActivity`. It is custom-scheme based; the README describes https redirects only for iOS 17.4+ and says they are not supported elsewhere. No mention of loopback or `http`. | https://pub.dev/packages/flutter_appauth ; https://raw.githubusercontent.com/MaikuB/flutter_appauth/master/flutter_appauth/README.md (digest) | Medium |
| 8.2 | Consequence for Supla: `flutter_appauth` Android uses a custom scheme redirect, but supla-cloud registration accepts only `http(s)://` redirect URIs (3.1). The two do not meet unless the redirect is an https URL handled as an Android App Link (AppAuth-Android supports app links per its README, but flutter_appauth README does not document them for Android) or the intent filter is hand-written for an http(s) URI. Inference from two sources. | 3.1 plus 8.1 plus `openid/AppAuth-Android` README (digest: "HTTPS redirects can be secured by configuring the redirect URI as an app link" on Android M+, custom scheme recommended) | Low-Medium |
| 8.3 | `flutter_appauth` PKCE: AppAuth supports the PKCE extension; with `authorize()` separate from `token()` the code verifier is returned and must be stored and passed to `token()`. Whether the one-call `authorizeAndExchangeCode` sends PKCE by default is not stated in the README digest (AppAuth-Android generates a verifier for code flow by default in its builder; not confirmed). Supla now accepts S256 only, so the library's method matters (`plain` would be refused). | pub.dev README digest | Low-Medium |
| 8.4 | `flutter_web_auth_2` 6.1.0 (femtopedia.de, "published 13 days ago", Dart >=3.13, Flutter >=3.47 per the digest). A browser launcher that returns the callback URL; the app builds the authorize URL, PKCE and token exchange itself. Android: declare `com.linusu.flutter_web_auth_2.CallbackActivity` (`exported=true`, `taskAffinity=""`) with a VIEW/DEFAULT/BROWSABLE intent filter for the scheme; `callbackUrlScheme` rules: lowercase letters, digits, `+ . -`, starting with a letter. An `https` callback on Android needs `httpsHost` and `httpsPath` plus an intent filter with host/path. `http://localhost:{port}` callbacks are documented only for Windows/Linux (`useWebview: false`), not Android. | https://pub.dev/packages/flutter_web_auth_2 (digest) | Medium |
| 8.5 | Maintenance: both packages have a recent release (days). Not an assessment of the AppAuth-Android library itself (README gave no policy). | pub.dev digests | Low-Medium |
| 8.6 | Wiring: an app that uses `flutter_web_auth_2` must implement PKCE (verifier/challenge S256), state, code exchange with the client secret and token refresh itself over `package:http`; `flutter_appauth` can do the whole exchange natively but the refresh also needs the client secret in `TokenRequest`. | package descriptions (digest) | Low |

## 9. Documentation sources (digest, Low-Medium)

- Supla wiki "Integrations" (mirror): https://github-wiki-see.page/m/SUPLA/supla-cloud/wiki/Integrations . Says: authorization-code flow; client secret sent with the code; access token about 1 hour; code about 30 s; refresh about 30 days (stale vs code); `offline_access` scope for refresh; users can alter the authorize URL so check granted scopes; public apps listed at `cloud.supla.org/apps` and usable on any instance, listing needs contacting SUPLA; local apps are only valid on the server of the account; self-hosted clouds register at `cloud.supla.org/register-cloud`. No PKCE mentioned (page predates the PKCE commit).
- Supla wiki "OAuth SUPLA Broker workflow" (mirror dated Nov 2018): https://github-wiki-see.page/m/SUPLA/supla-cloud/wiki/OAuth-SUPLA-Broker-workflow . Describes public clients, mapped client ids, broker/target flow. Does not say how to apply for a public client.
- `https://cloud.supla.org/register-cloud` returned only a JS loader page; no text.
- Official interactive API docs `https://cloud.supla.org/api-docs/docs.html` appear in search results but were not fetched.

## 10. Re-verification of M1 claim K4 (`cloudrest-auth.md`)

| M1 statement | At `4e2bfb5` | Status |
| --- | --- | --- |
| authorization-code, 3600 s access | 3600 s + random 0..10 % (`supla.yaml:89`, `SuplaOAuth2.php:131,172`) | Confirmed |
| 60-day refresh | 5184000 s + random up to 10 % (`supla.yaml:89`) | Confirmed |
| rotating refresh | old refresh deleted, new one returned (`oauth2-php:1274-1283`) | Confirmed |
| refresh only with `offline_access` | `SuplaOAuth2.php:142` | Confirmed |
| reuse detection disabled | `SuplaOAuth2.php:252` commented | Confirmed |
| no PKCE | optional S256 PKCE exists (`OAuthPkce.php`, added 2026-10-20, in `v26.11`+) | **Changed** |
| client created in the web app | `OAuthController.php:86-96` | Confirmed |
| (M1 gap) redirect rules | http(s) only at registration, prefix match, equal host/port | New |

## Contradictions and gaps

- Wiki 30-day refresh vs code 60 days (5.6).
- PKCE: M1 and the wiki say none; code says optional S256 (4.1). Which server version cloud.supla.org runs is not established (4.4).
- Custom-scheme redirects (what AppAuth on Android uses) are rejected at client registration (3.1). Whether the web UI has additional client-side validation was not checked; the server check is authoritative.
- No evidence found for: how SUPLA decides to list a public client; any documented policy on third-party native apps; whether cloud.supla.org's reCAPTCHA/lockout applies to the OAuth login form (lockout is in code: `FailedAuthAttemptsUserBlocker`, error `locked`, `AuthorizeOAuthController.php:134`). Queries tried: GitHub code/issue search in supla-cloud for PKCE, public client, redirect; web search on Supla OAuth docs.
- The bundle code for the consent POST handler (grant creation, scope union) was not read; `docs/internal-oauth-authorization.md:152-162` only describes it.
- Rate limit: global API rate limit exists (`supla.yaml:25-28`, `1000/3600` per user, `320/60` global); not traced to the token endpoint.

## Rejected Information

| Information | Source | Why Rejected | Re-include If |
| --- | --- | --- | --- |
| Broker-to-target internal authorize API (`POST /api/internal/oauth/authorize`, `POST /api/oauth/authorize`) request/response details, capability negotiation (`oauthAuthorizationApiVersion`) | `docs/internal-oauth-authorization.md:3-62,209-297` | Private broker operation, not usable by a mobile client; password-grant-like, belongs to cloud-password-grant or M8/M9 | Route (a) analysis or broker design in scope |
| Webapp password grant (`/api/webapp-tokens`) details | M1 `cloudrest-auth.md` 3.2 | Other gatherer (cloud-password-grant) | Cross-route comparison |
| Target-cloud registration/removal flows (reCAPTCHA, domain rule, version check) | `AuthorizeOAuthController.php:219-300` | Only summarised in 7.5; registration of a private cloud is not a sign-in path | M8/M9 broker design |
| Personal access token endpoints | `OAuthController.php:148-190` | Current route (PAT), not route (b) | Comparison of the PAT option |
| Mapped-client migration SQL and unique-constraint preflight | `docs/internal-oauth-authorization.md:75-107` | Operator concern for private clouds | Self-hosted ops study |
| `AppAuth-Android` and iOS internals, Chrome Custom Tabs behaviour | AppAuth README digest | Package setup is in scope; library internals are not | Implementation spike |
| RFC 6749 / 7636 / 8252 text | named in sources.md | Reference only; facts needed are taken from code | Spec conformance question |
