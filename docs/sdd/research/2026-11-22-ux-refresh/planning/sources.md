# Research Sources

Never record token, cloud host, captions or channel/device ids. tado: public pages only; no APK, no API, no asset
downloads; describe in own words. Access date is recorded per finding.

## ostoja-ui (local)
Root: `/home/lsawicki/Projects/CDV/ostoja`
- `apps/mobile/lib/entry/flutter/channels/` (`channel_list_screen.dart`, `channel_tile.dart`, `channel_list_controller.dart`)
- `apps/mobile/lib/entry/flutter/thermostat/thermostat_screen.dart`
- `apps/mobile/lib/entry/flutter/meters/meter_screen.dart`
- `apps/mobile/lib/entry/flutter/history/` (`history_screen.dart`, `history_chart.dart`, `history_controller.dart`)
- `apps/mobile/lib/entry/flutter/sign_in/`, `icons/channel_icon.dart`, `error_banner.dart`, `channel_texts.dart`,
  `pending_tracker.dart`, `poll_controller.dart`
- `apps/mobile/lib/entry/config/app.dart` (theme, routes), `apps/mobile/lib/main.dart`
- `apps/mobile/pubspec.yaml`, `apps/mobile/android/app/src/main/res/`, `.flutter-version` (3.47.9)

## ostoja-tests (local)
- `apps/mobile/test/widget/` (`app_test`, `channel_list_screen_test`, `history_screen_test`, `meter_screen_test`,
  `sign_in_screen_test`, `thermostat_screen_test`)
- `apps/mobile/test/integration/`, `apps/mobile/test/unit/entry/`, `apps/mobile/test/unit/architecture_test.dart`
- `apps/mobile/patrol_test/app_test.dart` (`test_bundle.dart` is generated: skip)
- `packages/supla_fake_cloud/` (fixtures, `bin/serve.dart`)
- `docs/adr/0003-test-strategy-fake-cloud-live-suite-patrol.md`, `docs/adr/0006-github-actions-ci-emulator-suite-local.md`

## feature-fit (local)
- `docs/roadmap.md`, `docs/sdd/psp.md`, `CLAUDE.md` ("Supla Cloud facts")
- `docs/adr/0005-flutter-app-structure-and-rest-client.md`, `0007-channel-state-sealed-per-kind.md`,
  `0008-fl-chart-as-chart-library.md`, `0009-on-device-history-store-file-per-channel.md`
- `docs/sdd/design/{sensors-meters-icons,sensor-history}.md`, `docs/sdd/review/{sensors-meters-icons,sensor-history}.md`
  (open notes for this feature)
- `docs/sdd/research/2026-11-17-sensors-and-history/research.md` and `analysis/findings/` (reuse)
- `apps/mobile/lib/domain/**` (entities, `ChannelState` subtypes, `ChannelAction`)
- `packages/supla_fake_cloud/` fixtures (function ids present)
- Optional local reference for official Supla app rendering: `/home/lsawicki/Projects/CDV/supla/supla-android`
  (GPL-2.0: describe, do not copy)

## tado-official (web)
- Play Store: https://play.google.com/store/apps/details?id=com.tado&hl=en
- tado.com product and app pages (Smart Thermostat, Smart Radiator Thermostat, app features, Auto-Assist, Geofencing,
  Open Window Detection, Energy IQ, Smart Schedule): start at https://www.tado.com/
- tado support/help centre (rooms and zones, schedules, manual control, away/home, notifications, history reports):
  https://support.tado.com/
- tado blog/release notes about app redesigns (search `site:tado.com app redesign`)

## tado-reception (web)
- Play Store review text and rating summary for `com.tado`
- Forum/community threads (Reddit, tado community, Home Assistant community): lower confidence
- Tech-press reviews of tado (The Verge, TechRadar, Wired, Stuff, Trusted Reviews) and UX case studies/critiques
- tado brand/trademark pages, if public (for RQ2)

## flutter-m3 (web)
- https://docs.flutter.dev (Material 3 migration, theming, accessibility, adaptive design, animations, testing)
- https://api.flutter.dev (`ColorScheme.fromSeed`, `ThemeData`, `NavigationBar`, `SegmentedButton`, `Card`, `Semantics`)
- https://m3.material.io (color roles, typography, cards, navigation bar, motion, accessibility)
- Android dynamic colour documentation (developer.android.com), WCAG 2.2 contrast and target size (w3.org)
- pub.dev + repositories: `dynamic_color`, `sleek_circular_slider`, `syncfusion_flutter_gauges`, other circular
  slider/dial packages found by search, `fl_chart` (already ADR-0008)
- Flutter 3.47.9 release notes / breaking changes relevant to theming
