# Rejected Information

Research question: API v3 contracts and app behaviour for M2's read-only sensors, meters, `measurement-logs` and user
icons; fixture coverage; Flutter charting options.
Scope: see `planning/research-plan.md` (in: cloud, apps, core meaning, Ostoja code and fixtures, chart libraries;
out: design decisions, SRPC/M5, control/M3, scenes and groups/M4).

Consolidated from the `## Rejected Information` tables of all 12 findings files (100 rows), deduplicated. The
per-file tables keep the exact citations.

## Out of scope (different milestone)

| # | Information | Sources | Why rejected | Re-include if |
| --- | --- | --- | --- | --- |
| 1 | SRPC live value, extended-value and server-to-client update flows; icon update events | android-app, core-values, ios-sensors-meters, ios-icons | Live updates are M5 | M5 enters scope |
| 2 | Control functions: actions, gate/garage/roller/roof window/valve/digiglass/RGBW detail pages, partial-open state, dimmer state, auto gate closing, `possibleActions` | android-app, cloudstate (both), core-values, ios-sensors-meters, ios-icons | M3 | M3 enters scope |
| 3 | Scenes, schedules and channel groups: state getters, totals, icons and altIcon | android-app, cloudstate (both), cloudhist-user-icons, cloudhist-scope, ios-icons, ios-sensors-meters | M4 | M4 enters scope |
| 4 | Thermostat/HVAC: screens, state keys, history download, heatpol history, HVAC sentinels ×100, HP thermostat logger, icon subfunctions | android-app, cloudstate-meters, core-values, ios-history, ios-icons, ios-sensors-meters, ostoja-fixtures | Not in M2's function list (thermostat history is loggable, see cloudhist F6) | Thermostat history added to M2 |
| 5 | Widgets reading sensors and icons | android-app, ios-icons, ios-sensors-meters | Widgets are M7 | Widgets in scope |
| 6 | Polling `checksum` semantics for `/channels/states` | cloudstate (both) | Polling design is M1/M5 | Change-detection design in scope |

## Out of scope (write operations; M2 is read-only)

| # | Information | Sources | Why rejected | Re-include if |
| --- | --- | --- | --- | --- |
| 7 | `DELETE /channels/{id}/measurement-logs` | cloudhist-measurement-logs, cloudhist-scope | Write path | Deleting history in scope |
| 8 | Icon create, replace, delete; resize of uploads; altIcon reset on delete | cloudhist-user-icons | Write path (`ROLE_CHANNELS_RW`) | Icon editing in scope |
| 9 | EM initial counter values, CT type, phase LED settings | cloudstate-meters | Device configuration | Settings screen in scope |

## Out of scope (other functions or features)

| # | Information | Sources | Why rejected | Re-include if |
| --- | --- | --- | --- | --- |
| 10 | OCR photos of impulse counters | android-app, ios-history, ios-sensors-meters | Not an M2 sensor or meter feature | OCR in scope |
| 11 | General-purpose measurement/meter loggers and the `value != NAN` check | core-values | GP not in M2's list (GP history is loggable, see cloudhist F6) | GP added to M2 |
| 12 | Virtual channels (OpenWeather, energy price forecast) and the energy price log | cloudhist-measurement-logs, cloudhist-user-icons, cloudstate-meters | Not physical sensors | Virtual channels in scope |
| 13 | Voltage-aberration thresholds and alerting, aberration logs | cloudstate-meters, core-values | Outside the read-only view | Aberration history in scope |
| 14 | Deprecated routes (`temperature-log-*`), API < 2.4 flat params, deprecated meter aliases | cloudhist-measurement-logs, cloudstate-functions | Ostoja uses API v3 | Older API support needed |
| 15 | Device-side ingestion quirks (`deviceBatteryLevel` stale value); supla-server internals not in supla-cloud | core-values, cloudstate-functions | Not REST output | Device ingestion in scope |
| 16 | Orphan cleanup timing, logs DB copy internals beyond what a client sees | cloudhist-scope | Operational | Self-hosting (M8/M9) in scope |
| 17 | CSV export UX and unit labels (scaling facts kept in cloudhist F6) | cloudhist-scope, cloudhist-measurement-logs | Export feature | Export in scope |

## Out of scope (solution, not evidence)

| # | Information | Sources | Why rejected | Re-include if |
| --- | --- | --- | --- | --- |
| 18 | Chart markers, tooltips, colours, visibility persistence, web chart strategies, EM balance formulas | android-app, ios-history, ios-sensors-meters, cloudhist-measurement-logs | Chart UX is a design decision | Design asks for chart UX evidence |
| 19 | Client persistence designs (web IndexedDB schema, Android DB migration history, diagnostics) | cloudhist-scope, android-app | Client cache design is a design decision | Design asks for cache evidence |
| 20 | General large-data advice (LTTB downsampling) | charts-libraries | Not a candidate library | Design considers downsampling |

## Insufficient evidence or out of category

| # | Information | Sources | Why rejected | Re-include if |
| --- | --- | --- | --- | --- |
| 21 | Syncfusion vendor performance blog; FlutterFlow DateTime hang; unrelated Syncfusion forum threads | charts-libraries | Marketing, not fetched, or different widget | A benchmark is needed |
| 22 | Alt-icon max index per function from core (`trim_alt_icon_index`) | core-values | Cloud enum is the contract (cloudhist-user-icons F1a) | Device-side clamping matters |
| 23 | Items owned by another category (full enum, icon fields, DGCharts licence, formatters, Android enum, cloud `HasIcon`) | ostoja-fixtures, cloudstate-functions, ios-history | Covered elsewhere | — |
| 24 | Sanitiser test raw input with icon keys; fake cloud `DISCONNECTED`; M1 thermostat range | ostoja-fixtures | Test-only or M1 | Icon sanitising or offline tests designed |

## Summary

- Total rows in findings tables: 100; consolidated groups: 24.
- Most rejections are other milestones (M3, M4, M5) and write paths; nothing was rejected for lack of evidence that
  would change an M2 finding.
