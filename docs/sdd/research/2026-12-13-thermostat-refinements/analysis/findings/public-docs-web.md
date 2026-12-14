# Public docs findings (web): thermostat 420/422, backlog #25 and #26

Access date for all URLs: 2026-12-13. Generic search terms only. Method: WebSearch and WebFetch (page text summarised by the fetch tool, so quotes are as relayed).

## Summary
- Q1 (#25): The public record is the supla-cloud design issue #752. It says "heating now" / "cooling now" are read from HVAC value flags `SUPLA_HVAC_VALUE_FLAG_HEATING` and `SUPLA_HVAC_VALUE_FLAG_COOLING`, and that `isOn` means actively heating or cooling, not "switched on". It does NOT show the REST JSON key names. Confidence: high for the protocol flags, low for the REST JSON shape (must be confirmed in cloud serializer code and fixtures).
- Q2 (#26): Setpoints are int16 in hundredths of a degree C (issues #749, #739). No public page found that states a step, a rounding rule or a refusal error. Confidence: high for unit, none for step/rounding.
- Official API docs (SwaggerHub URL from sources.md) returned 404. Forum search was blocked (403) or returned nothing relevant. Official apps' step is not documented publicly in what was reachable.

## Findings

### F1. Heating/cooling now is a flag, not `isOn` alone (protocol level)
- Source: https://github.com/SUPLA/supla-cloud/issues/752 ("Thermostat status", closed 2023-11-02). Design text by Supla developers (Polish).
- Evidence (relayed): "To czy 'isOn' znaczy 'grzanie', czy 'chłodzenie' odczytujemy z flag" (whether isOn means heating or cooling is read from flags); "W zasadzie wystarczy czytać stan tych flag, aby wiedzieć czy aktualnie grzeje, czy chłodzi"; "IsOn nie oznacza, że termostat jest włączony, tylko że akurat grzeje lub chłodzi."
- Flags named: `SUPLA_HVAC_VALUE_FLAG_HEATING`, `SUPLA_HVAC_VALUE_FLAG_COOLING`. Other flags named: `_COOL` (0 heat subfunction, 1 cool subfunction), `_WEEKLY_SCHEDULE`, `_COUNTDOWN_TIMER`, `_THERMOMETER_ERROR`, `_CLOCK_ERROR`, `_FORCED_OFF_BY_SENSOR`, `_WEEKLY_SCHEDULE_TEMPORAL_OVERRIDE`.
- Value format in the IPC comment: `VALUE:%isOn,%mode,%setpointTemperatureHeat,%setpointTemperatureCool,%flags`. `mode` values: not_set, off, heat, cool, auto. Setpoints "set only if the matching flag is present".
- Caveat: this is a design discussion from 2023; final names in REST JSON are not shown. The Ostoja design already uses `weeklyScheduleTemporalOverride` as a REST state key, which suggests flags are exposed as named booleans or a list, but this must be verified in cloud code.
- Confidence: high (protocol), low (REST).

### F2. Setpoint unit is hundredths of a degree
- Source: https://github.com/SUPLA/supla-cloud/issues/749 ("Thermostat actions from Cloud", closed 2023-10-17).
- Evidence: `HVAC_SET_TEMPERATURE` (action type 234); IPC `ACTION-HVAC-SET-TEMPERATURE:%userId,%deviceId,%channelId,%temp`; example `2250` = 22.5 C; stored as `{"temperature": 22.5}` in the cloud; klew: "Stored as int16 type, where 1 = 0.01 Celcius degree."
- No statement on rounding of inputs not a whole hundredth, nor on a step.
- Confidence: high for unit; none for rounding.

### F3. Config constraints model, no step key
- Source: https://github.com/SUPLA/supla-cloud/issues/739 ("Thermostat - channel configuration", closed 2023-10-03).
- Evidence: temperature multiplier 0.01 (comment); property keys `roomMin`, `roomMax`, `auxMin`, `auxMax`, `histeresisMin`, `histeresisMax`, `autoOffsetMin`, `autoOffsetMax`; user keys `freezeProtection`, `eco`, `comfort`, `boost`, `heatProtection`, `histeresis`, `belowAlarm`, `aboveAlarm`, `auxMinSetpoint`, `auxMaxSetpoint`. Rule: room setpoints must satisfy roomMin <= t <= roomMax; in auto mode t_max - t_min >= autoOffsetMin. Temperatures may be null.
- No step or resolution key named. Page is inconsistent on units (example config shows `histeresis: 2`, i.e. degrees, vs. 0.01 multiplier), so unit per key must be checked in code.
- Confidence: medium (early design; later changes in #843).

### F4. Related issues checked, nothing on step or heating state
- https://github.com/SUPLA/supla-cloud/issues/905 (temperatureControlType: ROOM_TEMPERATURE, AUX_HEATER_COOLER_TEMPERATURE, NOT_SUPPORTED; "all temperature setpoints ... should be within limits").
- https://github.com/SUPLA/supla-cloud/issues/843 (new HVAC config parameters; adds heat-or-cold-source switch function 970 as relay, no step).
- Listed only (not read): supla-cloud #941, #879, #738.

### F5. Forum (practice, not specification)
- https://forum.supla.org/viewtopic.php?p=205108 and sibling posts (Zigbee thermostat valves thread): a device-side config line `valueStep: 0.2` for a Zigbee valve (via search-result snippet, not opened). Forum opinion/practice only; it is a gateway device setting, not Supla Cloud or app behaviour.
- https://forum.supla.org/viewtopic.php?p=237545 (SmartPool code thread): mentions hysteresis in user code; no relevant fact.
- No forum evidence found on the official Android/iOS app step. Direct forum search URL returned 403.

## Gaps and open questions
1. REST JSON key for heating/cooling now (flag array vs. booleans vs. absent): not in public docs; check cloud serializer, fixtures, supla-android parsing.
2. Step/rounding/refusal for non-0.5 setpoints: not documented publicly; check cloud executor code and device firmware behaviour.
3. Official app step: not found; read supla-android/supla-ios code.
4. SwaggerHub URL in sources.md is 404; the cloud's own `/api-docs` in the checkout is the practical API reference.
5. GitHub issue search in supla-android for "thermostat step" returned 0 results (one query only).

## Rejected Information

| # | Information | Source | Rejection Reason | Re-include If |
| --- | --- | --- | --- | --- |
| 1 | Other vendors' thermostat APIs (Nest HVAC status OFF/HEATING/COOLING, Alexa PREHEATING) | WebSearch results, developers.google.com, developer.amazon.com | Not Supla; no bearing on Supla fields | Design wants cross-vendor naming precedent |
| 2 | 0.1 C step requests for Tado, TP-Link, Home Assistant | community.tado.com, community.tp-link.com, community.home-assistant.io | Other products | Design wants UX precedent for step choice |
| 3 | Zigbee valve `valueStep: 0.2` | forum.supla.org/viewtopic.php?p=205108 (snippet) | Gateway device setting, forum practice, not cloud/app spec | Scope includes Zigbee-bridged thermostats |
| 4 | Aux thermometer, heat/cold source switch (970), min on/off time, outputValueOnError | supla-cloud #739, #843, #905 | Config for other features, not state flag or step | Scope expands to aux sensors or pump/source display |
| 5 | Schedule quarter layout, countdown timer, clock error flags | supla-cloud #752, #739 | Schedules/other flags out of scope | Scope includes schedules or error display |
