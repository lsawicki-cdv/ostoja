# Threats — thermostat-modes

Status: approved
Approved-by: Łukasz Sawicki · 2026-11-30
Risk-accepted-by: Łukasz Sawicki · 2026-11-30
Reads: docs/sdd/design/thermostat-modes.md, docs/sdd/psp.md, docs/sdd/threats/mobile-app-foundation.md,
docs/sdd/threats/sensors-meters-icons.md, docs/sdd/threats/ux-refresh.md, docs/sdd/threats/cover-controls.md,
docs/sdd/threats/lighting-controls.md, docs/adr/0012-controls-offered-from-possible-actions.md,
docs/sdd/research/2026-11-30-control-breadth/research.md

Tier L1 threat discussion, 2026-11-30, between the engineer (Łukasz Sawicki, Tech Lead) and Claude. The trust
boundaries (phone ↔ Supla Cloud, repository, live suite) are unchanged and M1's T1–T9, sensors-meters-icons' S1–S8,
sensor-history's H1–H11, ux-refresh's U1–U5, cover-controls' C1–C8 and lighting-controls' L1–L9 still hold; the
feature adds control of real heating (on/off, schedule or manual, heat and cool targets; research K14: medium risk)
and a new, personal input, the weekly schedule. Threats named:

- (M1) Heating switched off by mistake from a stray tap on the card or screen `Switch` (frost, comfort). One tap sends
  one action, without confirmation, as for switches and lights; the card then reads "off" and the screen "Off", and
  pending or "Not confirmed by the device" shows the outcome.
- (M2) Schedule or manual switched by mistake: the selector sends at once; it is reversible the same way and the state
  line shows the result.
- (M3) A wrong state leading to a wrong decision. Covered by unknown mode strings shown as "unknown", "not set" shown as
  off, and wrongly typed keys failing the reply (`ServerError`, poll backoff).
- (M4) The schedule reveals when the household is home. Covered by the sanitiser replacing any recorded schedule with
  a made-up one, the live check printing no schedule content, and the app holding the schedule in memory only, for
  the signed-in user.
- (M5) The fake cloud differing from the real one: the hand-made 422 and its `possibleActions`, the
  `heatCoolOffsetMin` key, the fake's mode and temporary-change model, and whether `SWITCH_TO_PROGRAM_MODE` turns an
  off thermostat on rest on research only (design §12). A mismatch shows as a 400 action error or a state the next
  refresh corrects.
- (M6) The live suite acting on real heating. The new live checks only read thermostat state and schedules; they send
  no action to a thermostat and print no caption, id, host or schedule; `STOP` on the safe shutter stays the only live
  action.
- (M7) A stale schedule: it is loaded once per session, so a change made in the Supla web app shows after the next
  sign-in or app start.
- (M8) A malformed or hostile `weeklySchedule`: read tolerantly, so the worst case is no schedule view; it never fails
  the channel list and never adds controls.
- (M9) A target set while the schedule runs may move the device to manual (its own
  `temperatureSetpointChangeSwitchesToManualMode` setting); the state line shows the result on the next refresh.
- (M10) The app's heat/cool gap check differing from the cloud's: the cloud answers 400, shown as the action error.

> Superseded by channel-writes design §11 · 2026-12-03: M7: the schedule also reloads after each save and on a
> conflict, which shows a change made elsewhere (channel-writes design §5.4, §5.6).

The engineer added no threats. The design does not change.

Accepted: M1 — a thermostat is switched off with one tap, without a confirmation step.
Accepted: M2 — the schedule/manual selector sends at once, without a confirmation step.
Accepted: M5 — the hand-made 422, the offset key, the fake's mode model and the effect of a schedule switch while off
are unchecked against a real device; a mismatch shows as an action error or a corrected state.
Accepted: M7 — the schedule shown is the one loaded at sign-in or app start.
Accepted: M9 — a target set in schedule mode may switch the device to manual, which the app shows after the fact.

> Superseded by channel-writes design §11 · 2026-12-03: M7: the schedule shown is the one last loaded: at sign-in or
> app start, or by the reload after a save or a conflict (channel-writes design §5.4).
