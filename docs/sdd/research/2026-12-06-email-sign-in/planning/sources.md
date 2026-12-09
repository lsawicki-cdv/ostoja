# Research sources

Access date for external sources: 2026-12-06 or later. GitHub repos are read as raw files via
`mcp__github__get_file_contents` / `mcp__github__search_code`, pinned to a commit SHA recorded in each findings file.
No token, password, e-mail, host, captions or ids in any file.

## ostoja-signin (local)

### Directories and key files
- `apps/mobile/lib/entry/flutter/sign_in/sign_in_controller.dart`, `sign_in_screen.dart`
- `apps/mobile/lib/use_cases/decode_cloud_account.dart`, `save_access_token.dart`, `check_saved_token.dart`,
  `sign_out.dart`, `sync_channel_history.dart`
- `apps/mobile/lib/entry/adapters/supla_cloud_rest_client.dart`, `secure_access_token_store.dart`
- `apps/mobile/lib/entry/config/app.dart`, `apps/mobile/lib/main.dart`
- `apps/mobile/lib/domain/**` (CloudAccount, domain errors, ports)
- `apps/mobile/lib/entry/flutter/channels/` (`PollController`), `apps/mobile/lib/entry/flutter/ui/`
- `docs/adr/0002-mobile-app-uses-supla-cloud-rest-with-pat.md`, `0005-*.md`, `0014-token-requires-channels-rw-checked-each-session.md`
- `docs/roadmap.md`, `docs/sdd/psp.md`, `CLAUDE.md`
- Android config: `apps/mobile/android/app/src/main/` (manifest, network security config) for redirect-URI impact

## ostoja-test-safety (local)

- `packages/supla_fake_cloud/lib/src/{server,state,sanitiser,history}.dart`, `packages/supla_fake_cloud/bin/serve.dart`,
  `packages/supla_fake_cloud/test/server_test.dart`
- `apps/mobile/test/unit`, `test/widget`, `test/integration` (sign-in, app, token tests), `test/live/supla_cloud_live_test.dart`,
  `apps/mobile/patrol_test/app_test.dart`, `apps/mobile/dart_test.yaml`, `justfile`
- `docs/sdd/threats/*.md` (esp. `mobile-app-foundation.md`), `docs/sdd/design/mobile-app-foundation.md`
- `docs/sdd/research/2026-11-11-mobile-app-foundation/research.md` (K2, K4, K16, open questions)
- `docs/sdd/research/2026-11-11-mobile-app-foundation/analysis/findings/cloudrest-auth.md`, `android-findings.md`,
  `core-client-registration.md`, `ios-transport-auth.md`, `suplaext-public-docs.md`, `00-summary.md`, `98-rejected.md`, `99-verification.md`
- `~/.config/ostoja.env` exists; no live use planned, never print it

## cloud-password-grant (web)

- https://github.com/SUPLA/supla-cloud (OAuth server config, OAuth client entity and creation, token endpoint, scope
  handling, login throttling, 2FA, web front end login code)
- https://cloud.supla.org/api-docs/ (OpenAPI spec), SUPLA developer docs and wiki
- Supla forum threads on password grant / third-party apps (low confidence)

## cloud-auth-code (web)

- https://github.com/SUPLA/supla-cloud (authorize endpoint, client management API/UI, redirect URI validation,
  refresh token handling, PKCE support, changelog and issues)
- Supla docs on OAuth applications
- https://pub.dev/packages/flutter_appauth, https://pub.dev/packages/flutter_web_auth_2 and their repos (Android
  redirect scheme setup, loopback limits)
- RFC 6749, RFC 7636, RFC 8252 (reference only)

## srpc-registration (web)

- https://github.com/SUPLA/supla-core (SRPC library, protocol constants, client registration and `oauth_token`
  call ids and structs, supla-server handler)
- https://github.com/SUPLA/supla-android and https://github.com/SUPLA/supla-ios (client registration flow, token
  request, TLS/port 2016, certificate handling)
- supla-cloud code that issues the SRPC token (lifetime, scopes)
- Supla protocol docs (`suplaext` public docs referenced in M1 findings)

## cloud-multiserver-terms (web)

- https://github.com/SUPLA/supla-cloud (autodiscover / target cloud lookup by e-mail, broker routes)
- supla-android, supla-ios (server lookup from e-mail before login)
- Supla terms of use, privacy policy, API terms (cloud.supla.org / supla.org)
- Supla forum (third-party clients, 2FA, rate limits, captcha), low confidence
