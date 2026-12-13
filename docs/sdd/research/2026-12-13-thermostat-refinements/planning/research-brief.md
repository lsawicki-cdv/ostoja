# Research brief: thermostat-refinements (backlog #25, #26)

Date: 2026-12-13 · Tier: L1 · Type: mixed

## Question

What does Supla expose, for HVAC thermostats (functions 420 and 422), to show (a) that the device is heating or
cooling right now and (b) the target temperature's resolution and step? What does the cloud accept when the app sets
a target with a finer step than 0.5 °C?

Sub-questions:

1. **Heating and cooling now (#25):**
   - Which REST API v3 fields (`state`, `config`, extended state) say a thermostat is heating or cooling at this
     moment, for example the HVAC value flags (HEATING, COOLING and others in `proto.h`)?
   - What are their names, types and meanings in the cloud's JSON?
   - Are they present for both 420 and 422, and for every device type?
   - How fresh are they, and what do they show while the thermostat is off or offline?
   - How do the official Android and iOS apps show "heating now"?
   - Is the flag in the SRPC HVAC value too? It could matter for a later live-updates coverage of thermostats, but
     that is not in this feature's scope.
2. **Target step (#26):**
   - Does the channel config advertise a step or resolution (`temperatureStep`, `temperatureConstraints`, or
     similar)?
   - What does `HVAC_SET_TEMPERATURE` (and `HVAC_SET_TEMPERATURES` for 422) accept: decimals, any rounding in the
     cloud, and the error for a value it refuses?
   - How is the temperature sent on to the device (hundredths of a degree in `proto.h`)?
   - What step do the official apps offer?
   - Do devices round or refuse finer values?
3. **App today:**
   - Where the app maps thermostat state (`ThermostatState`) and config, and where it hard-codes 0.5 °C.
   - Which approved statements fix the current behaviour: the mobile-app-foundation design §5.3 (0.5 °C steps), the
     ux-refresh design G3 and §5.2 (tint by measured temperature), the thermostat-modes design, and ADRs.
   - What the fake-cloud fixtures hold for thermostats today.

## Scope

Included:

- Supla Cloud REST API v3 behaviour for 420 and 422, from the local `supla-cloud` checkout and the public docs;
- `supla-core` (`proto.h` HVAC value and config) and the official apps, `supla-android` and `supla-ios`, all under
  `/home/lsawicki/Projects/CDV/supla/` (read-only);
- Ostoja's app code, fake-cloud fixtures, approved designs and ADRs;
- public Supla documentation and forum posts.

Excluded:

- design decisions, such as colours, UI or which step to offer;
- thermostat coverage in live updates (SRPC), beyond whether the flag exists there;
- other HVAC functions;
- schedules.

Constraints:

- no live requests to the real cloud;
- no secrets, hosts, captions or ids recorded;
- no GPL code copied into Ostoja.

## Success criteria

- The exact JSON field (or its absence) that says "heating now" and "cooling now", with a source for each claim.
- The step and resolution the cloud and devices accept, with a source, and what happens with a finer value.
- A list of app files and approved statements that this feature would touch.
- Open questions listed where the sources do not answer.
