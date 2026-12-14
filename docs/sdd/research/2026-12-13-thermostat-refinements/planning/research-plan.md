# Research plan: thermostat-refinements (backlog #25, #26)

Date: 2026-12-13 · Tier: L1 · Type: mixed (technical on local Supla sources and Ostoja code, plus short literature/forum check)

## Research overview

Question (from `research-brief.md`): what does Supla expose for HVAC thermostats (functions 420 and 422) to show that
the device is heating or cooling right now (#25), and what target-temperature step and resolution do the cloud and the
devices accept, including what happens with a step finer than 0.5 °C (#26)? Sub-questions are numbered Q1 (heating and
cooling now), Q2 (target step), Q3 (app today), as in the brief. Research gathers evidence only; design choices
(colours, which step to offer) are left to the design phase.

## Scope

### In Scope
- REST API v3 `state`, `config` and extended state of 420 and 422 channels; flags for heating/cooling now.
- `HVAC_SET_TEMPERATURE` and `HVAC_SET_TEMPERATURES`: accepted precision, rounding, refusal errors, conversion to
  hundredths of a degree toward the device.
- Channel config fields about step, resolution or constraints (`temperatureConstraints` and similar).
- `proto.h` HVAC value and HVAC channel config; whether the heating/cooling flag exists in the SRPC HVAC value.
- How `supla-android` and `supla-ios` show "heating now" and which target step they offer.
- Ostoja: thermostat state mapping, config mapping, hard-coded 0.5, fixtures, approved designs and ADRs.
- Public Supla docs and forum.

### Out of Scope
- Design decisions (colours, UI, which step to offer).
- Thermostat coverage in SRPC live updates, beyond whether the flag is in the SRPC HVAC value.
- Other HVAC functions; schedules.

### Source Restrictions
- No live request to the real cloud (no `just live`, no `record-fixtures`); no SRPC connection.
- Never record token, host, captions, ids, e-mail or password.
- GPL code of the Supla checkouts is read-only and for facts: cite file:line, give identifiers and numbers, copy no code.
- Web: official Supla docs and the forum first; forum posts are labelled as practice, not specification.

## Success Criteria

### Concrete Deliverables
- [ ] Exact JSON field (or its absence) for "heating now" and "cooling now" for 420 and 422, with type, meaning and
      file:line source for each claim; behaviour while off or offline; freshness.
- [ ] Table: HVAC value flags in `proto.h` vs. the keys the cloud puts in REST `state` (present / absent / renamed).
- [ ] How supla-android and supla-ios decide "heating now", with file:line.
- [ ] Target step and resolution: what config advertises (if anything), what the cloud accepts, rounds or refuses
      (error code and message), the wire unit toward the device, the step the official apps offer, device rounding.
- [ ] List of Ostoja files and approved statements (design sections, ADRs) that a change would touch.
- [ ] Fixture check: do `channels.json` and `states.json` (420, 422) carry the heating/cooling field and step fields?
- [ ] Open questions where sources do not answer (for example per-device-type presence, live behaviour).

### Information Quality Requirements
- Local claims cite file:line; web claims cite URL and access date.
- A claim about the REST JSON is confirmed on the cloud side (serializer/executor code) and, where possible, by an
  Ostoja fixture or the official apps' parsing; contradictions are reported, not resolved silently.
- Confidence (high / medium / low) per answer.

## Actors

No actors identified: research is actor-agnostic. The reader is the designer of #25 and #26; the end user's view
(thermostat owner) only informs what "heating now" must mean.

## Information Layers

### Big Picture
- What the official apps tell the user (heating now, cooling now, target step) and what the Supla docs promise.
- Which approved Ostoja statements (0.5 °C steps, tint by measured temperature) the findings would change.

### Modeling
- HVAC value semantics: mode, flags, setpoints, "heating now" vs. "mode is heat" vs. "relay on".
- 420 vs. 422 differences (single setpoint vs. heat and cool setpoints); off and offline states.
- Constraints model: min/max, offset between heat and cool, any step.

### Implementation
- JSON key names and types in `state`; unit conversion (degrees to hundredths); rounding and validation code in the
  cloud executors; rounding in supla-core server; Ostoja's `ThermostatState` mapping, `temperatureStep` constant,
  `TemperatureDial`, `SetThermostatTemperature`, fake-cloud handling of the actions.

## Methodology

Primary: codebase reading of local sources, cross-checked between cloud, core and the two official apps; Ostoja code
and fixtures read to establish today's behaviour. Fallback: public docs and forum where code is silent (confidence
lowered). Analysis: field-by-field trace (device flag -> proto -> cloud serializer -> REST JSON -> app), value trace
for a set-temperature call (app -> cloud validation -> wire unit -> device), then gap list.

Phases:
1. Broad discovery: confirm the source files exist; grep `HVAC`, `HEATING`, `COOLING`, `temperatureConstraints`,
   `HVAC_SET_TEMPERATURE` across the checkouts.
2. Targeted reading per category below.
3. Deep dive: trace the heating flag and the setpoint value end to end.
4. Verification: cross-check cloud JSON against app parsing and fixtures; write findings and open questions.

## Gathering Strategy

### Instances: 5 (maximum for this narrow question)

| # | Category ID | Sub-questions | Sources (summary) | Local / Web | Output prefix |
| --- | --- | --- | --- | --- | --- |
| 1 | cloud-rest | Q1, Q2 | supla-cloud: HvacSetTemperature(s)ActionExecutor, HvacThermostatConfigTranslator, ChannelFunction/ChannelFunctionAction enums, state serialisation of HVAC channels, REST/OpenAPI docs in the checkout | local-only | cloud-rest |
| 2 | core-proto | Q1, Q2 | supla-core: `supla-common/proto.h` (THVACValue, `SUPLA_HVAC_VALUE_FLAG_*`, TChannelConfig_HVAC, setpoint units), server HVAC value and config handling | local-only | core-proto |
| 3 | official-apps | Q1, Q2 | supla-android thermostat list item and general view model, shared-core; supla-ios ThermostatGeneralVM, SuplaChannelHvacConfig, SAChannelBase+Ext | local-only | official-apps |
| 4 | ostoja-today | Q3 | Ostoja thermostat code, REST adapter, fixtures, fake cloud, tests, designs (foundation §5.3, ux-refresh G3/§5.2, thermostat-modes), ADRs, GitHub issues #25 and #26 | local-only | ostoja-today |
| 5 | public-docs | Q1, Q2 | Supla public docs (REST API docs, developer docs), forum posts about thermostat heating state and setpoint step, GitHub issues of supla-cloud | web | public-docs |

### Rationale
Cloud, core and apps are three distinct code bases, so each local gatherer reads a short file list. Ostoja's own state
is kept apart so that the "what exists today" answer does not mix with Supla facts. Web research is one small category
used to corroborate and to fill gaps. Layers: cloud-rest Modeling+Implementation; core-proto Modeling+Implementation;
official-apps Big Picture+Modeling; ostoja-today Implementation (and approved statements for Big Picture); public-docs
Big Picture.

## Expected Outputs
- `analysis/findings/<prefix>-*.md` per category (findings only, with file:line).
- A research report answering Q1..Q3 with confidence levels, the flag and step tables, the touched-files list, and open
  questions. No design recommendations.
