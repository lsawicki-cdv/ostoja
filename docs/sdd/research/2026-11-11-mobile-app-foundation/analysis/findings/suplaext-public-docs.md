# suplaext: public Supla docs, supla-docker, API, OAuth, realtime, push, apps

Category: supla-external. Accessed 2026-11-11 (WebFetch/WebSearch and `curl` of raw GitHub and the GitHub REST API).
Answers RQ2 (partly), RQ3. Evidence only; no decisions.
Limits: forum.supla.org returned HTTP 403 to WebFetch and to curl with a browser User-Agent. Forum content below comes
only from WebSearch result summaries and is labelled lower confidence (L). The GitHub wiki "Integrations" page,
fetched via raw.githubusercontent.com, is the best source for OAuth.

## 1. Official self-hosting: supla-docker

Sources: https://github.com/SUPLA/supla-docker (README, `docker-compose.yml`, `docker-compose.standalone.yml`,
`.env.default`, default branch `master`, last push 2026-11-04 per `api.github.com/repos/SUPLA/supla-docker`).
Confidence: High (official repo, fetched today).

- Requirements per README: Docker CE 24+ with `docker-compose-plugin`, and Git. The README states no Supla release version
  and links to the latest release.
- Install per README: clone the repo, run `./supla.sh` once to generate a sample config, edit `.env`, run `./supla.sh start`.
  Create a user with `./supla.sh console supla:user:create`. Upgrade with `git pull` then `./supla.sh upgrade`.
  The search summary also names `create-confirmed-user` (L, not verified in the README).
- Compose files: `docker-compose.yml` (base), `docker-compose.standalone.yml` (publishes `${PORT_HTTP}:80` and
  `${PORT_HTTPS}:443` on supla-cloud), `docker-compose.proxy.yml` (behind an Nginx Proxy Manager on external network `webproxy`).
- Services in `docker-compose.yml` (raw file fetched today):

| Service | Image | Ports | Notes |
| --- | --- | --- | --- |
| supla-cloud | `supla/supla-cloud:${SUPLA_CLOUD_VERSION:-latest}` | none in base (80/443 added by standalone file) | Mounts `./ssl/cloud` at `/etc/apache2/ssl`, `cloud-local` and `cloud-logs` volumes, and a shared socket volume |
| supla-db | `${DATABASE_IMAGE}` (default `mariadb:12.2.2`) | none | `MYSQL_DATABASE=supla`, `MYSQL_USER=supla` |
| supla-server | `supla/supla-server:${SUPLA_SERVER_VERSION:-latest}` | **2015:2015 and 2016:2016** | Mounts `./ssl/server` at `/etc/supla-server/ssl` and the shared socket volume `supla-server-socket` at `/var/run/supla` |

- `.env.default` variables: `SUPLA_HOST_ADDRESS` (default `cloud.supla.org`; set to your own domain/IP), `MAILER_DSN`
  (default `null://null`), `SUPLA_MAILER_FROM`, `VOLUME_DATA`, `PORT_HTTP`, `PORT_HTTPS`, `DATABASE_PASSWORD` and `APP_SECRET`
  (placeholders that must be changed before first launch), `DATABASE_IMAGE`, `DATABASE_VERSION`, `DOCKER_NETWORK_NAME`,
  `COMPOSE_PROJECT_NAME`, `COMPOSE_FILE`. The file has no MQTT, push or autodiscover variables
  (URL: https://raw.githubusercontent.com/SUPLA/supla-docker/master/.env.default). The file header points to a wiki "Environment variables" page.
- SSL: self-signed certificate generated on first launch; own certificate goes in `ssl/cloud/server.{key,crt}`.
- Not in the compose file: no scheduler container, no MQTT broker container, no push/Firebase service. This is what the compose file shows
  (High); whether supla-cloud/supla-server images embed a scheduler or broker is not stated in the docs read (gap, see core-protocol and cloudrest findings).
- Release history of supla-cloud (https://github.com/SUPLA/supla-cloud/releases, fetched via GitHub API): CalVer; latest v26.05.01
  (2026-05-27), v26.05 (2026-05-13, Symfony 5 upgrade, PHP 8.4 ready), v26.03 (2026-03-28), v26.02 (2026-02-20), v25.12.x.
  The supla-cloud README (https://github.com/SUPLA/supla-cloud) states the production deployment is via supla-docker and releases use CalVer `0Y.0M[.MICRO]`.
  Licence of supla-cloud: GNU GPL v2 (https://raw.githubusercontent.com/SUPLA/supla-cloud/master/LICENSE, header "GNU GENERAL PUBLIC LICENSE Version 2, June 1991").
- Download page lists supla-cloud, supla-core, supla-docker, supla-android, supla-ios and supla-device (Arduino library) as the open-source set:
  https://www.supla.org/download (accessed 2026-11-11). The announcement "supla cloud docker" is dated 2017-12-21: https://www.supla.org/en/news/supla-cloud-docker.

## 2. Autodiscover (the part that makes a private cloud work with official apps)

Source: GitHub wiki https://github.com/SUPLA/supla-cloud/wiki/OAuth-SUPLA-Broker-workflow and
`config_local.yml reference` (https://github.com/SUPLA/supla-cloud/wiki/config_local.yml-reference). Confidence: High (official wiki; wiki edit dates not shown).

- `supla.autodiscover_url` defaults to `https://autodiscover.supla.org`. The Autodiscover service is a separate repo (https://github.com/SUPLA/supla-autodiscover, linked from the wiki; not read).
- The wiki defines: Autodiscover (maps e-mail address to an official `svrX` target server, stores the public OAuth clients list, registers Target Clouds and issues their authorization tokens),
  Broker Cloud (any official svrX instance), Target Cloud (a cloud registered in the Autodiscover, e.g. a private one).
- Registering a private cloud: https://cloud.supla.org/register-cloud (wiki "Integrations" page). The command it produces is run on the Target Cloud host; the Target Cloud then
  holds a token it uses for all later Autodiscover requests (broker-workflow page, section IV).
- Consequence stated by the wiki: for public OAuth apps the official `cloud.supla.org` brokers the login; the user types their username and may tick "custom SUPLA Cloud server" and give the domain/IP
  (SSL required, so a domain or IP with a certificate).
- `config_local.yml` also exposes: `accounts_registration_enabled`, `clients_registration.registration_active_time` (initial 604800 s, manual 86400 s, for smartphone registration),
  `io_devices_registration.registration_active_time` (same defaults, for device registration), `brute_force_auth_prevention`, `oauth.tokens_lifetime` per token type, `api_rate_limit`.
  Registration windows matter for switching devices: a device or app can register only while the window is enabled.

## 3. Supla Cloud API and OAuth for third-party apps

Sources: https://github.com/SUPLA/supla-cloud/wiki/Integrations, .../wiki/OAuth-scopes, https://svr1.supla.org/api-docs/docs.html,
https://raw.githubusercontent.com/SUPLA/supla-cloud/master/config/supla-api-docs.yaml (2458 lines). Confidence: High.

- Each cloud instance serves interactive docs at `/api-docs` (wiki Integrations). The public docs page offers three auth methods: webapp token (when logged in), personal access token (`BearerAuth`), OAuth2 (svr1.supla.org/api-docs/docs.html).
- OpenAPI file header `version: '2.3.0'`. Top-level paths in the file (17): `/accessids`, `/channels`, `/channel-groups`, `/client-apps`, `/direct-links` (+ `{id}`, `{id}/audit`),
  `/iodevices`, `/locations`, `/server-status`, `/server-info`, `/token-info`, `/schedules`, `/user-icons` (+ id variants), `/users/current`.
  `grep -i "scene|notification|webhook|reaction|mqtt"` over the file found nothing: scenes, notifications, state webhook and MQTT settings are not in this OpenAPI file (gap against what the app uses; check cloudrest findings for controller routes).
- `GET /server-info` (no auth) returns `address` ("SUPLA Server address, to be used in smartphones"), `time`, `timezone`, `authenticated`, `username`, `cloudVersion`, `apiVersion`, `supportedApiVersions`.
  This is the documented way for a client to learn the SRPC server host from the REST host.
- OAuth2: authorization-code flow only (wiki: "SUPLA Cloud API implements OAuth2 authorization-code flow"). Refresh tokens via `offline_access` scope.
  Access tokens approx 1 hour (example response `expires_in: 3610`), refresh tokens approx 30 days, authorization code approx 30 seconds.
  Token request bodies are JSON (`grant_type`, `client_id`, `client_secret`, `redirect_uri`, `code`), response includes `target_url`.
- Official public URLs: `https://cloud.supla.org/oauth/v2/auth` and `/oauth/v2/token`. **Local OAuth apps** (default for apps created in an account) must use the instance URL directly,
  e.g. `https://yoursupla.yourraspberry.com/oauth/v2/auth` (wiki). So a Flutter app against a private cloud can be a local OAuth app on that instance, no Autodiscover registration needed for the app itself (from the wiki text; not tested).
- Personal access tokens: created under My Account, Integrations, Personal access tokens; never expire; scopes chosen at creation.
- Token format: `<random>.<base64(target API URL)>`. Requests must go to the issuing instance, not `cloud.supla.org`.
- Scopes (https://github.com/SUPLA/supla-cloud/wiki/OAuth-scopes): suffixes `_r`, `_rw`, `_ea` (execute action); `accessids`, `account`, `channels` (also `channels_files`), `channelgroups`,
  `clientapps`, `directlinks`, `iodevices`, `locations`, `schedules`. The table seen lists no scene or notification scope (output was cut; verify against `OAuthScope.php` in cloudrest findings).
- Rate limiting config exists (`api_rate_limit`, enabled, non-blocking by default).

## 4. Realtime options

- REST: no websocket or SSE endpoint found in the OpenAPI file or wiki page titles. WebSearch for official webhook/websocket docs found none (https://www.supla.org/en/... search 2026-11-11). Gap: "no evidence found" for REST push channel; queries: "supla cloud state webhook websocket realtime API".
- SRPC server (ports 2015/2016 published by supla-server in compose) is the realtime path used by the apps (code side in core findings).
- MQTT: https://supla.org/get-started/integrate-and-build says SUPLA recommends MQTT for Home Assistant; two scenarios: account-wide MQTT provided by the SUPLA server with MQTT Discovery, and local MQTT where some devices connect straight to your broker.
  The `SUPLA Server commands` wiki page (https://github.com/SUPLA/supla-cloud/wiki/SUPLA-Server-commands) lists IPC commands `USER-MQTT-SETTINGS-CHANGED:USER_ID` ("MQTT Broker support enabled/disabled", "MQTT Auth password changed"),
  `USER-STATE-WEBHOOK-CHANGED:USER_ID`, `USER-ALEXA-CREDENTIALS-CHANGED`, `USER-GOOGLE-HOME-CREDENTIALS-CHANGED`: so MQTT broker support and a state webhook are per-user server features (High, official wiki).
  Cloud also sends `USER-RECONNECT`, `CLIENT-RECONNECT`, `GET-X-VALUE` etc. to supla-server over a socket (hence the shared socket volume).
- MQTT self-hosted configuration is documented only in forum threads (Low): https://forum.supla.org/viewtopic.php?p=237050 and search summaries say `MQTT_BROKER_ENABLED=true` plus host/port/TLS in `.env`,
  and a prefix mismatch bug (`SUPLA_MQTT_*` in cloud vs `MQTT_*` in server). `.env.default` today has no MQTT variables, so these may be from an older layout. Home Assistant docs mention port 8883 for the hosted broker (https://www.home-assistant.io/integrations/supla/). Two sources only, forum; treat as unverified.
- Direct Links: `/direct-links` endpoints exist in the OpenAPI file; v26.03 release notes say "new design for direct links details page". Direct links are per-channel URLs for executing/reading actions (cloud v2.3.0 release notes via search summary, https://github.com/SUPLA/supla-cloud/releases/tag/v2.3.0). They are not a subscription mechanism.

## 5. Push notifications for private servers

- Cloud release v26.02 (2026-02-20): "support for mobile push notifications on self-hosted instances" (https://github.com/SUPLA/supla-cloud/releases, GitHub API, High).
  v26.03 (2026-03-28): "push notifications with INJA language support"; v26.03.02: notification title/body max length 2000/4000.
- Public push feature announced 2023-07-14 with cloud v23.07 together with Reactions (https://www.supla.org/en/news/push-notifications). That page says nothing about private servers or FCM.
- Forum thread "v26.02 - powiadomienia PUSH na prywatnych instancjach" (https://forum.supla.org/viewtopic.php?p=233062; body not readable, 403): per search summaries (Low) users on private instances see
  "Could not get any token for any remote gateway from AD server", one reports an assertion crash in `cfg.c` after updating to 26.03.01, and `supla:ad:fetch-settings` output showed "Allow notifications: NO", limit 100.
  Reading: push for private clouds appears to go through the Autodiscover (supla.org infrastructure) and is gated by an Autodiscover setting. Not confirmed by an official doc. Check core `supla-server/src/push` findings for the code.
- No Firebase credentials variable exists in `.env.default`. No official step-by-step for private push found (queries: "supla push notifications self-hosted firebase", "supla push private instance autodiscover").

## 6. Switching a device or gateway to a private server

- Official doc gap: no step-by-step page found. Queries tried: "supla change server address device location password", "supla zmiana serwera urządzenia własny serwer", supla-device README, supla.github.io/supla-device index (empty Doxygen shell).
- Evidence (Low to Medium, forum summaries): in SuplaDevice code the server address is the second argument of `SuplaDevice.begin`, followed by e-mail and AUTHKEY; generic firmware is configured by hand on its config page;
  a registered device whose channel order changes is rejected and must be removed from the cloud and re-registered (SuplaDevice docs via https://forum.supla.org/viewtopic.php?p=128125 summary).
  One user reports a device pointed at self-hosted cloud not appearing in I/O devices until the server was updated (forum, Low).
- supla-device README (https://github.com/SUPLA/supla-device, accessed today): SDK for devices to "SUPLA Server, which can be cloud-hosted or self-hosted"; Arduino, ESP-IDF, Linux `sd4linux`. Config stored in plaintext on Arduino builds (LittleFS), encryption possible with ESP-IDF.
- Gateway/device registration also requires the cloud's device registration window to be enabled (`io_devices_registration`, section 2).
- The mobile app side: `server-info.address` (section 3) and "Add account" with server address; check android/ios findings for the exact login flow.

## 7. Current official apps: feature list from release notes and stores

iOS App Store (https://apps.apple.com/pl/app/supla/id996384706, accessed 2026-11-11), version 26.07 shown (page cache; GitHub shows iOS v26.11 on 2026-11-02):
- Store feature bullets: open/close gates, garages, doors, roller shutters; control RGB, brightness, outlets, lights; monitor shutters/gates/doors; liquid, distance, depth sensors; temperature and humidity;
  electricity, gas, water consumption with charts; Varilight dimmers and Heatpol Home+ heaters.
- Version history: 26.05 NFC tag support, notification filtering, heating-cooling thermostat; 26.04 CCT and Hungarian; 26.01 redesigned RGB/dimmer views; 25.12 detailed views for gates/wickets/doors/switch groups, binary and motion sensors.
Android (GitHub releases https://github.com/SUPLA/supla-android/releases via API; Google Play page not readable):
- v26.09 (2026-11-02): smoke, carbon monoxide and gas sensors; "Battery state" channel field with low-battery warning; Add Device Wizard works without Wi-Fi internet. v26.09.01 (2026-11-04): restore rotation lock.
- v26.07: profile management fixes, dimmer calibration. v26.05: hide unavailable channels, aggregated values for impulse counters and electricity meters, Varilight SSID prefix. v26.04: notification list filtering, NFC fixes, heating-cooling thermostat, landscape thermostat views. v26.03: widget refresh fixes, double gate widget.
iOS v26.11 (2026-11-02, GitHub): list refresh, search in channel/group/scene lists, smoke/CO/gas sensors, battery state, car icons.
Cloud-side features by release: reactions for connection status, dimmer CCT and RGB+CCT (v26.03).
Feature to channel mapping is in android-/ios-/cloudrest-/core- findings; this file only records public statements.

## Gaps
- No official doc on switching devices; no official doc on private push; MQTT private config only in forum posts; forum pages unreadable directly (403).
- Autodiscover repo (https://github.com/SUPLA/supla-autodiscover) and the actual register-cloud flow not read.
- Whether OpenAPI file (v2.3.0) covers everything the apps call: it omits scenes and notifications.

## Rejected Information

| # | Information | Source | Rejection Reason | Re-include If |
| --- | --- | --- | --- | --- |
| 1 | Home Assistant Supla integration (cloud broker port 8883, MQTT 3.1) | https://www.home-assistant.io/integrations/supla/ | Third-party integration detail, not a client-foundation question | Scope adds MQTT as client transport |
| 2 | Community gist adding events to a self-hosted cloud | https://gist.github.com/fracz/9aa9923aec02db8b5ef5baf09113fa63 (search hit, unread) | Unofficial modification | Scope includes realtime alternatives |
| 3 | Alexa and Google Home hooks (IPC commands) | wiki SUPLA-Server-commands | Voice-assistant integration out of scope | Scope includes assistants |
| 4 | Supla Data Act PDF, Zamel support pages | search hits | Legal/vendor support, off topic | Compliance scope |

## Actor Relevance

No actors defined (plan: single engineer; relevant roles are mobile client, Supla Cloud, device/gateway).
