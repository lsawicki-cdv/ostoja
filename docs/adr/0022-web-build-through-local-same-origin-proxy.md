# 0022. Web build reaches Supla's cloud through a local same-origin proxy

Date: 2026-12-13
Status: proposed
Feature: cloud-proxy

## Context

Roadmap M7b builds the Flutter app for the web too. Research `docs/sdd/research/2026-12-13-web-and-management/`
(K1) found that Supla's hosted cloud sends `Access-Control-Allow-Origin` only to its own web hosts, so a browser page
on any other origin cannot read its responses. The options were a proxy, a self-hosted cloud that allows Ostoja's
origin (M8), asking Supla to allow an origin, or no web build until M8. On 2026-12-13 the engineer chose a proxy first,
so the web UI comes before M8, and a public deployment later.

## Decision

- The web build talks to the cloud through a proxy, `apps/proxy`, a Dart package in the workspace with no
  dependencies beyond the SDK.
- The proxy also serves the web build's files, so the page and the API share one origin and no CORS header is sent.
- A request for `/cloud/<host>/api/<rest>` is forwarded to `https://<host>/api/<rest>`. The host must be
  `cloud.supla.org` or a `*.supla.org` name; no other host, scheme or port is reachable through it.
- The proxy listens on `127.0.0.1` only, over plain HTTP, and keeps no state: it parses and stores no body,
  stores no token and logs nothing per request.
- A public deployment (TLS, listening beyond loopback, abuse limits) is a later feature with its own design.

## Consequences

- The web build works with the hosted cloud now, from a browser on the machine that runs the proxy.
- The proxy sees the token, the password at sign-in and all data in transit; the user must trust and run it, and
  its code is a trust boundary with its own tests.
- A self-hosted cloud cannot be used through this proxy; M8 removes the need for it by allowing the origin directly.
- The app maps each cloud URL to `<origin>/cloud/<host>` in one place (web-build package); the mobile build does not
  change.
