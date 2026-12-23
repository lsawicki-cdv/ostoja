# Ostoja roadmap

Status: draft (proposed with the mobile-app-foundation design, 2026-11-11; progress updated 2026-12-10)

Each milestone becomes its own feature with its own design, threat model and plan. The order follows the
engineer's choice: app parity first, then the cloud, then Mill, then devices. Evidence for the feature list:
`docs/sdd/research/2026-11-11-mobile-app-foundation/research.md` (K1–K18).

Milestone IDs stay fixed because ADRs and designs cite them; the table lists milestones in the order they are
planned. M1–M4b are merged to `main` (PR #23, 2026-12-10). Small app requests are tracked as GitHub issues and listed
under Backlog below; the next milestone is not chosen yet.

| # | Milestone | Content | Depends on | Status |
| --- | --- | --- | --- | --- |
| M1 | mobile-app-foundation | Monorepo, Android app with PAT sign-in, channel list by location, polling, switches, roller shutters, thermostat target temperature, read-only thermometers, humidity-and-temperature sensors, pump and heat-or-cold-source switches; fake cloud, live suite, Patrol, `just`, CI | — | Done (merged to `main`) |
| M2 | sensors-meters-icons | All other read-only sensor functions with a cloud state (humidity-only, pressure, wind, rain, weight, depth, distance, opening and other binary sensors, flood, motion, tanks); battery level; meters (electricity, impulse counters) with a detail screen; user icons. Split from history on 2026-11-17 (design `docs/sdd/design/sensors-meters-icons.md`) | M1 | Done (merged to `main`, PR #13) |
| M2b | sensor-history | History charts from `measurement-logs` for thermometers, humidity sensors and meters (design `docs/sdd/design/sensor-history.md`) | M2 | Done (merged to `main`, PR #15) |
| M2c | ux-refresh | Own theme (light and dark), room card grid, temperature tint, thermostat dial, goldens (design `docs/sdd/design/ux-refresh.md`) | M2b | Done (merged to `main`, PR #15) |
| M3 | Control breadth | Dimmers, RGB/RGBW, CCT; gates, garage doors, locks; valves; other window types (roof window, facade blinds, awnings, curtains); staircase timer; thermostat modes, heat/cool, weekly schedule; rename channels. cover-controls (PR #16), lighting-controls (PR #17), thermostat-modes (PR #18), open-close-controls and channel-writes (PR #20) | M1 | Done (merged to `main`) |
| M3b | E-mail sign-in | Sign in with the Supla account's e-mail and password instead of pasting a personal access token; the PAT stays as an option. Route chosen: the password is used once against `POST /api/webapp-auth` (1200 s token, no refresh) to create the app's own PAT, and the app then keeps only that PAT (ADR-0015); OAuth and SRPC were not needed, so M5 is not pulled forward (design `docs/sdd/design/email-sign-in.md`) | M3 | Done (merged to `main`, PR #21) |
| M4 | Scenes, channel groups | Run and interrupt scenes, list channel groups and send them one-tap actions (REST, API ≥ 2.4); tabs Channels, Groups and Scenes (design `docs/sdd/design/scenes-groups-schedules.md`, ADR-0016) | M1 | Done (merged to `main`, PR #22) |
| M4b | Cloud schedules | Schedules list and enable/disable; starting point is research K6 and K7 in `docs/sdd/research/2026-12-06-scenes-groups-schedules/research.md`; fourth tab, ten-scope token (design `docs/sdd/design/cloud-schedules.md`, ADR-0018) | M4 | Done (merged to `main`, PR #23) |
| M5 | Live updates over SRPC | Dart client for the native Supla protocol (TLS 2016): live channel values for covered kinds; registration at e-mail sign-in; REST polling stays as fallback (design `docs/sdd/design/live-updates.md`) | M1 | Done on branch `live-updates`, awaiting merge |
| M6 | Notifications | Notification log and push. Risk: Supla push for third-party apps goes through Supla's own FCM project and Autodiscover tokens; realistic only with M8/M9 | M5, M8 | Planned |
| M7 | Remaining app parity | Multiple profiles/accounts, PIN/biometric lock, home-screen widgets, NFC tags, Android Auto, add-device wizard (device AP `192.168.4.1`), localisation (PL/EN first), location ordering, iOS build | M2–M5 | Planned |
| M7b | Web app and cloud management | The same Flutter app (`apps/mobile`) built for the web target too, one codebase (engineer's choice, 2026-12-10). The web build comes close to the Supla Cloud web UI: managing devices, channels, locations, access IDs, client apps, schedules, scenes, groups, reactions, direct links and icons, not only control. Management features that fit a phone go into the mobile build too, so Ostoja does more than the official Supla app (#24; research #27, web build of today's app #28). Open points: wider token scopes (resolved: read scopes in the PAT and a password unlock for writes, `management-token`, ADR-0024), Supla Cloud CORS (resolved: a same-origin proxy, feature `cloud-proxy`, ADR-0022; it sees the token, so it runs locally first and forwards only to `*.supla.org`), token storage in the browser (resolved: tab `sessionStorage`, web-build, ADR-0023), history store without files (resolved: in memory, web-build, ADR-0023), hosting | M1–M4b | Web build of today's app (#28, feature `web-build`, ADR-0023): implemented on branch `web-build`; the manual browser check is done; `just ux` and the merge are pending. Management token and unlock (feature `management-token`, ADR-0024): implemented on branch `management-token`; `just ux`, `just live` and the merge are pending. Management views (feature `management-read-views`, #35 and #39: a read-only Manage tab, signal strength, theme setting, about page): implemented on branch `management-read-views`; its live tests ran and passed on the real cloud on 2026-12-23, before the stronger checks added after the feature review, and the merge is pending. The management edits and the open points still unresolved are Planned |
| M8 | Self-hosted Supla | Official `supla-docker` on a home server; register with Autodiscover; switch the AURATON Box; app and live suite pointed at the own instance | M1 | Planned |
| M9 | Rust Supla Cloud | REST-compatible subset first (verified by the M1–M4 contract tests and fake-cloud fixtures), then the SRPC server for clients and devices; replaces M8's instance | M8 | Planned |
| M10 | Mill devices | Mill socket (Gen3 local API if the socket is Gen3, otherwise the Mill cloud) and air purifier (Mill cloud, payloads to be captured); where the integration lives (app or Rust cloud) decided then | M9 (or M1 for an app-only variant) | Planned |
| M11 | Rust devices | Device firmware in Rust speaking the Supla device protocol to the Rust cloud | M9 | Planned |

## Backlog (GitHub issues)

Small changes to existing features, not milestones of their own:

- ~~#25 Thermostat tiles change colour while the device is heating (needs the HVAC heating flag from the cloud state).~~
  Done on branch `thermostat-refinements`: the card shows an icon and border while heating or cooling.
- ~~#26 Thermostat target in 0.1 °C steps instead of 0.5 °C (`temperatureStep`; check what the cloud accepts).~~
  Done on branch `thermostat-refinements`: buttons step 0.1 °C, the dial drag still snaps to 0.5 °C.

## Open questions

- Does the AURATON Box configuration page (AP mode) have a server-address field? Blocks M8's switch-over plan.
- Exact Mill models: is the socket Gen3; which purifier (Silent Pro / Compact); is capturing Mill app traffic
  acceptable? Blocks M10.
- ~~GPL-2.0: will M5, M9 or M11 port Supla protocol code?~~ Answered by ADR-0019: M5 ported `proto.h`, so Ostoja is
  GPL-3.0-or-later.
