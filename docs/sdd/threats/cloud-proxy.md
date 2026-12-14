# Threats — cloud-proxy

Status: approved
Approved-by: Łukasz Sawicki · 2026-12-13
Risk-accepted-by: Łukasz Sawicki · 2026-12-13
Reads: docs/sdd/design/cloud-proxy.md, docs/adr/0022-web-build-through-local-same-origin-proxy.md, docs/sdd/psp.md,
docs/sdd/threats/email-sign-in.md, docs/sdd/threats/mobile-app-foundation.md,
docs/sdd/research/2026-12-13-web-and-management/research.md

Tier L1 threat discussion, 2026-12-13, between the engineer (Łukasz Sawicki, Tech Lead) and Claude.

The phone app's boundaries are unchanged, and the earlier notes of mobile-app-foundation and email-sign-in still hold
for the token and the password. The feature adds three boundaries:

- the proxy's HTTP server on `127.0.0.1`, reachable by every process and every web page in a browser on the machine;
- its HTTPS connections to `cloud.supla.org` and `*.supla.org`;
- the directory of web files it serves.

The PAT, the e-mail and password, the webapp token and all channel data pass through the proxy's memory.

Threats named:

- (P1) **Another site in the same browser sends requests to the proxy** (cross-site requests to localhost). Covered
  by:
  - the `Origin` check, which refuses any origin other than the proxy's own (403);
  - no CORS header, so such a page cannot read an answer;
  - adding `Authorization` would need a preflight, and `OPTIONS` gets 405.
- (P2) **DNS rebinding:** an attacker's name re-pointed at `127.0.0.1` gets around the browser's same-origin rule.
  Covered by the `Host` check (403).
- (P3) **The proxy as an open relay or a way into other servers.** Covered by:
  - only `cloud.supla.org` and `*.supla.org` over HTTPS, checked before any connection;
  - redirects not followed, a 3xx becoming 502;
  - `--dev-upstream` accepting loopback only and printed at start.
- (P4) **Secrets leaking** through logs, error bodies or crash output. Covered by:
  - nothing logged per request;
  - errors logged by type only;
  - refusal bodies naming no host, token or path;
  - a test that nothing is written per request.
- (P5) **The browser keeping a token or channel data on disk.** The `webapp-auth` answer holds a token and its
  request carries no `Authorization`, so a browser could cache it. Covered by `Cache-Control: no-store` on every
  `/cloud/` answer (design revision 2, added in this discussion).

  > Superseded by web-build design §11 · 2026-12-14: `no-store` covers the HTTP cache only; a browser that restores
  > tabs keeps the web build's session storage, with the PAT, in the profile on disk (web-build design §5.3,
  > ADR-0023). The web-build threat model takes this threat over.
- (P6) **Files outside the web directory** read through path traversal or symbolic links. Covered by decoding and
  checking each segment, and by the real-path check against `--web-dir`.
- Accepted: (P7) **The allow-list is wider than the account's cloud.** It covers any `*.supla.org` host, not only
  the account's `svrN`. The app sends the token only to its own cloud, so the proxy adds no new way to send it
  elsewhere.
- Accepted: (P8) **Other local users and processes** can reach `127.0.0.1`. They could relay to Supla only with a
  token they already hold, and reading the clear-text loopback traffic needs root.
- Accepted: (P9) **Another program takes port 8080 first** and serves a fake page that asks for the password. The
  proxy stops with an error when it cannot bind the port, so the user sees it did not start.
- Accepted: (P10) **Interception by a certificate authority installed on the machine** (for example a company's
  TLS inspection). The proxy trusts the system's authorities, as the browser does.
- Accepted: (P11) **Overload.** Bodies are capped at 1 MiB and both timeouts apply, but there is no limit on
  simultaneous connections; for a local-only proxy that is enough.

The engineer added no threats. Design change from this discussion: `Cache-Control: no-store` on every `/cloud/`
answer (P5), design revision 2. A public deployment changes P1–P3, P8, P9 and P11 and gets its own threat model.
