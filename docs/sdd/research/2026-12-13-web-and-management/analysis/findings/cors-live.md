# CORS: code and live read-only probe (category cors-live)

Date: 2026-12-13. "The account's cloud" is the cloud named by the PAT's last segment; the host is not recorded.
Tags: **verified** = seen in code or in a live response; **declarative** = stated without proof.

## Answer in short

- The cloud sends CORS headers for `/api/*`, but only to an allow-listed origin. The code default allows only
  localhost and 127.0.0.1; the production cloud allows at least `https://app.supla.org` and `https://cloud.supla.org`
  and does not allow `localhost` (any port), `https://ostoja.example` or `null`. A browser app on a foreign origin
  therefore gets no `Access-Control-Allow-Origin` and the browser blocks the response. (verified, probe)
- The preflight itself is answered 200 for any origin, with methods and headers, but without
  `Access-Control-Allow-Origin` for a disallowed origin. The browser still fails the check. (verified, probe)

## Code evidence (supla-cloud, read-only checkout)

| Claim | Evidence | Tag |
| --- | --- | --- |
| CORS is configured by `nelmio/cors-bundle` and enabled in all environments | `composer.json:41` (`nelmio/cors-bundle ^2.6.0`); `config/bundles.php:9` | verified |
| Rule for `^/api/`: origin from `CORS_ALLOW_ORIGIN` as a regex, all headers, methods POST PUT PATCH HEAD GET DELETE, `max_age` 3600 | `config/packages/nelmio_cors.yaml:2-14` | verified |
| Exposed headers: `X-Total-Count`, `X-Count`, `X-Min-Timestamp`, `X-Max-Timestamp`, `SUPLA-MQTT-Password` | `config/packages/nelmio_cors.yaml:8-13` | verified |
| `^/direct/` allows any origin (`*`) for `OPTIONS` and `PATCH` only (direct links) | `config/packages/nelmio_cors.yaml:15-19` | verified |
| Default `CORS_ALLOW_ORIGIN` is `^https?://(localhost\|127\.0\.0\.1)(:[0-9]+)?$` | `.env:19-21`; `config/services.yaml:9` | verified |
| The env var is documented as "Regex for hosts that should be enabled for CORS requests" and is a deploy-time setting | `frontend/scripts/generate-env-docs.js:25` | verified |
| `POST /api/webapp-auth` is a normal `/api/` route and is public (no authentication) | `src/Controller/Api/TokenController.php:77`; `config/packages/security.yaml:62` (PUBLIC_ACCESS list includes `webapp-auth`, `webapp-tokens`, `server-info`) | verified |
| `/api/` firewall is stateless and uses the token authenticator; no cookies are involved | `config/packages/security.yaml:54-58` | verified |
| No CORS header is set in the web server config | `public/.htaccess:27-31` sets only X-XSS-Protection, X-Frame-Options, X-Content-Type-Options; no other CORS mention in `docs/`, `release.Dockerfile` or compose files (grep) | verified (absence in the checkout; a production reverse proxy is not visible) |

Consequence of the code: the regex is configurable per deployment, so a self-hosted cloud can allow Ostoja's web
origin by setting `CORS_ALLOW_ORIGIN`. For the Supla-run cloud the value is set by Supla and is not in the
checkout. The production value is only visible through the probe below.

## Live probe (GET and OPTIONS only)

Method: a script in the session scratchpad, token from the env file, cloud URL decoded from the token and never
printed, redirects not followed, only `Access-Control-*` and `Vary` headers printed with the host replaced by
`<host>`. No POST, PUT, PATCH or DELETE was sent; the `OPTIONS` requests carried `Access-Control-Request-Method:
POST/PATCH` as a preflight question only, which does not execute those methods. `POST /api/webapp-auth` was never
called. All requests answered 200. Origins: `https://ostoja.example` (made up), `http://localhost:8080`, and others
below.

### Account's cloud, preflight (`OPTIONS`)

| Path, requested method | Origin | Status | ACAO | Other CORS headers |
| --- | --- | --- | --- | --- |
| `/api/webapp-auth`, POST | `https://ostoja.example` | 200 | absent | Allow-Methods `POST, PUT, PATCH, HEAD, GET, DELETE`; Allow-Headers echoes request (`content-type`); Max-Age 3600; `Vary: Origin,Accept-Encoding` |
| `/api/3/channels`, GET | `https://ostoja.example` | 200 | absent | same methods; Allow-Headers `authorization,content-type`; Max-Age 3600 |
| `/api/3/channels/1`, PATCH | `https://ostoja.example` | 200 | absent | same |
| `/api/3/oauth-personal-tokens`, POST | `https://ostoja.example` | 200 | absent | same |
| `/api/3/channels`, GET | `http://localhost:8080` | 200 | absent | same (`authorization`) |
| `/api/3/channels`, GET | `http://localhost`, `http://127.0.0.1:5000`, `https://localhost:8443`, `null` | 200 | absent | same |
| `/api/3/channels`, GET | `https://app.supla.org` | 200 | `https://app.supla.org` | same |
| `/api/3/channels`, GET | `https://cloud.supla.org` | 200 | `https://cloud.supla.org` | same |

Tag: verified (live responses).

### Account's cloud, simple requests (`GET` with a bearer token)

| Path | Origin | Status | ACAO | Other |
| --- | --- | --- | --- | --- |
| `/api/3/token-info` | none | 200 | absent | `Vary: Authorization` |
| `/api/3/token-info`, `/api/3/channels?include=location` | `https://ostoja.example` | 200 | absent | `Vary: Authorization` |
| `/api/3/token-info` | `http://localhost:8080`, `http://localhost`, `http://127.0.0.1:5000`, `https://localhost:8443`, `null` | 200 | absent | `Vary: Authorization` |
| `/api/3/token-info` | `https://app.supla.org`, `https://cloud.supla.org` | 200 | echoes the origin | `Access-Control-Expose-Headers: x-total-count, x-count, x-min-timestamp, x-max-timestamp, supla-mqtt-password` |
| `/api/server-info` (public) | `https://ostoja.example` | 200 | absent | no CORS or Vary headers at all |

Tag: verified (live responses). Notes: the server does answer the request itself (200 with data); only the browser
would hide the response, so the data is not protected by CORS, which is why a non-browser client works. The
`Vary` header on simple requests is `Authorization`, not `Origin` (the `Vary: Origin` appears on preflights); this
is a caching detail, not a blocker for the question.

### Public default cloud web host (`OPTIONS` only)

| Path | Origin | Status | ACAO |
| --- | --- | --- | --- |
| `/api/webapp-auth`, POST | `https://ostoja.example` | 200 | absent (methods and `content-type` header listed) |
| `/api/webapp-auth`, POST | `http://localhost:8080` | 200 | absent |
| `/api/3/channels`, GET | `https://ostoja.example` | 200 | absent |

Tag: verified. The public host behaves like the account's cloud: the same nelmio headers, and no ACAO for the made-up
origin or localhost. `webapp-auth` was not tested from an allow-listed origin, so whether `webapp-auth` allows
`https://cloud.supla.org` is inferred from the shared `^/api/` rule (declarative; the account-cloud rows above show
the rule applies to `/api/3/*` and the `webapp-auth` preflight matches the same path rule).

### What the probe does not show

- `Access-Control-Allow-Credentials` was absent everywhere; the app uses a bearer header, not cookies, so it is not
  needed. (verified)
- The exact production `CORS_ALLOW_ORIGIN` regex is not visible; only the tested origins are known. `https://app.supla.org` and
  `https://cloud.supla.org` are allowed; `localhost`, `127.0.0.1`, `null` and a made-up `https://` origin are not.
  Whether other `*.supla.org` hosts are allowed was not tested. (verified for tested origins only)
- A `svr*` host was not probed separately: the account's cloud is the host named in the token, and the brief does
  not say a separate one is documented. (gap)
- No real browser was used; header results follow the CORS spec rules (a missing ACAO fails the check). This is the
  standard fetch behaviour, declarative here; MDN CORS reference not fetched in this category.

## Options if the web build cannot be on an allowed origin

All options are evidence for the designer, not a decision.

1. **Reverse proxy owned by the Ostoja web host (same origin or proxy that adds CORS).** The browser talks to the
   proxy, which forwards to the account's cloud. What it would see: the bearer token in every request, the
   `webapp-auth` e-mail and password if sign-in goes through it, and all channel data, captions and state. It adds
   no CORS requirement for the cloud, because the proxy request is server to server. It must be one trusted
   by the user and must not log secrets. It would also need to forward response headers (`X-Total-Count` and the
   others in the exposed list). (declarative; follows from the probe and from `nelmio_cors.yaml:8-13`)
2. **Self-hosted cloud (M8).** Set `CORS_ALLOW_ORIGIN` to a regex matching Ostoja's web origin
   (`.env:19-21`, `config/services.yaml:9`); then the cloud itself sends ACAO for that origin and no proxy is
   needed. Only works for a cloud the user controls. (verified from config)
3. **Serve the web build from an origin the Supla cloud already allows.** Not possible for a third-party app; the
   allowed origins are Supla's own hosts (probe). (verified for the tested origins)
4. **Browser extension or desktop shell (non-browser origin).** Not CORS-limited, but outside "web build". (declarative)
5. **Ask Supla to add the origin to the production allow-list.** An external dependency; no evidence on feasibility.
   (declarative)

Not CORS-solvable: SRPC (TLS on port 2016) cannot run in a browser at all; see the flutter-web findings.

## Rejected Information

| # | Information | Source | Rejection Reason | Re-include If |
| --- | --- | --- | --- | --- |
| 1 | `^/direct/` rule allows any origin for `PATCH` | `config/packages/nelmio_cors.yaml:15-19` | Direct links are not a path the app's token flow uses; recorded only as a code fact above | Scope includes direct-link execution from a browser |
| 2 | Security headers in `.htaccess` (X-Frame-Options and others) | `public/.htaccess:27-31` | Not CORS | Scope covers embedding or hardening of the web build |

## Actor Relevance

No actors defined for this research.
