# Rejected Information

Research question: what Supla exposes for thermostats 420 and 422 to show heating or cooling now, and what target step
the cloud and the devices accept. Scope: as `planning/research-plan.md` (no design decisions, no SRPC coverage, no
other HVAC functions, no schedules).

## Out of scope (different function, feature or integration)

| # | Information | Source | Why rejected | Re-include if |
| --- | --- | --- | --- | --- |
| 1 | `HVAC_SET_PARAMETERS` (mode, setpoints and duration) and the forced switch to manual on a setpoint change | cloud-rest #5, core-proto #5, ostoja-today #6 | Another action; it belongs to the thermostat-modes design | Mode or duration control is in scope |
| 2 | Schedules: the weekly schedule, program setpoints, timers, and the 0.1 step in the program dialogs | cloud-rest #2, official-apps #2, ostoja-today #8, public-docs #5 | Schedules are excluded. Ostoja's schedule steppers share the same constant (`99-verification.md` V9), so the design must decide whether they follow | Schedule editing joins the step change |
| 3 | Scenes, groups and schedule handling of setpoints | cloud-rest #6, ostoja-today #7 | Out of scope | Groups or scenes of thermostats are in scope |
| 4 | Alexa, Google Home and Home Assistant mappings | cloud-rest #7, core-proto #1 and #2, public-docs #1 | Third-party integrations | Voice-assistant parity is in scope |
| 5 | Other HVAC functions (dryer, fan, DHW 426), and pump and source switches 960 and 970 | cloud-rest #9, ostoja-today #9, public-docs #4 | Other functions | Those functions are added |
| 6 | Heat-pump preset and decorator mapping | core-proto #4 | Device-type specific | A heat-pump device type is in scope |

## Out of scope (device configuration)

| # | Information | Source | Why rejected | Re-include if |
| --- | --- | --- | --- | --- |
| 7 | Minimum on and off times, `outputValueOnError`, anti-freeze, eco, comfort and boost, alarm temperatures, aux limits | cloud-rest #4, core-proto #6, public-docs #4 | Device configuration, not the step or the flag | A thermostat settings screen is in scope |
| 8 | Local UI lock and the limits set from the local UI | cloud-rest #8, core-proto #7 | Device UI | Local-UI parity is in scope |
| 9 | Control algorithm bits, thermometer validation and aux thermometer types | core-proto #8 and #9 | Not displayed state | The design explains a heating delay |
| 10 | The `partially` heating percentage | cloud-rest #1 | A percentage output, not the on/off "heating now" flag | The design wants a heating percentage |

## Out of scope (other flags or displays)

| # | Information | Source | Why rejected | Re-include if |
| --- | --- | --- | --- | --- |
| 11 | Webhook flags (weekly schedule, countdown, fan, errors), sensor issues, forced off by sensor, action-trigger flags | core-proto #3 and #11, official-apps #6 and #8 | Other flags | Error, fan or forced-off display is in scope |
| 12 | Display precision preference and conversion helpers, meter precision | official-apps #3 and #4, core-proto #10 | Display and other channel types | How decimals are shown is in scope |
| 13 | Master and slave thermostat icon ranking and lists | official-apps #5 and #7 | Multi-child display | Master/slave thermostats are in scope |
| 14 | Sensor sentinels (-27300, -1) | cloud-rest #3 | Already handled by Ostoja | The climate card's rules are restated |

## Design material (solution, not evidence)

| # | Information | Source | Why rejected | Re-include if |
| --- | --- | --- | --- | --- |
| 15 | Tint colours and strengths, card-colour options, the tado comparison | ostoja-today #1-#3 | Design decisions | The design phase reopens colours (it will, for #25) |
| 16 | 0.1 °C step requests in other products (Tado, TP-Link, Home Assistant); a Zigbee valve `valueStep: 0.2` | public-docs #2 and #3 | Other products, or forum practice | The design wants precedent |

## Insufficient evidence or risk notes

| # | Information | Source | Why rejected | Re-include if |
| --- | --- | --- | --- | --- |
| 17 | `%hi` truncation in the SET_TEMPERATURES parse | core-proto #12 | Not tested; the cloud bounds the value first | A fault with an out-of-range setpoint is reported |
| 18 | Live-account safety (real heating) and the comfort risk of switching heating off | ostoja-today #4 and #5 | Safety notes for live tests and modes | Live thermostat tests are planned |
| 19 | Old "no target set" tile text | ostoja-today #10 | Already superseded | The null-target behaviour is researched |
| 20 | The server mock's HVAC flags | cloud-rest #10 | A test double | The fake-cloud rules need it |

## Summary

- Findings collected: about 45 across 5 files.
- Rejected: 20 grouped items (45 rows in the source files).
- Rejection rate: about 50 %. That is high because the HVAC sources cover far more than the two questions.
