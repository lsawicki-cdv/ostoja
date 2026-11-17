# iOS test setup and CI (category ios-app, RQ6 input)

Repo root: `/home/lsawicki/Projects/CDV/supla/supla-ios`. Paths relative to root, with line numbers.
Scope: what the iOS app tests today and how it runs them. No test was executed (no Xcode or simulator on the
analysis machine; not probed).

## 1. Test targets and frameworks

| Item | Evidence |
| --- | --- |
| One unit-test target `SUPLATests` (productType `unit-test`) | `SUPLA.xcodeproj/project.pbxproj:8305` |
| No UI-test target (no `XCUIApplication` use, no `*UITests*` target or folder) | `SUPLA.xcodeproj/project.pbxproj:8266-8330`; grep for `XCUIApplication` and `UITests` returned no targets |
| Scheme runs only `SUPLATests` as testable | `SUPLA.xcodeproj/xcshareddata/xcschemes/SUPLA.xcscheme:39-48` |
| No `.xctestplan` file | `find . -name "*.xctestplan"` returned nothing |
| Test pod `RxTest` in the test target only | `Podfile:21-24` (`target 'SUPLATests'`, `pod 'RxTest'`) |
| Test base classes: `CompletableTestCase`, `ObservableTestCase`, `SingleTestCase<R>`, `ViewModelTest`, `UseCaseTest` | `SUPLATests/Tools/Core/CompletableTestCase.swift:24`, `ObservableTestCase.swift:195`, `SingleTestCase.swift:262`; `SUPLATests/Tools/Core/ViewModelTest.swift`, `UseCaseTest.swift` |
| Mock helpers: `FunctionMock`, `MockReturns<T>` | `SUPLATests/Tools/Core/FunctionMock.swift:81`, `MockReturns.swift:129` |

## 2. Size of the suite

| Measure | Value | How counted |
| --- | --- | --- |
| Test functions (`func test...`) under `SUPLATests/Tests` | 807 | `grep -rho "func test[A-Za-z0-9_]*" SUPLATests/Tests \| wc -l` |
| Files that contain at least one `func test` | 121 | `grep -rln "func test" SUPLATests/Tests` |
| Source files under `SUPLATests` (swift + m) | 228 | `find SUPLATests -name "*.swift" -o -name "*.m"` (includes mocks and tools) |
| Mock files under `SUPLATests/Mocks` | about 90 (largest groups: `Repositories` 21, `UseCase` 16, `Entity` 11, `Model/SuplaClient` 5) | directory listing |

Test areas (directory names under `SUPLATests/Tests`):

- `UseCase/` (Channel 16, ChannelBase 3, ChannelConfig 2, ChannelRelation 3, Client 9, Group 6, List 5,
  Profile 5, Scene 2, Thermostat 1, Icon 2, Location 1, Lock 1, Detail 1, App 1, AddWizard 2, Channel/ValueProvider 11, Channel/LogDownload 1)
- `Features/` (AddWizard, AppSettings, ChannelList, Details/* for Gpm, Switch, Thermometer, Thermostat,
  Window variants, GroupList, LockScreen, PinSetup, RateApp, SceneList, Status, UpdateToken, AccountRemoval)
- `Model/` (SuplaClient 3 plus ChannelConfig and Thermostat subfolders, Chart 2, CoreData 1, AppSettings 1, SuplaApp 2)
- `Core/` (Infrastructure, Navigation, Networking, Networking/Esp)
- `Other/` (Keychain, digiglass, formatter, calibration wheel, thermostat calendar and schedule, NSData encryption)

## 3. What is tested at the network boundary

| Item | Evidence |
| --- | --- |
| REST client is tested with a mocked `RequestHelper`, `SuplaCloudConfigHolder` mock; covers history fetch and "token missing" error | `SUPLATests/Tests/Core/Networking/SuplaCloudServiceTests.swift:25-29`, `:52` (`test_shoulGetInitialMeasurements`), `:72` (`test_shoulGetErrorWhenTokenMissing`), `:89`; 8 `func test` in that file |
| ESP (device Wi-Fi setup) HTML parser tested | `SUPLATests/Tests/Core/Networking/Esp/EspHtmlParserTests.swift` |
| SRPC client wrapper: model tests for channel config, device config, weekly schedule program | `SUPLATests/Tests/Model/SuplaClient/SuplaChannelConfigTests.swift`, `SuplaDeviceConfigTests.swift`, `SuplaWeeklyScheduleProgramTests.swift` |
| SRPC session (`SASuplaClient`) itself: no test found that opens a socket or runs the SRPC state machine | grep for `supla_client_connect` in `SUPLATests` returned no matches (not re-verified beyond that grep) |
| Single-call SRPC (`SingleCallImpl`) is replaced by `SingleCallMock` in tests | `SUPLATests/Mocks/SingleCallMock.swift` |
| Push-token update logic tested with mocks (`GlobalSettingsMock` push-token fields) | `SUPLATests/Tests/Features/UpdateToken/UpdateTokenTaskTests.swift:55-74`; `SUPLATests/Mocks/GlobalSettingsMock.swift:58-69` |

Implication for the Flutter client plan: the iOS suite mocks at the boundary (repositories, `SingleCall`,
`RequestHelper`, `SuplaClientProvider`). No recorded-fixture or live-server test is present in this repo.

## 4. Test-aware production code

| Item | Evidence |
| --- | --- |
| Token wait loop shortens to 1 round when the process runs under XCTest (`XCTestConfigurationFilePath`) | `SUPLA/Core/Networking/SuplaCloud/SuplaCloudConfigHolder.swift:64` |
| Scene delegate has branches that read `XCTestConfigurationFilePath` | `SUPLA/SceneDelegate.swift:116-117` and `:160` (branches reading `XCTestConfigurationFilePath`; the one at :160 is inside `#if DEBUG`) |
| Mock singletons are registered through the DI container in tests (`SuplaClientProviderMock`, `SuplaAppProviderMock`) | `SUPLATests/Mocks/SuplaClientProviderMock.swift`, `SUPLATests/Mocks/SuplaAppProviderMock.swift` |

## 5. CI and automation

| Item | Evidence | Note |
| --- | --- | --- |
| Post-clone script (`ci_post_clone.sh` name, Xcode Cloud convention): install CocoaPods via Homebrew, run `pod install` | `ci_scripts/ci_post_clone.sh:3-7` | Installs dependencies only. No test or build step in the repo |
| `.github/` contains only issue and PR templates. No workflow files | `.github/PULL_REQUEST_TEMPLATE.md`, `.github/ISSUE_TEMPLATE/*.md` | No GitHub Actions test run |
| Legacy Travis file `._travis.yml` (a macOS AppleDouble file at the repo root) sets `osx_image: xcode12`, scheme `SUPLA`, simulator `iOS 14.0`, `iPhone 11` | `._travis.yml:1-5` | Stale. Platform floor is now iOS 15.6 (`Podfile:1`), widgets need iOS 17 and iOS 18. Treat as not maintained |
| No SwiftLint or SwiftFormat configuration | `find . -name ".swiftlint.yml" -o -name ".swiftformat"` returned nothing | No lint gate |
| No coverage configuration in the scheme | `SUPLA.xcodeproj/xcshareddata/xcschemes/SUPLA.xcscheme` (no `codeCoverageEnabled` check performed beyond scheme read) | Not confirmed |
| No pre-commit hooks in this repo | repo root listing | Not confirmed beyond listing |

## 6. How tests would run (from repo facts only)

- Build and test with Xcode on macOS using the `SUPLA` scheme, which includes `SUPLATests` (`SUPLA.xcscheme:39-48`).
- Pods must be installed first (`Podfile` target `SUPLATests` with `RxTest`; `ci_scripts/ci_post_clone.sh`).
- The prebuilt `SharedCore.xcframework` and `LibSuplaClient.xcframework` are linked; their simulator slices
  are `ios-arm64_x86_64-simulator` (`SharedCore.xcframework/`, `LibSuplaClient.xcframework/`). This means the
  test run depends on a macOS host and the simulator slice; Linux cannot run the suite.
- No command-line test runner script exists in the repo. The exact `xcodebuild` invocation was not verified.

## 7. Gaps

- Not run: the suite's pass or fail state and run time were not measured. Not possible on this Linux machine.
- Coverage numbers: not available (no coverage report in repo).
- The number of `func test` may include helper functions named `test...` in mocks. Counted under `Tests` only.
- No evidence of flaky-test handling (retry, skips). The scheme has the `SUPLATests` testable with `skipped = "NO"` only.

## 8. Declarative Conclusions

| # | Claim | Speaker | Timestamp | Supporting Reasons (quoted) | Unsupported? |
| --- | --- | --- | --- | --- | --- |
| 1 | `._travis.yml` describes the CI: `osx_image: xcode12`, `xcode_destination: platform=iOS Simulator,OS=14.0,name=iPhone 11` (`._travis.yml:1-5`) | Legacy CI config (no author) | n/a | Contradicted as current config. `Podfile:1` requires `platform :ios, '15.6'`; widgets use `@available(iOS 17.0)` and `iOS 18.0` (`SUPLAWidgets/SUPLAWidgetsBundle.swift:26-33`). No Travis run is configured in the repo | Yes (stale; not current CI) |
| 2 | `ci_post_clone.sh` "Install dependencies you manage with CocoaPods" (`ci_scripts/ci_post_clone.sh:6-7`) | Script comment (no author) | n/a | The comment is accurate for what the script does. It does not claim tests run. Recorded because a reader could infer that CI runs tests | No (accurate, but no test step follows) |

## Rejected Information

| # | Information | Source | Rejection Reason | Re-include If |
| --- | --- | --- | --- | --- |
| 1 | Individual test-case names and assertions (e.g. channel thermostat, roller shutter, rgb tests) | `SUPLATests/Tests/**` | Detail below the level needed for the test-strategy comparison; the counts and boundary mocks suffice | Scope includes mapping iOS test cases to a Flutter test pyramid |
| 2 | Mock implementation details (e.g. `GlobalSettingsMock` property layout) | `SUPLATests/Mocks/GlobalSettingsMock.swift` | Mock internals, not a test-strategy fact | Scope includes building a test-double layer for Flutter |
| 3 | Xcode project internals: build settings, code signing, bundle IDs | `SUPLA.xcodeproj/project.pbxproj:10540-10740` | Build configuration, not test setup | Scope includes CI build pipeline design |
| 4 | Localisation count (18 `.lproj`) | repo root | Feature-level localisation is in the inventory file | Scope includes localisation testing |
| 5 | `SUPLATests/Tests/Other/NSDataEncryptionTest.m` and digiglass tests | `SUPLATests/Tests/Other/` | Device-specific or legacy helper tests, not relevant to a Flutter client | Scope includes crypto or device-specific test parity |
| 6 | Licence and contribution documents | `LICENSE`, `CONTRIBUTING.md`, `SECURITY.md`, `CODE_OF_CONDUCT.md` | Out of scope (licence analysis is out of scope per plan) | Scope includes licence or contribution policy |

## Actor Relevance

No actors defined. The research plan's Actors section names only the engineer and the Supla ecosystem roles
(mobile client, Supla Cloud, device/gateway); the plan states that no per-actor sections are needed.
