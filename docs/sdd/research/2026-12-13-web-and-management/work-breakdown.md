# Work breakdown — M7b web build and management

Status: approved
Approved-by: Łukasz Sawicki · 2026-12-13
Reads: docs/sdd/research/2026-12-13-web-and-management/research.md

M7b (#24) splits into eleven features, each run through the SDD phases on its own. The engineer decided on
2026-12-13 that the web build reaches Supla's cloud through a proxy first, so the web UI comes early. A
self-hosted cloud (M8), which allows the web origin itself, comes later and is not part of this breakdown. GitHub
issues: #27 is this research, and #28 is the `web-build` package. There is no Jira, so the Jira column is empty.

Each management package adds REST calls to `supla_cloud_rest_client.dart` and routes to the fake cloud. Because they
share those two places, they run one after another, never in parallel. The order follows the research's proposal:
read first, renames next, creation and editing after that, and destructive operations last.

| Feature | Title | Jira | Touches | Depends on |
| --- | --- | --- | --- | --- |
| cloud-proxy | Proxy that lets a browser call the Supla cloud (CORS, token and password pass-through, no logging of secrets) | — | apps/proxy/, justfile, .github/workflows/, docs/development-setup.md | — |
| web-build | Today's app on the Flutter web target through the proxy: web entry point without SRPC, browser history store, token storage, wide layout (#28) | — | apps/mobile/lib/main.dart, apps/mobile/lib/entry/config/, apps/mobile/lib/entry/adapters/http_errors.dart, apps/mobile/lib/entry/adapters/web/, apps/mobile/lib/entry/flutter/home/, apps/mobile/lib/entry/flutter/ui/, apps/mobile/web/, packages/supla_fake_cloud/lib/src/server.dart, justfile | cloud-proxy |
| management-token | Token strategy for management: scope set, re-sign-in, webapp-token step-up; ADR superseding ADR-0021 | — | apps/mobile/lib/use_cases/save_access_token.dart, apps/mobile/lib/use_cases/sign_in_with_password.dart, apps/mobile/lib/entry/adapters/supla_password_sign_in_client.dart, apps/mobile/lib/entry/flutter/sign_in/, packages/supla_fake_cloud/, docs/adr/, CLAUDE.md | web-build |
| management-read-views | Read-only views: devices, locations, client apps, access IDs, notifications, account | — | apps/mobile/lib/domain/, apps/mobile/lib/use_cases/, apps/mobile/lib/entry/adapters/supla_cloud_rest_client.dart, apps/mobile/lib/entry/flutter/management/, apps/mobile/lib/entry/flutter/home/, packages/supla_fake_cloud/ | management-token |
| renames-and-icons | Rename locations, scenes and groups; upload user icons | — | apps/mobile/lib/domain/, apps/mobile/lib/use_cases/, apps/mobile/lib/entry/adapters/supla_cloud_rest_client.dart, apps/mobile/lib/entry/flutter/management/, apps/mobile/lib/entry/flutter/scenes/, apps/mobile/lib/entry/flutter/groups/, apps/mobile/lib/entry/flutter/icons/, packages/supla_fake_cloud/ | management-read-views |
| schedule-editing | Create, edit and delete cloud schedules | — | apps/mobile/lib/domain/, apps/mobile/lib/use_cases/, apps/mobile/lib/entry/adapters/supla_cloud_rest_client.dart, apps/mobile/lib/entry/flutter/cloud_schedules/, packages/supla_fake_cloud/ | renames-and-icons |
| reactions | List, create, edit and delete reactions | — | apps/mobile/lib/domain/, apps/mobile/lib/use_cases/, apps/mobile/lib/entry/adapters/supla_cloud_rest_client.dart, apps/mobile/lib/entry/flutter/reactions/, packages/supla_fake_cloud/ | schedule-editing |
| scene-group-editing | Create, edit and delete scenes and channel groups | — | apps/mobile/lib/domain/, apps/mobile/lib/use_cases/, apps/mobile/lib/entry/adapters/supla_cloud_rest_client.dart, apps/mobile/lib/entry/flutter/scenes/, apps/mobile/lib/entry/flutter/groups/, packages/supla_fake_cloud/ | reactions |
| organisation-management | Locations create and delete, client apps, access IDs, direct links | — | apps/mobile/lib/domain/, apps/mobile/lib/use_cases/, apps/mobile/lib/entry/adapters/supla_cloud_rest_client.dart, apps/mobile/lib/entry/flutter/management/, packages/supla_fake_cloud/ | scene-group-editing |
| device-history-operations | Device edit and actions, history CSV, counter reset, history delete, device delete, factory reset | — | apps/mobile/lib/domain/, apps/mobile/lib/use_cases/, apps/mobile/lib/entry/adapters/supla_cloud_rest_client.dart, apps/mobile/lib/entry/flutter/management/, apps/mobile/lib/entry/flutter/history/, apps/mobile/lib/entry/flutter/meters/, packages/supla_fake_cloud/ | organisation-management |
| webapp-step-up-actions | Webapp-only actions with a step-up sign-in: token list and revoke, valve open after manual close | — | apps/mobile/lib/use_cases/, apps/mobile/lib/entry/adapters/supla_password_sign_in_client.dart, apps/mobile/lib/entry/flutter/management/, apps/mobile/lib/entry/flutter/sign_in/, packages/supla_fake_cloud/ | device-history-operations |

Dependency order:

- cloud-proxy: first; new code only.
- web-build: after cloud-proxy, which fixes how the app addresses the proxy.
- management-token: after web-build, since both change sign-in wiring.
- management-read-views: after management-token, which sets the scopes it reads with.
- renames-and-icons: after management-read-views (shared adapter and management screens).
- schedule-editing: after renames-and-icons (shared adapter and fake cloud).
- reactions: after schedule-editing (shared adapter and fake cloud).
- scene-group-editing: after reactions (shared adapter, scene and group screens).
- organisation-management: after scene-group-editing (shared adapter and management screens).
- device-history-operations: after organisation-management; the most destructive, so last of the management steps.
- webapp-step-up-actions: after device-history-operations (shared sign-in client and management screens).
