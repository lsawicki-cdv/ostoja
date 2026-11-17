# Research Sources

Root of local repos: `/home/lsawicki/Projects/CDV/supla`. Paths below are relative to it unless absolute.

## android-app
- `supla-android/README.md`, `supla-android/Development.md`, `supla-android/app/build.gradle.kts`, `supla-android/gradle/` (version catalog)
- `supla-android/app/src/main/java/org/supla/android/features/` (feature dirs)
- `supla-android/app/src/main/java/org/supla/android/{widget,automotive,lib,data,usecases}/`
- `supla-android/app/src/main/AndroidManifest.xml`, `supla-android/app/src/main/res/values*/`
- `supla-android/shared-core/src/`
- `supla-android/app/src/test/`, `supla-android/app/src/internaltest/`

## ios-app
- `supla-ios/README.md`, `supla-ios/Podfile`
- `supla-ios/SUPLA/Features/`, `supla-ios/SUPLA/CarPlay/`, `supla-ios/SUPLA/Controls/`, `supla-ios/SUPLA/Core/`, `supla-ios/SUPLA/Repositories/`
- `supla-ios/SUPLAWidgets/`, `supla-ios/SUPLA/Info.plist`, `supla-ios/SUPLATests/`, `supla-ios/ci_scripts/`

## cloud-rest
- `supla-cloud/README.md`, `AGENTS.md`, `Development.md`, `docs/agents/domain.md`, `docs/agents/issue-tracker.md`
- `supla-cloud/config/supla-api-docs.yaml` (OpenAPI 3.0.0, v2.3.0)
- `supla-cloud/src/Controller/Api/*.php`, `supla-cloud/src/Controller/OAuth/`
- `supla-cloud/src/Auth/` (OAuthScope.php, SuplaAccessTokenManager.php, SuplaOAuth2.php, AutodiscoverPublicClientStub.php)
- `supla-cloud/docker-compose.yml`, `compose.override.yaml`, `release.Dockerfile`, `config/`, `composer.json`
- `supla-cloud/tests/Integration/`, `tests/Controller/`, `phpunit.dist.xml`

## core-protocol
- `supla-core/how-protocol-works.md`, `supla-core/README.md`
- `supla-core/supla-common/{proto.h,proto.c,srpc.h,srpc.c,supla-socket.c}`
- `supla-core/supla-client/src/`, `supla-core/supla-console-client/`
- `supla-core/supla-server/src/{client,device,conn,srpc,push,mqtt,http,ipc,scene,schedule,amazon,google}/`, `cfg.c`
- `supla-core/supla-scheduler/`, `supla-core/sql/`, `supla-core/supla-dev/`, `supla-core/test/`
- `supla-*/LICENSE` for all four repos

## supla-external
- https://github.com/SUPLA/supla-docker
- https://github.com/SUPLA/supla-cloud , https://github.com/SUPLA/supla-core , https://github.com/SUPLA/supla-device
- https://svr1.supla.org/api-docs/docs.html
- https://forum.supla.org
- https://www.supla.org

## mill
- https://www.home-assistant.io/integrations/mill/
- https://github.com/Danielhiversen/pymill , https://github.com/Danielhiversen/home_assistant_mill , https://github.com/Danielhiversen/mill_local
- Mill official developer/API pages (search: "Mill Norway API documentation")
- openHAB / Homebridge Mill integrations (search)

## flutter-testing
- https://docs.flutter.dev/testing/overview , https://docs.flutter.dev/testing/integration-tests
- https://pub.dev/packages/patrol , https://patrol.leancode.co
- https://maestro.mobile.dev
- https://pub.dev/packages/integration_test , https://pub.dev/packages/alchemist , https://pub.dev/packages/golden_toolkit , https://pub.dev/packages/mocktail
- https://github.com/reactivecircus/android-emulator-runner
- Local machine probes (report only): `/dev/kvm`, `flutter`, `adb`, `emulator`, `docker` on PATH

## auraton-supla
- https://auraton.pl (search "Auraton Smart")
- https://forum.supla.org (Auraton threads)
- https://www.supla.org (device catalogue)
- Local: `grep -ril auraton /home/lsawicki/Projects/CDV/supla` (excluding vendor, node_modules)

## Project context (read by all gatherers)
- `/home/lsawicki/Projects/CDV/ostoja/docs/sdd/psp.md` (tier L1), `docs/sdd/pipeline-review.md`
- No ADRs or earlier research exist in the Ostoja repo (only this task under `docs/sdd/research/`).
