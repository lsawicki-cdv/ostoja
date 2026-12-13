# Summary: thermostat-refinements research

Question (from `planning/research-brief.md`): what does Supla expose for HVAC thermostats (420, 422) to show heating or
cooling now (#25), and what target step and resolution do the cloud and devices accept (#26)?

## Sources per category

| Category | Kind | File | Sources |
| --- | --- | --- | --- |
| cloud-rest | local | `cloud-rest-hvac.md` | supla-cloud at 099f50f7: state getter, flags enum, two action executors, config translator, web UI, integration tests |
| core-proto | local | `core-proto-hvac.md` | supla-core: `proto.h` value, flags and config; supla-server HVAC value, IPC parse, device channels |
| official-apps | local | `official-apps-thermostat.md` | supla-android and supla-ios thermostat list item, detail view model, config, step and rounding helpers |
| ostoja-today | local | `ostoja-today-thermostat.md` | Ostoja adapter, domain, dial, screens, card tint, fake cloud and fixtures, tests and goldens, designs, ADRs |
| public-docs | web | `public-docs-web.md` | supla-cloud issues #739, #749 and #752, searches of forum.supla.org and GitHub (accessed 2026-12-13) |

## Key findings

### Heating or cooling now (#25)

- **REST keys.** The cloud's REST state for 420 and 422 has two booleans, `state.heating` and `state.cooling`
  (cloud-rest 1.1).
- **Where they come from.** They are bits 2 and 3 of the device's HVAC value flags (core-proto; cloud-rest 1.2). The
  cloud does not look at the mode, and its own test data has `heating: true` while the mode is OFF.
- **Offline.** The state is `{connected: false}` without either key (cloud-rest).
- **Official apps.** Both read the same flags. The detail screen also requires online and `isOn`, but the list icon
  requires only online (official-apps).
- **Ostoja today.** It does not read either key. The fixtures' 420 entries have both keys, always `false`, and the
  hand-made 422 has neither (ostoja-today).

### Target step (#26)

- **No step anywhere.** The cloud has no step field or step check. `HVAC_SET_TEMPERATURE(S)` check only the range
  (and, for 422, the heat-cool offset), then round to 0.01 °C. Values go on as integer hundredths (cloud-rest; the
  core passes them on unchanged).
- **What Supla's own clients offer.** The web UI, Android and iOS step by 0.1 °C and round to tenths before sending.
  The step is a constant in each, not read from the config (cloud-rest, official-apps).
- **Ostoja today.** One constant, `temperatureStep = 0.5` (`temperature_dial.dart:8`), drives the dial, the 420
  stepper, the 422 rows and the schedule steppers. Approved designs and tests fix it (ostoja-today).

### Approved statements touched

- mobile-app-foundation design: 238-239.
- ux-refresh design: 26 (G3), 39, 91, 139-140 and 222-227.
- thermostat-modes design: 189-190.
- No ADR fixes the step or excludes a heating field. ADR-0010 and ADR-0007 describe the tint and `ThermostatState`.

## Gaps

- Whether every real 420 and 422 device sets the HEATING and COOLING flags. Device firmware was not read, the fixtures
  hold only `false`, and the account has no real 422.
- Whether devices round or refuse a 0.1 °C setpoint. The cloud and the core pass it on.
- What a device sends while it is off with the HEATING flag set. The sources disagree; see `99-verification.md` C1.
- The cloud's exact error text for a refused setpoint was not traced; it is an HTTP 400.
