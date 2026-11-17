# Mill Norway: cloud API, local Gen3 API, devices, OSS references (RQ5)

Gathered 2026-11-11 via WebSearch/WebFetch. Research stops at evidence; no decisions. Layers: Big Picture, Implementation.

## Headline findings
1. No official Mill cloud API documentation or developer portal was found (several searches). The cloud API is used by the official Mill app and reverse engineered by the community. Only contact found: integrations@millnorway.com (Homey listing). Confidence: Medium (absence of evidence).
2. Mill publishes an official local API spec for Gen3 heaters and Gen3 Wi-Fi sockets: https://github.com/Mill-International-AS/Generation_3_REST_API (API version 0x220727, dated 27.07.2022).
3. No local API evidence for air purifiers. Purifiers (Silent Pro / Silent Pro Compact) are listed as cloud-only by the Homey app. The Home Assistant `mill` integration and pymill do not name purifiers.
4. Exact models of the engineer's socket and purifier are unknown: open question for engineer (Gen2 socket vs Gen3 socket decides whether the local API applies; purifier model APSILENT vs APSILENTCO).
5. The engineer-facing GitHub orgs `Mill-Norway` returned 404. The real org is `Mill-International-AS`.

## 1. Cloud API (unofficial, reverse engineered)
Source: https://raw.githubusercontent.com/Danielhiversen/pymill/master/mill/__init__.py (fetched 2026-11-11; Python lib `millheater`, repo https://github.com/Danielhiversen/pymill, MIT, 184 commits, no GitHub releases shown).
- Base URL: `https://api.millnorwaycloud.com/`
- Login: `POST customer/auth/sign-in` JSON `{"login","password"}` (Mill app account credentials). Response gives `idToken` (used as access token) and `refreshToken`.
- Token lifetime: read from JWT `exp` claim; fallback `TOKEN_DEFAULT_LIFETIME = 10` minutes.
- Refresh: `POST customer/auth/refresh` with `Authorization: Bearer <refresh_token>`; 401 triggers full re-login.
- Endpoints seen: `GET customer/details` (user id); `GET houses` (`ownHouses`); `GET houses/{home_id}/devices/independent`; `GET houses/{home_id}/devices` (rooms with devices); `GET rooms/{room_id}/devices`; `POST devices/{device_id}/statistics` (`{"period":"daily|hourly","year","month","day"}`); `POST rooms/{room_id}/temperature` (`roomSleepTemperature`, `roomAwayTemperature`, `roomComfortTemperature`); `PATCH devices/{device_id}/settings` (`{"deviceType","enabled","settings":{...}}`; keys include `operation_mode`, `temperature_normal`, `max_heater_power`, `lock_status`, `open_window`, `regulator_type`, `predictive_heating_type`, `night_saving_mode_active`, `frost_protection_active`, `additional_socket_mode`).
- Device classes in the lib: Heater, Socket (subclass of Heater, adds humidity and cooling mode), Sensor (temperature, humidity, TVOC, eCO2, PM values per fetch summary). Purifiers: not supported; other types log "Unsupported device type".
- Rate limits: no documented limit. Client handles HTTP 429 (`TooManyRequestsError`), serves stale cache, retries timeouts with backoff. So limits exist in practice but values are unknown.
- Terms of use for third parties: not found. Mill's own Homey listing is "Mill Norway Official" integration using app credentials (https://homey.app/sv-se/app/com.millnorway/Mill-WiFi/), so a vendor-sanctioned third-party path exists but its terms were not located.
- Stability: Homey changelog v1.5.23 "fixed a problem where the app stopped communicating with Mill's servers after a time, requiring manual re-authentication"; Homey forum reports cloud dropouts (https://community.homey.app/t/app-pro-mill-heating/87777). Medium confidence.
- Other clients: npm `millheat-api` (unofficial; https://socket.dev/npm/package/millheat-api), openHAB `Millheat` binding uses the cloud via reverse engineering (https://community.openhab.org/t/millheat-local-api-development-questions/160139, Nov 2024).
- Cloud also has concepts absent locally: rooms and weekly schedules (same openHAB thread, 8 Nov 2024).
- Note: pymill fetched via a summarising fetch tool; endpoints should be re-verified against the source before design.

## 2. Local API on Gen3 devices (official)
Source: https://github.com/Mill-International-AS/Generation_3_REST_API (README "Millheat heater Gen. 3 local WiFi Control API", version 0x220727, 27.07.2022; licence not visible).
- Device types covered: Gen3 panel heaters, convection heaters, oil heaters, Wi-Fi sockets. Purifiers not listed.
- Transport: HTTP server on the device (modes: joined to router Wi-Fi, or access point at 192.168.4.1). Port not stated (presumably 80). JSON bodies, GET read / POST write; responses carry `result` and `status` (`ok` or error strings).
- Enabling: no separate enable step described; find IP in router client list. Provisioning via `POST /device-config` (AP mode) or BLE.
- Auth: none by default. `POST /set-api-key` sets a key; device restarts and switches from HTTP to self-signed HTTPS; every request then needs the key in header `Authentication`. README warning: key can be reset only by factory reset.
- Endpoints (basic): status, soft/hard reset, reboot, temperature calibration offset, control status, operation mode, commercial/child lock, open window, weekly program, non-repeatable timers, display unit, set temperature, oil heater power, predictive heating type, overwrite weekly program, vacation mode, timezone offset, set temperature in independent mode, additional socket mode (sockets only, value 0-4). Advanced: PID params, cloud communication (GET status; POST disables cloud completely, reboot needed), OTA update, config parameter, max heater power, Wi-Fi scan, device config, hysteresis, limited heating power, controller type, custom name, increase/decrease temperature, set API key.
- Telemetry: control-status example has `current_power` (W) and `connected_to_cloud`; no energy-counter field in the example.
- Polling only: no subscription/notification (openHAB thread, 8 Nov 2024). Offline/off devices stop answering.
- OSS client: https://github.com/Danielhiversen/pyMillLocal (PyPI `mill-local`, MIT, 66 commits; v0.5.0 pinned by HA manifest). Uses plain `http://<ip>` with endpoints `/status`, `/control-status`, `/temperature-calibration-offset`, `/set-temperature` (`{"type":"Normal","value":x}`), `/operation-mode` (`"Control individually"`, `"OFF"`, `"Weekly program"`, `"Independent device"`), `/oil-heater-power`. No auth header support in that code (fetched source), so API-key mode appears unsupported there. Medium confidence.

## 3. Device specifics
Socket (Gen3 Wi-Fi socket; Gen2 socket and "smart WiFi Plug" also exist per Homey listing)
- Power: HA Mill sensor.py gives sockets `current_power` (W), `control_signal` (%), day and year energy consumption (kWh, from cloud statistics), humidity. Source: https://raw.githubusercontent.com/home-assistant/core/dev/homeassistant/components/mill/sensor.py
- On/off, individual control mode, schedules (weekly program, timers, vacation mode) exist in local spec; cloud adds rooms and weekly schedule. Homey flow cards: on/off, toggle, individual control (plugs and sockets), energy meter, current.
- Whether a plain on/off for a socket is `operation_mode` "Control individually"/"OFF" locally: inferred from pyMillLocal enum, not confirmed. Low-Medium.

Air purifier (Mill Silent Pro APSILENT, Silent Pro Compact APSILENTCO; models of the owner unknown)
- Cloud only per Homey listing (Homey Bridge required): https://homey.app/sv-se/app/com.millnorway/Mill-WiFi/
- Homey triggers expose PM1, PM2.5, PM10, CO2, TVOC, temperature, humidity (Homey card list is for the whole app, not purifier-specific; attribution to purifier is Medium-Low).
- Retail specs: 8 fan levels, HEPA 13, PM1/PM2.5/PM10 sensors, filter change indicator, timer, Wi-Fi + Mill app (https://www.wasserman.eu/en/p/mill-silent-pro-compact-air-purifier-white-1501835, https://www.komplett.no/product/1213205/hjem-fritid/klima-varme/luftrensere/mill-silent-pro-luftrenser; retailer data, conflicting CADR figures).
- Fan modes, filter state, TVOC/eCO2 for the purifier via the API: not documented anywhere found. The Mill Sense Air sensor (separate product) gives temperature, humidity, TVOC, eCO2 (HA forum https://community.home-assistant.io/t/add-suport-for-mill-sense-air-indoor-climate-sensor/345022); HA's Sensor class carries these.
- Gap: the purifier's cloud payloads would need traffic capture of the Mill app; no OSS reference found. Note the unrelated brand "Mila" has milasdk, do not conflate.

## 4. Open-source references
| Item | URL | Notes |
|---|---|---|
| HA `mill` integration | https://www.home-assistant.io/integrations/mill/ ; https://github.com/home-assistant/core/tree/dev/homeassistant/components/mill | manifest: iot_class `local_polling`, connectivity cloud+network, requires `millheater==0.14.1`, `mill-local==0.5.0`, codeowner @danielhiversen; files climate, number, sensor, services, coordinator. Docs mention heaters only; 1,617 installs |
| pymill (`millheater`) | https://github.com/Danielhiversen/pymill | cloud client, MIT |
| pyMillLocal (`mill-local`) | https://github.com/Danielhiversen/pyMillLocal | local client, MIT, subset of endpoints |
| Official Gen3 spec | https://github.com/Mill-International-AS/Generation_3_REST_API | primary local source |
| `home_assistant_mill`, `mill_local` repos | https://github.com/Danielhiversen/mill_local returned 404 (real name pyMillLocal); home_assistant_mill not fetched | |
| Homey app | https://homey.app/sv-se/app/com.millnorway/Mill-WiFi/ | v1.5.23, official Mill-backed; covers purifier, plugs, sockets |
| openHAB Millheat | https://community.openhab.org/t/millheat-local-api-development-questions/160139 | cloud binding exists; local binding in development (2024) |
| Homebridge | https://socket.dev/npm/package/homebridge-mill-local | exists (npm), not examined |

## 5. Open questions for the engineer
- Exact socket model and generation (Gen2 vs Gen3) and purifier model.
- Whether the Mill app account has a way to obtain officially sanctioned cloud access (contact integrations@millnorway.com).
- Whether traffic capture of the Mill app is acceptable for purifier payloads.

## Rejected Information
| # | Information | Source | Rejection Reason | Re-include If |
|---|---|---|---|---|
| 1 | Heater-specific features (PID, oil-heater power levels, open window) | Gen3 spec, pymill | Owner has no heater | Heaters added to scope |
| 2 | Mila / milasdk air purifier library | HA forum | Different brand | Owner's purifier turns out to be Mila |
| 3 | Retailer CADR/noise figures | komplett.no, galaxus | Marketing specs, conflicting | Hardware sizing matters |
| 4 | Unrelated Norwegian developer portals | search results | Not Mill | never |

## Actor Relevance
No actors defined.
