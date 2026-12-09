# Research sources

Access date for external sources: 2026-12-06 or later. GitHub repos are read as raw files via
`mcp__github__get_file_contents` / `mcp__github__search_code`, pinned to a commit SHA recorded in each findings file.
No token, password, e-mail, host, captions or ids in any file. Paths below were checked to exist on 2026-12-06 unless
marked "to locate".

## ostoja-reuse (local)

- `apps/mobile/lib/domain/entities/{channel,channel_action,channel_state,channel_function,action_kind,state_kind,location,user_icon,weekly_schedule}.dart`
- `apps/mobile/lib/domain/repositories/{channel_repository,user_icon_repository,measurement_log_repository}.dart`,
  `apps/mobile/lib/domain/errors/errors.dart`
- `apps/mobile/lib/entry/adapters/{supla_cloud_rest_client,http_errors}.dart`
- `apps/mobile/lib/entry/flutter/{poll_controller,pending_tracker,error_banner,channel_texts}.dart`
- `apps/mobile/lib/entry/flutter/channels/{channel_list_controller,channel_list_screen}.dart`, `entry/flutter/ui/`,
  `entry/flutter/icons/`
- `apps/mobile/lib/use_cases/{list_channels,refresh_channel_states,execute_channel_action,load_user_icons,save_schedule}.dart`
- `apps/mobile/lib/entry/config/app.dart`, `apps/mobile/lib/main.dart`
- `docs/adr/0005-*.md`, `0007-*.md`, `0012-*.md`, `0013-*.md`, `docs/roadmap.md`, `CLAUDE.md`
- `docs/sdd/design/{channel-writes,open-close-controls,cover-controls,lighting-controls}.md` (action handling patterns)

## ostoja-test-safety (local)

- `packages/supla_fake_cloud/lib/src/{server,state,sanitiser,history}.dart`, `packages/supla_fake_cloud/bin/{serve,record}.dart`
- `packages/supla_fake_cloud/fixtures/{channels,states,token_info,user_icons}.json` (shape only; contain recorded data)
- `packages/supla_fake_cloud/test/{server_test,sanitiser_test,package_smoke_test}.dart`
- `apps/mobile/test/{unit,widget,integration,support}`, `apps/mobile/test/live/supla_cloud_live_test.dart`,
  `apps/mobile/dart_test.yaml`, `apps/mobile/patrol_test/app_test.dart`, `justfile`
- `docs/adr/0003-*.md`, `0014-*.md`, `0015-*.md`; `docs/sdd/psp.md`; `docs/sdd/threats/*.md`
- `docs/sdd/research/2026-11-30-control-breadth/analysis/findings/{ostoja-fixtures-live,safety-and-split,ostoja-app}.md`
- Never open or print `~/.config/ostoja.env`.

## cloud-scenes (web)

- https://github.com/SUPLA/supla-cloud (scene controller, entity, operations, state/execution, serializer groups, security
  annotations; paths to locate with `search_code`)
- https://cloud.supla.org/api-docs/ (OpenAPI), Supla docs on scenes
- `docs/sdd/research/2026-11-11-mobile-app-foundation/analysis/findings/cloudrest-api-surface.md` and `research.md` K3
  (claims to re-verify)

## cloud-channel-groups (web)

- https://github.com/SUPLA/supla-cloud (channel-group controller, entity, state, action execution, function rules)
- https://cloud.supla.org/api-docs/, Supla docs on channel groups
- `docs/sdd/research/2026-11-30-control-breadth/analysis/findings/{supla-api-spec,supla-source-control}.md`
  (channel action path to compare)

## cloud-schedules (web)

- https://github.com/SUPLA/supla-cloud (schedule controller, entity, modes, next-run computation, enable/disable,
  validation, subject types)
- https://cloud.supla.org/api-docs/, Supla docs on schedules

## cloud-scopes-versions (web)

- https://github.com/SUPLA/supla-cloud (OAuth scope definitions, per-endpoint security annotations, PAT creation
  code and UI, server-info / API version exposure, changelog)
- https://cloud.supla.org/api-docs/, Supla docs/wiki on API versions and tokens
- `docs/adr/0002-*.md`, `0014-*.md`, `0015-*.md`;
  `docs/sdd/research/2026-11-11-mobile-app-foundation/analysis/findings/cloudrest-auth.md`;
  `docs/sdd/research/2026-12-06-email-sign-in/research.md` (scope tables for the password route)

## official-apps (web)

- https://github.com/SUPLA/supla-android, https://github.com/SUPLA/supla-ios (scene, channel-group and schedule UI,
  data sources, running-scene and group-state display)
- Supla user guides and forum (low confidence)
- `docs/sdd/research/2026-11-11-mobile-app-foundation/analysis/findings/{android-findings,ios-feature-inventory}.md`
  and `research.md` K7 (claims to re-verify)
