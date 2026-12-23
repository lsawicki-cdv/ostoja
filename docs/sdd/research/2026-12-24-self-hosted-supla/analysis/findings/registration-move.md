# Findings: Autodiscover registration and later move (sub-questions 3 and 6)

Gathered 2026-12-24, read only. Nothing was installed, registered or sent to an Autodiscover or Supla API.
Autodiscover (AD) is not open source in the local checkouts, so what AD itself does is inferred from its callers.

Checkouts: supla-cloud `099f50f73` (2026-10-20), supla-core `8cd3bbff3` (v26.06), supla-android `a206dd38`,
supla-ios `05bd9617`. Path roots: `cloud/` = `supla-cloud/`, `core/` = `supla-core/supla-server/src/`,
under `/home/lsawicki/Projects/CDV/supla/`. "Inferred" marks a conclusion that the source does not state.

## 1. What registration gives

| # | Finding | Source | Confidence |
| --- | --- | --- | --- |
| R1 | Registration stores a long-term "target token" from AD. "Is registered" means only that this setting exists. | `cloud/src/Command/Autodiscover/RegisterTargetCloudCommand.php:57-59`; `cloud/src/Supla/SuplaAutodiscover.php:84-86` | High |
| R2 | Push to phones (FCM and APNs): `supla-server` gets gateway tokens and URLs from `https://autodiscover.supla.org/service-tokens`, authorised by the target token. The URL is hard-coded in C++. On 403 it waits an hour before retrying. Without registration there is no token, so no push (the refusal is inferred from the code and R5). | `core/http/remote_gateway_access_token_provider.cpp:221-249` | High (mechanism) |
| R3 | Push on self-hosted instances is announced for supla-cloud v26.02: "support for mobile push notifications on self-hosted instances". The cloud UI shows notifications only after AD's settings set `allowNotifications`; AD also sends a limit (`limitTotalPushNotifications`). The settings are fetched by `supla:ad:fetch-settings`, an initialization command (so presumably at each container start, not on a timer). | https://github.com/SUPLA/supla-cloud/releases (read 2026-12-24); `cloud/src/Twig/FrontendConfig.php:64-67`; `cloud/src/Command/Autodiscover/AutodiscoverFetchSettingsCommand.php:13, 45-47` | High (code), Medium (release note read through a summary) |
| R4 | Public OAuth apps: a registered instance can list AD's public clients and receive mapped client ids and secrets. A user links through `cloud.supla.org` (the broker), which can ask for the private cloud's address and redirect there. Unregistered, `GET /api/public-oauth-apps` answers 406. Personal access tokens and the owner's own OAuth apps work locally. | `cloud/src/Controller/Api/OAuthController.php:208-220`; `cloud/src/Controller/OAuth/AuthorizeOAuthController.php:104-115, 152-190`; https://github.com/SUPLA/supla-cloud/wiki/OAuth-SUPLA-Broker-workflow and https://github.com/SUPLA/supla-cloud/wiki/Integrations (both read 2026-12-24) | High |
| R5 | Weather virtual channels, the energy price forecast and ESP firmware update lists come from AD. A user report (issue #1109, opened 2026-12-15, no maintainer reply) says AD answers 403 to these three without registration. | `cloud/src/Model/VirtualChannel/VirtualChannelStateUpdater.php:80`; `cloud/src/Command/Cyclic/EnergyPriceForecastFetchCommand.php:43`; `SynchronizeEspUpdatesCommand.php:47`; https://github.com/SUPLA/supla-cloud/issues/1109 | High (source of data), Low (403; one user) |
| R6 | **Registration does not give e-mail-only sign-in in the official apps (inferred).** The apps look up `https://autodiscover.supla.org/users/<email>`. A cloud writes a user into AD only when it is a broker (`registerUser` does nothing otherwise), and a private instance is not one by default (`SUPLA_ACT_AS_BROKER_CLOUD=false`). Registration sends the owner's e-mail and the URL, not the accounts. So on an own server the app user turns server auto-detection off and types the address. This contradicts the premise in the brief's sub-question 3. | `cloud/src/Supla/SuplaAutodiscover.php:152-159`; `cloud/config/packages/supla.yaml:14`; `supla-android/app/src/main/java/org/supla/android/lib/SuplaClient.java:1410-1420, 1539-1546`; `supla-ios/SUPLA/Repositories/SuplaCloudClientRepository.swift:30`; `supla-ios/SUPLA/Features/CreateProfile/CreateProfileView.swift:319` | High (code), Medium (AD's side) |
| R7 | OCR (meter image reading, `ocr.supla.org`) is called with the same stored token; it is off by default (`SUPLA_OCR_ENABLED=false`). | `cloud/src/Supla/SuplaOcrClient.php` (`registerDevice`, `requestWithStoredToken`); `cloud/config/packages/supla.yaml:18, 93-94`; `core/svrcfg.c:169-171` | Medium |

### Voice assistants

| # | Finding | Source | Confidence |
| --- | --- | --- | --- |
| V1 | Official statement: Alexa and Google Home work with SUPLA, but on a private instance push, voice assistants and some integrations "may need their own keys, certificates, or external services". No list of which. | https://supla.org/en/faq; https://supla.org/get-started/integrate-and-build (both read 2026-12-24) | Medium (quoted through a page summary) |
| V2 | Linking them goes through public OAuth clients, so it needs registration (inferred from R4). | R4 | Medium |
| V3 | At run time `supla-server` also uses Supla-operated AWS endpoints: Alexa token refresh posts the user's refresh token to a Supla bridge (`...execute-api.eu-west-1.amazonaws.com/.../amazonRefreshTokenBridge`); Google Home calls go straight to Google when AD gave a HomeGraph token, otherwise to a Lambda URL. Neither path is gated on registration in the code. That the endpoints are Supla's is inferred. | `core/amazon/alexa_client.cpp:670-705`; `core/google/google_home_client.cpp:80-107` | High (code), Medium (ownership) |

## 2. What registration requires

Flow: the form on `cloud.supla.org/register-cloud` (e-mail, domain, terms) makes the broker probe the instance, then
AD returns a short-lived registration token; the admin runs
`php bin/console supla:register-target-cloud <token>` in the `supla-cloud` container, which trades it for the target
token. Sources: `cloud/frontend/src/account/integrations/register-target-cloud-form.vue:55-63, 175, 208`;
`cloud/src/Controller/OAuth/AuthorizeOAuthController.php:211-250`; wiki "OAuth SUPLA Broker workflow" section IV. High.

| # | Requirement | Source | Confidence |
| --- | --- | --- | --- |
| Q1 | Reachable from the internet over HTTPS: the broker calls the instance's `/api/v2.3/server-info` and needs `cloudVersion` of at least 2.3.0. | `AuthorizeOAuthController.php:235-246`; `cloud/src/Model/TargetSuplaCloudRequestForwarder.php:76-83, 106-108` | High |
| Q2 | A domain name (the form asks for one; it must contain a dot; private and reserved IP addresses are refused). The port is given only if not 443. | `cloud/src/Model/TargetSuplaCloud.php:37-55`; `register-target-cloud-form.vue:63` | High |
| Q3 | Neither of the last two labels of the host may contain `supla` (only `supla.io` is excepted). This limits the choice of domain name. | `AuthorizeOAuthController.php:228-233` | High |
| Q4 | The configured URL of the instance (`SUPLA_URL`, else protocol and `SUPLA_HOST_ADDRESS`) must match the one registered; it is what the instance sends to AD. | `SuplaAutodiscover.php:225-229`; `cloud/config/packages/supla.yaml:3-9`; wiki broker page (mismatch gives 400) | High |
| Q5 | A certificate that the broker's HTTP client accepts, so most likely publicly trusted: the client leaves curl's verification at its default. A self-signed certificate (what `supla-docker` generates at first start) would fail the probe (inferred). | `cloud/src/Supla/SuplaHttpClient.php` (`request`, no verify options); https://raw.githubusercontent.com/SUPLA/supla-docker/master/README.md (read 2026-12-24) | Medium (inferred) |
| Q6 | An e-mail address of the owner and acceptance of Terms and Conditions; the broker may use reCAPTCHA. The form says the e-mail is used "only in justified situations". No manual approval step appears in the code or the wiki (not proof that none exists). | `register-target-cloud-form.vue:43-69`; `AuthorizeOAuthController.php:216-224` | High (form), Medium (no approval) |
| Q7 | One registration per URL: AD answers 409 for a URL already registered, and the command refuses if a token is already stored. | `SuplaAutodiscover.php:214-219`; `RegisterTargetCloudCommand.php:52-55` | High |

## 3. What is sent to Supla

| When | Data | Source | Confidence |
| --- | --- | --- | --- |
| Registration form | Owner e-mail, instance URL (broker to AD) | `SuplaAutodiscover.php:207-211` | High |
| `register-target-cloud` | Instance URL, registration token; AD sees the source IP (inferred) | `SuplaAutodiscover.php:225-229` | High |
| Every AD request from the cloud | Bearer target token, `X-Cloud-Version` | `cloud/src/Supla/SuplaBrokerHttpClient.php:56-70` | High |
| Public OAuth clients | Mapped client id and the instance's client secret | `SuplaAutodiscover.php` `updateTargetCloudCredentials`, `fetchTargetCloudClientSecret` | High |
| Push | The request goes to the URL that AD's token names, carrying the phone's push token, title, body, localisation arguments (which may hold channel or device names, inferred), profile name, device or channel id. Test fixtures use `push-fcm.supla.org` and `push-apns.supla.org`, so content probably passes a Supla relay (inferred). | `core/push/fcm_client.cpp:46-175`; `core/test/push/DeliveryTaskTest.cpp:63-70` | High (content), Low (relay) |
| Device unlock | Unlocker's e-mail, owner's e-mail, device name, GUID | `SuplaAutodiscover.php:396-440` | High |
| Weather, energy, ESP, OCR | City ids; nothing but the token for forecasts and updates; OCR sends device GUID, channel, AuthKey, user short id | `SuplaAutodiscover.php` `fetchOpenWeatherData`, `getEspUpdates`; `SuplaOcrClient.php` `registerDevice` | High |
| Official app, e-mail auto-detect | The e-mail typed, sent by the phone to AD | R6 | High |

Not seen in the code: any bulk upload of the instance's users, devices or measurements on registration. Medium.

## 4. Renewal and undoing

| # | Finding | Source | Confidence |
| --- | --- | --- | --- |
| U1 | The target token is rotated by the instance itself every 5 to 10 days (`supla:ad:rotate-token`, a cyclic command), so the cyclic task dispatcher must run. What AD does with an instance that stops rotating is unknown. | `cloud/src/Model/TargetCloudAuthTokenRotator.php:11-12, 36-90`; `RotateTargetCloudTokenCommand.php` | High |
| U2 | Undo: the same form on `cloud.supla.org`, "Undo registration"; an e-mail to the registration address carries a confirmation link that removes the target cloud in AD. A different e-mail gets 404. | `register-target-cloud-form.vue:89-104, 218`; `AuthorizeOAuthController.php:252-283`; `SuplaAutodiscover.php:275-314` | High |
| U3 | No command clears the local `target_token`. After undoing, the instance still considers itself registered and refuses to register again until the row is removed from `supla_settings_string` (inferred; no code clears it). | grep of `cloud/src`; `RegisterTargetCloudCommand.php:52-55` | Medium |
| U4 | Setting `SUPLA_AUTODISCOVER_URL` empty does not appear to disable AD: the constructor prefixes `https://` to the empty value, which then counts as enabled. `supla-server`'s token URL is not configurable at all. Stopping AD traffic would need a firewall or DNS rule. | `SuplaAutodiscover.php:66-78`; `remote_gateway_access_token_provider.cpp:231` | Medium (not run) |

## 5. What works without registration

| Works | Does not work or unknown |
| --- | --- |
| Accounts, web UI, REST API, personal access tokens, own OAuth apps (R4) | Push to phones (R2) |
| Device and client registration on 2015/2016; the official apps with the server address typed in (R6) | Public OAuth apps from the Supla catalogue, hence voice assistant linking (R4, V2) |
| Scenes, schedules, measurement history (no AD call found; inferred) | Weather and energy price virtual channels, synced ESP update list (R5) |
| | Unlocking a manufacturer-locked device (M5): likely, not confirmed |

Ostoja signs in by address and token, not through AD (see `ostoja-assumptions.md`), so none of this blocks M8 with
virtual devices unless push is wanted. Medium (inferred).

An unregistered instance still tries AD: the ESP update and forecast commands and the server's push token fetch are
not gated on registration (`SuplaAutodiscover.php:369-376`; `remote_gateway_access_token_provider.cpp:221-233`). Medium.

## 6. Later move: what M8 must not block

A device changes server only by changing its own server setting and registering again (research 2026-11-11, K11;
`analysis/findings/core-device-registration-switchover.md`). Not repeated here. Server-side additions:

| # | Finding | Source | Confidence |
| --- | --- | --- | --- |
| M1 | A device new to the server is accepted only while the account's device registration window is open, else `REGISTRATION_DISABLED`; the default is 7 days for a new account and 24 h after a manual enable. | `core/device/call_handler/abstract_register_device.cpp:193-197`; `core/device/device_dao.cpp:279-280`; `cloud/src/DependencyInjection/Configuration.php:46-51` | High |
| M2 | The account's device limit must have room, else `DEVICE_LIMITEXCEEDED`; a location must exist. | `abstract_register_device.cpp:199-215` | High |
| M3 | The device is identified by (user, GUID). On a new server it is a new row: ids, captions, channel settings, schedules, scenes, groups and history are not carried over by the device (inferred from the schema and K11). Moving back finds the old row on the old server only if it was not deleted there. | research 2026-11-11, `core-device-registration-switchover.md` sections 2 and 5 | High (identity), Medium (consequence) |
| M4 | E-mail registration uses the account e-mail on the device, so an own account with the same e-mail keeps one device setting fewer to change (inferred). | same, section 1 | Low |
| M5 | Locked devices (protocol 22 and later, flag `DEVICE_LOCKED`): a new row is refused with `DEVICE_LOCKED` until unlocked, and unlocking goes through AD (request code by e-mail, then confirm). A device that sets this flag may therefore need a registered instance to move in. Which products set it is unknown. | `abstract_register_device.cpp:523-563`; `cloud/src/Controller/Api/IODeviceController.php:425-432, 513-545`; `SuplaAutodiscover.php:396-454` | High (server), Low (effect on real products) |
| M6 | Account data: no account export or import was found in `supla-cloud` (no such command or route). Measurement history can be downloaded per channel (CSV; the FAQ also names ODS, XLSX, HTML); no import route was found. The FAQ says a move "is not always automatic" and advises exporting history before migrating. | `cloud/src/Controller/Api/ChannelMeasurementLogsController.php:736`; https://supla.org/en/faq (read 2026-12-24) | Medium (absence by search) |

So that nothing is closed off (inferred, options for the design, not decisions):

- A stable domain name that satisfies Q2 and Q3: devices, apps and the AD registration all hold it.
- A publicly trusted certificate if registration is wanted later (Q5); trust by devices is `network-tls`.
- History export from `cloud.supla.org` must happen before a device is deleted there.
- Keep the database backup: the target token and device identities live in it.

## Contradictions

- Issue #1109 (supla-cloud 26.11.02) says the broker's probe is blocked for private addresses by
  `SuplaHttpClient::isProhibitedIp()`. The local checkout has no such method, so the released code differs from it.
- The brief and `supla.org` wording suggest registration relates to app sign-in by e-mail; the code does not support
  that for a private instance (R6). A forum snippet (old, undated) says e-mail auto-detection needs an own AD server.

## Lower-evidence reports (forum, search snippets only; unverified)

- Thread "v26.02 - powiadomienia PUSH na prywatnych instancjach"
  (https://forum.supla.org/viewtopic.php?p=233062, seen 2026-12-24): a Docker self-hoster gets repeated "could not get
  any token from AD server" errors. Resolution not visible. Low.
- A Polish forum thread says integrations with Google, Alexa and others require registering the instance
  (https://forum.supla.org/viewtopic.php?t=9195, seen as a snippet). Low.

## Rejected Information

| # | Information | Source | Rejection Reason | Re-include If |
| --- | --- | --- | --- | --- |
| 1 | Community push workaround through Pushover (`supla-pushover` fork) | https://github.com/lukbek/supla-pushover (search result) | Unofficial fork, not registration | Push is wanted without registering |
| 2 | Proposed "outbound-only" registration mode | supla-cloud issue #1109 | A proposal, not a feature; M8 has a public address | The server moves behind NAT or VPN |
| 3 | Broker-only behaviour: `supla:ad:set-ips`, new-account server routing, password reset forwarding | `SetAutodiscoverIpsCommand.php`; `UserController.php:365-580` | Applies to Supla's own clouds | An own broker is considered |
| 4 | MQTT broker settings | `cloud/config/packages/supla.yaml:33-39` | Not part of registration (`stack`, `virtual-devices`) | MQTT integration replaces assistants |
| 5 | Weak GUID and AuthKey generator in reference tools | research 2026-11-11, switchover findings section 6 | Belongs to virtual devices and security | Virtual devices use those tools on the public server (worth passing to `network-tls`) |

## Gaps

- AD's own code and terms are not available: what it stores, how long, whether it approves or expires registrations,
  and what it charges or limits (only a push limit field was seen).
- The Terms and Conditions and privacy text behind the registration form were not read.
- Not verified by running: push after registration, voice assistant linking to a private instance, U3, U4, Q5.
- Whether voice assistants need keys of the operator's own, as the FAQ's general wording allows.
- Which real devices set the lock flag, and whether unlock works from an unregistered instance.
- The iOS push path was not read beyond the server's APNs client; how iOS behaves when e-mail lookup finds nothing was
  not read.
- `forum.supla.org` refuses automated requests; only search snippets were used.
- The released images may differ from the local checkouts (see Contradictions).

## Open questions for the design

1. Is push to the official apps wanted in M8? It is the main reason to register; it sends instance URL, owner e-mail
   and notification content to Supla.
2. Are voice assistants wanted? Same dependency, plus Supla-operated bridges (V3).
3. Which domain name, given Q2 and Q3, and is its certificate publicly trusted?
4. If not registering, should outbound traffic to AD be blocked (U4)?
5. For the later move: is losing ids, settings and history acceptable, or is a data migration needed?

Spike candidates: register a throwaway instance and undo it (needs the engineer's consent); check outbound AD traffic
of an unregistered stack; try a locked-flag virtual device.
