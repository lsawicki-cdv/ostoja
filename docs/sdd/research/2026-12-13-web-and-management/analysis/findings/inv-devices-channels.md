# Findings: devices, subdevices and channels (category inv-devices-channels)

Source checkout: `/home/lsawicki/Projects/CDV/supla/supla-cloud/` (read-only). Local only: no live probe, no web.
Evidence tags: **verified** = seen in code or frontend source; **declarative** = stated without proof.
Scope notes: `ROLE_*` names are Symfony roles; a PAT or webapp token gets them from its scopes (see `src/Auth/SuplaOAuth2Authenticator.php:80-108`).

## 1. Inventory

Columns: feature | method and path | scope (role) | PAT or webapp-only | destructive effect | source (controller / frontend)

| Feature | Method and path | Scope (role) | PAT or webapp-only | Destructive effect | Source |
| --- | --- | --- | --- | --- | --- |
| List devices | GET `/iodevices` (`include=channels,location,connected,accessids`) | `iodevices_r` (`ROLE_IODEVICES_R`) | PAT | none | `IODeviceController.php:123-124`, `frontend/src/api/devices-api.js:5` |
| Get device | GET `/iodevices/{id}` and by GUID `/iodevices/{guid}` | `iodevices_r` | PAT | none | `IODeviceController.php:199-200`, `:253-254` |
| Edit device (enabled, comment, location, config) | PUT `/iodevices/{id}?safe=` | `iodevices_rw` | PAT | disabling the device disables dependent schedules/reactions; moving location updates dependants; `safe=1` returns 409 instead | `IODeviceController.php:280-281`, `devices-api.js:15-17`, `device-details-tab-settings.vue:117-130` |
| OTA check for updates | PATCH `/iodevices/{id}` `{action:"otaCheckUpdates"}` | `iodevices_rw` | PAT | none (device-side) | `IODeviceController.php:367-368`, `devices-api.js:18-20` |
| OTA perform update | PATCH `/iodevices/{id}` `{action:"otaPerformUpdate"}` | `iodevices_rw` | PAT | firmware update on device | same, `devices-api.js:21-23` |
| Factory reset (remote) | PATCH `/iodevices/{id}` `{action:"factoryReset"}` | `iodevices_rw` | PAT (no webapp check in code) | device factory reset; the cloud does not delete the device record here; frontend confirms with a modal | `IODeviceController.php` action branch `factoryReset`, `devices-api.js:24-26`, `device-remote-factory-reset-button.vue` |
| Set device config-mode password | PATCH `/iodevices/{id}` `{action:"setCfgModePassword", password}` (5-64 chars) | `iodevices_rw` **and** `ROLE_WEBAPP` | **webapp-only** (`Assertion::true($this->isGranted('ROLE_WEBAPP'))`) | changes device password | `IODeviceController.php` branch `setCfgModePassword`, `devices-api.js:27-29` |
| Enter config mode | PATCH `{action:"enterConfigurationMode"}` | `iodevices_rw` | PAT | device goes to config mode | `IODeviceController.php` branch, `device-enter-configuration-mode-button.vue` |
| Remote restart | PATCH `{action:"restartDevice"}` | `iodevices_rw` | PAT | device restart | `IODeviceController.php` branch, `device-remote-restart-button.vue` |
| Identify device | PATCH `{action:"identifyDevice"}` | `iodevices_rw` | PAT | none | `IODeviceController.php` branch, `device-identify-device-button.vue` |
| Set device clock | PATCH `{action:"setTime", time}` | `iodevices_rw` | PAT | device clock changed | `IODeviceController.php` branch, `device-set-time-button.vue:45` |
| Pair subdevice | PATCH `{action:"pairSubdevice"}` | `iodevices_rw` | PAT | device enters pairing | `devices-api.js:30-32`, `device-pair-subdevice-button.vue:93` |
| Request device unlock code by e-mail | PATCH `{action:"unlock", email}` | `iodevices_rw` | PAT | e-mail sent to given address | `IODeviceController.php` branch `unlock`, `device-unlock.vue:58` |
| Confirm device unlock | PATCH `/confirm-device-unlock/{device}` `{code}` | **none (no `@Security`)** | **public route (see section 4)** | device unlocked | `IODeviceController.php:513`, `security.yaml:62` |
| Delete device (with channels) | DELETE `/iodevices/{id}?safe=` | `iodevices_rw` | PAT | removes device, **all its channels**, and dependants; `safe=1` returns 409 with dependency list | `IODeviceController.php:468-469`, `devices-api.js:12-14`, `device-details-page.vue:74-80` |
| List subdevices | GET `/subdevices` | `iodevices_r` | PAT | none | `IODeviceController.php:446-447`, `subdevices-api.js:4-7` |
| Identify / restart subdevice | PATCH `/channels/{id}/subdevice` `{action:"identify"|"restart"}` | `channels_rw` | PAT | subdevice restart | `ChannelController.php:721`, `subdevices-api.js:8-13` |
| List device channels | GET `/iodevices/{id}/channels` | `channels_r` | PAT | none | `ChannelController.php:613-614` |
| List channels | GET `/channels` (`include=state,connected,...`) | `channels_r` | PAT | none | `ChannelController.php:156-157`, `channels-api.js:5-17` |
| Channels state (bulk) | GET `/channels/states` | `channels_r` | PAT | none | `ChannelController.php:225-226`, `channels-api.js:25-28` |
| Get channel | GET `/channels/{id}` | `channels_r` | PAT | none | `ChannelController.php:270-271`, `channels-api.js:18-24` |
| Edit channel (caption, function, location, hidden, icon, config) | PUT `/channels/{id}?safe=` | `channels_rw` | PAT | changing function clears config and dependants (`clearDependencies`); hiding/moving propagates to dependants; `safe=1` returns 409 with dependency list | `ChannelController.php:315-317`, `frontend/src/channels/channel-details-page.vue:329-373` |
| Channel action (open, close, turn on, etc.) | PATCH `/channels/{id}` `{action, ...}` | `channels_ea` | PAT (open on flooded or manually closed valve is webapp-only, see section 4) | physical action (e.g. shutter, gate, valve) | `ChannelController.php:528-529`, `channels-api.js` (via Ostoja; see section 5) |
| Reset counters | PATCH `/channels/{id}/settings` `{action:"resetCounters"}` | `channels_rw` | PAT | **resets meter counters** (irreversible in the cloud) and OCR counter when OCR is on | `ChannelController.php:554-555`, `patchChannelSettingsAction` branch `resetCounters`, `channel-params-meter-reset.vue:33-36` |
| Recalibrate shutter | PATCH `/channels/{id}/settings` `{action:"recalibrate"}` | `channels_rw` | PAT | device motion calibration | same, `channel-params-controllingtherollershutter-recalibrate.vue:41` |
| Mute alarm | PATCH `/channels/{id}/settings` `{action:"muteAlarm"}` | `channels_rw` | PAT | none | same, `channels-api.js:29-31` |
| OCR take photo / mark last valid | PATCH `/channels/{id}/settings` `{action:"ocr:takePhoto"|"ocr:markLastMeasurementValid"}` | `channels_rw` | PAT | marks a measurement valid/invalid | same, `ocr-settings-form.vue:194`, `ocr-history.vue:94` |
| Refresh extended state | PATCH `/channels/{id}/settings` `{action:"refreshState"}` | `channels_rw` | PAT | none | same, `channel-extended-state-display.vue:95` |
| Delete channel | DELETE `/channels/{id}?safe=` | `channels_rw` | PAT | removes channel, dependants, and channels removed with it; `safe=1` returns 409 | `ChannelController.php:628-636`, `channel-delete-button.vue:57` |
| Create virtual channel (data source) | POST `/channels` `{virtualChannelType, virtualChannelConfig}` | `channels_rw` | PAT | creates a channel; limited by the account's `virtualChannels` limit | `ChannelController.php:749-760`, `channels-api.js:32-34` |
| Measurement log items | GET `/channels/{id}/measurement-logs` (`afterTimestamp`, `beforeTimestamp`, `order`, `logsType`, `limit` ≤ 10000, `offset`) | `channels_r` | PAT | none | `ChannelMeasurementLogsController.php:506-507`, `:59`, `channel-measurements-storage.js:141,164` |
| Delete measurement history (all types) | DELETE `/channels/{id}/measurement-logs` (no `safe` guard) | `channels_rw` | PAT | **deletes the whole history of the channel** (all log tables) | `ChannelMeasurementLogsController.php:673-675`, `channel-measurements-download.vue:65-67` |
| Delete voltage aberrations (per phase or all) | DELETE `/channels/{id}/measurement-logs?logsType=voltageAberrations&phase=1-3` | `channels_rw` | PAT | deletes voltage-aberration rows (one phase or all) | `ChannelMeasurementLogsController.php:673-689`, `channel-voltage-history.vue:362` |
| History CSV (zip) | GET `/channels/{id}/measurement-logs-csv?logsType=` | `channels_files` (implied by `channels_r`) | PAT; also reachable with the webapp's download token in the query string | none | `ChannelMeasurementLogsController.php:733-734`, `channel-measurements-download-form.vue:71`, `common/filters.js:13-16` |
| Obsolete log endpoints (`temperature-log-*`, `temperature-and-humidity-*`) | GET `/channels/{id}/temperature-log-count`, `…-items`, etc. | `channels_r` | PAT | none; return 404 from API 2.2 on | `ChannelMeasurementLogsController.php:353-412` |

## 2. Scope and role mapping for these features

- Role hierarchy: `ROLE_CHANNELS_RW > ROLE_CHANNELS_R > ROLE_CHANNELS_FILES`; `ROLE_IODEVICES_RW > ROLE_IODEVICES_R` (verified, `config/packages/security.yaml:79-83`). Therefore `channels_rw` implies `channels_r` and `channels_files`; `iodevices_rw` implies `iodevices_r`.
- `channels_ea` is a separate scope (`ROLE_CHANNELS_EA`) used only for `PATCH /channels/{id}`; it does not imply `channels_r` by hierarchy, but `OAuthScope::addImplicitScopes` only adds `_r` for `_rw` scopes (`src/Auth/OAuthScope.php:69-80`, verified). Thus a token with only `channels_ea` cannot read `/channels/{id}` (declarative from code path, not probed).
- Known scope list for this category: `channels_r`, `channels_rw`, `channels_ea`, `channels_files`, `iodevices_r`, `iodevices_rw` (`src/Auth/OAuthScope.php:138-160`, verified). The scope list is repeated in category 5 (auth-scopes).
- `channels_files` is special: a token that carries it may be passed in the URL or form body (`src/Auth/SuplaOAuth2Authenticator.php:96-108`, verified); the webapp's login returns a `download_token` with that scope (`src/Auth/SuplaOAuth2.php:100-110`, verified). This is how the web UI downloads CSV and icons without an Authorization header (`frontend/src/common/filters.js:13-16`).

## 3. Destructive or hard-to-undo effects

| Effect | Guard in code | Source |
| --- | --- | --- |
| Device delete removes all channels and dependants | `safe=1` returns 409 with dependency list; otherwise immediate | `IODeviceController.php:468-500` |
| Device disable disables dependent schedules/reactions | `safe=1` returns 409 | `IODeviceController.php` PUT branch, `getItemsThatDependOnEnabled` |
| Channel delete | `safe=1` returns 409; channel must be `isDeletable()` (conflict, always-allow flags, or virtual) else 403 | `ChannelController.php:638-700`, `IODeviceChannel.php:540-546` |
| Channel function change clears config and dependants | `safe` / `changesConfirmed` returns 409; blocked if another channel requires it | `ChannelController.php:330-380` |
| Reset meter counters | Only if `resetCountersAvailable` in config; no confirmation in API | `ChannelController.php` `resetCounters` branch |
| Delete measurement history (all) | No `safe` guard, no confirmation in API; the web UI asks once | `ChannelMeasurementLogsController.php:677-710` |
| Delete voltage aberrations | No `safe` guard | `ChannelMeasurementLogsController.php:677-689` |
| Factory reset device | No webapp-only check; the web UI shows a modal confirm | `IODeviceController.php` `factoryReset` branch |
| Set device password | Webapp-only | `IODeviceController.php` `setCfgModePassword` branch |

## 4. Access-control observations (verified from code)

1. `PATCH /api/confirm-device-unlock/{device}` has no `@Security` annotation (`IODeviceController.php:513-528`). The firewall's `access_control` lists `confirm` as a public prefix with no end anchor: `^/(api/(v?\d\.\d\.\d/)?(…|confirm|…))` (`config/packages/security.yaml:62`). The regex therefore also matches `/api/confirm-device-unlock/…`, which is public. The action checks only that the device is locked and that the unlock code matches (`ad->unlockDevice`). Declarative: this is intentional (the code comes from an e-mail), but it is the only device write reachable without authentication. Category 5 should confirm the firewall behaviour.
2. The valve OPEN guard for a flooded or manually closed valve is relaxed only for webapp tokens (`src/Model/ChannelActionExecutor/OpenActionExecutor.php:45-60`, verified). A PAT gets 409 in that state. (Declarative: Ostoja's ADR-0013 applies the confirm rule to valve OPEN; not checked here.)
3. `setCfgModePassword` needs `ROLE_WEBAPP` (`IODeviceController.php`, branch `setCfgModePassword`), so it is the one device action a PAT cannot do.
4. Factory reset and restart need only `iodevices_rw`, so a PAT can do them.

## 5. Ostoja today (for the gap view; verified by grep of `apps/mobile/lib`)

- `entry/adapters/supla_cloud_rest_client.dart:98` reads `channels/<id>`.
- `:399` PUTs `channels/<id>` with only `caption`.
- `:430` PATCHes `channels/<id>` (channel actions).
- `:454` reads `channels/<id>/measurement-logs` (history).
- No Ostoja code calls `iodevices`, `subdevices`, `DELETE`, `measurement-logs-csv`, `settings` actions, or the device PATCH actions (grep of `lib/` for `iodevices` and `subdevices` returned no hits).

## 6. Observations about the web UI code

- `frontend/src/channels/channel-voltage-history.vue:235` sends `behforeTimestamp` (typo). The API reads `beforeTimestamp` (read in `ChannelMeasurementLogsController.php`, the `getMeasurementLogsAction` branch around line 512). The filter is never applied; paging uses only `offset`. Verified.
- The API docs state `limit` "from 1 to 5000" (`ChannelMeasurementLogsController.php:436`), but the code allows 10000 (`:59`, `:170`). Verified discrepancy. Ostoja's fake cloud is documented to use the code value (declarative, from the project CLAUDE.md).
- `PUT /channels/{id}` and `PUT /iodevices/{id}` accept `config` plus `configBefore` (merge-on-conflict model). The web UI sends `configBefore` copies (`channels-api.js:11-14`). Ostoja's caption PUT sends only `caption`, which is allowed.
- API version switch: many behaviours depend on the `version` request parameter (`src/Model/ApiVersions.php:35`, verified); for example, `safe` replaces `confirm` from API 2.4 (`IODeviceController.php` PUT branch; `ChannelController.php:300-305`). A client that sends no version gets the default version.

## 7. Confidence

- Endpoints, methods, roles and guards: **high** (read from annotations and code in the checkout).
- Destructive effects: **high** for the code paths; device-side effects (e.g. what a restart does on hardware) are **declarative**.
- PAT-capable vs webapp-only: **high** from code (`ROLE_WEBAPP` checks), except that `factoryReset` and `restartDevice` are PAT-capable by code, not by a live probe (not probed; out of this category).
- Not verified live: nothing was called on the account, as this category is local only.

## Rejected Information

| # | Information | Source | Rejection Reason | Re-include If |
| --- | --- | --- | --- | --- |
| 1 | Measurement-log CSV export details (zip layout, column names, XLSX building in the web UI) | `ChannelMeasurementLogsController.php:733-752`, `channel-measurements-download-form.vue` | Export format detail, not a feature-inventory fact | Design needs an offline export format |
| 2 | Channel config schema per function (`params/*.vue`, about 80 parameter editors) | `frontend/src/channels/params/` | Per-function UI detail; belongs to the "channels" configuration design | Scope includes a per-function settings editor |
| 3 | Device-side settings tabs (LED, screen brightness, Modbus, home screen, user interface) | `frontend/src/devices/details/device-details-tab-settings-*.vue` | Device firmware configuration; carried through the generic `config` field | Scope includes device settings UI |
| 4 | Thermostat and HVAC channel params and programs | `frontend/src/channels/hvac/`, `ChannelController` config | Channel actions and params for thermostats, covered by category 2 (automation) and the live-updates research | Scope includes thermostat programming |
| 5 | Subdevice pairing flow details (`pairingResult`) | `device-pair-subdevice-button.vue:58` | Pairing UX detail; the inventory only needs endpoint and method | Scope includes pairing support |
| 6 | Unlock e-mail content and code format | `ConfirmDeviceUnlockEmailNotification` | Message content, not an API fact | Scope includes account recovery flows |
| 7 | Virtual channel types and their config schema | `VirtualChannelFactory`, `VirtualChannelType` | Data-source integrations, category 4 territory | Scope includes data sources (integrations) |
