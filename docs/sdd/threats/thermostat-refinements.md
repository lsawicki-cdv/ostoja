# Threats — thermostat-refinements

Status: approved
Approved-by: Łukasz Sawicki · 2026-12-13
Risk-accepted-by: Łukasz Sawicki · 2026-12-13
Reads: docs/sdd/design/thermostat-refinements.md, docs/sdd/psp.md, docs/sdd/threats/mobile-app-foundation.md,
docs/sdd/threats/ux-refresh.md, docs/sdd/threats/thermostat-modes.md, docs/sdd/threats/channel-writes.md,
docs/sdd/research/2026-12-13-thermostat-refinements/research.md

Tier L1 threat discussion, 2026-12-13, between the engineer (Łukasz Sawicki, Tech Lead) and Claude.

The trust boundaries (phone ↔ Supla Cloud over HTTPS, repository, live suite) are unchanged, and the earlier threat
notes still hold: M1's T1–T9, ux-refresh's U1–U5, thermostat-modes' M1–M10 and channel-writes'. The feature adds:

- one input, the `heating` and `cooling` booleans of a thermostat's cloud state;
- finer setpoints (0.1 °C), sent to real heating through the existing actions and the schedule `PUT`.

Threats named:

- (R1) **A wrong heating or cooling icon.** A stale flag, or a device that sets it oddly while off, would mislead the
  user. Covered by:
  - the rule that shows it only while the thermostat is on (mode not OFF, NOT_SET or unknown) and the channel is
    online;
  - polling every 10 s;
  - the strict parse.

  Whether the account's device sets the flag at all is not checked in code. The design's device check (§8, §12)
  confirms it once.
- (R2) **A device that rounds or ignores a 0.1 °C setpoint.** The cloud accepts and forwards it (research K6). A
  device that rounds would leave "Not confirmed by the device" showing, and the target would not be what the user
  chose. Nothing unsafe follows, and the screen shows the reported target at the next poll. The account's thermostat
  is checked once on the device; other device types are not.
- (R3) **A wrong target from a mis-tap.** With 0.1 °C steps each press changes less. Covered by Confirm: nothing is
  sent before it. Dragging the dial stays at 0.5 °C.
- (R4) **Binary noise in a setpoint**, such as 21.300000000000004 sent or shown. Covered by `stepTemperature` and
  `snapTemperature` rounding to one decimal, a unit test that sweeps the range, and the cloud's own rounding to
  0.01 °C.
- (R5) **The list fails on a malformed flag.** A `heating` or `cooling` of the wrong type makes the reply a
  `ServerError`: the banner and the poll back-off, never a wrong icon. This is the existing strict rule
  (thermostat-modes M3, sensors-meters-icons §5.1).
- (R6) **Heating now hints whether someone is home.** Covered by:
  - showing it only on the signed-in screens, held in memory;
  - never storing it: the history store keeps temperatures only;
  - never logging it;
  - the fixtures keeping only the recorded booleans of one moment through the sanitiser, and the hand-made 422's
    made-up values;
  - the live check printing no value, caption, id or host.
- (R7) **Colour as the only signal.** The red and blue borders can be hard to tell apart for colour-blind users, or
  on a red-tinted card. Covered by the icon (in the value's colour, at text contrast), the word on the screen, and the
  card's semantics label. The border is supplementary (design §5.3).
- (R8) **The live suite touching real heating.** The new live check only reads `heating` and `cooling`. It sends no
  action to a thermostat, and `STOP` on the safe shutter stays the only live action.

The engineer added no threats. The design does not change.

Accepted: R1 — whether a device sets the heating and cooling flags is not checked in code; the device check confirms
it for the account's thermostat only.
Accepted: R2 — a device type that rounds or ignores 0.1 °C setpoints leaves "Not confirmed by the device" showing;
only the account's thermostat is checked.
