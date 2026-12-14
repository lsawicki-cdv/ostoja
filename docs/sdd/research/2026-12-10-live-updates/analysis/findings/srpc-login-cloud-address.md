# srpc-login: how a client finds the SRPC server for an account (Q3)

Category: srpc-login (local-only). Sub-question: Q3 (cloud address). Task: live-updates (M5).
Sources: Supla repos under `/home/lsawicki/Projects/CDV/supla` (supla-core commit `8cd3bbff3`, supla-cloud, supla-android,
supla-ios; GPL-2.0, facts only). Ostoja under `/home/lsawicki/Projects/CDV/ostoja`. No host names of any real account are
recorded here. Public service host names appear only where the code names them.

## Summary

- **Apps (e-mail sign-in).** Both official apps learn the SRPC host from the public autodiscover service: they query it
  with the account e-mail and read the JSON field `server`. Android uses it as the connect host when the profile has no
  server address and auto-detect is on. iOS writes it into the profile. Port 2016, TLS. Confidence: High (code).
- **Cloud side.** The cloud reaches its own supla-server on `tls://<cloud host>:2016`, where the host is the cloud's own
  configured host (`SUPLA_HOST_ADDRESS`). The same value is returned as `address` by `GET /server-info`. So in a
  single-host install the SRPC endpoint and the REST host are the same host name. Confidence: High (code), Medium (the
  public cloud's actual SRPC host is not in the repo).
- **Multi-cloud.** Autodiscover can return a different cloud per account (`target` clouds). The cloud forwards webapp
  sign-in to that cloud (`TokenController.php:77-91`). The account's cloud address is then in `target_url` and in the PAT's
  last segment. Confidence: High.
- **Ostoja today.** The REST base comes from `target_url` (webapp-auth) or from the PAT's last `.` segment (base64 of the
  cloud address). Nothing in Ostoja calls autodiscover. The SRPC host would be a new input (autodiscover `server`, or the
  same cloud host). Confidence: High (Ostoja code read).
- **Same host as REST?** Likely yes for a single-host cloud and for the official design. It is not proven: the autodiscover
  `server` value and `target_url` come from different services, and the autodiscover service is not in the repo.
  Confidence: Medium.

## 1. Official Android app

- E-mail profile without a stored host: `autodiscoverGetHost(email)` builds `https://<autodiscover host>/users/<email>`
  and returns `server` when the response's `email` equals the input (`supla-android/app/src/main/java/org/supla/android/lib/SuplaClient.java:1410-1450`).
  The host name is set in `:1417`.
- Used only when the profile has no host (`cfg.Host.isEmpty()`) and `shouldAutodiscoverHost()` (profile auto-detect flag,
  `:1539-1540`, `:1592-1597`). If the network is up and the result is empty, the app reports `SUPLA_RESULT_HOST_NOT_FOUND`
  (`:1541-1545`). The found host is stored on the profile (`updateServerForEmail`, `:1546`).
- Connect: `cfg.host` is the host, port = `ssl_port` 2016 with TLS (`supla-core/supla-client/src/supla-client.c:1212`,
  `:1242`), and the registration sends this host as `ServerName` (`supla-client.c:1376`, `:1385`), which the server never
  reads for clients (see the registration finding file).
- Note: the e-mail is placed in the autodiscover URL path. Do not log it in Ostoja.

Confidence: High.

## 2. Official iOS app

- SRPC host: `getServerHostName` returns the profile's `serverAddress`. If it is empty and the auth type is e-mail with an
  e-mail set, it returns the value loaded by `loadServerHostName` (`supla-ios/SUPLA/SuplaClient.m:480-488`).
- `loadServerHostName` runs `UpdateServerHostNameUseCase` (`supla-ios/SUPLA/UseCase/LegacyWrapper.swift:153-161`).
  That use case calls `users(email:)` on the autodiscover repository, then stores the returned `server` into the
  profile (`supla-ios/SUPLA/UseCase/Client/UpdateServerHostNameUseCase.swift:20-45`).
- The autodiscover URL is `https://autodiscover.supla.org/users/%@` (`supla-ios/SUPLA/Repositories/SuplaCloudClientRepository.swift:30`).
- Port and TLS: same SRPC client library, so 2016 TLS (M1 `ios-transport-auth.md` section 2.1 for the connect config).
- The iOS REST and SRPC hosts therefore both derive from the same autodiscover `server` value (for the e-mail profile),
  or from the user-typed server address for an access-ID profile.

Confidence: High (code read in this pass).

## 3. Autodiscover response

- The field the apps read is `server` (Android `SuplaClient.java:1442`; iOS via the `Autodiscover` model; the cloud
  reads the same field: `supla-cloud/src/Supla/SuplaAutodiscover.php:117`, `:143`). The cloud's test mock returns
  `{"server": ...}` (`supla-cloud/src/Supla/SuplaAutodiscoverMock.php:122-126`).
- The autodiscover service itself is not in the repo. Its response for a real account is not verified here. Gap.
- The cloud's autodiscover URL is configured with `autodiscover_url` (`supla-cloud/config/packages/supla.yaml:98`).

Confidence: High for the field name; the service's behaviour is a gap.

## 4. Cloud side: which host supla-server sits on

- `supla.host` = `%env(SUPLA_HOST_ADDRESS)%` (`supla-cloud/config/packages/supla.yaml:7-9`); `supla.default_url` is built from it.
- `GET /api/server-info` returns `address` = the same `supla.host` (`supla-cloud/src/Controller/Api/ServerController.php:78-88`;
  DI binding `supla-cloud/config/services.yaml:75`). `server-info` is public (`config/packages/security.yaml:62`).
- The cloud opens the TLS connection to its supla-server at `tls://<local cloud host>:2016`, the host from
  `LocalSuplaCloud`, with a 3 s connect timeout (`supla-cloud/src/Supla/SuplaServerReal.php:63`). A plain connection on port 2015
  is a fallback in the same method.
- For a non-local (target) cloud, the same class uses the target's host (`TargetSuplaCloud::getHost`,
  `supla-cloud/src/Model/TargetSuplaCloud.php:28-31`).

So in the cloud's own design, the supla-server that serves SRPC is on the cloud's host. Confidence: High (code). The
public cloud's real topology (a load balancer or a separate `svrNN` host) is not in the repo: Gap.

## 5. Token-embedded addresses

| Token | Suffix (last `.` segment) | Set by | Evidence |
| --- | --- | --- | --- |
| PAT and webapp tokens (REST) | base64 of the issuing cloud's own address (`LocalSuplaCloud::getAddress`) | cloud | `supla-cloud/src/Auth/SuplaOAuth2.php:65-67`, `:119`, `:110` (`target_url`) |
| SRPC OAuth token (REST, from OAUTH_TOKEN_REQUEST 340) | base64 of the supla-server's OAuth URL, default `https://<gethostname()>` | supla-server | `supla-core/supla-server/src/client/client_dao.cpp:169-175`; `supla-core/supla-server/src/svrcfg.c:90-98`, `:184-195` |

So the two token types can name different hosts if the server's OAuth URL is not set to the cloud's public host. For
Ostoja's PATs the cloud's address is the right source. Ostoja decodes it in `apps/mobile/lib/use_cases/decode_cloud_account.dart:65-85`.
`webapp-auth` also returns `target_url` (`supla-cloud/src/Auth/SuplaOAuth2.php:110`), which Ostoja reads
(`apps/mobile/lib/entry/adapters/supla_password_sign_in_client.dart:52-56`).

Confidence: High.

## 6. Ostoja comparison (inputs for the design phase, not decisions)

| Input | REST today | SRPC candidate | Notes |
| --- | --- | --- | --- |
| Cloud address | `target_url` from webapp-auth, or PAT suffix | same cloud address (same host, port 2016) | Needs the cloud's SRPC host to be the public host. Not verified. |
| Autodiscover | not called | `GET` on the autodiscover service with the e-mail, field `server` | Sends the e-mail to a third-party service. The apps already do this. |
| Port and TLS | HTTPS 443 | TLS 2016 (`supla-client.c:1212`) | Certificate and TLS version checks are in the srpc-wire finding file (Q1). |

Confidence: Medium (design-side comparison; depends on the public cloud's SRPC host, see gaps).

## 7. Gaps

- The public cloud's SRPC host and whether it equals `cloud` REST host: not in repo, needs a read-only check (e.g. a DNS
  lookup, not a connection) in the design phase, or a documented answer from Supla.
- Autodiscover service behaviour and response for the public cloud: not in repo.
- Whether `target_url` and autodiscover `server` always agree for a multi-cloud account: not verified.
- No runtime test was run: no request, no connection (plan rule).

## Rejected Information

| # | Information | Source | Rejection reason | Re-include if |
| --- | --- | --- | --- | --- |
| 1 | iOS app's REST calls, Bearer handling and the token refresh over SRPC | `ios-transport-auth.md` section 2.2 (M1) | REST and token handling belongs to the cloud-rest and official-app categories | Scope includes the REST token lifecycle |
| 2 | Device-side Wi-Fi setup hosts (`192.168.4.1`) | `supla-ios` `EspRepository.swift` (M1) | Device provisioning, not cloud addressing | Device provisioning in scope |
| 3 | Broker-cloud role, `SuplaBrokerHttpClient`, the broker's registration endpoint `new-account-server` | `supla-cloud/src/Supla/SuplaAutodiscover.php:105-125` | Cloud operator feature, not client discovery | Operator or self-hosting scope (M8) |
| 4 | Public-clients and broker-clouds save paths | `supla-cloud/src/Supla/SuplaAutodiscover.php:31-33` | Cloud implementation detail | Cloud internals in scope |
| 5 | Cloud account registration routing (`getRegisterServerForUser`) | `supla-cloud/src/Supla/SuplaAutodiscover.php:110-125` | New-account flow, not login | Account creation in scope |
| 6 | Android `ServerName` handling and the M1 device-side switchover | `supla-core/supla-client/src/supla-client.c:1376`; M1 `core-device-registration-switchover.md` | Covered by the registration finding file | Device registration in scope |
| 7 | Supla server config: OAuth lifetimes, authkey cache sizes | `supla-core/supla-server/src/svrcfg.c` | Not addressing | Token lifetime design |
| 8 | Email body text and template translations | `supla-cloud/src/Resources/views/Email/*`, translations | Not addressing | Notifications in scope |

## Actor Relevance

None. The research plan defines no actors.

## Confidence

- High: Android and iOS host derivation, cloud host usage, token suffix sources, the `server` field name.
- Medium: "same host as REST" for the public cloud (plausible from design, not proven).
- Low: none in this file.
