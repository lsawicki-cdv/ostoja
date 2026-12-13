# Findings: account and integrations (category inv-account-integrations)

Scope: supla-cloud `UserController`, `IntegrationsController`, `OAuthController`, `MqttSettingsController`,
`StateWebhookController`, `ServerController`, `EnumController`, related OAuth/target-cloud controllers, security
config, and the frontend `account/` and `home/` modules. Local only; no live probe (that belongs to `cors-live`).
Base path for every route is `/api/{version}/` or `/api/` (`config/routes.yaml:14-22`). Paths below are written
without the prefix.

Evidence tags: **verified** = seen in code or a primary source; **declarative** = stated without proof.
The cloud is "the account's cloud" throughout; no host, id or credential is recorded here.

## Scope mapping used in the tables

`SuplaOAuth2Authenticator` turns each token scope `x_y` into role `ROLE_X_Y` (`src/Auth/SuplaOAuth2Authenticator.php:86-90`,
verified). It also adds `ROLE_WEBAPP` only when the token belongs to a WEBAPP-type client and carries `channels_ea`
(`:91-93`, `src/Entity/Main/OAuth/AccessToken.php:159-162`, verified). So `ROLE_WEBAPP` is not reachable from any
token created through `POST /oauth-personal-tokens` (the PAT has no client set; see `createPersonalAccessToken`
in `src/Auth/SuplaOAuth2.php:114-121`, verified). Role hierarchy: `ROLE_ACCOUNT_RW` implies `ROLE_ACCOUNT_R`
(`config/packages/security.yaml:78`, verified).

Non-webapp scopes are removed from any PAT the webapp creates: `offline_access`, `state_webhook`, `mqtt_broker`
(`src/Auth/OAuthScope.php:117-122`, verified). The frontend PAT form hides the same three prefixes
(`frontend/src/account/safety/personal-tokens/personal-access-token-generate-form.vue:45`, verified).

## 1. Inventory: account (UserController)

| Feature | Method and path | Scope or guard | PAT or webapp-only | Destructive effect | Source |
| --- | --- | --- | --- | --- | --- |
| Read current user (limits, relations, sun) | GET `users/current` | `ROLE_ACCOUNT_R` | PAT capable (any token with `account_r`) | none | `UserController.php:205-221` (verified) |
| Read a user by e-mail (broker only) | PATCH `user-info` | broker request voter only | not a user token | none | `UserController.php:190-203` (verified) |
| Set timezone | PATCH `users/current` `action=change:userTimezone` | `ROLE_ACCOUNT_RW` | PAT capable | recalculates enabled schedules when the UTC offset changes (`src/Model/UserManager.php:276-292`, verified) | `UserController.php:253-259` |
| Set UI locale | PATCH `users/current` `change:userLocale` | `ROLE_ACCOUNT_RW` | PAT capable | none | `UserController.php:260-262` |
| Enable/disable client-app registration window | PATCH `users/current` `change:clientsRegistrationEnabled` | `ROLE_ACCOUNT_RW` | PAT capable | opens a time window for new client apps | `UserController.php:239-245` |
| Enable/disable device registration window | PATCH `users/current` `change:ioDevicesRegistrationEnabled` | `ROLE_ACCOUNT_RW` | PAT capable | opens a time window for new devices | `UserController.php:246-252` |
| Opt-out of e-mail/push notifications, push access-id filter | PATCH `users/current` `change:optOutNotifications` | `ROLE_ACCOUNT_RW`, `assertNotApiUser` | PAT capable (guard always passes, see note) | changes notification preferences | `UserController.php:296-317` |
| Accept rules / cookies | PATCH `users/current` `agree:rules` / `agree:cookies` | `ROLE_ACCOUNT_RW` | PAT capable | records consent | `UserController.php:275-280` |
| Change password | PATCH `users/current` `change:password` (`oldPassword`, `newPassword`, 8-32 chars) | `ROLE_ACCOUNT_RW` | PAT capable (by the code) | calls `clearSessions`, deletes sessions with non-null `expiresAt` (`UserManager.php:144-152`); see open question 3 | `UserController.php:263-274` |
| Enable/disable MQTT broker for the account | PATCH `users/current` `change:mqttBrokerEnabled` (`enabled`) | `ROLE_ACCOUNT_RW`; rate-limited by audit (`recentChange`) | PAT capable | changes broker access; calls `mqttSettingsChanged` relay | `UserController.php:281-295`, `:330-332` |
| Regenerate MQTT broker password | PATCH `users/current` `change:mqttBrokerPassword` (`password`) | `ROLE_ACCOUNT_RW` | PAT capable | replaces the old broker password; the new raw password is returned once, in response header `SUPLA-MQTT-Password` (`:319-326`, `:336`) | `UserController.php:319-336` |
| Read security/audit log (last 30, filterable) | GET `users/current/audit` | `ROLE_ACCOUNT_R` | PAT capable | none | `UserController.php:339-357` |
| Request account deletion | PATCH `users/current` `action=delete` (`password`) | `ROLE_ACCOUNT_RW` | PAT capable to request; deletion is not final | sends an e-mail link, does not delete (`UserManager.php:178-192`) | `UserController.php:228-236` |
| Confirm account deletion (second step) | PATCH `account-deletion` (`token`, `username`, `password`, `captchaCode` if enabled) | public (`/api` public list, `security.yaml:62`) | not a token call | irreversible: removes access IDs, client apps, groups, channels, direct links, devices, locations, schedules, icons, scenes and the user (`UserManager.php:293-321`) and reconnects the server | `UserController.php:541-563` |
| Request deletion without a session (second step entry point) | PUT `account-deletion` | public, or broker | not a token call | sends the confirmation e-mail | `UserController.php:510-539` |
| Check deletion token | GET `account-deletion/{token}` | public | not a token call | none | `UserController.php:501-508` |
| Register account | POST `register` | public, optional captcha; registration may be disabled | not a token call | creates a disabled account, sends confirmation e-mail | `UserController.php:364-459` |
| Resend activation | POST/PATCH `register-resend` | public | not a token call | e-mail only | `UserController.php:461-488` |
| Confirm account | PATCH `confirm/{token}` | public | not a token call | enables account | `UserController.php:490-499` |
| Forgotten password (request, token check, set new) | PATCH/POST `forgotten-password`, HEAD/PUT `forgotten-password/{token}` | public | not a token call | a successful reset clears all sessions (`:595`) | `UserController.php:565-604` |

Note on `assertNotApiUser()` (`UserController.php:359-362`): it asserts the current user is an instance of `User`.
No class named `ApiUser` exists in `src/` (grep, verified), so in this checkout the guard passes for any
authenticated `User`. It does not block PATs. Treat it as a no-op until verified otherwise.

Note on the frontend account pages (`frontend/src/account/account-page.vue:77`, `account-delete-modal.vue:48`,
`safety/account-password-change.vue:61`, `account-opt-out-notifications-modal.vue:107`,
`timezone-picker.vue:51`): they use exactly these PATCH actions (verified).

## 2. Inventory: integrations and server

| Feature | Method and path | Scope or guard | PAT or webapp-only | Destructive effect | Source |
| --- | --- | --- | --- | --- | --- |
| Amazon Alexa credentials (store, API v2.3+) | PUT `integrations/amazon-alexa` (`aeg_access_token`, `aeg_refresh_token`, `aeg_expires_in`, `aeg_region`) | `ROLE_CHANNELS_EA` | PAT capable (scope `channels_ea`) | overwrites stored Alexa credentials; signals the relay `ALEXA-CREDENTIALS-CHANGED` | `IntegrationsController.php:44-71`; `src/ParamConverter/AmazonAlexaParamConverter.php:26-50`; test shapes `tests/Integration/Controller/AmazonAlexaControllerIntegrationTest.php:52-60` (all verified) |
| Google Home credentials (store, API v2.3+) | PUT `integrations/google-home` (`gh_access_token`, up to 255 chars) | `ROLE_CHANNELS_EA` | PAT capable | overwrites credentials; relay `GOOGLE-HOME-CREDENTIALS-CHANGED` | `IntegrationsController.php:73-97`; `src/ParamConverter/GoogleHomeParamConverter.php:24-33` (verified) |
| Where Alexa/Google credentials come from | (no route in this checkout) | external OAuth linking by the vendor | n/a | n/a | declarative: the web UI never calls these PUTs (grep of `frontend/src` finds none, verified); the caller is outside this checkout |
| Per-channel Alexa/Google toggles and Google action confirmation (PIN, simple) | saved with the channel (`subject.config.alexa`, `subject.config.googleHome`) | channel scopes | web UI only in practice | changes what the vendor may control | `frontend/src/channels/params/channel-params-integrations-settings.vue:1-20`, `:166`, `:180`, `:209-217` (verified). Owned by the devices/channels category |
| OCR images for a channel | GET `integrations/ocr/{channel}/images`, `.../images/latest` | `ROLE_CHANNELS_R` plus access-ID check | PAT capable | none | `IntegrationsController.php:99-147` (verified). Channel-level, see `inv-devices-channels` |
| OpenWeather cities list | GET `integrations/openweather/cities` | `ROLE_CHANNELS_R` | PAT capable | none | `IntegrationsController.php:149-159` (verified) |
| Energy price forecast parameters | GET `integrations/energy-price-forecast/parameters` | `ROLE_CHANNELS_R` | PAT capable | none | `IntegrationsController.php:161-189` (verified) |
| Create/list OAuth apps (developer side) | GET/POST `oauth-clients`, GET/PUT/DELETE `oauth-clients/{client}` | `ROLE_WEBAPP` (+ owner check) | webapp-only | DELETE removes the app and its tokens; also signals `ALEXA-CREDENTIALS-CHANGED` (`OAuthController.php:117-123`; `src/Supla/SuplaServer.php:245-247`, verified) | `OAuthController.php:66-123` (verified) |
| Authorised apps (user side) | GET `oauth-authorized-clients`, DELETE `oauth-authorized-clients/{id}` | `ROLE_WEBAPP` | webapp-only | DELETE revokes the app's authorisation | `OAuthController.php:125-146` (verified); frontend `account/safety/authorized-oauth-apps.vue:65-74` |
| Personal access tokens: list | GET `oauth-personal-tokens` | `ROLE_WEBAPP` | webapp-only | none | `OAuthController.php:148-155` (verified) |
| Personal access tokens: create | POST `oauth-personal-tokens` (`name`, `scope`) | `ROLE_WEBAPP`; non-webapp scopes removed | webapp-only | none; returns the token once | `OAuthController.php:157-178`; `OAuthScope.php:117-122` (verified) |
| Personal access tokens: revoke | DELETE `oauth-personal-tokens/{id}` (also `access-tokens/{id}`) | `ROLE_WEBAPP` | webapp-only | revokes the token | `OAuthController.php:180-191` (verified) |
| Logout (revoke current session token) | POST `logout` | `ROLE_WEBAPP` | webapp-only | removes the current access token | `OAuthController.php:193-206` (verified) |
| Active sessions and tokens (non-PAT, with expiry) | GET `access-tokens` | `ROLE_WEBAPP` | webapp-only | none | `OAuthController.php:223-238` (verified) |
| Public apps catalogue | GET `public-oauth-apps` | public (`security.yaml:62`) | not a token call | none; 406 if the cloud is not a target | `OAuthController.php:208-221` (verified) |
| State webhook: register or replace (one per client and user) | PUT `integrations/state-webhook` (`url`, `accessToken`, `refreshToken`, `expiresAt` 1-90 days ahead, `functions`, `enabled`) | `ROLE_STATE_WEBHOOK` (scope `state_webhook`) | not PAT (scope removed for PATs); used by OAuth clients | pushes channel state changes to a third-party URL; 409 for non-public clients when the setting is on | `StateWebhookController.php:63-107` (verified); `config/packages/supla.yaml:91-93`, `:120-121` |
| State webhook: read | GET `integrations/state-webhook` | `ROLE_STATE_WEBHOOK` | not PAT | none; 404 when none | `StateWebhookController.php:123-134` (verified) |
| State webhook: delete | DELETE `integrations/state-webhook` | `ROLE_STATE_WEBHOOK` | not PAT | stops notifications | `StateWebhookController.php:109-121` (verified) |
| MQTT: read settings | GET `settings/mqtt-broker` | any authenticated token (no `@Security`) | PAT capable | none; reveals host, port, TLS flags, whether local credentials exist, the user's broker username | `MqttSettingsController.php:97-117` (verified); test `MqttSettingsControllerIntegrationTest.php:53` |
| MQTT: create broker credentials for an OAuth client | POST `integrations/mqtt-credentials` | `ROLE_MQTT_BROKER` (scope `mqtt_broker`) | not PAT | returns host/port/TLS and, in integrated-auth mode, a new password; 409 when broker is off or the user disabled it; 404-style assertion when the client is not authorised | `MqttSettingsController.php:46-95` (verified) |
| Server info (public) | GET `server-info` | public | not a token call | none; includes the web-app config (`frontendConfig`) and, with auth, the username | `ServerController.php:58-121` (verified) |
| Server status | GET `server-status` | public | not a token call | none | `ServerController.php:123-139` (verified) |
| Enums (functions, actions, channel types, virtual types) | GET `enum/functions`, `enum/actions`, `enum/channel-types`, `enum/virtual-channel-types` | no `@Security`; authenticated under `/api` | PAT capable | none | `EnumController.php:28-71` (verified) |
| Target-cloud registration (multi-cloud) | POST `register-target-cloud`, POST `remove-target-cloud`, DELETE `remove-target-cloud/{id}/{token}` | public, optional captcha, e-mail token | not a token call | remove needs an e-mailed token; the target cloud is removed from the directory | `src/Controller/OAuth/AuthorizeOAuthController.php:211-296` (verified). Multi-cloud is out of scope (M8/M9) |

## 3. Frontend map (what the web UI actually calls)

Verified from `frontend/src`: `account/account-page.vue` (`users/current`), password change, delete and opt-out modals
(`users/current` PATCH), `timezone-picker.vue`, `safety/security-log.vue` (`users/current/audit`, filtered to
`AUTHENTICATION_SUCCESS`, `AUTHENTICATION_FAILURE`, `PASSWORD_RESET`, `PASSWORD_CHANGED`,
`security-log.vue:56`), `safety/security-access-tokens.vue` (`access-tokens`, `:114`, `:121`),
`safety/personal-tokens/*` (`oauth-personal-tokens`, `:105`, `:119`), `safety/authorized-oauth-apps.vue`,
`integrations/oauth-apps/*` (`oauth-clients`, `:99`, `:117`, `:124`), `integrations/mqtt-broker-settings.vue`
(`settings/mqtt-broker`, `:110`; PATCH actions `:118`, `:129`, `:137`), `integrations/catalog/public-apps-catalog.vue:82`,
`common/errors/cookie-warning.vue:27` and `error-agree-on-rules.vue:42` (agreements), `login/*` and `register/*`
(public flows). Not called by the web UI (verified by grep): `integrations/amazon-alexa`, `integrations/google-home`,
`integrations/state-webhook`, `integrations/mqtt-credentials`, `enum/*`, `server-status`.

## 4. Destructive and hard-to-undo effects (this category)

1. Account deletion (`account-deletion` PATCH after the e-mail link): irreversible. It removes all channels, devices
   and scenes with the account (`UserManager.php:300-319`). Two steps: a PATCH `users/current` `action=delete` request
   (ROLE_ACCOUNT_RW) plus the e-mailed token, password and optional captcha. The second step is public.
2. OAuth app delete (`oauth-clients/{id}`): removes the app, its tokens and webhooks; the relay is also signalled.
3. Password change and reset: `clearSessions` removes non-null-expiry access tokens (see open question 3).
4. MQTT password regeneration: old integrations stop working (the web UI warns, `mqtt-broker-settings.vue:80`).
5. Alexa/Google credential PUT: overwrites stored vendor tokens (channel-scope PAT capable).

## 5. Token-scope facts for this category (input to category 5)

- Management endpoints here need `account_r` / `account_rw` (PAT capable). Every other management item here needs
  `ROLE_WEBAPP` (not PAT capable), `state_webhook` or `mqtt_broker` (not PAT capable), or `channels_ea` (PAT capable).
- A PAT can never reach `ROLE_WEBAPP` (see scope mapping above), so the PAT lifecycle (create, list, revoke,
  OAuth-app management, logout) is webapp-only. A PAT cannot create other PATs.
- The known scope set for account features is `account_r`, `account_rw` (`src/Auth/OAuthScope.php:136-160`, verified).

## Mobile and Ostoja relevance (evidence only)

- Ostoja M1 already uses `users/current` (ROLE_ACCOUNT_R) and the PAT list is not needed. Account writes
  (timezone, locale, password, opt-out) are PAT-capable, so a native or web client could do them with `account_rw`.
- Items that need the webapp token (PAT management, OAuth app admin, access-token list, logout) cannot be done with a
  PAT. An Ostoja web build that manages PATs would need the webapp token path, which the cloud reserves to
  `webapp-auth` (see `auth-scopes` category).
- Account deletion is a two-step flow with an e-mail link, so a client can start it but not finish it in-app
  (no token needed for step two). This is a risk for any "delete account" feature.

## Open questions and unverified items

1. `clearSessions` deletes tokens whose `expiresAt IS NOT NULL` (`UserManager.php:144-152`). A PAT is created with
   `expiresAt = 0` (`src/Entity/Main/OAuth/AccessToken.php:98-99`), and `findPersonalTokens` treats both NULL and 0 as
   personal (`src/Repository/AccessTokenRepository.php:8-16`). Whether a stored PAT row is NULL or 0 decides if a
   password change also deletes the user's PATs. Unverified: needs the Doctrine mapping or a test.
2. `assertNotApiUser` may be a no-op (see note in section 1). Unverified against the real token types.
3. Whether the vendor-side Alexa/Google linking calls the cloud's PUT routes directly: declarative, not in this checkout.
4. The web UI's security-log and PAT pages show `PASSWORD_CHANGED` events; the effect on other sessions after a
   password change is then as in item 1.

## Actor Relevance

No actors are defined in the research plan; the section is omitted.

## Rejected Information

| # | Information | Source | Rejection Reason | Re-include If |
| --- | --- | --- | --- | --- |
| 1 | Google Home action-confirmation (none/simple/PIN) and per-channel Alexa/Google toggles | `channels/params/channel-params-integrations-settings.vue` | Channel configuration, owned by the devices/channels category | Scope includes per-channel voice-assistant settings |
| 2 | OCR image endpoints and OpenWeather/energy forecast virtual channels | `IntegrationsController.php:99-189` | Channel and data-source features, not account management | Scope includes data sources or virtual channels |
| 3 | Multi-cloud target registration and removal (`register-target-cloud`, `remove-target-cloud`) | `AuthorizeOAuthController.php:211-296` | Multi-cloud federation, belongs to M8/M9 | Scope expands to self-hosted cloud (M8) |
| 4 | Public apps catalogue details (`public-apps-catalog.vue`) | `frontend/src/account/integrations/catalog/*` | Discovery UI, no new endpoint beyond `public-oauth-apps` | Scope includes app-store style discovery |
| 5 | Account registration and resend/confirm flow | `UserController.php:364-499` | Onboarding, already covered by the e-mail sign-in research (2026-12-06) | Scope includes sign-up in the app |
| 6 | Forgotten-password flow | `UserController.php:565-604` | Onboarding/recovery, not management | Scope includes account recovery in the app |
| 7 | Cookie and rules agreement PATCHes | `frontend/src/common/errors/*` | Consent UI, no management value | Scope includes compliance/consent screens |
| 8 | `ServerController` config field passed to the web UI | `ServerController.php:113` | Relevant to CORS and web-build config, owned by `cors-live` | Scope includes CORS or web build |
