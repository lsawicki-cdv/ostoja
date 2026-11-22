# Findings: ostoja-tests

Category: `ostoja-tests` (local) · Research questions: RQ3 (test side), RQ4 (test impact) · Accessed 2026-11-22

Saved unchanged by the orchestrator from the gatherer's text report (the gatherer could not write files).

Scope: `apps/mobile/test/widget/*`, `test/integration/*`, `test/unit/entry/*`, `test/unit/architecture_test.dart`,
`patrol_test/app_test.dart`, `packages/supla_fake_cloud/**`, the relevant `lib/entry/flutter/**` widgets (for the
`file:line` the tests bind to), `pubspec.yaml`, `app.dart`, `main.dart`, and the Android resources. Method: grep and
read only. No tests were run. Counts are approximate where helper definitions inflate the grep. Captions, tokens,
hosts and channel/device ids are not recorded. Fixtures are described by function name and array position only.

## 1. Test inventory and runner

| Area | File(s) | Runner / what it pumps | Approx. tests |
| --- | --- | --- | --- |
| Widget, full app | `apps/mobile/test/widget/app_test.dart` | `testWidgets` via `appTest` helper (line 150-155); pumps `OstojaApp` with in-memory `FakeClient` (lines 47-102), no HTTP | ~16 |
| Widget, channel list | `test/widget/channel_list_screen_test.dart` | `screenTest` helper (~line 147+); pumps `MaterialApp` + `ChannelListScreen` with `FakeRepo` (lines 49-80); sets view 800x4000 @1.0 dpr (lines 108-110) | ~31 |
| Widget, history | `test/widget/history_screen_test.dart` | `MaterialApp` + `HistoryScreen` (lines ~160-170) | ~15 |
| Widget, meter | `test/widget/meter_screen_test.dart` | `screenTest` (line 115) | ~12 |
| Widget, sign-in | `test/widget/sign_in_screen_test.dart` | `MaterialApp(home: SignInScreen(...))` (lines 66-67) | ~13 |
| Widget, thermostat | `test/widget/thermostat_screen_test.dart` | `testWidgets` helper (line 112) | ~20 |
| Integration, fake cloud | `test/integration/supla_cloud_rest_client_test.dart` (1012 lines, ~68 `test(`), `test/integration/file_history_store_test.dart` | Plain `test()` with `FakeSuplaCloud.start` (line 35); `MockClient` for edge cases (line 326) | ~68 + file store |
| Unit, entry | `test/unit/entry/{android_config,channel_icon,channel_list_controller,history_controller,pending_tracker,poll_controller,secure_access_token_store}_test.dart` | plain `test()` | - |
| Unit, layer rule | `test/unit/architecture_test.dart:24-49` | scans `lib/domain` and `lib/use_cases` only | 2 |
| Live | `test/live/supla_cloud_live_test.dart`, tagged `live` (`dart_test.yaml`) | skipped in `just check` | - |
| UX (Patrol) | `patrol_test/app_test.dart` | real emulator against fake cloud | 9 `patrolTest` (lines 94, 107, 128, 154, 172, 182, 203, 216, 232) |

- The widget tests use in-memory fakes, not HTTP (CLAUDE.md "Test conventions"). The integration and Patrol suites
  open sockets.
- `patrol_test/app_test.dart:91` resets the fake cloud in `patrolSetUp`. Each test uses `_launch` with
  `key: UniqueKey()` (line 72).
- Confidence: high. These are direct reads.

## 2. Finder inventory: what the tests bind to

**2a. Text finders (exact strings).** Most assertions are `find.text` or `find.textContaining` on strings built in
`lib/entry/flutter/channel_texts.dart` or in screen files. Examples:

- Sign-in: `'Paste token'`, `'Continue'`, `'Confirm and sign in'`, `'Sign in to <host>?'`,
  `'Paste your access token first.'`, `'Could not sign in'`, `'The token will be sent to:'`. Tests:
  `sign_in_screen_test.dart:77, 100, 121, 155, 179, 191, 224, 238, 295`. Sources: `sign_in_screen.dart:45, 70, 87, 91,
  94, 99`.
- Channel list: `'Channels'` (`channel_list_screen.dart:65`), `'Sign out'` tooltip (line 70), `'offline'`,
  `'pending'`, `'Not confirmed by the device'` (`channel_texts.dart:89-90`), `'Reveal'`, `'Shut'`, `'Stop'`
  (`channel_tile.dart:134-136`), `'on'`, `'off'`, `'unknown'`, `'unsupported in this version'`
  (`channel_tile.dart:80-96`).
- Value formats: `formatTemperature` `'21.5 °C'` and `'—'` (`channel_texts.dart:15-19`), `formatHumidity` `'55 %'`
  (line 21-22), `formatTank` `'Sensor error'`, `'Alarm'`, `'Warning'` (lines 57-66), `formatBinary` `'OK'`/`'Alarm'`,
  `'Closed'`/`'Open'`, `'Motion'`, and so on (lines 40-55), `formatElectricityMeter` `'3.75 kWh, 150 W'` (lines 72-77),
  `formatImpulseCounter` `'7.000'` (lines 79-85), `'no target set'` / `'target'` (`channel_tile.dart:87-90`).
- Thermostat: `'Current 19.5 °C'`, `'Target 21.0 °C'`, `'no target set'`, `'offline'`, `'Confirm'`
  (`thermostat_screen.dart:97-133`). Tests: `thermostat_screen_test.dart:126-128, 133, 140-274`.
- Meter: `'Phase 1'`, `'Voltage 230.5 V'`, `'Current 1.250 A'`, `'Power 288 W'`, `'Energy 10.50 kWh'`, `'Value …'`,
  `'Counter …'`, `'Price per unit 4.5000 PLN'`, `'Total cost 9.25 PLN'`, `'History'` (`meter_screen.dart:74, 90-113`).
  Tests: `meter_screen_test.dart:130-193`.
- History: `'24 h'`, `'7 d'`, `'30 d'` (chips, `channel_texts.dart:119-123`), `'Temperature'`, `'Humidity'`
  (segments, `channel_texts.dart:125-128`), `'Min … · Max … · Latest …'` (`channel_texts.dart:142-144`),
  `'Total 2.25 kWh'` / `'Total 0.500 m³'` (lines 145-150), `'No history for this period'` (line 117). Tests:
  `history_screen_test.dart:171-310`.
- Banners: `cannotReachBanner` and `serverErrorBanner` constants (`channel_texts.dart:10-12`), imported by tests
  (`history_screen_test.dart:16`, `channel_list_screen_test.dart:11`).

**2b. Textual containment and regex.** `find.textContaining` and regex finders reach into composite strings, so
changing separators, units or order breaks them:

- `patrol_test/app_test.dart:138` `textContaining(', target ')` on the tile subtitle.
- `:189` `RegExp(r'^(OK|Alarm)$')`; `:191` `RegExp(r'^\d+ %')` with `findRichText: true`; `:221`
  `RegExp(r'^-?\d+\.\d °C$')`.
- `:194, 236` `' kWh, '`; `:198` `'Phase 1'`; `:199` `'Voltage '`; `:224, 228` `'Min '` and `'Max '`; `:225`
  `'Latest '`; `:240` `'Total '`.
- Widget: `channel_list_screen_test.dart:297-298` (`textContaining('21.5')`, `text('on')`), `:338-339`, `:566-567`,
  `:581`, `:597`; `history_screen_test.dart:225, 228, 231` (`textContaining('Min 15.0')`, `'Min 10.0'`, `'Min 30 %'`);
  `sign_in_screen_test.dart:204` (`textContaining('https://')`), `:211` (`'Security → Personal access tokens'`),
  `:224` (`'offline right now'`), `:179` (`'channels_ea, locations_r'`), `:284` (`'looks suspicious'`).

**2c. Type finders (widget class coupling).**

- `find.byType(Switch)`: `channel_list_screen_test.dart:300, 534, 598, 644, 662, 689`; Patrol `app_test.dart:49,
  99-102, 160, 164`. The `Switch` is built at `channel_tile.dart:118`.
- `find.byType(ListTile)`: `channel_list_screen_test.dart:201-203, 364-366`; Patrol `app_test.dart:208-210`. Used as
  ancestor scope for captions. Built at `channel_tile.dart:45`.
- `find.byType(Opacity)` / `find.ancestor(of: text, matching: byType(Opacity))`:
  `channel_list_screen_test.dart:501-502, 605`. The dimming of offline tiles is `channel_tile.dart:51`; the thermostat
  dim is `thermostat_screen.dart:102`.
- `find.byType(ChannelIcon)`: `channel_list_screen_test.dart:208, 222-224`. `find.byType(Image)`:
  `channel_list_screen_test.dart:224`, Patrol `app_test.dart:210`. `Image` is used as the user-icon marker
  (`channel_icon.dart:45`); the built-in icon is an `Icon`. Patrol line 207 documents this assumption.
- `find.byType(FilledButton)`: `sign_in_screen_test.dart:245` (`tester.widget<FilledButton>`).
- `find.byType(CircularProgressIndicator)`: `history_screen_test.dart:274, 279, 287, 310`;
  `channel_list_screen_test.dart:638`.
- `find.byType(AppBar)` with `descendant` text: `app_test.dart:201-203`.
- `find.byType(HistoryScreen)`, `MeterScreen`, `Navigator`, `MaterialApp`: `app_test.dart:199`,
  `meter_screen_test.dart:307`, `app_test.dart:248` and others; `app_test.dart:333`.
- `find.byWidgetPredicate` on `Text` for token leak checks: `sign_in_screen_test.dart:124-127, 240-244`;
  `app_test.dart:260`.

**2d. Icon finders.** `find.byIcon(...)` with `Icons.*` constants: `channel_list_screen_test.dart:182-191` (mapping),
`:203, 233, 255, 487`; the mapping in code is `channel_texts.dart:95-114` (`builtInIcon`). The test asserts both
`builtInIcon(f)` and the rendered `Icon` (lines 203-204). Thermostat stepper icons `Icons.remove` / `Icons.add` at
`thermostat_screen.dart:108, 120`, not asserted by tests.

**2e. Keyed finders.** Keys in `lib`:

- `error_banner.dart:6` default `Key('error-banner')` (overridable). Used in `channel_list_screen_test.dart:615-648`,
  `thermostat_screen_test.dart:192-196`, `meter_screen_test.dart:243`.
- `thermostat_screen.dart:107` `target-down`, `:119` `target-up`, `:129` `target-confirm`. Used in
  `thermostat_screen_test.dart:120-122, 141` and Patrol `app_test.dart:141-142`.
- `channel_list_screen.dart:108` `ValueKey(ch.id)` on each tile. No test in `test/` uses `ValueKey` (grep empty).
  Patrol and widget tests find channels by text, not by key.
- No key on the history chart, the sign-in fields, the channel `Switch`, or the meter screen.

**2f. Structure and order coupling.**

- `channel_list_screen_test.dart:262-272` grouping test asserts vertical order with
  `tester.getTopLeft(find.text(...)).dy`. Depends on the `ListView` layout (`channel_list_screen.dart:96-122`) and on
  the location heading order.
- `channel_list_screen_test.dart:109-110` sets a fixed physical size so the lazy `ListView` builds every tile; the
  comment at line 108 says so.
- `channel_list_screen_test.dart:197-210` finds the leading icon via `widgetWithText(ListTile, 'c$i')` and descendant
  `byIcon`. Depends on the `ListTile` leading slot (`channel_tile.dart:46`).
- Patrol uses `scrollTo(step: 300, maxScrolls: 60)` at many sites (e.g. `app_test.dart:99, 111, 138, 160, 183-190,
  212, 222, 236`) to bring off-screen widgets into view. A layout change that alters scroll extent or item heights
  changes these scrolls but not their assertions.

**2g. Error banner and route coupling.**

- `ErrorBanner` is used in four screens: `channel_list_screen.dart:79`, `history_screen.dart:61`,
  `meter_screen.dart:60`, `thermostat_screen.dart:62`. Note that CLAUDE.md says "shared by the list and thermostat
  screens" (see contradictions).
- `ErrorBanner` renders `MaterialBanner` with `actions: [SizedBox.shrink()]` (`error_banner.dart:13-16`). It has no
  dismiss or retry control, so tests cannot find one by label.

## 3. Timing, polling and pumping

- `PollController` polls every 10 s; the tests advance by 10 s explicitly: `meter_screen_test.dart:301-318`,
  `thermostat_screen_test.dart:288-335`. Pumps with `pumpAndSettle(const Duration(milliseconds: 100))` at
  `meter_screen_test.dart:306, 315` and `thermostat_screen_test.dart:328`. `pumpAndSettle` is used 21 times in
  `sign_in_screen_test.dart` and 7 times in `app_test.dart`. History and channel-list tests use explicit `pump()` and
  `pump(Duration)`.
- Patrol `_until` polls at 500 ms steps with 30 s default timeout (`app_test.dart:55-66`) and waits for the 10 s poll.
- Widget tests that leave polling timers alive must dispose: `app_test.dart:149-151`,
  `channel_list_screen_test.dart:~150-158`, `history_screen_test.dart` `screenTest` (line 160-168).
- Implication for a motion or transition change: `pumpAndSettle` waits for scheduled frames. `fl_chart` animations,
  if any, would be included. No test asserts on animation values. Evidence of animation in the app: none found by grep
  for `AnimatedContainer|AnimationController|Tween|Hero|AnimatedSwitcher` in `lib/entry/flutter` (confidence medium,
  grep-only).

## 4. Fake cloud and fixtures (packages/supla_fake_cloud)

- Fixture channel array: 64 entries (`fixtures/channels.json`). Function counts: HVAC_THERMOSTAT 20; THERMOMETER 6;
  CONTROLLINGTHEROLLERSHUTTER 4; ELECTRICITYMETER 4; HEATORCOLDSOURCESWITCH 3; FLOOD_SENSOR 3; PUMPSWITCH 2;
  POWERSWITCH 2 (one hand-made); VALVEOPENCLOSE 1; LIGHTSWITCH 1 (hand-made); HUMIDITY 1 (hand-made);
  HUMIDITYANDTEMPERATURE 1 (hand-made); DEPTHSENSOR, WINDSENSOR, PRESSURESENSOR, RAINSENSOR, WEIGHTSENSOR,
  OPENINGSENSOR_DOOR, NOLIQUIDSENSOR, HOTELCARDSENSOR, ALARMARMAMENTSENSOR, MAILSENSOR, CONTAINER_LEVEL_SENSOR,
  MOTIONSENSOR, BINARYSENSOR, CONTAINER, IC_GASMETER, DIGIGLASS_HORIZONTAL: 1 each (all hand-made).
- 21 entries carry `"_handmade": true` (indices 43-62). Hand-made entries include functions the real account lacks.
  Source: `packages/supla_fake_cloud/README.md` (Fixtures section).
- Not in fixtures (by function name): IC_HEATMETER, IC_WATERMETER, THERMOSTAT (legacy), ALARM, STAIRCASE timer, and
  others. Tests that need these build `Channel` objects in code (for example `channel_list_screen_test.dart:160-265`).
- `user_icons.json`: one entry with two images; it belongs to the hand-made POWERSWITCH at channel index 63, the only
  channel with `userIconId` set. Hand-made, not recorded (`README.md`, Fixtures). The Patrol test at line 203 depends
  on this.
- `states.json` top-level keys: `states`, `devices`.
- Control routes (`lib/src/server.dart:79-82`, `README.md` table): `POST /_control/reset`, `revoke-token`, `fail`,
  `devices/{id}/offline`, `GET /_control/actions`. Patrol uses `reset` (`app_test.dart:91`), `devices/…/offline`
  (line 158), `revoke-token` (line 175), `GET /_control/actions` (line 117).
- Integration test finds channels by function, not id: `supla_cloud_rest_client_test.dart:43`
  (`firstWhere((c) => c.function == f)`). Patrol checks the stopped channel's function name (`app_test.dart:120-121`),
  not id, for the STOP test.
- Fake-cloud package tests: `packages/supla_fake_cloud/test/server_test.dart` (367 lines), `sanitiser_test.dart`
  (505 lines), `package_smoke_test.dart`.

## 5. Architecture test and Android config constraints

- `architecture_test.dart:24-27, 29-49`: forbids Flutter, `package:http` and `entry/` imports in `lib/domain` and
  `lib/use_cases`. No rule covers `lib/entry/flutter/**`. A new theme or widget file under `lib/entry/flutter/` is not
  constrained by this test. Confidence high.
- `android_config_test.dart`: checks `allowBackup`, backup and extraction rules, `INTERNET` permission, network
  security config (lines ~6-40). It does not check theme or colour resources.
- Android resources: `android/app/src/main/res/values/styles.xml` (`LaunchTheme`, `NormalTheme`, lines 4-17) and
  `values-night/styles.xml` exist. No test reads them.

## 6. Theme, colour, dark mode and goldens

- `MaterialApp` is built with `title`, `navigatorKey`, `navigatorObservers`, `home` only
  (`apps/mobile/lib/entry/config/app.dart:195-200`). No `theme`, `darkTheme` or `themeMode` is set. No `ThemeData` or
  `ColorScheme.fromSeed` exists in `lib` (grep).
- Theme-reading code in `lib`: `Theme.of(context).colorScheme.error` (`channel_tile.dart:57`,
  `thermostat_screen.dart:139`), `colorScheme.primary` and `onInverseSurface` (`history_chart.dart:22-24`),
  `textTheme.titleMedium` and `titleLarge` (`channel_list_screen.dart:103`, `sign_in_screen.dart:92`).
- Tests referencing theme: none (grep `Theme|colorScheme|textScale|TextScaler|devicePixelRatio` in `test/` returns
  only the `physicalSize` and `devicePixelRatio` lines at `channel_list_screen_test.dart:109-110`).
- No golden tests: no `matchesGoldenFile` call and no `.png` under `test/` or `patrol_test/` (grep). `pubspec.yaml`
  dev dependencies: `flutter_test`, `fake_async`, `flutter_lints`, `supla_fake_cloud`, `xml`, `patrol 4.9.0`. No
  `alchemist` or `golden_toolkit`. The prior research at
  `docs/sdd/research/2026-11-11-mobile-app-foundation/analysis/findings/fluttertest-options.md:22-27` evaluated
  Alchemist and golden_toolkit (the latter marked discontinued on pub.dev as of that research). Not adopted.
- Patrol screenshot-on-failure: not configured (`pubspec.yaml` `patrol:` block lines ~53-56 has only `app_name` and
  `package_name`). Confidence high.

## 7. Open notes: test-side status

1. **History chart x axis spans only the data.** Chart code: `history_chart.dart:83-110` (`_titles`,
   `interval = range.length.inSeconds / 4` at line 85 for lines, `barCount/4` for bars). No test references
   `HistoryChartView`, `LineChart`, `BarChart`, `FlSpot` or `fl_chart` (grep over `test/` empty). Only the summary text
   under the chart is tested (`history_screen_test.dart:171-310`). A change to axis range or labels is not caught by
   any test. Confidence high.
2. **`_channel()` duplicated.** `thermostat_screen.dart:44-49`, `meter_screen.dart:42-47`,
   `history_screen.dart:43-48` (the last reads `widget.list.channels`). Tests reach these only through the public
   widgets, so refactoring them affects no test assertion directly. Confidence high.
3. **Post-frame `onTopRoute`.** `thermostat_screen.dart:39-41`, `meter_screen.dart:37-39`, `history_screen.dart:38-40`
   (history calls `widget.list.poll.onTopRoute()`, the others call `_c.poll`). Tested by
   `thermostat_screen_test.dart:288` ("polling stays at 10 s across push and pop") and `meter_screen_test.dart:275`
   ("polling stays at 10 s") and Patrol through navigation. A change to this block is caught by those two widget tests
   only.
4. **"Total" formatting.** Literal `Total` strings: `channel_texts.dart:147, 149, 150` (`historySummary`, shared
   helper, already used by the history screen) and `meter_screen.dart:113` (`'Total cost …'`, meter screen inline).
   Tests: `history_screen_test.dart:244, 256, 266`; `meter_screen_test.dart:175, 192`; Patrol `app_test.dart:240`. No
   `Total` literal in `thermostat_screen.dart` (grep). See contradictions.

## 8. Test impact: what a layout or text change would touch

| Change | Tests and checks touched |
| --- | --- |
| Rename or reword any text in `channel_texts.dart` (`pending`, `offline`, `Not confirmed by the device`, `no target set`, `Min/Max/Latest`, `Total`, `No history for this period`, banners, `OK`/`Alarm`, `Closed`/`Open`) | Widget: `channel_list_screen_test.dart` (most value tests, ~30 asserts); `history_screen_test.dart:171-310`; `meter_screen_test.dart:130-193`; `thermostat_screen_test.dart:126-274`. Patrol: `app_test.dart:138, 177, 189, 191, 198-200, 221-225, 228-229, 240`. Sign-in strings also in `sign_in_screen_test.dart`. |
| Change the separator or word order in composite strings (`'X, target Y'`, `'Min … · Max … · Latest …'`, `'N kWh, W'`, `'Shut N %'`) | Same as above, plus Patrol regex at `app_test.dart:189, 191, 221` and `textContaining` at `:138, 194, 236`. |
| Replace `Switch` with another toggle widget (e.g. `SwitchListTile`, `Checkbox`, `FilterChip`) | `channel_list_screen_test.dart:300, 534, 598, 644, 662, 689`; Patrol `app_test.dart:99-102, 160, 164`. Also `Opacity` checks at `channel_list_screen_test.dart:501-502, 605`. |
| Replace `ListTile` or change tile structure | `channel_list_screen_test.dart:201-203, 364-366`; Patrol `app_test.dart:208-210`. Descendant-of-ListTile finders break. |
| Replace `Icon` leading or user `Image` | `channel_list_screen_test.dart:182-233, 255, 487`; Patrol `app_test.dart:207-213`. The `Image`-as-user-icon assumption (Patrol comment at line 207) would break. |
| Change `ErrorBanner` widget type (`MaterialBanner` → `SnackBar` or inline) | `channel_list_screen_test.dart:615-648` (`Key('error-banner')`); `thermostat_screen_test.dart:192-198`; `meter_screen_test.dart:243`. A change of key or widget type breaks all four screens' banner tests. |
| Change app bar title or AppBar structure | `app_test.dart:201-203` (`descendant of AppBar`); `app_test.dart:212, 226, 277` (`byTooltip('Sign out')`, `channel_list_screen.dart:70`); Patrol `app_test.dart:86` (`'Channels'`), `:177`, `:179`. |
| Move or re-key the thermostat stepper (`target-up`/`target-down`/`target-confirm`) or change `Confirm` label | `thermostat_screen_test.dart:120-122, 141-145`; Patrol `app_test.dart:141-142` (keys), `:138` (tile text). |
| Change the history range control from `ChoiceChip` to another widget, or the series control from `SegmentedButton` | `history_screen_test.dart:173-183` (`widgetWithText(ChoiceChip, …)`), `:214, 229` (`find.text('Humidity')`); Patrol `app_test.dart:227` (`find.text('7 d')`). |
| Change the thermostat or meter screen body (`ListView` → other widget) | `meter_screen_test.dart` (`find.text` mostly; less structural); Patrol `app_test.dart:239-240` (`'History'`). |
| Change the list layout (grouping, headings, scroll) | `channel_list_screen_test.dart:262-272` (vertical order via `getTopLeft`); `channel_list_screen_test.dart:109-110` (800x4000 view size so all tiles build); Patrol `scrollTo` calls (10+ sites). |
| Change navigation (bottom navigation, tabs, new route) | `app_test.dart:197-199` (tap tile → `HistoryScreen`); `meter_screen_test.dart:305-314` and `thermostat_screen_test.dart:335` (`Navigator.pop`); `app_test.dart:248, 281, 294` (`canPop`); `app_test.dart:333` (`MaterialApp.navigatorObservers`). |
| Change sign-in screen | `sign_in_screen_test.dart` (14 tests): `Paste token`, `Continue`, `Confirm and sign in`, field lookup by label (line 71); `app_test.dart:159-172` (`widgetWithText(TextField, 'Access token')`). Patrol `app_test.dart:81-86` (`$(TextField).first`, `'Continue'`, `'Confirm and sign in'`). |
| Change chart widget (`fl_chart`) or its axis | No widget or Patrol test covers the chart itself (section 7.1). Only the text summary is asserted. |
| Add dark theme or change colours | No theme tests. `channel_tile.dart:57` and `thermostat_screen.dart:139` read `colorScheme.error`; no test asserts the colour. |
| Add text scale or accessibility changes | No test uses `TextScaler`, `textScaleFactor`, `Semantics` or `semanticsLabel` (grep empty). |

Confidence: high for the finder inventory (direct reads); medium for impact, since impact depends on the refactor
chosen.

## 9. What the test suites do not cover (relevant for RQ4)

- Semantics: no `Semantics`, `semanticLabel`, `excludeFromSemantics` or `SemanticsHandle` in `lib` or `test` (grep).
  Icons such as `ChannelIcon` and `Icon(Icons.battery_full)` carry no labels (`channel_icon.dart:40`,
  `channel_tile.dart:102`).
- Tooltips: only `Sign out` (`channel_list_screen.dart:70`).
- Touch target size: no test asserts a minimum size. `channel_tile.dart:134-136` uses default `TextButton`s;
  `thermostat_screen.dart:106-118` uses `IconButton`s.
- Accessibility text scale, contrast, dark mode: none.

## 10. Prior and related test documentation

- ADR-0003 (`docs/adr/0003-test-strategy-fake-cloud-live-suite-patrol.md`): Patrol for UX, fake cloud for
  integration; no UI golden decision recorded.
- ADR-0006 (`docs/adr/0006-github-actions-ci-emulator-suite-local.md:21-30`): the Patrol suite is local-only, run with
  `just ux` before merge; "Pull requests have no automatic UX gate".
- `docs/sdd/design/sensor-history.md:260`: planned Patrol UX check for history.
- `docs/sdd/review/sensor-history.md:108`: review note that `history_screen.dart:43` copies `_channel()` and the
  post-frame block from `MeterScreen` and `ThermostatScreen`, and that "Total" formatting exists twice; "left for the
  planned ux-refresh feature".
- `justfile:35-52`: `just ux` starts the fake cloud and runs `patrol test`.

## Contradictions and open points

1. CLAUDE.md (architecture section) says `ErrorBanner` is "shared by the list and thermostat screens". Code: four
   screens use it (`channel_list_screen.dart:79`, `history_screen.dart:61`, `meter_screen.dart:60`,
   `thermostat_screen.dart:62`).
2. The review note (`docs/sdd/review/sensor-history.md:108`) says "Total formatting exists twice". Code: the history
   summary helper is in one place (`channel_texts.dart:145-150`), and the meter uses a different string,
   `'Total cost'` (`meter_screen.dart:113`). The thermostat screen has no `Total` formatting, so "duplicated across
   history, meter and thermostat" is only partly supported for Total. Confidence medium. (The review note concerns the
   history tooltip `_format` versus `historySummary`, both for history.)
3. The live suite is excluded from `just check` and does not bind to UI. No impact on a UI refresh.

## No evidence found (queries tried)

- Golden files: `grep -rn "matchesGoldenFile\|goldens\|\.png"` in `test`, `patrol_test`: none.
- Theme in tests: `grep -rn "Theme\|colorScheme\|textScale\|TextScaler"`: none beyond view size lines.
- Animation in app: `grep -rn "AnimatedContainer\|AnimationController\|Tween\|Hero\|AnimatedSwitcher"` in
  `lib/entry/flutter`: none.
- Semantics: `grep -rn "Semantics\|semanticLabel\|SemanticsHandle"` in `lib` and `test`: none.
- Chart in tests: `grep -rn "HistoryChartView\|FlSpot\|LineChart\|BarChart\|axis"` in `test`: none.
- ValueKey in tests: `grep -rn "ValueKey"` in `test`: none.

## Rejected Information

| # | Information | Source | Rejection reason | Re-include if |
| --- | --- | --- | --- | --- |
| 1 | Fake-cloud sanitiser rules and its test | `packages/supla_fake_cloud/lib/src/sanitiser.dart`, `test/sanitiser_test.dart` | Recording pipeline, not UI test coupling | Redesign requires re-recording fixtures |
| 2 | Recorder CLI behaviour | `packages/supla_fake_cloud/bin/record.dart` | Data capture, not UI | New fixture recording for a redesign |
| 3 | Live contract tests and the STOP-only safe-channel rule | `test/live/supla_cloud_live_test.dart:114`, CLAUDE.md "Safety rules" | Cloud contract, not UI | Scope includes live contract changes |
| 4 | File history store test | `test/integration/file_history_store_test.dart` | Storage, not UI | History data model changes |
| 5 | Android launcher and night styles | `android/app/src/main/res/values-night/styles.xml` | Resource detail, no test reads it | Scope includes Android window or launch theme |
| 6 | `pumpAndSettle` in sign-in screen tests (21 uses) | `test/widget/sign_in_screen_test.dart` | Timing, not visual coupling | Motion or transition changes are in scope |
| 7 | Fake-cloud `server_test.dart` and control route details | `packages/supla_fake_cloud/test/server_test.dart` | Already summarised in section 4 | Patrol control API changes |
| 8 | Real captions and ids in local fixtures | `packages/supla_fake_cloud/fixtures/*.json` | Forbidden to record | Never |
