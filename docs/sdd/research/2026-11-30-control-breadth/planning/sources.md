# Research sources

All paths relative to `/home/lsawicki/Projects/CDV/ostoja` unless a URL. Verified to exist at planning time unless
marked "to locate".

## Codebase Sources

### Key files (`apps/mobile/lib`)
- `domain/entities/channel_function.dart`, `channel_state.dart`, `channel_action.dart`, `state_kind.dart`,
  `channel.dart` - function ids, sealed state/action
- `domain/repositories/channel_repository.dart` - port with `channelStates`
- `entry/adapters/supla_cloud_rest_client.dart` - REST mapping, `PATCH` action
- `entry/flutter/channels/channel_list_screen.dart`, `channel_list_controller.dart`
- `entry/flutter/thermostat/thermostat_screen.dart`, `entry/flutter/ui/` (`ChannelCard`, `TemperatureDial`)
- `entry/flutter/channel_texts.dart`, `pending_tracker.dart`, `poll_controller.dart`, `icons/`
- `entry/config/app.dart`, `lib/use_cases/`

### Tests
- `apps/mobile/test/unit/` (incl. `architecture_test.dart`, `entry/channel_texts_test.dart`,
  `entry/pending_tracker_test.dart`), `test/widget/` (`channel_card_test.dart`, `channel_screen_test.dart`,
  `thermostat_screen_test.dart`, `temperature_dial_test.dart`), `test/integration/supla_cloud_rest_client_test.dart`,
  `test/goldens/`, `test/live/supla_cloud_live_test.dart`, `patrol_test/app_test.dart`

### Fake cloud and fixtures
- `packages/supla_fake_cloud/fixtures/{channels,states,token_info,user_icons}.json`
- `packages/supla_fake_cloud/lib/src/**`, `bin/`, `test/{server,sanitiser,package_smoke}_test.dart`, `README.md`

### Directories to skip
- `**/build/`, `**/.dart_tool/`, `apps/mobile/patrol_test/test_bundle.dart`

## Documentation Sources
- `CLAUDE.md` (Supla Cloud facts, Safety rules, test conventions), `docs/roadmap.md`, `docs/development-setup.md`
- ADRs: `docs/adr/0002-*`, `0003-*`, `0005-*`, `0006-*`, `0007-channel-state-sealed-per-kind.md`, `0010-*`, `0011-*`
- Designs: `docs/sdd/design/{mobile-app-foundation,sensors-meters-icons,sensor-history,ux-refresh}.md`
- Reviews: `docs/sdd/review/{mobile-app-foundation,sensors-meters-icons,sensor-history,ux-refresh}.md`
- PSP: `docs/sdd/psp.md`
- Prior research (reuse, do not re-gather): `docs/sdd/research/2026-11-11-mobile-app-foundation/research.md`,
  `docs/sdd/research/2026-11-17-sensors-and-history/research.md`, `docs/sdd/research/2026-11-22-ux-refresh/research.md`

## Configuration Sources
- `justfile`, `.flutter-version`, `pubspec.yaml`, `apps/mobile/pubspec.yaml`, `apps/mobile/dart_test.yaml`
- `~/.config/ostoja.env` (live token env: read via environment only, never print or copy; mode 600)

## Live account (read-only)
- Supla Cloud REST `GET /channels` (and `GET /channels/states` if needed) on the account in `OSTOJA_LIVE_TOKEN`.
  Only `GET`; output reduced to counts per function id; no host, caption, id or token in output or files; no actions.

## External Sources
- Supla Cloud OpenAPI / API docs: https://cloud.supla.org/api-docs/ (to locate exact spec file in repo)
- supla-cloud: https://github.com/SUPLA/supla-cloud (function enums, action executors, scopes, channel update API)
- supla-core: https://github.com/SUPLA/supla-core (function ids, action parameters, value layout)
- supla-android: https://github.com/SUPLA/supla-android (official app behaviour per function)
- Supla developer docs and wiki: https://github.com/SUPLA/supla-cloud/wiki, https://www.supla.org/ (help, forum)
- Supla forum: https://forum.supla.org (lower confidence; use only where official sources are silent)
- GPL-2.0 note: read for behaviour, describe in own words, no copied code.
