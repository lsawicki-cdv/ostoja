# 0025. Own Supla server from the official images, behind Caddy

Date: 2026-12-24
Status: accepted
Feature: own-server-stack

## Context

Roadmap M8 runs an own Supla server at a public address. Supla publishes container images and `supla-docker`, a compose
package with a control script. Research `docs/sdd/research/2026-12-24-self-hosted-supla/` and the local trial found that
the package's default database fails on a fresh install, versions float, the clear-text port 2015 is published, its
backup does not restore into an empty database, and its website certificate is self-made and never renewed.

## Decision

- Ostoja keeps its own compose configuration in `server/stack/`. It uses Supla's official images unchanged and does not
  use `supla-docker` or its script.
- Every image is pinned by version and digest. The cloud and server images are upgraded together, as a pair that Supla
  releases.
- Caddy is the only entry to the website. It obtains and renews the public certificate. Apache takes the visitor's
  address from Caddy only.
- Published ports are 80, 443 and 2016. 2015 and the database are never published.
- The domain and all secrets stay outside the repository, in `server/stack/.env`.

## Consequences

- The later M8 packages (backup, AWS, virtual devices, live updates) build on these services and volumes.
- Changes in `supla-docker` must be read at every upgrade, because nothing takes them over automatically.
- Devices that cannot use TLS (old 8-bit ones) cannot connect to this server.
- Port 2016 does not pass through Caddy. Its certificate is decided separately (`own-server-live-updates`).
