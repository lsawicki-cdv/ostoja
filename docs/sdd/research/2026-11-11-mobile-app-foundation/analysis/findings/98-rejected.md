# Rejected Information

Research question: see `00-summary.md`.
Scope: the four Supla repos, public Supla/Auraton/Mill sources and Flutter testing tools; no design or tool decisions,
no Rust firmware internals (`../../planning/research-plan.md`).

## Out of Scope (Different Module/Component)

| # | Information | Source | Why Rejected | Re-include If |
| --- | --- | --- | --- | --- |
| 1 | Alexa and Google Home bridges (cloud integrations, server clients, IPC hooks) | `IntegrationsController.php:46-170`; `supla-server/src/amazon/*`, `src/google/*`; wiki server commands | Voice assistants, not mobile client core | Roadmap includes voice-assistant parity |
| 2 | OCR camera, OpenWeather, energy-price integrations; OCR IPC and config | `IntegrationsController.php`; svrcfg OCR block | Feature-specific integrations | Roadmap includes OCR/meter photos |
| 3 | ESP firmware update endpoints and sync command | `SynchronizeEspUpdatesCommand.php:41` | Device OTA | Device OTA in scope |
| 4 | Direct-link public executor | `ExecuteDirectLinkController.php:100-350` | Non-app execution path | Direct-link parity required |
| 5 | Device config, CALCFG/calibration and sub-device pairing calls | `proto.h:218-302`, `:2173-2272`, `:302-`; device handlers | Device-configuration protocol | Parity includes device settings/calibration/pairing screens |
| 6 | supla-dev hardware drivers, channel-io, ESP/mbedTLS branches | `supla-dev/src/*`, `supla-common/supla-socket.c` | Firmware internals excluded | Rust device work starts |
| 7 | Action/value-based triggers, auto-gate closing, scheduler math | supla-server, sql | Automation engine internals | Schedules/automations designed |
| 8 | MQTT topic composition and HA discovery payloads; HA Supla integration (port 8883) | `mqtt_channel_message_provider.cpp:838-1453`; home-assistant.io | Third-party integration | MQTT chosen as client transport |
| 9 | Frontend (Vue) and Cypress e2e internals | `frontend/`, `.drone.yml:22-56` | Web UI | Web UI parity in scope |
| 10 | Varilight vendor dimmer support | Android `strings.xml:331`, legacy Java | Vendor-specific | Third-party device parity |
| 11 | Non-Auraton Supla devices (Zamel, Somef, Peveko); Auraton Tuya thermostats | supla.org devices/partners; retailer manuals | Not the engineer's devices / not Supla | Engineer owns them |
| 12 | Mill heater features; Mila purifier library | Gen3 spec, pymill; HA forum | Engineer has no heater / different brand | Heaters added; purifier turns out to be Mila |
| 13 | Community gist adding events to self-hosted cloud | gist (unread) | Unofficial modification | Realtime alternatives evaluated |

## Out of Scope (Different Information Layer)

| # | Information | Source | Why Rejected | Re-include If |
| --- | --- | --- | --- | --- |
| 1 | Full Autodiscover broker flows (`/users`, `/mapped-client*`, `/target-cloud-*`, `/unlock-device`) | `SuplaAutodiscover.php:96-453` | Multi-cloud internals; mobile-login touch points summarised | Multi-cloud/broker support in scope |
| 2 | Brute-force audit, password hashing/md5 migration, voters, error payloads | `src/Auth/*`, `src/Model/Audit/*` | Implementation detail below the API contract | Security review of login |
| 3 | Account lifecycle e-mail, captcha, password reset | `UserController.php:365-569` | Route existence is enough here | Account features designed |
| 4 | Electricity-meter specific log types and retention | `ChannelMeasurementLogsController.php:428-445` | Generic history shape covered | EM channels in mobile scope |
| 5 | TimescaleDB procedures, migrations, monolog config, cyclic maintenance commands | `migrations/`, `src/Command/*` | Storage/ops internals | Cloud reimplementation storage/ops design |
| 6 | Individual test-case names, mock internals, build settings | iOS `SUPLATests/**`, `project.pbxproj` | Counts and boundaries suffice | Mapping tests to a Flutter pyramid |
| 7 | SRPC message-structure catalogue (`TCS_*`, `TSC_*`) and HVAC param structs | `proto.h` | Message-level detail for the Rust server phase | Rust cloud protocol implementation |
| 8 | Legacy UIKit/Java shells and ObjC SRPC wrappers | iOS `LegacyDetail/`, `SuplaClient.m`; Android legacy activities | Same features, older UI layer | UI-stack migration or full screen inventory |
| 9 | Chart-library patch, Hpple parser, Firebase BOM, Podfile versions | supla-ios, supla-android | Dependency detail | Dependency audit |
| 10 | Electricity-meter/Core Data storage model | iOS `SUPLA.xcdatamodeld` | Data-model detail | Offline caching designed |
| 11 | Third-party libraries (crypt_blowfish, date/tz incl. `CURLOPT_SSL_VERIFYPEER false` in tz download, MQTT-C) | supla-server | Third-party code, not protocol path | tz download or library choice reviewed |
| 12 | supla-afl fuzzing, core test infrastructure | supla-core | Backend test infrastructure | Backend test strategy compared |

## Out of Scope (Solution Not Problem)

| # | Information | Source | Why Rejected | Re-include If |
| --- | --- | --- | --- | --- |
| 1 | Device-farm pricing (Firebase Test Lab, emulator.wtf, BrowserStack), Allure, Very Good CLI | Patrol docs, vendor blogs | Tool/cost decisions belong to design | CI strategy evaluated |
| 2 | Ostoja design implied by the transport split | n/a | Design decision | Design phase |

## Insufficient Evidence

| # | Information | Source | Why Rejected | Re-include If |
| --- | --- | --- | --- | --- |
| 1 | Redroid / Docker Android without KVM | blog, search summary | Single blog source; host has KVM | KVM unavailable on CI |
| 2 | Appium, Detox | search results | No primary source | Broader tool survey wanted |
| 3 | Retailer CADR/noise figures for Mill purifier | komplett.no, galaxus | Marketing, conflicting | Hardware sizing matters |

## Not reproduced

| # | Information | Source | Why Rejected | Re-include If |
| --- | --- | --- | --- | --- |
| 1 | Drone CI encrypted secrets; account-deletion hash path | supla-android `.drone.yml:1-16`, `strings.xml:26-27` | Secrets / environment-specific | Never (secrets); endpoint must be copied (path) |
| 2 | Box price, Supla Data Act PDF, Zamel support pages, stale `docs/agents/domain.md` pointers, licence and contribution docs | various | Off topic (licence noted as GPL-2.0 in summary) | Procurement, compliance or licence analysis in scope |

## Summary

- Findings files: 15 (categories: 8)
- Rejected items consolidated: 34 (deduplicated from ~60 rows across files)
