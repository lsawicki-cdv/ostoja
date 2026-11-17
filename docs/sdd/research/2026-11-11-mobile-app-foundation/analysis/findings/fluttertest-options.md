# fluttertest: Flutter test strategy evidence (RQ6)

Gathered 2026-11-11. Layer: Implementation. Evidence only, no tool decisions.
Pub.dev pages gave relative dates ("N months ago") via fetch, not absolute dates; flagged "date n/a". Several
search results are vendor blogs; marked Low confidence.

## 1. Local machine facts (probed, report only)
| Probe | Result |
| --- | --- |
| `/dev/kvm` | present: `crw-rw----+ root:kvm` |
| user groups | includes `docker`; **not** `kvm` (access via ACL `+` marker is possible, unverified with an actual emulator launch) |
| on PATH | `docker` (/usr/bin/docker), `make`. **Absent:** flutter, dart, adb, emulator, sdkmanager, avdmanager, cargo, melos, just |
Implication: Flutter SDK, Android SDK/emulator and Rust toolchain all have to be installed from scratch. Confidence High (direct probe).

## 2. Flutter unit / widget / integration basics
- Docs define unit (mock external deps, no disk/screen), widget (single widget UI + interactions), integration (whole app, usually device/emulator). Trade-off table: unit = low confidence/low maintenance/quick; widget = higher/higher/quick; integration = highest/highest/slow. https://docs.flutter.dev/testing/overview (last updated 2026-05-05, Flutter 3.47). High.
- Same page: `integration_test` "can't interact with native UI such as permission dialogs, notifications, or platform views" and recommends `patrol` for those. Same URL. High.
- Page does not mention golden tests, `flutter test --machine` or how to measure coverage (checked). 
- integration_test run: `flutter test integration_test/app_test.dart` (mobile and desktop alike; prompts for a device if several). Linux desktop in CI needs an X server (`xvfb-run ... flutter test integration_test -d linux -r github`). Android section covers a real device, not an emulator specifically; warns to uninstall the app after run if the test did not. Web needs `flutter drive` + chromedriver (`-d web-server` for headless). Firebase Test Lab path: build debug APK + `app:assembleAndroidTest`. https://docs.flutter.dev/testing/integration-tests (updated 2026-09-29). High.
- Test reporting/coverage (community sources, Medium confidence): `flutter test --machine` emits JSON (used with a converter to JUnit); `flutter test --coverage` writes `lcov.info`; `--file-reporter json:<path>` suggested in a Very Good CLI issue thread, with one commenter reporting slowdown; no "expanded" reporter flag confirmed. https://verygood.ventures/blog/flutter-tests-very-good-cli/ , https://github.com/VeryGoodOpenSource/very_good_cli/issues/331 , https://medium.com/ideas-by-idean/flutter-test-reports-in-cis-current-state-of-art-8968b0c8dd4a . Verify with `flutter test --help` once SDK is installed.

## 3. Golden tests
| Package | Version / date | Status | Evidence |
| --- | --- | --- | --- |
| alchemist | 0.14.1, published ~34 days before fetch (date n/a); publisher betterment.dev (Very Good Ventures + Betterment) | active | https://pub.dev/packages/alchemist |
| golden_toolkit | 0.15.0, ~3 years old | **marked discontinued** on pub.dev | https://pub.dev/packages/golden_toolkit |
- Alchemist: "platform" goldens (readable text, vary by host OS) for local use vs "CI" goldens (Ahem font, coloured squares, platform-agnostic). Relevant to Linux dev machine plus Linux CI producing identical goldens. High.

## 4. Emulator / UX test frameworks
### integration_test (SDK package)
Official, ships with SDK, plain Dart, runs via `flutter test`. No native UI (see section 2). Hot restart/fast loop: not documented on the pages fetched.

### Patrol (LeanCode)
- patrol 4.11.0 (pub.dev, "8 days" before fetch; date n/a), Apache-2.0; Android, iOS, macOS, web. patrol_cli 4.9.0. Builds on flutter_test/integration_test; native interactions via `$.platform.mobile` (pressHome, openNotifications, pressBack etc.); permission dialogs, notifications, WebViews, device settings (e.g. Wi-Fi toggle) per https://patrol.leancode.co ; custom finders (`patrol_finders`), hot restart, DevTools extension, per-test isolation, sharding, console logs. Also ships "agent skills" for AI agents (needs Dart 3.12+). https://pub.dev/packages/patrol , https://pub.dev/packages/patrol_cli . High.
- Setup: `flutter pub global activate patrol_cli`, `patrol doctor`, `patrol` section in pubspec, native Android/iOS setup, tests in `patrol_test/`, run with `patrol test -t patrol_test/x_test.dart` (plain `flutter test` will not run them). Success run prints total/passed/failed/skipped and report path; `screenshot_on_failure` Android-only, off by default. https://patrol.leancode.co/documentation . High.
- CI: official page says "Running an Android emulator on the default GitHub Actions runner is a bad idea... slow to start and unstable (apps crash randomly)"; recommends device farms (Firebase Test Lab, emulator.wtf). https://patrol.leancode.co/ci/platforms (date n/a). High that this is the vendor stance; it contradicts the KVM-accelerated runner claim in section 6 (see Conflicts).
- Build hang workaround: pin Android test orchestrator 1.6.1 (via mirror docs, https://www.mintlify.com/leancodepl/patrol/resources/faq , Medium confidence: third-party mirror).

### Maestro
- YAML flows, framework-agnostic; works via the Semantics tree, not Dart keys. Text widgets targetable by default; icons need `semanticLabel`; on Flutter 3.19+ `Semantics(identifier:)` targets via `id`. Flutter Desktop unsupported. https://docs.maestro.dev/platform-support/flutter . High.
- Android emulator support documented for API 29, 30, 31, 33, 34 (35/36 "planned Q2 2026" - stated at fetch time, current status unverified). Android Studio emulator via Virtual Device Manager. https://docs.maestro.dev/getting-started/installing-maestro . High.
- JUnit: `maestro test --format junit --output report.xml flows/`; example workflow wraps it in `reactivecircus/android-emulator-runner@v2`, pins Maestro 2.11.0. Sources: https://docs.maestro.dev/cli/test-suites-and-reports , https://www.devicelab.dev/blog/maestro-cicd-github-actions-jenkins (vendor blog, Medium). Java requirement, licence, headless specifics not confirmed.
- Speed: one community report "about 3s per action" (anecdotal). https://forum.itsallwidgets.com/t/e2e-testing-tools-patrol-vs-maestro-vs-appium-what-do-you-use/4034 and summary search; Low confidence.
- Also noted by search: independent third-party "maestro-runner" (https://github.com/devicelab-dev/maestro-runner), not evaluated.

### Comparison against plan criteria (from sourced facts only)
| Criterion | integration_test | Patrol | Maestro |
| --- | --- | --- | --- |
| Language | Dart | Dart | YAML |
| Native dialogs | no (official docs) | yes | system-level via accessibility (Flutter side via Semantics); permission specifics not fetched |
| Setup effort | lowest | native Android/iOS setup + CLI | CLI + semantics labels |
| Headless Linux emulator | works with any adb device | vendor discourages GH-hosted emulator | needs running emulator/adb device |
| Reporting | `-r` reporters, JSON/machine | summary + report path, screenshots Android | JUnit built in |
| Hot restart loop | not documented | documented feature | n/a (black-box) |
Run times: no authoritative benchmark found; vendor posts only. Benchmark on own app.

## 5. HTTP API testing / contract / OpenAPI
- mocktail 1.0.5 (~7 months old, date n/a): mocks without codegen. https://pub.dev/packages/mocktail . High.
- http_mock_adapter 0.6.1 (~2 years old, date n/a), MIT, mocks **Dio** via DioAdapter (onGet/server.reply, delay, exact body matcher). Only applicable if client uses Dio. https://pub.dev/packages/http_mock_adapter . High. (Note staleness.)
- pact_dart 0.8.0 (~18 months, unverified uploader, ~3k downloads, partial Pact v3, FFI native lib via `dart run pact_dart:install`). Consumer-side only evidence; low adoption. https://pub.dev/packages/pact_dart . High on facts, maintenance signal Medium.
- Supla Cloud publishes interactive API docs at `/api-docs/docs.html` (e.g. https://cloud.supla.org/api-docs/docs.html); auth via personal access token or OAuth2. A downloadable OpenAPI JSON URL was **not found** by search; check the page source/network or the local `supla-cloud` repo (not done here). Medium.
- OpenAPI -> Dart generators:
  - swagger_parser 2.1.1 (date n/a): Swagger 2.0, OpenAPI 3.0/3.1/3.2; outputs Retrofit+Dio, Dio, `package:http`; serializers plain/json_serializable/freezed/dart_mappable; `--check` diff mode, `validate`. Pure Dart. https://pub.dev/packages/swagger_parser . High.
  - openapi_generator 7.0.0 (~5 months, date n/a): wraps Java OpenAPI Generator via `@Openapi()` + build_runner; **requires Java 8+**. https://pub.dev/packages/openapi_generator . High.
  - Other pure-Dart generators surfaced by search: tonik, flap, space_gen, openapi_gen (not individually verified; one comparison table is by an interested party, openapi_flutter_gen, June 2026). Low.
- Backend in docker for tests: Dart packages `testcontainers_core` 1.0.14 (unverified uploader) and `testainers` 0.4.0 exist (https://pub.dev/packages/testcontainers_core , https://pub.dev/packages/testainers). Docker Compose pattern for Flutter specifically: no source found. Local docker present. Supla Cloud docker deployment is covered by the self-hosting category, not here.

## 6. Headless Android emulator on Linux / CI
- ReactiveCircus/android-emulator-runner `@v2`: default options `-no-window -gpu swiftshader_indirect -no-snapshot -noaudio -no-boot-anim`; KVM enable step on Linux: udev rule `KERNEL=="kvm", GROUP="kvm", MODE="0666", OPTIONS+="static_node=kvm"` + `udevadm control --reload-rules` + `udevadm trigger --name-match=kvm`; AVD snapshot caching of `~/.android/avd/*` and `~/.android/adb*` keyed by API level, tests run with `-no-snapshot-save`. https://github.com/ReactiveCircus/android-emulator-runner . High.
- GitHub announced hardware-accelerated Android virtualization on GitHub-hosted Linux runners (2 vCPU+): https://github.blog/changelog/2024-04-02-github-actions-hardware-accelerated-android-virtualization-now-available/ . High. ARM Linux runners reportedly lack `/dev/kvm` (secondary sources, Low).
- Software-only fallback `-no-accel -gpu swiftshader_indirect` is slower (secondary, Medium).
- Locally: `/dev/kvm` exists; running `emulator -avd X -no-window -gpu swiftshader_indirect` would need the Android SDK installed (absent).

## 7. Monorepo tooling (Flutter + Rust)
- Dart pub workspaces: Dart >= 3.6.0; root `workspace:` list, members `resolution: workspace`; single `pubspec.lock`; globs need Dart 3.11; single resolution means shared version constraints. https://dart.dev/tools/pub/workspaces . High. Page does not mention Flutter/Melos.
- Melos 8.10.1 (verified publisher invertase.io, ~5 days before fetch; date n/a): built on pub workspaces, config under `melos:` in root pubspec, `melos exec`/`run`, filters (scope, diff), Conventional Commits versioning, GitHub Action; needs Dart >= 3.9 (globs 3.11). https://pub.dev/packages/melos . High.
- just / make for Rust+Flutter task running: no source gathered (make present locally; just absent). Gap.
- Flutter docs https://melos.invertase.dev fetch timed out.

## Conflicts and gaps
- Conflict: android-emulator-runner and GitHub changelog present KVM-accelerated emulators on hosted Linux as supported; Patrol's docs call it unstable. Both are vendor positions; no neutral benchmark found.
- Gaps: absolute publish dates; Maestro Java/licence/headless details; `flutter test` hot-reload watch loop (no first-party "watch mode" source found); just/cargo-make; Supla OpenAPI spec URL; what official Supla apps test (belongs to local categories); AI-agent usability: only Patrol "agent skills" and Melos "AI agent skills" mentions, plus JSON/JUnit machine-readable outputs.

## Rejected Information
| # | Information | Source | Rejection Reason | Re-include If |
| --- | --- | --- | --- | --- |
| 1 | Redroid / Docker-based Android without KVM | codersera.com blog, search summary | Vendor/blog, host has KVM | KVM unavailable on CI runner |
| 2 | Cloud device farms (Firebase Test Lab, emulator.wtf, BrowserStack) pricing | patrol.leancode.co | Out of scope (tool/cost decision) | CI strategy evaluated |
| 3 | Appium, Detox, other E2E tools | search results | Not in plan's named tools, no primary source | Broader tool survey wanted |
| 4 | Allure reports / Very Good CLI | verygood.ventures | Tooling choice, not evidence of need | Reporting evaluation |

## Actor Relevance
No actors defined
