# Live state check — sensors-meters-icons

Date: 2026-11-17. Read-only: one `GET /api/3/channels?include=state` and one `GET /api/3/channels/states`, after the
token-info check answered 200. No PATCH. Raw replies stayed outside the repository; an analysis script printed only
aggregates. The record holds no token, host, caption or identifier.

## Channels per function

43 channels: `HVAC_THERMOSTAT` (420) 20, `THERMOMETER` (40) 6, `CONTROLLINGTHEROLLERSHUTTER` (110) 4,
`ELECTRICITYMETER` (310) 4, `HEATORCOLDSOURCESWITCH` (970) 3, `FLOOD_SENSOR` (1000) 3, `PUMPSWITCH` (960) 2,
`VALVEOPENCLOSE` (500) 1. Same set as the M1 check.

## State key names per function

Both replies carry identical key sets for every function (counts equal in both replies). Keys, besides `connected`
and `connectedCode` (all channels):

- Thermometer: `temperature`, `extendedState` (on 5 of 6; the sixth has neither, presumably offline).
- Roller shutter: `shut`, `notCalibrated`, `isCalibrating`, `calibrationError`, `calibrationLost`, `motorProblem`,
  `extendedState`.
- Electricity meter: `support`, `currency`, `pricePerUnit`, `totalCost`, `phases`, `extendedState`.
- Thermostat (19 of 20 with state): `mode`, `temperatureHeat`, `temperatureCool`, `temperatureMain`, `humidityMain`,
  `heating`, `cooling`, `partially`, `manual`, `countdownTimer`, error flags, `extendedState`.
- Valve: `closed`, `manuallyClosed`, `flooding`, `motorProblem`, `extendedState`.
- Pump and heat-or-cold-source switch: `on`, `extendedState` (all 5).
- Flood sensor: `hi`, `extendedState`.

`extendedState` keys seen: `batteryLevel`, `batteryPowered`, `defaultIconField`, `ipv4`, `mac`, `wifiRSSI`,
`wifiSignalStrength`, `bridgeNodeSignalStrength`, `uptime`, `connectionUptime`, `lastConnectionResetCause`,
`switchCycleCount`.

## A1 — `/channels/states` carries the same state keys as `?include=state`: holds

Per function, the key sets and counts of both replies are identical, including `extendedState` and the meter
`phases` and `support`.

## A3 — `extendedState.batteryLevel`: holds

Present in both replies, always as an integer, on 8 channels: 2 thermometers, 2 thermostats, 1 valve, 3 flood
sensors. `batteryPowered` (bool) appears on 1 thermometer and 1 thermostat. Mains-powered channels have no
`batteryLevel`, so "battery shown only when present" is right.

## Electricity meters — phases rule holds

All 4 meters: `support` = `0x10e`; the bit `POWER_ACTIVE_KW` (`0x100000`) is not set, so `powerActive` is in W. Each
has 3 phases in the reply, each with the keys `number`, `voltage`, `current`, `powerActive`,
`totalForwardActiveEnergy`; exactly 1 phase per meter has a non-zero value (the other two read 0). This matches design
§5.1: three phases always sent, unused ones dropped, one kept. `currency`, `pricePerUnit` and `totalCost` are present.

## Icons

0 channels have a `userIconId`. The icon path has no live data on this account; it relies on hand-made fixtures.

## A2 — rain unit: stays an assumption

No rain sensor (function 260) on this account, so the REST unit is not settled.

## §9 — smoke, CO and gas functions (1030–1050)

None appear. They stay unsupported until a later change. No other function outside the design's G1/G2 appears
besides the M1 ones.

## Conclusion

A1 and A3 hold; the meter phases match design §5.1; A2 remains an assumption; no smoke/CO/gas channel. T2 can proceed.
