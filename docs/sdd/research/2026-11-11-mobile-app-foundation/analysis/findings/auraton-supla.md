# Auraton Smart in Supla (category auraton-supla, RQ4)

Date gathered: 2026-11-11. Confidence tags: High = official/manufacturer page or repo line; Medium = retailer/secondary; Low = forum snippet (forum.supla.org returned HTTP 403 to WebFetch, so only search-result snippets were seen).

## 1. How Auraton Smart integrates with Supla

| # | Finding | Source | Confidence |
|---|---|---|---|
| 1 | Supla announced (17 Jul 2024) a gateway between Supla and Auraton devices "equipped with an energy-efficient processor"; Auraton brand owner is Lars; planned range: thermostatic heads, underfloor strips, flood sensors, valves, thermostats, radio controllers. | https://www.supla.org/en/news/auraton-joins-supla | High |
| 2 | The product is the **AURATON Box** (AURSMC1101010V), "SUPLA System Gateway": Wi-Fi 2.4 GHz (802.11 b/g/n) + sub-GHz radio 868.150 / 868.450 / 869.800 MHz (11 dBm ERP), up to 50 paired AURATON Smart devices, USB-C 5 V, range 30 m indoor / 300 m open. | https://www.auraton.pl/en/offer/smart-home/smart-app/auraton-box ; https://onninen.pl/en/product/AURATON-BOX-AURATON-Box-gateway-SUPLA-gateway-AURSMC1101010V-687917 | High |
| 3 | Radio protocol between Box and devices is proprietary/unspecified: pages give only frequencies and "multi-channel communication"; no protocol name or spec found. NOT Zigbee/Z-Wave (none of those words appear in Auraton or Supla sources). | same as #2 | Medium (absence of evidence) |
| 4 | The Box registers in Supla Cloud as one Supla IO device (named "AURATON Box"); paired Auraton devices appear as sub-devices/channels under it. Evidence: cloud test fixture has iodevice "AURATON Box", manufacturer_id 18, `sub_device_id` column on channels, and a pairing_result JSON naming "AURATON Heat Monitor". | /home/lsawicki/Projects/CDV/supla/supla-cloud/tests/Integration/fixtures/issue-885.sql:7-10 (device row), :12-16 (channel with `sub_device_id`) | High (code) |
| 5 | Supla protocol defines manufacturer id `SUPLA_MFR_AURATON 18`; Supla server maps it to the string "Auraton" for MQTT discovery. | /home/lsawicki/Projects/CDV/supla/supla-core/supla-common/proto.h:599 ; /home/lsawicki/Projects/CDV/supla/supla-core/supla-server/src/mqtt/mqtt_message_provider.cpp:148-149 | High |
| 6 | Mobile add-wizard treats Wi-Fi SSIDs starting `AURATON-` (+ 4 or 12 hex) as known Supla device setup networks (Android and iOS). Box setup AP is named `AURATON-BOX`. | /home/lsawicki/Projects/CDV/supla/supla-android/app/src/main/java/org/supla/android/features/addwizard/model/Esp.kt:33 ; /home/lsawicki/Projects/CDV/supla/supla-ios/SUPLA/Model/Esp/Esp.swift:29 ; https://manuals.auraton.pl/en/manuals/auraton-box/ | High |
| 7 | No Auraton-specific code was found in the Android/iOS apps beyond the SSID prefix, and none in supla-core beyond the manufacturer id. `grep -ril auraton` over the four repos (excl. vendor/node_modules/var/.git) returned exactly 8 files: proto.h x2 (iOS xcframework copies), Esp.swift, issue-885.sql, Esp.kt, EspTest.kt, supla-core proto.h, mqtt_message_provider.cpp. So Auraton devices are ordinary Supla clients-side: the app needs no special support. | local grep | High |
| 8 | Box firmware is closed: no Auraton firmware repo found; supla-device (https://www.github.com/SUPLA/supla-device) is a generic SDK and does not name the Box. | web search; https://www.github.com/SUPLA/supla-device | Medium |
| 9 | There is a second Auraton gateway, "Auraton Pulse", tied to the separate "Auraton Smart App" (own cloud); the Heat Monitor page lists "Auraton Pulse or Auraton Box" as internet gateway. Only the Box is the Supla gateway. Unclear if one can be switched to Supla. | https://www.auraton.pl/en/offer/smart-home/heating/auraton-heat-monitor | Medium |
| 10 | Auraton 2YA / Orion Wi-Fi thermostats are Tuya-based and "do not work with AURATON Smart line"; not Supla. Distinguish when asking which models the engineer owns. | search snippet of https://www.kvelektro.cz/api/products/2004088/images/O/auraton_2ya_manual.pdf (not opened) | Low |

## 2. Device catalogue (Supla-compatible, via Box)

Supla device page says all listed Auraton items need the Box as gateway: https://www.supla.org/en/devices

| Device | Kind | Source |
|---|---|---|
| Auraton Box | gateway | https://www.supla.org/en/devices |
| Heat Monitor | wireless thermostat, AAA x2, setpoint 0-40 C, hysteresis +-0.2 C, FrostGuard <4 C, hotel mode (limits), button lock, schedules | https://www.auraton.pl/en/offer/smart-home/heating/auraton-heat-monitor |
| Radiator Controller (Radiator Set) | electronic radiator head / valve | supla.org/en/devices |
| Multizone Controller | underfloor heating strip set (also sold as Aries; openHAB lists "AURATON Aries" as certified) | supla.org/en/devices ; https://community.openhab.org/t/supla-integration/156114 |
| Heater Controller (Heater Set) | boiler/heater control | supla.org/en/devices |
| Temperature Sensor Indoor / Outdoor | wireless temperature sensors | supla.org/en/devices |
| Flood Sensor 2.0, Flood Sensor Valve, Water-Stop Set | flood sensor, motorised water valve | supla.org/en/devices |
| Door Window Sensor, PIR Sensor | battery sensors | supla.org/en/devices |
| Switch ONE / Switch TWO | 1-/2-channel relay actuator | supla.org/en/devices |
| Roller Shutter | shutter controller | supla.org/en/devices |

Confidence: High that these are Supla-listed; **no humidity sensor** appears in the Auraton list (gap vs brief's "temperature/humidity"; Zamel THW-01 is the Supla temp/humidity device on the same page).

## 3. Supla channel types / functions exposed

- No official per-model table of channel types/functions for Auraton devices was found (gap). Queries tried: "Auraton Smart Supla termostat", "Auraton Smart Supla forum", device-list query, supla-device GitHub query.
- What the Supla protocol offers for such devices (generic, from local code, not Auraton-verified):
  - `SUPLA_CHANNELTYPE_HVAC 6100` (ver >= 21): /home/lsawicki/Projects/CDV/supla/supla-core/supla-common/proto.h:424
  - `SUPLA_CHANNELFNC_HVAC_THERMOSTAT 420`, `_HEAT_COOL 422`, `_DRYER 423`, `_FAN 424`, `_DIFFERENTIAL 425`, `_DOMESTIC_HOT_WATER 426`: proto.h:484-489
  - `SUPLA_CHANNELFNC_THERMOMETER 40`, `HUMIDITYANDTEMPERATURE 45`: proto.h:441,443
  - `SUPLA_CHANNELFNC_VALVE_OPENCLOSE 500`, `VALVE_PERCENTAGE 510`: proto.h:491-492
  - `CONTROLLINGTHEROLLERSHUTTER 110`, `POWERSWITCH 130`, `LIGHTSWITCH 140`, `NOLIQUIDSENSOR 80`, `CHANNELTYPE_BINARYSENSOR 1000`: proto.h:450,454,455,447,386
- Only hard Auraton channel evidence: fixture channel type 1000 (binary sensor) func 80 (NOLIQUIDSENSOR = flood/liquid sensor semantic) on the Box device, flagged with `sub_device_id`=1: supla-cloud/tests/Integration/fixtures/issue-885.sql:12-16. Medium confidence that this is a flood/liquid sensor; fixture is a test record.
- Thermostat support in Supla was released 18 Nov 2023 ("long-awaited version of SUPLA with thermostat support"; no HVAC channel or Auraton mention in text): https://www.supla.org/en/news/thermostat-support . Inference (Medium, not stated by source): Heat Monitor/Radiator Controller most likely map to HVAC type 6100 and temperature to thermometer; verify on a real Box via Supla Cloud device page.
- Supla app/cloud feature for Auraton (schedules, boiler control, Alexa/Google, scene/schedule sharing) are the generic Supla ones: https://www.auraton.pl/en/offer/smart-home/smart-app/auraton-box .

## 4. Pointing the Box at a private Supla server

- Official manual (summary page): Box creates AP `AURATON-BOX`, added via Supla app "Add device" wizard; config page at http://192.168.4.1 has "Additional settings" > "Firmware update"; Supla LED states include "irregular blink = server connection error". No mention of a server address field or private server. https://manuals.auraton.pl/en/manuals/auraton-box/ . Full PDF manual (https://manuals.auraton.pl/files/manuals/short/AURATON_Box_short.pdf) could not be read (binary). Confidence: High that docs do not advertise it; the 192.168.4.1 page itself was NOT inspected.
- Forum thread "Auraton Box a lokalny serwer Supla" (https://forum.supla.org/viewtopic.php?t=17069): snippet says Box does not need server access to work and keep settings; a local server is suggested for outage control; no confirmed answer that the Box can register to a private server. Low confidence (snippet only, page 403).
- Generic Supla device facts: other Supla devices have a server-address field in their web config (standard Supla Wi-Fi firmware); forum notes there is no migration between servers, devices must be re-registered (https://forum.supla.org/viewtopic.php?t=8677 , https://forum.supla.org/viewtopic.php?t=13973, snippets, Low), and a DNS override of the public Supla server name is a community workaround (Low).
- Conclusion: **no evidence found** that the Box allows a custom server address; cloud lock-in is unconfirmed either way. Practical probe for the engineer: put the Box in config mode, load 192.168.4.1, look for a server/email field. DNS override of the Supla server hostname is the fallback to test. The cloud registration flow also depends on the Supla email/account registration (Box "appears only in Supla Cloud, not in the app", manual summary).
- Fixture shows the Box speaks Supla protocol version 25 and software version `24.09.03-debug.01` (issue-885.sql:7-9), i.e. standard SRPC registration; a self-hosted supla-server speaks the same protocol, so a protocol-level blocker is not indicated. (Medium; inference.)

## 5. Auraton-specific app features
- Supla app only (Box). The "Auraton Smart App" is a separate app tied to Auraton Pulse (Heat Monitor page, schedules from Auraton Smart App via Pulse). Not Supla. https://www.auraton.pl/en/offer/smart-home/heating/auraton-heat-monitor
- Heat Monitor features (hotel mode, FrostGuard, button lock) are device features; how they surface in Supla (config via HVAC channel user_config) not verified.
- Third-party: openHAB Supla binding certifies AURATON Aries, Heat Monitor, Switch ONE; jSupla added Auraton support in 2.1.0; native/private server mode of that binding loses Supla Cloud. https://community.openhab.org/t/supla-integration/156114 (Medium).

## Gaps
- Per-model channel type/function table; radio protocol; whether 192.168.4.1 offers server address; forum threads (t=15740 test thread, 16132, 16128, 17113) unreadable (403). Queries tried: see section 3-4 plus "Auraton Smart własny serwer Supla", "Auraton Box Supla własny serwer adres serwera konfiguracja", "forum.supla.org AURATON Box brama własny serwer SUPLA".
- Suggested next evidence step (read-only on engineer's hardware): inspect Box config page and the registered channels in the engineer's Supla Cloud; engineer's exact models unknown.

## Rejected Information

| # | Information | Source | Rejection Reason | Re-include If |
|---|---|---|---|---|
| 1 | Box price ~39-41 EUR | aio.lv, Onninen | Purchasing, not integration | Procurement in scope |
| 2 | Zamel GKW-01/02, THW-01, Peveko valve in Supla device list | https://www.supla.org/en/devices | Non-Auraton devices | Non-Auraton device catalogue wanted |
| 3 | Somef lists ZAMEL devices under own brand | https://www.supla.org/en/partners | Not Auraton | Somef devices owned |
| 4 | Auraton 2YA/Orion Tuya thermostats | retailer manuals | Not Supla | Engineer owns them |

## Actor Relevance
No actors defined (single engineer; plan says actor-agnostic).
