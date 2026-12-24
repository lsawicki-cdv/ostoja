# Findings: ostoja-assumptions (M8, sub-question 8)

Category: `ostoja-assumptions` · Mode: local only (no web, no test, build or server run) · Date: 2026-12-24
Ostoja checkout: `/home/lsawicki/Projects/CDV/ostoja`, commit `f60a5d9` (branch `self-hosted-supla`).
Supla checkouts (read-only): `supla-cloud` `099f50f73`, `supla-core` `8cd3bbff3`.
Made-up names only: `svr1.supla.org`, `svrX`, `svr9` appear in tests and fixtures; no real account host, id, e-mail or
token is quoted. `~/.config/ostoja.env` and `~/.aws` were not read.

Every line cited below was opened and checked at this commit. Inference is marked **(inferred)**.

## 1. Summary

- The app has one hard-coded production cloud: `suplaCloud = https://cloud.supla.org`. Everything that grants trust
  for the default server is keyed on that constant or on the `*.supla.org` suffix.
- Other servers are already allowed in the app code, and the rules for them are the stricter "exact host the user
  typed" rule. An own server reachable at an https address can already do e-mail sign-in, token sign-in and REST.
- SRPC live updates work only with Supla's own CA (bundled asset). An own server with another certificate authority
  gets no live values; the app falls back to REST polling. That is the one hard blocker of the app code.
- The web build cannot reach an own server through the proxy: the proxy and the browser's client allow only
  `cloud.supla.org` and `*.supla.org` on port 443. Reaching an own server from the web would need a changed proxy
  allow-list and a changed CSP (`connect-src 'self'`), or a direct CORS-enabled server.
- The live suite uses the `suplaCloud` constant for e-mail sign-in and the bundled CA for SRPC. An own server needs a
  configurable sign-in server and CA for those tests.
- The supla-cloud API that the app calls exists in the checkout for every route checked (section 5). The API is
  therefore not a blocker, as far as the routes checked go. The SRPC protocol version the app sends (23) is below the
  version in `supla-core` (28); the server's minimum (1) suggests old clients are still accepted **(inferred, medium)**.

## 2. Assumption sites (code and configuration)

Each row: where, the code, what it assumes today, what an own server meets.

| # | Site | Code (quoted in one line) | Assumes | Own server meets |
| --- | --- | --- | --- | --- |
| A1 | `apps/mobile/lib/use_cases/decode_cloud_account.dart:30` | `final suplaCloud = Uri.parse('https://cloud.supla.org');` | Default sign-in server is the hosted cloud | Works as a constant; the sign-in screen shows its host (A6). Changing the default is one constant or a config value. |
| A2 | `decode_cloud_account.dart:54-57` | `/// True for cloud.supla.org and any *.supla.org host.` / `return h == 'cloud.supla.org' \|\| h.endsWith('.supla.org');` | `*.supla.org` is the "trusted" suffix (used as a gate) | Own domain fails this gate (see B1, B2, B3). |
| A3 | `apps/mobile/lib/use_cases/sign_in_with_password.dart:24-27` | `// The default cloud may only hand out sessions on *.supla.org.` / `if (sameCloud(server, suplaCloud) &&` | Sessions of the default server must be on `*.supla.org` | Applies only when the server is `cloud.supla.org`. An own server typed under "Other server" is not checked here. |
| A4 | `apps/mobile/lib/use_cases/register_live_updates.dart:34-37` | `final allowed = sameCloud(signInServer, suplaCloud)` / `? isSuplaOrgHost(host)` / `: host == signInServer.host.toLowerCase();` | Live registration only for `*.supla.org` (default) or the typed host | Own host works only if it is the typed "Other server" host. |
| A5 | `apps/mobile/lib/main.dart:20-21` | `final ca = await rootBundle.load('assets/certs/supla_org_ca.crt');` / `final suplaContext = SuplaSrpcClient.suplaContext(ca.buffer.asUint8List());` | SRPC trusts only Supla's CA | Blocker for live values (B4). |
| A6 | `apps/mobile/lib/entry/flutter/sign_in/sign_in_screen.dart:117` | `Text('Server: ${_c.defaultSignInServer.host}'),` | Shows the default host, not the account's | Only a label; fine. |
| A7 | `apps/mobile/lib/entry/adapters/srpc/supla_srpc_client.dart:24` | `this.port = 2016,` | SRPC on TCP 2016 | Port is a constructor parameter, but the app never passes another value (no config). Own server must offer 2016 TLS. |
| A8 | `supla_srpc_client.dart:39-46` | `static SecurityContext? suplaContext(` / `return contextFactory(withTrustedRoots: false)` / `..setTrustedCertificatesBytes(caPem);` | Only the bundled CA is trusted on 2016 | Public-CA certificates (e.g. ACME) are refused (B4). |
| A9 | `supla_srpc_client.dart:77-78` and `:268-269` | `onBadCertificate: (_) {` / `badCertificate = true;` | Certificate failure maps to `LiveProtocolError` | Own-CA failure is silent: live values do not start; the app polls. |
| A10 | `supla_srpc_client.dart:142-144` | `HandshakeException() when badCertificate => const LiveProtocolError(),` | Same | As A9. |
| A11 | `apps/mobile/lib/entry/adapters/web/proxy_routing_client.dart:18-19` | `(!url.hasPort \|\| url.port == 443) &&` / `CloudHostRule.allows(url.host);` | Only port 443 and `*.supla.org` through the web build | Own server on another port or domain is refused client-side (B5). |
| A12 | `apps/proxy/lib/domain/cloud_host_rule.dart:6` | `static final _suplaOrg = RegExp('^$_label(\\.$_label)*\\.supla\\.org\$');` | Allow-list is `*.supla.org` (plus `cloud.supla.org` at line 8-10) | Own host refused by the proxy (B5). Plus-a-config is not in code. |
| A13 | `apps/proxy/lib/use_cases/route_request.dart:56-57` | `if (!CloudHostRule.allows(cloudHost)) {` / `return const Refuse(403, 'proxy: cloud host not allowed');` | Same, server side | As A12. |
| A14 | `apps/proxy/lib/use_cases/route_request.dart:65` | `final base = devUpstream?.origin ?? 'https://$cloudHost';` | Upstream is always `https://<host>` with the default port 443 | No port in the upstream; an own server on a non-443 port cannot be reached **(inferred, high)**. |
| A15 | `apps/mobile/lib/entry/config/app.dart:143` (via `sign_in_controller.dart:27`) | `}) : defaultSignInServer = defaultSignInServer ?? suplaCloud {` | Default server | Overridable by `OstojaApp(defaultSignInServer:)` (app.dart:143 default). |
| A16 | `apps/mobile/lib/main_web.dart:36` | `allowOtherServer: false,` | Web: no "Other server" field | An own server cannot be typed on the web (also B5). |
| A17 | `apps/mobile/lib/main_web.dart:28` | `liveIdentityStore: NoLiveIdentityStore(),` | No SRPC on the web (no live registration factory passed) | Web stays on polling, whatever the server. |
| A18 | `apps/mobile/web/index.html:7` | `Content-Security-Policy" content="default-src 'self'; ... connect-src 'self'; ...` | The page can only connect to its own origin | A browser cannot call an own server directly; the proxy is the only route. |
| A19 | `apps/mobile/android/app/src/main/res/xml/network_security_config.xml:5` | `<certificates src="system"/>` | REST trusts system CAs; cleartext forbidden | An own server with a public CA works for REST. A self-signed certificate fails REST on Android **(inferred, medium: Dart's SecureSocket behaviour for REST is not checked here)**. |
| A20 | `apps/mobile/android/app/src/debug/res/xml/network_security_config.xml:9` | `<domain includeSubdomains="false">10.0.2.2</domain>` | Cleartext only for the emulator's host | No change needed for production. |
| A21 | `justfile:91` | `... --advertise-url https://fake.supla.org > "$fake_log" &` | Fake cloud advertises a made-up `*.supla.org` name | Test-only; a made-up name is a test choice, not a dependency. |
| A22 | `apps/mobile/lib/main.dart` (`allowCleartext: kDebugMode`, line ~34) and `main_web.dart:32,35` (`allowCleartext: false`) | `allowCleartext: kDebugMode,` | Production is https only | An own server must be https; a plain-http test server works only in debug builds. |

### Supporting checks in the app

- `apps/mobile/lib/entry/adapters/supla_password_sign_in_client.dart:36` — `origin(server).resolve('/api/webapp-auth'),`
  (the sign-in server is any `Uri`; no host rule here).
- `supla_password_sign_in_client.dart:52-55` — `final target = map['target_url'] as String?;` / `: origin(parseCloudUrl(target, allowCleartext: allowCleartext));`
  (the account's cloud comes from `target_url`; its scheme follows `allowCleartext`, so https is required in production).
- `supla_password_sign_in_client.dart:145` — `origin(session.baseUrl).resolve('/api/3/oauth-personal-tokens$suffix'),`.
- `apps/mobile/lib/use_cases/decode_cloud_account.dart:16-17` — the token's last `.`-segment gives the URL; `manualUrl` is the
  fallback. Own server tokens carry the own address (section 5, S3). **Confidence high** for the code, medium for the cloud
  side, since the own cloud's PAT suffix is in `supla-cloud/src/Auth/SuplaOAuth2.php:66`, which is checked.
- `apps/mobile/lib/entry/adapters/secure_live_identity_store.dart:12` — `static const _hostKey = 'ostoja.live.host';`
  (the identity stores the host; no host rule on read).

## 3. Behaviour with another server, per path

Confidence in each row is the code reading; nothing was run (constraint).

| Path | Today with `cloud.supla.org` | With an own server at an https address | Confidence |
| --- | --- | --- | --- |
| E-mail sign-in, default server | `sign_in_with_password.dart:25-26` checks `*.supla.org` on the session; PAT created at `supla_password_sign_in_client.dart:145`. | Not possible unless the constant changes (A1). The `*.supla.org` check (A3) would refuse an own domain. | High |
| E-mail sign-in, "Other server" | `sign_in_screen.dart:118` shows the field; `sign_in_controller.dart:166-170` parses it with `parseCloudUrl`. No `*.supla.org` check (A3 covers only the constant). `CloudMismatch` (`sign_in_with_password.dart:42-43`) still compares the PAT's cloud with the session's. Works for any https server that has `webapp-auth`, `oauth-personal-tokens` and `token-info` (section 5). | Works **(inferred from code, medium)**: the webapp-auth route for a local user answers with the local cloud (supla-cloud `TokenController.php:88`). Not run. | Medium |
| Token sign-in (PAT pasted) | PAT suffix gives the URL (`decode_cloud_account.dart:16-17`); no host rule; the screen shows the host before any request. | Works if the PAT carries an https URL. The manual URL field covers a token without the suffix (`decode_cloud_account.dart:16`). Own cloud PAT carries its own address (`supla-cloud/src/Auth/SuplaOAuth2.php:66`). | High (code), medium (run) |
| REST after sign-in | Calls `<cloud>/api/3/...` (`supla_cloud_rest_client.dart:934`, base `'$base/api/3/$path'`). Trust: system CAs (A19). | Works with a public CA. | High (code) |
| SRPC live updates | Registration (`register_live_updates.dart:34-37`), then TLS on 2016 with Supla's CA only (A8, A9). | Registration is allowed only for the typed host (A4). TLS to 2016 fails with a non-Supla certificate (B4). Result: `LiveProtocolError`, the app keeps polling. Sign-in itself does not fail (`register_live_updates.dart` is called and its failure does not fail sign-in, per live-updates design §4 and ADR-0021 line 54). | High (code), medium (run) |
| Web build through the proxy | Proxy forwards `cloud.supla.org` and `*.supla.org` on 443 (`cloud_host_rule.dart:6`, `route_request.dart:56`); the browser client refuses others (A11). | Refused at both ends (B5). | High |
| Live suite (`just live`) | See section 4 (C1–C3). | Needs a configurable sign-in server and CA. | High |

## 4. Tests that enforce the assumptions

These fail (or are skipped) if an own server or another CA is added without change.

| Test | Line(s) | What it enforces |
| --- | --- | --- |
| `apps/mobile/test/unit/entry/supla_ca_asset_test.dart` | 9 (title), 24 and 28 (`contains('SUPLA.ORG CA')`), 30 (`notAfter=.* 2042 GMT`) | The bundled certificate is Supla's CA, valid into 2042. A new CA needs this test changed. |
| `apps/mobile/test/unit/adapters/srpc/srpc_context_test.dart` | 34-39 (`contextFactory` seam, `expect(asked, [false])` at 39) | SRPC context is built with system roots off. |
| `apps/mobile/test/integration/supla_srpc_client_test.dart` | 70 | The integration test trusts only the test CA (no system roots). |
| `apps/mobile/test/unit/use_cases/sign_in_with_password_test.dart` | 130-133 (`the *.supla.org check`, `'https://evilsupla.org'`), 151 (`https://CLOUD.supla.org/` passes), 157 (`another server needs no *.supla.org host`), 170 (`CloudMismatch`) | The default server's session must be on `*.supla.org`; another server needs no such host. |
| `apps/mobile/test/unit/use_cases/register_live_updates_test.dart` | 25-35 | Registration only for `*.supla.org` on the default server; `evil.example` refused. |
| `apps/mobile/test/unit/use_cases/decode_cloud_account_test.dart` | 126-127 | `suplaCloud` is `https://cloud.supla.org`. A default-server change breaks this test on purpose. |
| `apps/mobile/test/widget/sign_in_screen_test.dart` | 132, 450 (`Server: cloud.supla.org`), 494 (`sendTo('cloud.supla.org')`) | The sign-in screen text names the hosted cloud. |
| `apps/mobile/test/unit/entry/proxy_routing_client_test.dart` | 37-40 (`svr1.supla.org` rewrite), 44-48 (`cloud.supla.org`), 61 (`:443` allowed), 88-91 (`http://`, user info, `:444` refused) | The web client's host and port rule. |
| `apps/proxy/test/unit/cloud_host_rule_test.dart` | 5 (allowed), 10-18 (`supla.org`, `xsupla.org`, `-a.supla.org`, ... refused) | The proxy allow-list. |
| `apps/proxy/test/unit/route_request_test.dart` | 79-80 (`evil.com`, `SVR1.supla.org` refused), 115-130 (forward target `https://svr1.supla.org/...`) | The server-side route rule and the upstream form. |
| `apps/proxy/test/integration/proxy_server_test.dart` | 115, 433, 441 | Same, over sockets. |

Note: test fixtures use `svr1.supla.org` (made-up) as the account's cloud. A new test set for an own domain is a
change, not a bug.

## 5. The Supla API side (supla-cloud, read-only)

Checkout: `/home/lsawicki/Projects/CDV/supla/supla-cloud` at `099f50f73`.

| # | Fact | Code | Confidence |
| --- | --- | --- | --- |
| S1 | Routes are prefixed `/api/{version}`, so `/api/3/...` exists on every server running this code. | `config/routes.yaml:15` (`prefix: /api/{version}`) | High |
| S2 | Own-server `webapp-auth` answers locally when the user is local (`isLocal()`), otherwise forwards to the user's server. | `src/Controller/Api/TokenController.php:77` (`@Rest\Post("/webapp-auth")`), `:88` (`if ($server->isLocal()) {`) | High (code), medium (for a standalone server; the autodiscover lookup is not read) |
| S3 | A personal token's last segment is base64 of the cloud's own address. | `src/Auth/SuplaOAuth2.php:66` (`return parent::genAccessToken() . '.' . base64_encode($this->localSuplaCloud->getAddress());`) | High |
| S4 | `target_url` in the webapp token is the cloud's own address. | `src/Auth/SuplaOAuth2.php:110` (`$token['target_url'] = $this->localSuplaCloud->getAddress();`) | High |
| S5 | The own address is `SUPLA_PROTOCOL://SUPLA_HOST_ADDRESS`; the broker's public address defaults to `https://cloud.supla.org`. | `config/packages/supla.yaml:7` (`supla.default_url`), `:9` (`supla.host: '%env(SUPLA_HOST_ADDRESS)%'`), `:8` (`supla.default_broker_public_url: 'https://cloud.supla.org'`) | High |
| S6 | The cloud's own check of SRPC uses TLS 2016 with peer verification off. | `src/Supla/SuplaServerReal.php:62` (`stream_context_create(['ssl' => ['verify_peer' => false, 'verify_peer_name' => false]])`), `:63` (`tls://{$server}:2016`) | High |
| S7 | Autodiscover and the broker default to Supla's hosts (only when the instance is a broker or registers). | `config/packages/supla.yaml:17` (`SUPLA_AUTODISCOVER_URL` default `https://autodiscover.supla.org`); `src/Controller/DefaultController.php:77` (`str_replace('https://cloud.supla.org', $this->suplaUrl, $yaml)`) | High |
| S8 | The app's endpoints exist: `token-info` (`TokenController.php:148`), `oauth-personal-tokens` (`OAuthController.php:149/158/181`), `logout` (`OAuthController.php:195`), `channels/{channel}/measurement-logs` (`ChannelMeasurementLogsController.php:506`), `iodevices` (`IODeviceController.php:123`), `users/current` (`UserController.php:210`), `user-icons` GET (`UserIconController.php:223`), `client-apps`, `accessids`, `locations`, `schedules`, `channel-groups`, `scenes` (list routes found in the Api controllers). | as listed | High (routes exist in source), not run |
| S9 | The 14 required scopes are generated names the cloud accepts: `<name>_r` and `<name>_rw` for accessids, account, channels, channelgroups, clientapps, directlinks, iodevices, locations, scenes, schedules; plus the `_ea` scopes. | `src/Auth/OAuthScope.php:140-145` (`'channels_ea'`, `'channelgroups_ea'`, `'scenes_ea'`), `:150-170` (the generated `_r`/`_rw` list) | High |
| S10 | The app's required scope list: the fourteen names. | `apps/mobile/lib/use_cases/save_access_token.dart:5-19` | High |
| S11 | The app's SRPC protocol version is 23; `supla-core` says 28, minimum 1. | `apps/mobile/lib/entry/adapters/srpc/srpc_proto.dart:13` (`const srpcProtoVersion = 23;`), `:14` (`srpcProtoVersionMin = 1`); `supla-core/supla-common/proto.h:122` (`#define SUPLA_PROTO_VERSION 28`) | High (values), medium (what a newer server does with a 23 client: inferred from the minimum) |
| S12 | The `supla-cloud` docs and code paths keep `cloud.supla.org` as a string to replace (docs, not behaviour). | `src/Controller/DefaultController.php:77`, `:135`; `config/supla-api-docs.yaml:3` | High |

## 6. ADRs and designs on other servers

| Source | Text (one line) | What it says about an own server | Confidence |
| --- | --- | --- | --- |
| `docs/adr/0002-mobile-app-uses-supla-cloud-rest-with-pat.md:13` | "must later work against a self-hosted cloud and Ostoja's own Rust cloud" | The REST choice is meant to cover a self-hosted cloud. Status: superseded by ADR-0014 (line 3). | High |
| `docs/adr/0015-email-sign-in-creates-own-pat.md:34` | "That server is `cloud.supla.org` by default, or an https address the user types." | Other servers are a design input. | High |
| `docs/adr/0015-email-sign-in-creates-own-pat.md:56-59` | Supla's broker forwards to the account's own cloud; the Rust cloud (M9) must implement `webapp-auth` and the PAT routes compatibly. | An own server must give the same `webapp-auth` and PAT routes. Superseded by ADR-0016. | High |
| `docs/adr/0021-live-values-over-srpc-trusting-supla-ca.md:54` | "A self-hosted server (M8) with its own CA does not get SRPC under this rule; that milestone decides its own trust." | Explicit: SRPC stops for an own CA until M8 decides. | High |
| `docs/adr/0021-...md:33-34` | Registration only when the host passes the host rule: `*.supla.org` default, exactly the typed host otherwise. | The typed-host rule for another server. | High |
| `docs/adr/0022-web-build-through-local-same-origin-proxy.md:21` | "`cloud.supla.org` or a `*.supla.org` name; no other host, scheme or port is reachable through it." | The proxy's rule. | High |
| `docs/adr/0022-...md:31` | "A self-hosted cloud cannot be used through this proxy; M8 removes the need for it by allowing the origin directly." | M8 is expected to allow the web origin directly (CORS). | High |
| `docs/adr/0023-web-build-keeps-session-only-state-on-one-origin.md:37` | "only the proxy, which forwards only to `*.supla.org`" | The same rule, in the browser design. | High |
| `docs/adr/0024-read-scopes-in-pat-password-unlock-for-management-writes.md:77` | ADR-0021's consequence holds: "a self-hosted server with its own CA has no SRPC". | Same SRPC gap for the management unlock. | High |
| `docs/sdd/design/cloud-proxy.md:48` | "Self-hosted clouds or any host outside `*.supla.org` (M8 allows the web origin directly)." | Out of scope for the proxy. | High |
| `docs/sdd/design/cloud-proxy.md:74` (Not chosen column) | "Plus configured extra hosts (self-hosted clouds can allow the origin themselves in M8)" | A config of extra hosts was rejected for the proxy. | High |
| `docs/sdd/design/cloud-proxy.md:55-56` | "The account's cloud is a `svrN.supla.org` host named in the PAT's last segment ... sign-in starts at `cloud.supla.org`." | The design assumes the hosted layout. | High |
| `docs/sdd/design/email-sign-in.md:114-115` | "Server: `cloud.supla.org`, with an 'Other server' field for an https address" | The chosen design for another server. | High |
| `docs/sdd/design/email-sign-in.md:179` | "the session's host must be `cloud.supla.org` or end with `.supla.org`" (under `sameCloud(server, suplaCloud)`) | Matches code (A3). | High |
| `docs/sdd/design/live-updates.md:41-42`, `:74-75`, `:200-201` | SRPC verified against Supla's CA only; "a certificate from any other CA, public ones included, is refused on port 2016." | Same gap as ADR-0021. | High |
| `docs/sdd/design/live-updates.md:110` | Rejected option: "system CAs plus Supla's CA (any public CA could then sign for port 2016, for no gain)". | An ACME certificate was considered and rejected as a risk, not as a need. | High |
| `docs/sdd/design/live-updates.md:412` | Network consequence: the app opens TCP 2016 to the cloud host. | A firewall or NAT that blocks 2016 leaves polling. | High |

### Contradictions and stale statements

- **C-a (doc vs code).** `CLAUDE.md` (Supla Cloud facts / Architecture) says the `*.supla.org` check applies to "the
  default cloud's session". The code (`sign_in_with_password.dart:25`) and the design (`email-sign-in.md:179`) apply it
  whenever the server is `cloud.supla.org`, typed or default. The code matches the design; CLAUDE.md is narrower. The
  design review (`docs/sdd/review/email-sign-in.md:121`) already flagged this. Confidence high.
- **C-b (stale design).** `docs/sdd/design/mobile-app-foundation.md:335` and `:523` mention the bundled CA and host
  rule in terms the later designs changed (live-updates revision 2 and ADR-0021). Recorded as stale in the live-updates
  design's own table (`live-updates.md:443-460`). Not a conflict for M8.
- **C-c (ADR status).** ADR-0021 says "superseded by ADR-0024" and ADR-0024 says "supersedes ADR-0021". Consistent.
- **C-d (CA scope).** `docs/sdd/design/live-updates.md:41` names only Supla's CA. ADR-0024 (`:53`) repeats it. No
  contradiction; both leave other CAs out.

## 7. What would have to change for an own server (list, not design)

Only items backed by a file above. Each item says whether it is needed for the first step (virtual devices, own domain)
or for a later step.

| # | Change | Where | Needed for step 1? |
| --- | --- | --- | --- |
| B1 | Allow the default sign-in server to be an own host, or always type it under "Other server" (no constant change needed for that). | `decode_cloud_account.dart:30`, `sign_in_with_password.dart:25-26`, `register_live_updates.dart:34-35` | Only if the own server is to be the default. Typed "Other server" already works **(inferred)**. |
| B2 | Make the `*.supla.org` rule a configured allow-list (own domain), or keep it for the hosted default only. | `decode_cloud_account.dart:54-57`; ADR-0021 line 33-34; ADR-0024 line 45 | Only for the default server. |
| B3 | Add a test set for an own domain; update the `*.supla.org` tests that name `CLOUD.supla.org` and `evilsupla.org` (they still hold). | `sign_in_with_password_test.dart:130-157`, `register_live_updates_test.dart:25-35` | With B1/B2. |
| B4 | Decide the own server's SRPC trust: an own CA shipped in the app (new asset, new `supla_ca_asset_test.dart`), or system roots with a public CA on 2016 (changes `suplaContext` and the ADR-0021 rule), or no SRPC (keep polling). | `main.dart:20-21`, `supla_srpc_client.dart:39-46`, `supla_ca_asset_test.dart`; ADR-0021:54 | No for step 1 (polling works); yes before live values. |
| B5 | Web: allow the own host and port in both the proxy (`cloud_host_rule.dart:6`, `route_request.dart:65` which hard-codes `https://$cloudHost`) and the browser client (`proxy_routing_client.dart:18-19`); or allow the web origin directly on the own server (CORS), which needs a CSP change (`index.html:7`, `connect-src 'self'`). | `cloud_host_rule.dart:6`, `route_request.dart:56,65`, `proxy_routing_client.dart:18-19`, `index.html:7`; ADR-0022:31 | Not for step 1 (Android first). |
| B6 | Live suite: `suplaCloud` is the sign-in server (`supla_cloud_live_test.dart:509,517,651`); the SRPC live test uses the bundled CA (`supla_srpc_live_test.dart:20,43-46`). Add a server setting for the live suite and a CA setting. The token-based tests already use the token's own host (`supla_srpc_live_test.dart:51`, `DecodeCloudAccount`). | `apps/mobile/test/live/*.dart`, `justfile:32-38`; `apps/mobile/dart_test.yaml` | Only if the suite is pointed at an own server. |
| B7 | Android network security: system CAs only (`network_security_config.xml:5`). A self-signed own certificate needs a user-trust rule or a public CA. | `apps/mobile/android/app/src/main/res/xml/network_security_config.xml:5` | Yes for REST, if the certificate is not public **(inferred, medium)**. |
| B8 | Port: the app hard-codes 2016 in `SuplaSrpcClient` (default parameter, no config); the proxy hard-codes 443. | `supla_srpc_client.dart:24`, `route_request.dart:65`, `proxy_routing_client.dart:18` | Only if the own server does not use 443 / 2016. |
| B9 | The SRPC protocol version the app sends (23) against the server's version (28): check that a current `supla-server` accepts a 23 client. | `srpc_proto.dart:13-14`; `supla-core/supla-common/proto.h:122-123` | Before live values (open question). |

## 8. Rejected Information

| # | Information | Source | Rejection reason | Re-include if |
| --- | --- | --- | --- | --- |
| 1 | The fake cloud's advertise URL names `fake.supla.org` | `justfile:91` | Test-only naming, no runtime dependency | Fake cloud is pointed at an own domain |
| 2 | `supla-cloud` autodiscover mock and `DefaultController` replace `cloud.supla.org` strings | `supla-cloud/src/Supla/SuplaAutodiscoverMock.php:70-71`, `DefaultController.php:77` | Mock or documentation; not used by a standalone cloud | Own server is a broker or registers with Autodiscover (M8 registration research) |
| 3 | The emulator's cleartext rule (10.0.2.2) | `network_security_config.xml` (debug), line 9 | Debug only | Debug builds are part of the own-server test plan |
| 4 | Supla's CA is valid until 2042-07 | `supla_ca_asset_test.dart:30`; ADR-0021 line 16 | Not a gap today; relevant only to CA renewal | CA renewal is planned |
| 5 | The `MQTT` `supla.org` host in `supla.yaml` (dev only) | `supla-cloud/config/packages/supla.yaml:101` (`when@dev`) | Development configuration of the cloud | A dev-stack is used for M8 |
| 6 | Forum post and autodiscover URLs | not read (no web in this category) | Out of category | Web research of registration (`registration-move`) |
| 7 | `srpc_context_test.dart` and the SRPC fake's own test CA | `srpc_context_test.dart:34-39`; `live-updates.md:303` | Tests only, not a production rule | A different CA is chosen (B4) |
| 8 | The Patrol `supla_org_ca.crt` load | `apps/mobile/patrol_test/app_test.dart:102` | Same asset as A5 | As A5 |
| 9 | The "`Server: cloud.supla.org`" golden text | `screens_golden_test.dart:734` uses `svr1.supla.org` only as a fixture | Fixture | Host label changes |

## 9. Gaps and what could not be verified

- No test, build or run was done (constraint). Every "works" above is a reading of the code, not a run. Confidence is
  stated per row.
- Whether the own server's webapp-auth works for a standalone instance depends on the autodiscover lookup
  (`TokenController.php:87`, `getAuthServerForUser`), which was not read. (medium)
- The SRPC server certificate of an own `supla-server` (CA, chain) is not in this category; it belongs to `network-tls`.
- Android REST with a self-signed own certificate: Dart's `HttpClient` behaviour on Android was not verified. (medium)
- The `supla-server` version a current stack ships is not checked here (`stack` category). S11 depends on it.
- Whether `supla-cloud` allows an own domain to be shown as the "default" in the app's UI is not in code; the constant is
  the only default.
- Routes `client-apps`, `accessids`, `locations`, `schedules`, `channel-groups`, `scenes` were confirmed by their route
  annotation only, not their query parameters (`include=` values); the app's `include` values were not compared.
- The fourteen-scope list is compared by name, not by the cloud's answer to `token-info`.

## 10. Open questions for the design

1. Is the own server the default (B1, B2) or always typed under "Other server"? The default changes the `*.supla.org` gate.
2. Which SRPC trust for an own server (B4): an own CA in the app, a public CA on 2016 (changes ADR-0021), or polling only?
3. Does the first step need the web build against the own server (B5), or is Android enough?
4. Does the live suite need to point at an own server (B6), and with which account and CA?
5. Does a current `supla-server` accept the app's SRPC protocol version 23 (B9)?
6. Is the own server's certificate public (ACME) or self-signed? That decides B7 and the Android trust rule.

## Actor Relevance

Not applicable: the research plan has no Actors section.

## Spike candidates (not run)

- Point a debug build at a test server with an https address and a self-signed certificate: check REST and the sign-in
  screen (A19, B7).
- Run `just live` with an own sign-in server once B6 is decided (read-only tests only).
