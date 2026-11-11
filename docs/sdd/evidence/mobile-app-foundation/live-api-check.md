# Live API check — mobile-app-foundation

Date: 2026-11-11. Read-only: one `GET /api/3/token-info`, `GET /api/3/channels?include=location,state` and
`GET /api/3/channels/states` (the last two once more to confirm value shapes). No PATCH, no action on any channel.
The record holds no token, host, caption or identifier.

## A1 — the token carries the cloud address: holds

The token's last `.`-segment base64-decodes to a URL with scheme `https`. The sign-in flow can derive the cloud URL
from the token; the manual URL field stays as the fallback.

## Scopes

`token-info` answers 200 with the keys `expiresAt`, `scope`, `userShortUniqueId`. The scope contains `channels_r`,
`channels_ea` and `locations_r`.

## A3 — functions of the engineer's channels: holds

43 channels:

| Function | Count |
| --- | --- |
| `HVAC_THERMOSTAT` | 20 |
| `THERMOMETER` | 6 |
| `CONTROLLINGTHEROLLERSHUTTER` | 4 |
| `ELECTRICITYMETER` | 4 |
| `HEATORCOLDSOURCESWITCH` | 3 |
| `FLOOD_SENSOR` | 3 |
| `PUMPSWITCH` | 2 |
| `VALVEOPENCLOSE` | 1 |

The thermostats and heads appear as `HVAC_THERMOSTAT`. There is no `POWERSWITCH` or `LIGHTSWITCH` channel, so the
switch actions cannot be exercised live on this account. `PUMPSWITCH`, `HEATORCOLDSOURCESWITCH`, `ELECTRICITYMETER`,
`FLOOD_SENSOR` and `VALVEOPENCLOSE` are outside the supported list and show as "unsupported in this version".

## A5 — field names: holds, with one name to correct

`GET /api/3/channels?include=location,state` items (key paths present):

- Item keys include `id`, `caption`, `function` (object: `id`, `name`, `caption`, ...), `functionId`, `location`,
  `locationId`, `state`, `config`, `possibleActions`.
- `state.connected` (bool) is present on all 43 channels.
- `possibleActions` is a list of objects `{id, name, nameSlug, caption}`; it is empty for the read-only functions.
  Names seen: thermostat `HVAC_SET_TEMPERATURE`, `HVAC_SWITCH_TO_MANUAL_MODE`, `HVAC_SWITCH_TO_PROGRAM_MODE`,
  `TURN_ON`, `TURN_OFF`; roller shutter `REVEAL`, `SHUT`, `STOP`, `REVEAL_PARTIALLY`, `SHUT_PARTIALLY`, `COPY`;
  valve `OPEN`, `CLOSE`. All 20 thermostats list `HVAC_SET_TEMPERATURE`.
- `config.temperatureConstraints` (thermostats) has the keys `roomMin`, `roomMax`, `auxMin`, `auxMax`,
  `histeresisMin`, `histeresisMax`, `heatCoolOffsetMin`, `heatCoolOffsetMax`; values are integers.
- `config.defaultTemperatureConstraintName` is present; its value is `room`. The `<name>Min`/`<name>Max` mapping in
  design §5.3 matches (`roomMin`/`roomMax`).
- Thermostat `state` keys: `connected`, `connectedCode`, `mode`, `manual`, `heating`, `cooling`, `temperatureHeat`,
  `temperatureCool`, `temperatureMain`, `humidityMain`, `extendedState`, and error flags.

**Correction.** There is no `state.targetTemperature`. The heating target is `state.temperatureHeat` (number on 18 of
the 20 thermostats; always inside `roomMin`..`roomMax`). `state.temperatureMain` is the measured room temperature: it
differs from `temperatureHeat` on 9 thermostats. `temperatureCool` is null. Design §5.3 (Pending: "thermostat
`targetTemperature`") and the `ChannelState` mapping must use `temperatureHeat` for the target and `temperatureMain`
for the measured value. `state.mode` is `HEAT` or null.

`GET /api/3/channels/states` answers `{states: [...], devices: [...]}`:

- `states[]` items: `id`, `iodeviceId`, `state` (the same object as the channel `state`), `checksum`.
- `devices[]` items: `id`, `connected` (bool), `checksum`.

The merge in `RefreshChannelStates` therefore reads `states[].state` and `devices[].connected`, keyed by channel `id`
and `iodeviceId`.

Observation for A2: all 20 thermostats report `coolingModeAvailable` and `heatingModeAvailable` true, and the mode in
use is `HEAT`. `HVAC_SET_TEMPERATURE` is still offered on all of them.

## A4 — rate limit: holds

The three responses carry `X-RateLimit-Limit: 2000`, `X-RateLimit-Remaining` (counting down by one per request) and
`X-RateLimit-Reset` (a Unix timestamp about 52 minutes ahead, so the window is an hour or less). No `Retry-After`.
PATs were accepted on `/api/3` (HTTP 200 on all three). The limit is 2000 requests per window, higher than the 1000/h
in design §5.3; 360 requests an hour (10 s polling) uses 18% of it, and 36% of the 1000/h the design assumes. The
10 s cadence is safe. The design's "1000/h" figure should read 2000, or stay as the conservative bound.

## Conclusion

A1, A3, A4, A5 hold. One field name in design §5.3 is wrong: `targetTemperature` is `temperatureHeat`.

## Addendum — 2026-11-11, for design revision 2

Two more read-only `GET /api/3/channels` checks (`?include=state`), made while revising the design; no action sent.

- `PUMPSWITCH` (2) and `HEATORCOLDSOURCESWITCH` (3): `possibleActions` is empty on all five, so they cannot be
  controlled through the cloud (matching supla-cloud `ChannelFunction.php`, whose action table has no entry for
  them). Their `state` keys are `connected`, `connectedCode`, `extendedState` and `on` (a bool), except one
  heat-or-cold-source switch whose `state` has only `connected` and `connectedCode` (no `on`).
- `HVAC_THERMOSTAT` (20) `possibleActions`: `HVAC_SET_TEMPERATURE`, `HVAC_SWITCH_TO_MANUAL_MODE`,
  `HVAC_SWITCH_TO_PROGRAM_MODE`, `TURN_ON`, `TURN_OFF`.
- `CONTROLLINGTHEROLLERSHUTTER` (4) `possibleActions`: `REVEAL`, `SHUT`, `REVEAL_PARTIALLY`, `SHUT_PARTIALLY`,
  `STOP`, `COPY`.
- The channel in `OSTOJA_LIVE_SAFE_CHANNEL_ID` is a `CONTROLLINGTHEROLLERSHUTTER`; the engineer decided the live
  suite sends it only `STOP`.

Design revision 2 shows the pump and heat-or-cold-source switches read-only instead of "unsupported in this version"
(line above under A3 describes revision 1).
