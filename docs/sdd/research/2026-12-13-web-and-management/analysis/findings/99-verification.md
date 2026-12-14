# Cross-source verification

Each finding is checked against a second category or a second kind of source (code against live probe, cloud code
against Ostoja code or docs). The coordinator re-read the code for V5, V6, V7 and C1.

## Verified findings

| # | Finding | Sources that agree | Confidence |
| --- | --- | --- | --- |
| V1 | The cloud refuses CORS for any origin other than Supla's own web hosts; a browser build cannot call it directly | `cors-live` code (`nelmio_cors.yaml:2-14`, `.env:19-21`) and live probe on two hosts; `flutter-web` §3 (preflight on `Authorization`); `mobile-gap-and-docs` (no public CORS statement) | High |
| V2 | PATs never expire, carry at most 24 scopes, cannot be edited, and never get `ROLE_WEBAPP` | `auth-scopes` §4.2 (`AccessToken.php:98-99`, `SuplaOAuth2.php:114-121`); `inv-account-integrations` scope mapping; ADR-0016 K8 | High in code; runtime not probed |
| V3 | PAT management, OAuth apps, sessions and logout are webapp-only | `auth-scopes` §3 and `inv-account-integrations` §2 (both `OAuthController.php:67-236`); matches today's sign-in flow (ADR-0015) | High |
| V4 | The only webapp-only actions outside OAuth are the device configuration-mode password and opening a manually closed or flooded valve | `auth-scopes` §3, `inv-devices-channels` §4 (`IODeviceController.php:398`, `OpenActionExecutor.php:50-64`); CLAUDE.md valve 409 fact | High |
| V5 | `PUT /accessids/{id}` checks only ownership, no scope; any authenticated token of the account can change an access ID (password, locations, client apps) | `auth-scopes` §6.1, `inv-organisation` §4; coordinator read `AccessIDController.php:216-218` and the `^/api` `IS_AUTHENTICATED_FULLY` rule in `security.yaml` | High in code; not probed (a write) |
| V6 | `PATCH /api/confirm-device-unlock/{device}` is public; the credential is the e-mailed unlock code | `inv-devices-channels` §4.1; coordinator read `security.yaml` access_control (`confirm` prefix in the public list, no end anchor) and `IODeviceController.php:513-516` | High; the same pattern as `account-deletion` and `forgotten-password`, so by design (declarative) |
| V7 | `GET /notifications` and `GET /settings/mqtt-broker` need any authenticated token, no scope | `inv-organisation` row, `inv-account-integrations` row; coordinator read `NotificationController.php:199-203` | High in code |
| V8 | Scene and group create/edit/delete need `scenes_rw` / `channelgroups_rw`, missing from the app's ten scopes; schedules and reactions are covered | `inv-automation` §4, `auth-scopes` §2; Ostoja `use_cases/save_access_token.dart:5-16` and CLAUDE.md scope list | High |
| V9 | The ten scopes already allow deleting channels and whole measurement histories (`channels_rw`) | `auth-scopes` §5 option A, `inv-devices-channels` rows 46-50 | High |
| V10 | Device delete, factory reset and restart need `iodevices_rw`, which the app does not hold | `auth-scopes` §2, `inv-devices-channels` §4.4 | High in code |
| V11 | Official mobile apps have no REST management; their management (captions, function, registration window, calibration) is over SRPC | `mobile-gap-and-docs` §1 (`SuplaCloudService.kt:54`, `SuplaClient.java`); REST equivalents exist for captions (`PUT` channels, groups, scenes, locations, per the inventories) | High for REST; medium for SRPC completeness |
| V12 | `dart:io` is confined to `entry/adapters/` and `main.dart`; SRPC has no browser path | `flutter-web` §2 (grep); `architecture_test.dart` rule in CLAUDE.md; `cors-live` (raw TLS not CORS-solvable) | High |
| V13 | Web-token lifetime 1200-1320 s, no refresh; lock after three wrong passwords for 1200 s | `auth-scopes` §4.1 (`supla.yaml:23,56-57`, `SuplaOAuth2.php:82,123-125`); CLAUDE.md Supla Cloud facts | High |
| V14 | Full-replace PUTs (scene operations, location, client app, direct link, schedule) reset omitted fields | `inv-automation` §3, `inv-organisation` §3; CLAUDE.md fact for `PUT /schedules/{id}` | High |

## Contradictions

| # | Claim | Contradicting source | Resolution |
| --- | --- | --- | --- |
| C1 | `auth-scopes` §6.4: ADR-0018's status "superseded by ADR-0020" is wrong because ADR-0020 is about SRPC | ADR-0020 line 9 and 25 ("ADR-0018 decided the app's API, its ten-scope personal access token...", "Carried forward from ADR-0018 unchanged"); ADR-0021 line 9 ("ADR-0020 (which superseded ADR-0018)"); set in commit 72cf584 | The gatherer is wrong. The token rule passed 0018 → 0020 → 0021. The current token decision is ADR-0021, so a scope change supersedes ADR-0021, not ADR-0018. CLAUDE.md still names ADR-0018 for the scope list; that wording is stale but the content holds. |
| C2 | API docs: measurement-log `limit` 1-5000 | Code allows 10000 (`ChannelMeasurementLogsController.php:59,170`); Ostoja's fake cloud and CLAUDE.md use 10000 | Code wins. |
| C3 | `inv-organisation` §2 cites `OAuthScope.php:145-170` and `:101-118` for lists | `auth-scopes` cites `:136-165` and `:117-134` for the same lists | Line-number drift between gatherers; the content agrees. Use `auth-scopes`' numbers. |
| C4 | The local OpenAPI file lists 28 paths | Controllers have scenes, reactions, notifications, personal tokens | The file is v2.3.0 and stale; controllers are the source. |

## Missing information

- Runtime check of PAT facts: one read-only `GET /api/3/token-info` (scope expansion, `expiresAt` 0).
- `expiresAt` storage for PATs (NULL or 0), which decides whether a password change deletes PATs.
- Production CORS regex beyond the tested origins.
- `flutter build web` and `--wasm` results.
- Wiki "OAuth scopes" page body.
- Whether supla-cloud offers SRPC over WebSocket (not seen; the flutter-web gatherer did not check).

## Declarative conclusions

| # | Claim | Speaker | Supporting evidence | Corroborated by | Verdict |
| --- | --- | --- | --- | --- | --- |
| 1 | The unlock-confirm route is public on purpose | inv-devices-channels | public list holds `account-deletion`, `forgotten-password`, `confirm`; the handler checks the e-mailed code | Same pattern for account confirmation (`UserController.php:490-499`) | Partially supported |
| 2 | `flutter_secure_storage` on web is obfuscation, not a keystore | flutter-web | pub.dev: key kept in LocalStorage next to the ciphertext | None independent | Partially supported |
| 3 | Effort and risk per feature (mobile-gap table) | mobile-gap-and-docs | Endpoint shapes and destructive effects from the inventories | Inventories agree on destructive effects | Partially supported (assessment, not measurement) |
