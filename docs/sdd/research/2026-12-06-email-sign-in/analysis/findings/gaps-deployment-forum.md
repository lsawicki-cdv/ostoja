# gaps-deployment-forum: deployed version, forum evidence, regulations, third-party clients

Access date for every URL and request below: 2026-12-06. Evidence only, no design decisions.
Live requests: unauthenticated `GET` and one `OPTIONS` to public Supla domains, no credentials, no POST, no e-mail.
No token, password, e-mail or private host appears here. Source SHAs: supla-cloud `4e2bfb5b503078f32d36f062f49fec9c7019c7d5`
(tag v26.11.02), tag SHAs as listed in section 1.

## 1. Which supla-cloud version is deployed (gap 1)

### 1.1 Live version reading

Host numbers are masked as `svrN` by the orchestrator (project rule: never commit the cloud host).

Request: `GET https://cloud.supla.org/api/v2.4.0/server-info` (no auth, no body). The same request was sent to
eight numbered `svrN.supla.org` target hosts (numbers withheld: one may be the engineer's own cloud host) (public Supla service domains).
The version fields exist only for API version 2.2 or newer (`ServerController.php` at the SHA: `cloudVersion`,
`cloudVersionFull`, `apiVersion`, `supportedApiVersions`, `broker`, `config` are inside the
`isRequestedEqualOrGreaterThan(V2_2)` branch). The unversioned `GET /api/server-info` returns only the wrapped legacy
shape.

| # | Fact | Evidence | Confidence |
| --- | --- | --- | --- |
| 1.1 | Unversioned `GET https://cloud.supla.org/api/server-info` answers 200 `{"data":{"address":"svrN.supla.org","time":...,"timezone":{...},"oauthAuthorizationApiVersion":1}}`. So `cloud.supla.org` is served by one numbered `svrN` host, and the capability field is advertised. | live response, 2026-12-06 | High |
| 1.2 | `GET /api/v2.4.0/server-info` on `cloud.supla.org` answers `"cloudVersion":"26.11.01"`, `"cloudVersionFull":"26.11-3-gb68e449fa"`, `"apiVersion":"2.4.0"`, `"supportedApiVersions":["2.1.0","2.2.0","2.3.0","2.4.0","3"]`, `"broker":true`, `"oauthAuthorizationApiVersion":1`, `config.actAsBrokerCloud:true`, `config.accountsRegistrationEnabled:true`, `config.regulationsAcceptRequired:true`, `config.maintenanceMode:false`. | live response, 2026-12-06 | High |
| 1.3 | All eight probed `svrN.supla.org` hosts return the identical `cloudVersion` `26.11.01`, `cloudVersionFull` `26.11-3-gb68e449fa`, `oauthAuthorizationApiVersion` 1 and `broker` true. Every probed target is also a broker cloud. | live responses, 2026-12-06 | High for these 8 hosts, Medium for the whole fleet (not all svrN probed) |
| 1.4 | `cloudVersionFull` is git-describe form: 3 commits after `v26.11`, abbreviated SHA `b68e449fa`. Tag `v26.11.01` is exactly `b68e449fa4be829f09c23d13d1e1c66811c248f1`. So the running build is tag **v26.11.01** (2026-11-22), not `v26.11.02` (`4e2bfb5b`, 2026-11-23). | tags API (`mcp__github__list_tags` SUPLA/supla-cloud); live 1.2 | High |
| 1.5 | The static web app is a Vite bundle; `GET /` is a 2208-byte HTML shell referencing `/dist/index-BMG2dkcO.js` (hashed names, no version string). The bundle only references `cloudVersion` from the frontend config store, so it adds nothing beyond `server-info`. `/version` and `/VERSION` return the SPA HTML (200 text/html), `/assets/version.json` 404. | live GETs, 2026-12-06 | High |

### 1.2 What the deployed build contains

| # | Fact | Evidence | Confidence |
| --- | --- | --- | --- |
| 1.6 | PKCE commit `e6aa9f6c90b26ca25b8b2adda699151a8ca1c583` ("Endpoints for future OAuth changes, PKCE challenge", authored 2026-10-20, committed 2026-10-23) is in `v26.11.01`: the commit list of `docs/internal-oauth-authorization.md`, `src/Controller/OAuth/OAuthAuthorizationController.php`, `src/Controller/Api/InternalOAuthAuthorizationController.php` and `src/Controller/OAuth/BrokerAuthorizeController.php` at ref `v26.11.01` each shows `e6aa9f6c` as their latest commit. So the PKCE code is in the deployed tag. | `mcp__github__list_commits` with `sha=v26.11.01`, per path | High |
| 1.7 | Live proof that the broker endpoint is routed: `GET https://cloud.supla.org/api/oauth/authorize` answers `405 Method Not Allowed` with header `Allow: POST` and JSON content type; an unrouted path would be 404. The server advertises `oauthAuthorizationApiVersion:1`, which the code states "reflects the deployed internal authorization endpoint". Combined: `POST /api/oauth/authorize` is **deployed on cloud.supla.org and the probed svrN hosts**. No POST was sent, so its behaviour (dormant or not) is unverified live. | live `GET`, `OPTIONS` headers; `docs/internal-oauth-authorization.md` section "Release A capability advertisement (issue 08)" | High for "exists", Low for "usable by third parties" |
| 1.8 | The docs file (at SHA 4e2bfb5b) calls `POST /api/oauth/authorize` "a dormant backend operation; it does not change the legacy OAuth browser login/form/session routes", accepting `decision=approve`, `username`, and `password` or body-only `target_token`; it resolves the owner through Autodiscover and forwards only to a trusted peer; "never redirects the browser". The doc's scope section says "no new browser flow is activated". Whether it needs a broker-side client check (the broker resolves the public client's mapped id via Autodiscover) means it appears limited to public AD clients: that is an inference. | `docs/internal-oauth-authorization.md` at 4e2bfb5b ("Broker password authorization operation (Release A, issue 04)") | High for text, Medium for the inference |
| 1.9 | The internal target-side route `POST /api/internal/oauth/authorize` requires the `SUPLA-Broker-Token` header verified against Autodiscover; "A user session or WebApp bearer token alone is not sufficient." Not usable by an app. | same doc, "Transport contract" | High |
| 1.10 | Version gate for a target: `OAuthAuthorizationCapabilityChecker` treats a missing `oauthAuthorizationApiVersion` as `unsupported`, integer 1 as `supported`, regardless of `cloudVersion`. Live clouds return 1, so a broker would treat all probed targets as supported. | `src/Auth/OAuthAuthorizationCapabilityChecker.php` at 4e2bfb5b | High |
| 1.11 | The browser OAuth flow `GET/POST /oauth/v2/auth` stays active; PKCE challenge on GET is validated early (`BrokerAuthorizeController::authorizeAction`: `validateAuthorizationRequest` if `code_challenge` or `code_challenge_method` present). | `src/Controller/OAuth/BrokerAuthorizeController.php` at 4e2bfb5b | High |

### 1.3 Releases and release notes

| Tag | Published | Tag SHA | Notes (release body, abridged) |
| --- | --- | --- | --- |
| v26.11.02 | 2026-11-23 | 4e2bfb5b503078f32d36f062f49fec9c7019c7d5 | not read; commit "Deduplicate public client ids before migration" |
| v26.11.01 | 2026-11-22 | b68e449fa4be829f09c23d13d1e1c66811c248f1 | "allow to change visibility of action triggers; dependency updates" (deployed) |
| v26.11 | 2026-11-13 | 807c1081e8025e6995a7d78ab724e1972eba4b9f | smoke/CO/gas sensors, battery state, queued config feedback, TGE RDN prices, "security and dependency updates", bug fixes |
| v26.05.01 | 2026-05-27 | 7e0c8d5a... | PKCE not present (no commits to `OAuthAuthorizationApi.php` at this ref) |

Source: https://github.com/SUPLA/supla-cloud/releases and `mcp__github__list_releases/list_tags`, 2026-12-06. No release
note mentions OAuth, PKCE or the broker endpoint (v26.11, v26.11.01 read). No separate Supla release-note blog post was
found by search. Confidence High that the changelog is silent about PKCE.

Gap still open: whether `v26.11.02` rolls out to production (it will not change PKCE or the broker endpoint, only
migration-related client-id deduplication). The live reading is a 2026-12-06 snapshot.

## 2. Forum and community evidence (gap 2)

`forum.supla.org` returns HTTP 403 to WebFetch for every thread tried (t=7903, t=11110, t=5245), as before; the Internet
Archive is blocked by the tool. Everything from the forum below is **search-engine snippet only: Low** unless a second
source confirms it.

| # | Claim | Source | Confidence |
| --- | --- | --- | --- |
| 2.1 | Official API docs page (fetched, not forum) says integrations should "issue a personal access token or follow the OAuth2 flow"; options listed: reuse the webapp token (button only for a logged-in session), personal access token (`BearerAuth`), private OAuth app (redirect `.../api-docs/oauth2-redirect.html`). `webapp-auth` and password login are **not documented** for third parties and not explicitly discouraged. | https://svrN.supla.org/api-docs/docs.html (a numbered target host; number withheld) | High (page fetched), 2026-12-06 |
| 2.2 | Wiki "Integrations": "OAuth apps can be made public, i.e. available in the apps catalog." Getting listed: "feel free to contact us with the application details and purpose." No criteria, form or SLA stated. Personal tokens "never expire". "Every user that wants to use your app will be asked to authorize it." No statement about e-mail/password login. | https://github.com/SUPLA/supla-cloud/wiki/Integrations (WebFetch summary) | Medium (summary by fetch model, not raw page) |
| 2.3 | Wiki "OAuth SUPLA Broker workflow": a public client is an "Application that was accepted by supla.org administrator and can be authenticated in any registered Target Clouds"; "Public OAuth clients are managed by the supla.org administrator." No criteria, request process or contact on that page. | https://github.com/SUPLA/supla-cloud/wiki/OAuth-SUPLA-Broker-workflow (WebFetch summary) | Medium |
| 2.4 | Approval process, per a search snippet of a 2022 forum thread (thread id not identifiable from the snippet; candidates among results: t=14291 "Integracje", t=10400): after a working implementation one may ask for the app to be placed in the catalog, "after acceptance you can use the global address"; contact address given as the project's general `supla@supla.org` mailbox. The same snippet mentions an OAuth login error saying the application is not public. | WebSearch (extended) result summary for query on public OAuth app approval, 2026-12-06; forum URLs listed: https://forum.supla.org/viewtopic.php?t=14291, https://forum.supla.org/viewtopic.php?t=10400 | Low (snippet only, thread not read, date 2022) |
| 2.5 | Snippet of "Logowanie przez użytkownika i hasło" (t=7903): an old thread; says login is now by e-mail and password only (older versions used a user name). This is about the Supla web/mobile login, not about third-party apps; no staff statement on third-party use. | https://forum.supla.org/viewtopic.php?t=7903 (snippet) | Low |
| 2.6 | Other forum thread titles surfaced for the topic but not readable: "Wejście do Cloud z poziomu aplikacji bez potrzeby logowania" (t=11110), "Link bezpośredni i token wyciągnięty z aplikacji" (t=10494), "supla scripts logowanie" (t=5245), "OAuth - problem z przyznaniem dostępu" (p=206188), "Nie działa OAuth" (t=4579), "Pomoc Rest api" (t=6502), "api supli" (t=12575). Snippet summary: users report personal tokens in the Bearer header, a 401/`invalid_grant` when the request goes to the wrong server, and the server address readable from the token. Threads are mostly 1400 to 2600 days old. | WebSearch (extended), forum URLs as listed | Low |
| 2.7 | **No Supla staff statement found** (forum, GitHub issues, wiki, docs) about third-party apps using `webapp-auth` or the OAuth password grant. Searches for "webapp-auth", "grant_type=password" with forum terms returned no Supla result. | WebSearch standard and extended, GitHub issue search | Medium (absence of evidence; forum not readable) |
| 2.8 | supla-cloud issue search found only #558 "OAuth authorization - add a clear warning that the application is accessing your email address." (closed, 2022-05-17) and #415 "Check unauthorization of OAuth apps" (closed, 2021-01-18). Neither concerns password login or PKCE. | https://github.com/SUPLA/supla-cloud/issues/558, https://github.com/SUPLA/supla-cloud/issues/415 (titles only, bodies not read) | Medium for titles |
| 2.9 | Main site page "Integrate & Build with SUPLA": only "Access can be authorized using OAuth 2.0, and API documentation is available in OpenAPI format." | https://supla.org/en/get-started/integrate-and-build | High |

## 3. Regulations (gap 3)

Files: `public/regulations/rules/rules_en.html` (16779 bytes) and `rules_pl.html` (17851 bytes) at SHA
`4e2bfb5b503078f32d36f062f49fec9c7019c7d5`, read raw from
`https://raw.githubusercontent.com/SUPLA/supla-cloud/4e2bfb5b503078f32d36f062f49fec9c7019c7d5/public/regulations/rules/rules_en.html`
(and `_pl`), 2026-12-06. Both read fully by keyword and section scan. Provider named: AC SOFTWARE sp. z o.o., Paczków; service
domain named: cloud.supla.org.

| # | Finding | Location | Confidence |
| --- | --- | --- | --- |
| 3.1 | **No clause** on third-party software, third-party clients, APIs, OAuth, tokens, sharing credentials, or entering the password in another application. The word "password" occurs once, in the registration clause (an e-mail is needed so the user can restore the account "in the event of, for example, losing a password"). The words API, token and OAuth do not occur. | rules_en.html section "Registration" (IV/V area); PL file keyword scan for hasł, API, aplikacj, osób trzecich gives only generic hits | High |
| 3.2 | Relevant general clauses (section IV "Terms of providing Services", items 3.1 to 3.8): the user must not cause "disruptions in work or overloading ICT systems cloud.supla.org", must not provide content contrary to law or violating third-party rights; the provider may restrict service in special cases affecting security or stability without notice, and may "discontinue the provision of Services in the event of a breach". Nothing that names or forbids API clients. | rules_en.html section IV items 3.1 to 3.8; rules_pl.html same numbering | High |
| 3.3 | Service Recipient requirements (section III): e-mail account, web browser, smartphone with iOS or Android, compatible executive devices. No requirement that the official app be used. | rules_en.html section III 3.2 to 3.5 | High |
| 3.4 | Regulations are tied to `cloud.supla.org` only; a prior finding (`cloud-multiserver-terms-*.md`) covers per-instance terms. Not repeated. | rules_en.html | High |

## 4. Third-party Supla clients that sign in with e-mail and password (gap 4)

| # | Project | Endpoint used | Evidence (raw read at SHA) | Confidence |
| --- | --- | --- | --- | --- |
| 4.1 | `andyli/ha-supla-server` (a Home Assistant add-on with its own Supla Cloud; a Python helper script `tools/supla_cloud.py`) | `POST <cloud>/api/webapp-auth` with JSON `{"username": <e-mail>, "password": ...}`; reads `access_token` from the response; then `Authorization: Bearer` on `GET /api/v3/iodevices?include=channels,connected` and `PUT /api/v3/channels/{id}?safe=true`. Target: a private instance given by `--url` (example is a LAN address, `--insecure` flag for a self-signed certificate). Password from `SUPLA_PASSWORD` or prompt, "never printed". No refresh handling (single use, one-shot script). | https://github.com/andyli/ha-supla-server/blob/b706b7bb8c3ac98da604c420f500d2fa5289579e/tools/supla_cloud.py, blob sha 6795e08c..., 2026-12-06 | High (source read) that this project uses `webapp-auth`; it is a tool for a self-run cloud, not for `cloud.supla.org` |
| 4.2 | `Goral64/SuplaOS` (`internal/panel/oauth.go`; device panel) | `POST /api/webapp-auth` with `{"username": e-mail, "password": ...}` → `access_token` (401 shown as "wrong e-mail or password"). The password is used once to create a private OAuth app via `POST /api/oauth-clients` (read secret via `GET /api/oauth-clients/{id}?include=secret`) or a personal access token via `POST /api/oauth-personal-tokens` (scope `channels_r channels_ea channelgroups_r channelgroups_ea scenes_r scenes_ea iodevices_r locations_r`), then only the app secret or token is kept; comments say "The password is used only for this." Target: the Cloud of the same device (`https://127.0.0.1:<port>`). | https://github.com/Goral64/SuplaOS/blob/119ab8e096bfb6cc151282090ba4afefdab905de/internal/panel/oauth.go, blob sha 27cdb022..., 2026-12-06 | High (source read); self-hosted target only |
| 4.3 | `patryk9200/SuplaApiExample` (C#, `SuplaOAuth.cs`) | `POST /oauth/v2/token` with `client_id`, `client_secret`, `grant_type=password` (method named `OldGetAccessToken`; username and password fields not set in the shown code, so it appears incomplete or relies on defaults), plus a second method that POSTs form data to `/oauth/v2/auth`. Uses a registered client secret, not `webapp-auth`. | https://github.com/patryk9200/SuplaApiExample/blob/e394d51f45aff8b885fac95cb6c421a3d36c364d/SuplaOAuth.cs, blob sha 52e23d4e..., 2026-12-06 | Medium (code read; repo age, license and whether it works unknown) |
| 4.4 | No third-party **mobile** or Flutter client found: GitHub repository search "supla cloud client app" returned zero; code search for `"api/v3"` with password/e-mail login terms returned zero; pub.dev web search returned no Supla package. Code search for `webapp-auth` outside supla-cloud returned only the two projects above (plus unrelated "dify"). | GitHub MCP search_repositories/search_code, WebSearch, 2026-12-06 | Medium (index-limited search; absence is not proof) |
| 4.5 | Two of three found projects use the e-mail/password for a **one-time bootstrap** (create an OAuth app or a personal token) and do not keep the password or a 1200 s token. The code does not show Supla approving or objecting to this. | 4.1, 4.2 | High (as a description of the code) |

Licence note: only short facts and endpoint names were taken; no code was copied. Licences of these three repos were not
checked.

## 5. Contradictions and updates to earlier findings

- The earlier finding `cloud-auth-code-oauth-authorization-code.md` row 4.4 says "Medium for deployed on cloud.supla.org (no
  evidence which version runs there)". This gather settles it: cloud.supla.org and 8 probed svrN hosts run `v26.11.01`
  (`26.11-3-gb68e449fa`), which contains the PKCE commit (section 1.4 and 1.6). Confidence for "PKCE code deployed"
  is now High; whether the `/oauth/v2/auth` consent form accepts `code_challenge` live was **not** tested (that would need
  an authorization request; only the 405 on the broker route and the version are verified).
- Previous finding said the broker POST is documented as "dormant"; the live route exists (405 + `Allow: POST`), and the
  capability flag is advertised. "Dormant" is the code's own wording about a backend operation with no browser flow
  switched on.
- The running tag (`v26.11.01`) is one tag behind the SHA the earlier findings were read at (`v26.11.02`, `4e2bfb5b`).
  Differences between them are not read in full (the two commit titles between are lint, annotation to attribute migration,
  and the client-id deduplication; see commit list at https://github.com/SUPLA/supla-cloud/commits/v26.11.02).

## 6. Gaps remaining

- Forum threads unreadable (403): staff statements, approval criteria and typical turnaround for public apps unverified.
- Not tested live: that PKCE is honoured by the production consent form; behaviour of `POST /api/oauth/authorize` (no POST allowed).
- Whole-fleet version spread (other svrN, private clouds): only 8 hosts probed.
- Terms of third-party use of `webapp-auth`: neither permitted nor forbidden in any source found.

## Rejected Information

| Information | Source | Why Rejected | Re-include If |
| --- | --- | --- | --- |
| Contact mailbox detail for app approval is only a forum snippet | WebSearch snippet, 2022 thread | Low-confidence, thread unreadable; kept as 2.4 with Low flag only | Forum becomes readable or Supla confirms contact |
| Google and Roblox OAuth documents returned by searches | WebSearch results | Different vendors, not Supla | Comparison with other vendors is added to scope |
| Supabase `grant_type=password` results | WebSearch result for staff-statement query | Different product | Never |
| `dify` webapp-auth code hits | GitHub code search | Unrelated product name collision | Never |
| Full `config` object of `server-info` (limits, retention, recaptcha key presence) | live `server-info` | Not about authentication; includes a public reCAPTCHA site key field name only | Captcha on password login becomes a question (field `recaptchaSiteKey` exists in the frontend config) |
| Unrelated commits between v26.11.01 and v26.11.02 (annotations, lint) | commit list | Do not touch OAuth | A change to token or client handling is suspected |
| `Dostępnik o logowaniu` and other unrelated search hits | WebSearch | Not Supla | Never |
