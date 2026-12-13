# Research Sources

Cloud root: `/home/lsawicki/Projects/CDV/supla/supla-cloud/` (read-only). Ostoja root: `/home/lsawicki/Projects/CDV/ostoja/`.

## Codebase Sources

### Backend (supla-cloud) - verified to exist
- `src/Controller/Api/`: AccessIDController, ChannelController, ChannelGroupController, ChannelMeasurementLogsController,
  ClientAppController, DirectLinkController, EnumController, IntegrationsController, IODeviceController,
  LocationController, MqttSettingsController, NotificationController, OAuthController, ReactionController,
  RestController, ScenesController, ScheduleController, ServerController, StateWebhookController, TokenController,
  UserController, UserIconController
- `src/Controller/ExecuteDirectLinkController.php`, `src/Controller/OAuth/`, `src/Controller/DefaultController.php`
- `src/Auth/`, `src/EventListener/`, `src/Entity/`, `src/Enums/`, `src/Serialization/`
- `config/routes.yaml`, `config/routes/`, `config/supla-api-docs.yaml`, `config/packages/nelmio_cors.yaml`,
  `config/packages/security.yaml`, `config/packages/fos_oauth_server.yaml`, `config/packages/fos_rest.yaml`,
  `config/packages/supla.yaml`, `config/services.yaml`
- `docs/`, `release.Dockerfile`, `docker-compose.yml`, `compose.override.yaml`, `tests/` (API tests show request shapes)

### Frontend (supla-cloud/frontend/src)
- API modules: `api/{access-ids,channel-groups,channels,client-apps,devices,direct-links,locations,notifications,reactions,scenes,schedules,subdevices,users}-api.js`, `api/api.js`
- Feature dirs: access-ids, account, activity, channel-groups, channels, client-apps, devices, direct-links, home,
  locations, login, notifications, register, scenes, schedules, router, stores

### Other checkouts
- `/home/lsawicki/Projects/CDV/supla/supla-android/app/src/main/java/org/supla/android/features/` (about, channellist,
  grouplist, scenelist, measurementsdownload, notificationslog, deleteaccountweb, createaccountweb, locationreorder,
  captionchangedialog, ...) and `shared-core`
- `/home/lsawicki/Projects/CDV/supla/supla-ios/`
- `/home/lsawicki/Projects/CDV/supla/supla-core/` (`supla-server`, `supla-scheduler`, `supla-common`; `how-protocol-works.md`)

### Ostoja
- `apps/mobile/lib/` (dart:io sites: `entry/adapters/http_errors.dart`, `entry/adapters/file_history_store.dart`,
  `entry/adapters/srpc/supla_srpc_client.dart`; also `entry/config/`, `main.dart`)
- `apps/mobile/pubspec.yaml`, `pubspec.yaml` (workspace), `pubspec.lock`, `.flutter-version`
- `packages/supla_fake_cloud/` (behaviour already recorded for the cloud)

## Documentation Sources
- ADRs (priority): `docs/adr/0002`, `0009`, `0014`, `0015`, `0016`, `0018`, `0019`, `0020`, `0021`
- `docs/roadmap.md`, `docs/m3-next-features.md`, `docs/sdd/psp.md`
- Earlier research (reuse, do not regather): `docs/sdd/research/2026-12-06-email-sign-in/`,
  `2026-12-06-scenes-groups-schedules/`, `2026-12-10-live-updates/`, `2026-11-30-control-breadth/`
- `supla-cloud/Development.md`, `README.md`, `AGENTS.md`

## Configuration Sources
- `apps/mobile/pubspec.yaml`, root `pubspec.yaml`, `justfile`
- `~/.config/ostoja.env` (live probe token; read only by category 6, never printed)
- `supla-cloud/config/packages/*.yaml`, `supla-cloud/composer.json`, `frontend/package.json`, `frontend/vite.config.js`

## External Sources (web; categories 7 and 8)
- Supla API docs and Swagger (cloud's own `config/supla-api-docs.yaml` as local cross-check); https://github.com/SUPLA/supla-cloud/wiki
- Supla forum: https://forum.supla.org/ (lower evidence)
- Flutter web docs: https://docs.flutter.dev/platform-integration/web
- pub.dev pages: fl_chart, flutter_secure_storage (and `_web`), http, path_provider
- MDN CORS reference (for preflight semantics)

## Live Sources (category 6 only)
- The account's cloud: GET and OPTIONS only on `/api/3/*` and OPTIONS only on `/api/webapp-auth`. No POST/PUT/PATCH/DELETE.
