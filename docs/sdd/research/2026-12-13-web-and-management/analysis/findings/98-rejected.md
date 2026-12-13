# Rejected information

Research question: see `planning/research-brief.md`. Scope: the web UI's feature inventory, endpoints and scopes,
CORS, Flutter web readiness and token scopes; not design decisions, M8/M9 beyond CORS options, or iOS build details.
Deduplicated from the eight findings files.

## Out of scope (different module or component)

| # | Information | Source | Why rejected | Re-include if |
| --- | --- | --- | --- | --- |
| 1 | Scheduler execution engine and relay to devices | `supla-core` (`inv-automation` R2, `auth-scopes` R7) | Only the cloud side is in scope | M8 or a scheduler design is in scope |
| 2 | Multi-cloud target registration and removal | `AuthorizeOAuthController.php:211-296` | Federation belongs to M8/M9 | Self-hosted cloud is in scope |
| 3 | Android widgets, Android Auto, NFC, PIN lock, profiles; Z-Wave, calibration tools, digiglass | `supla-android`, `supla-ios` features | Phone-local or device-specific, not cloud management | App parity (M7) is researched |
| 4 | Wi-Fi add wizard talking to a device in setup mode | `EspService.kt` | Not a cloud API; not web-capable | Device onboarding is in scope |
| 5 | Hosting, CDN and HSTS for a web deployment; `fetch_client` | pub.dev pages | Deployment and client choice are design | The web build is designed |

## Out of scope (different information layer)

| # | Information | Source | Why rejected | Re-include if |
| --- | --- | --- | --- | --- |
| 6 | Per-function channel config editors (about 80), device settings tabs, thermostat params | `frontend/src/channels/params/`, `devices/details/` | UI detail carried through the generic `config` field | A settings editor is designed |
| 7 | CSV export layout, unlock e-mail content, pairing UX, virtual channel schemas | `inv-devices-channels` R1, R5-R7 | Format or UX detail, not inventory | That feature is designed |
| 8 | Deprecated endpoints below API 2.4 (`next-run-dates`, temperature-log routes) | `ScheduleController.php:270-283`, `ChannelMeasurementLogsController.php:353-412` | Ostoja uses API 3 | Older API support is needed |
| 9 | Rate-limit values, OAuth-client count limit, event listeners of the OAuth flow | `supla.yaml:49-53`, `OAuthController.php:92` | Deployment values or option D only | A PAT design hits rate limits, or OAuth is chosen |
| 10 | Registration, resend, confirm, forgotten-password and consent flows | `UserController.php:364-604` | Onboarding, covered by the e-mail sign-in research | Sign-up or recovery in the app is in scope |
| 11 | Alexa and Google Home per-channel toggles; OCR, OpenWeather and energy-price data sources | `IntegrationsController.php:99-189`, `channel-params-integrations-settings.vue` | Channel config or data sources, not account management | Voice assistants or data sources are in scope |
| 12 | Security headers in `.htaccess`; `^/direct/` CORS rule | `public/.htaccess:27-31`, `nelmio_cors.yaml:15-19` | Not about the app's API calls | Embedding or browser direct-link execution is in scope |

## Insufficient evidence

| # | Information | Source | Why rejected | Re-include if |
| --- | --- | --- | --- | --- |
| 13 | Release years for v26.x | fetch tool inference from version numbers | Not shown on the page | A release date matters |
