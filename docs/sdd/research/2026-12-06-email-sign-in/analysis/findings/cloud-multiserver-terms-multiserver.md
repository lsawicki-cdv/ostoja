# cloud-multiserver-terms: multi-server handling (autodiscover, broker/target clouds)

Gatherer: cloud-multiserver-terms (web). Access date: 2026-12-06. Behaviour described in own words (GPL-2.0 code, no
copying). No live request was made (no autodiscover lookup, no sign-in). No e-mail, token, password or private host in
this file; `<email>`, `<svrX>` are placeholders.

## Pinned sources (one SHA per repo)

| Repo | SHA (default-branch HEAD, 2026-12-06) | How read |
| --- | --- | --- |
| SUPLA/supla-cloud | `4e2bfb5b503078f32d36f062f49fec9c7019c7d5` (2026-11-23) | GitHub MCP for several files; the rest by `curl` of `raw.githubusercontent.com/<repo>/<SHA>/<path>` and a shallow clone at the same SHA (the `gh` CLI is not installed; GitHub search hit a rate limit). Same bytes. |
| SUPLA/supla-android | `a206dd38a50d4772a1b45bae2a3793ef90b4695e` (2026-11-02) | shallow clone, HEAD verified equal to the SHA |
| SUPLA/supla-ios | `05bd9617c42e41758346bb04f01a729a3f90ea74` (2026-11-02) | shallow clone, HEAD verified equal to the SHA |
| SUPLA/supla-cloud.wiki | `051dc29a3dec49f2b17971632d11f10569715b48` | shallow clone (official docs, wiki) |

Autodiscover itself is not public: `SUPLA/supla-autodiscover` returns 404 (GitHub MCP, 2026-12-06). Its contract is only
known from the cloud code, the wiki and the apps' client code.

## M-1. Autodiscover maps an e-mail to the account's server (`GET /users/<email>`)

- Both official apps call the public autodiscover service directly with the user's e-mail and read two JSON fields,
  `email` and `server`; the Android app accepts the result only if the returned `email` equals the typed one.
  - Android: `supla-android@a206dd3 app/src/main/java/org/supla/android/lib/SuplaClient.java:1410-1451`
    (`https://autodiscover.supla.org/users/<email>`, plain HTTPS GET, no auth header, no body).
  - iOS: `supla-ios@05bd961 SUPLA/Repositories/SuplaCloudClientRepository.swift:30-48` (URL template
    `https://autodiscover.supla.org/users/%@`, e-mail percent-encoded) and `SUPLA/Model/CloudApi/Autodiscover.swift:20-35`
    (fields `email`, `server`).
- The cloud itself asks the same service for `/users/<email>` but with its stored broker/target bearer token
  (`supla-cloud@4e2bfb5 src/Supla/SuplaAutodiscover.php:139-150`, `src/Supla/SuplaBrokerHttpClient.php:58-70`). The
  response is read as `{"server": "<host>"}`; a missing or empty `server` is treated as "user unknown here".
- Confidence: high for the request shape and the two fields (two independent clients plus the cloud). Medium for
  "no auth needed from an app": inferred from both apps sending none; AD is closed source. No evidence found on the
  unknown-user status code (no AD source; queries tried: repo lookup, code search `autodiscover`).
- Rate limiting, enumeration protection or abuse rules of AD `/users/<email>`: no evidence found (closed source,
  not probed live by design). Note that an unauthenticated endpoint that answers "which server holds this e-mail" is an
  account-existence oracle (inference, low).

## M-2. How the official apps use it

- Android: the lookup runs only when the profile uses e-mail authorization, the host is empty and "server auto-detect"
  is on; a miss with network present raises a "host not found" connection error, a hit is saved to the profile
  (`SuplaClient.java:1539-1545`, `:1592-1598`). The manual alternative keeps the lookup off and lets the user type the
  server; the toggle pre-fills the server box with the part of the e-mail after `@` (`app/src/main/java/org/supla/android/
  features/createaccount/CreateAccountViewModel.kt:128-146`). Advanced mode cannot be switched off while e-mail auth is
  off or auto-detect is off (`CreateAccountViewModel.kt:87-94`).
- iOS: `serverAutoDetect` defaults to true (`SUPLA/Features/CreateProfile/CreateProfileViewState.swift:29`); the same
  advanced-mode rule at `CreateProfileVM.swift:74`; `UpdateServerHostNameUseCase` (`SUPLA/UseCase/Client/
  UpdateServerHostNameUseCase.swift:27-45`) turns the e-mail into a server and stores it in the profile.
- Observation: these lookups feed the apps' SRPC connection (host to connect to). Neither app, as read here, uses the
  result for a REST base URL (the SRPC gatherer owns that). Confidence: medium (not traced end to end in this task).

## M-3. supla-cloud web login: the broker does the lookup server-side

- The web front end posts e-mail and password to `POST /api/webapp-auth` on whatever cloud host served the page
  (`frontend/src/stores/current-user-store.js:43-53`). It then derives the server for later calls from the token's
  suffix when the page is served by a broker (`:26-37`).
- `webapp-auth`: if either field is empty it answers 401 `invalid_grant`. Otherwise the cloud asks
  `getAuthServerForUser(<email>)`. On a broker, an e-mail that is not a local user and is a syntactically valid address
  is looked up in AD; if AD names a server the request is forwarded to that "trusted peer" (`/webapp-tokens` on the
  target, carrying e-mail and password); otherwise the local cloud is used (`src/Controller/Api/TokenController.php:77-94`;
  `src/Supla/SuplaAutodiscover.php:96-111`). The response from the target is relayed to the caller.
  Confidence: high (code at SHA).
- Both routes are `PUBLIC_ACCESS` in the firewall (`config/packages/security.yaml:64-66`: `webapp-tokens`,
  `webapp-auth`, `server-info`, `public-oauth-apps`, `register`, `forgotten-password`, ...).
- Therefore a single request to the broker host (the official one is `cloud.supla.org`) with e-mail and password can
  yield a token from the account's real server without the client doing its own lookup; the response carries the
  target address (see M-5). This is a fact about the web route only; whether a third party may use it is in the terms
  file (T-1..T-3) and the password-grant gatherer's file.

## M-4. Broker, target, public AD application (concepts and AD endpoints seen from the cloud)

- Terms (official glossary): Broker Cloud receives the public authorization request and coordinates; Target Cloud owns
  the account, local client and codes; "Public AD application" is an app listed in the AD public catalog and is not
  necessarily an OAuth public client; "mapped client" is a target's local copy of a public app, synchronised via AD
  (`supla-cloud@4e2bfb5 GLOSSARY.md:20-62`).
- AD endpoints the cloud calls (`src/Supla/SuplaAutodiscover.php`): `/users/<email>` (GET, :141; POST `/users` to
  register :152-159; DELETE :161-167), `/new-account-server/<client ip>` (:116), `/mapped-client/<publicId>/<targetUrl>`
  (:171-178 and secret fetch :197-205), `/mapped-client-public-id/<id>`, `/mapped-client-credentials/<id>`,
  `/public-clients` (:316), `/broker-clouds` (:355), `/about`, `/target-cloud-registration-token`,
  `/register-target-cloud`. Default AD URL is `https://autodiscover.supla.org`
  (`config/packages/supla.yaml:17`).
- Any cloud can be a broker technically, but AD only serves mapping requests to a strict list; "Broker Cloud is any svrX
  official instance" (wiki `OAuth-SUPLA-Broker-workflow.md:8`). Private clouds register as targets through a form on
  the official cloud; the target then holds an AD token (`wiki ...:47-53`).
- The OAuth browser flow on a broker: the login page asks only for the e-mail (plus a "private instance" checkbox for
  a custom domain, HTTPS required); the broker finds the target by AD (or the typed domain), swaps in the target's
  mapped client id and redirects the browser to the target's `/oauth/v2/auth` (`frontend/src/login/login-page-oauth.vue:
  5-82`; `src/Controller/OAuth/AuthorizeOAuthController.php:152-195`; wiki `OAuth-SUPLA-Broker-workflow.md:12-28`).
  The password is typed on the target's page, not the app's. Error text when AD has no account: "We were not able to find
  your account. ... check if the application you are trying to authorize is public." (`login-page-oauth.vue:72-75`).
- Public clients only: the broker reaches a mapped client only for apps in the AD catalog. An app that is merely a
  user-created OAuth client is local to the server of the user who created it (wiki `Integrations.md:22-29`, the page
  describing "Local OAuth Apps"). Becoming public means contacting SUPLA (wiki `Integrations.md:33`). Consequence for
  route (b) is for the analysis phase; the facts: local client = authorize/token URL must point at the account's own
  server (needs the M-1 lookup or the PAT-style suffix); public app = broker URL works for any server.
  Confidence: high (wiki + code agree).
- Token exchange for public apps goes through the broker: the code or refresh token carries the target address as a
  base64 suffix; the broker looks up the mapped credentials in AD and forwards the exchange to the target
  (`src/Auth/SuplaOAuth2.php:258-293`, `src/Model/TargetSuplaCloudRequestForwarder.php:48-60`; wiki
  `OAuth-SUPLA-Broker-workflow.md:30-45`). A "trusted peer" origin must be https, no userinfo/query/path, and (when
  validation is on) not a private or reserved IP (`src/Model/TargetSuplaCloud.php:56-86`).

## M-5. Token carries its own server address

- Every access token minted by a cloud is `<random>.<base64(cloud address)>` (`src/Auth/SuplaOAuth2.php:72-74`), and
  the token response also has `target_url` (`:159`). Official wiki: "the second part contains a base64-encoded URL
  address of the target API ... you must point your requests directly to the issuer instance, not to cloud.supla.org"
  (wiki `Integrations.md:45`). The cloud's glossary adds that the encoded address is "a routing hint, not proof of user
  identity" (`GLOSSARY.md:62`).
- This is the property Ostoja's `DecodeCloudAccount` relies on today for the PAT. For tokens issued by the OAuth
  password route or by code exchange through the broker the same suffix holds (same generator), with the `target_url`
  field as a second source. Confidence: high (code and wiki).

## M-6. New (Nov 2026) in-app password authorization API on the broker: "Release A"

- `POST /api/oauth/authorize` on a broker accepts the authorization parameters plus `decision=approve`, `username` and
  `password` (or a body-only `target_token`), resolves the owner's server with AD, resolves the public app's mapped id,
  checks the target advertises `oauthAuthorizationApiVersion: 1` in `GET /api/server-info`, and forwards to the target's
  internal route, returning `{outcome, redirectUrl|errorCode}` JSON with `Cache-Control: no-store`. Optional S256 PKCE
  is supported (`code_challenge`, `code_challenge_method`).
  Sources: `src/Controller/OAuth/OAuthAuthorizationController.php:46-125`, `docs/internal-oauth-authorization.md`
  ("Release A", sections "Broker password authorization operation" and "Release A capability advertisement"),
  `config/packages/security.yaml:62-63` (both the broker route and the internal route are `PUBLIC_ACCESS`).
- The doc calls it "dormant" and says it "does not change the legacy OAuth browser login/form/session routes"; the
  internal target route is "not a browser API" and needs the broker token header. The broker route requires a
  public AD application (otherwise `invalid_client`), an AD-known user (`unknown_target` 404), and answers 409
  `local_authorization_required` when the account is on the broker host itself (`OAuthAuthorizationController.php:77-90`).
- Facts to carry: only commit touching these files in the shallow clone is `4e2bfb5` (2026-11-23), so it is days old
  at the pinned SHA. Whether it is deployed on the official cloud, and whether it will be offered to third-party apps:
  no evidence found (queries tried: repo docs, code search, wiki, supla.org integrate page).
- Confidence: high that the code exists at the SHA; low for deployment and intent.

## M-7. PKCE status at this SHA (cross-check for the auth-code gatherer, K4)

- The cloud now stores an optional S256 challenge on authorization codes and checks `code_verifier` at exchange; PKCE is
  optional for every client; `plain` is rejected (`docs/internal-oauth-authorization.md`, "Transport contract" and
  "Pinned FOS compatibility approach"; `src/Auth/SuplaOAuth2.php:81-94,176-196`). The browser authorize controller also
  validates a supplied challenge on GET (`src/Controller/OAuth/BrokerAuthorizeController.php:60-66`).
- This contradicts the M1 carried-over claim "no PKCE" (K4) at the new SHA. Confidence: high (code + doc at SHA). Whether
  it is live on production is unknown (single repo snapshot, no release tag checked).

## M-8. Registration side (AD also decides which server a NEW account lands on)

- New accounts: the broker asks AD `/new-account-server/<client ip>` and sends the registration to that server
  (`SuplaAutodiscover.php:113-124`; `UserController.php:369`); after creating the user the target registers the e-mail in
  AD (`UserController.php:445-446`; AD `POST /users`, `SuplaAutodiscover.php:152-159`). Account deletion removes the AD
  mapping (`:161-167`). Not needed for sign-in, recorded because it shows AD is the only e-mail to server index.

## Gaps

- AD `/users/<email>` error codes, rate limit, auth requirement: no evidence found (closed source).
- Whether official apps cache the host and re-run the lookup after failures: not traced beyond the lines above.
- Whether `autodiscover.supla.org` accepts requests from a non-SUPLA app without an app-specific key: inferred yes from
  the apps' code only (medium).

## Rejected Information

| Information | Source | Why Rejected | Re-include If |
| --- | --- | --- | --- |
| AD endpoints for target-cloud registration/removal tokens (`/target-cloud-registration-token`, `/remove-target-cloud`) and the private-cloud registration steps | wiki `OAuth-SUPLA-Broker-workflow.md:47-53`, `SuplaAutodiscover.php:207-310` | Operator flow for hosting a private cloud, not client sign-in | Scope includes self-hosted or M8/M9 broker design |
| TrustedPeer DNS pinning, SSRF guards, no-redirect policy of the forwarder | `docs/internal-oauth-authorization.md` (issue 07 sections) | Server-side hardening of the cloud, not a client concern | Ostoja Rust cloud acts as a broker (M8/M9) |
| Public-client catalog JSON shape (`/public-clients`) and `If-Modified-Since` caching | wiki `...:145-156`, `SuplaAutodiscover.php:316-340` | Broker/target internal; the app never reads it. The cloud's own `GET /api/public-oauth-apps` (`OAuthController.php:209-222`) is target-only and returns 406 on a non-target | The design wants to list or verify public apps |
| Device-unlock, weather, energy-price, ESP-update AD endpoints | `SuplaAutodiscover.php:375-461` | Unrelated to sign-in | Never for this feature |
| GitHub issues #245 (new-account server by AD), #109 (implement autodiscover), #243 (OAuth token broker) | github.com/SUPLA/supla-cloud/issues/{245,109,243} (2017-2018) | Historical design chatter, superseded by the code read at the SHA | A contradiction needs history |
| GitHub issue #494 "Personal tokens no longer work" | github.com/SUPLA/supla-cloud/issues/494 (2021) | One-comment report, cause unclear, about PAT not multi-server | PAT breakage becomes a risk item |

## Actor Relevance

Skipped: the research plan defines no actors.
