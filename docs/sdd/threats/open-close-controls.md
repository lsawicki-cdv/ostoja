# Threats — open-close-controls

Status: approved
Approved-by: Łukasz Sawicki · 2026-12-03
Risk-accepted-by: Łukasz Sawicki · 2026-12-03
Reads: docs/sdd/design/open-close-controls.md, docs/sdd/psp.md, docs/sdd/threats/mobile-app-foundation.md,
docs/sdd/threats/cover-controls.md, docs/adr/0013-confirm-gate-lock-and-valve-actions.md,
docs/sdd/research/2026-11-30-control-breadth/research.md, docs/m3-next-features.md

Tier L1 threat discussion, 2026-12-03, between the engineer (Łukasz Sawicki, Tech Lead) and Claude. The trust
boundaries (phone ↔ Supla Cloud, repository, live suite) are unchanged and M1's T1–T9, sensors-meters-icons' S1–S8,
sensor-history's H1–H11, ux-refresh's U1–U5 and cover-controls' C1–C8 still hold; the feature adds actions with the
highest physical effect in the app so far, on gateway locks, gates, garage doors, door locks, a water valve and roller
garage doors (research K14: high risk for gates, doors and locks, medium-high for the valve). Threats named:

- (O1) Unintended opening of a gate, door or lock from a stray tap or a tap on the wrong card. Covered by the
  confirmation dialog naming the action and the channel's caption (ADR-0013), nothing sent on Cancel, back or a tap
  outside, buttons disabled while offline, and controls only for actions the cloud lists (ADR-0012). Anyone holding
  the unlocked phone can still confirm; the app has no PIN or biometric step.
- (O2) Repeated sending: a double tap giving two dialogs, or two `OPEN_CLOSE` impulses cancelling each other. Covered
  by the per-channel repeat guard in `confirmAction`, so one confirmed tap sends one action, and every further tap
  needs its own confirmation.
- (O3) A wrong state leading to a wrong decision: "Closed" shown without a sensor, a gate stopped part way, or
  "pending" clearing although nothing moved. Covered by "—" when no sensor is paired, a part-open gate reading "Open"
  (`partial_hi` ignored, the safe reading), and wrongly typed keys failing the reply (`ServerError`, poll backoff).
  Gate, garage door, lock and `OPEN_CLOSE` pending clears on the first refresh after the 202 without proof that
  anything moved, as for cover buttons; the card shows the sensor's own value.
- (O4) A valve opened during a flood or after it was closed by hand. Covered by Open enabled only when the state
  reports both `flooding` and `manuallyClosed` false (a missing flag disables it), the cloud's own guard (it refuses
  `OPEN` and fails closed), and the confirmation. A flood reported while the dialog is open is refused by the cloud and
  shown as the action error.
- (O5) A valve closed by mistake, cutting off water. Covered by the confirmation; Open stays available once the valve
  reports it is safe.
- (O6) `OPEN_CLOSE` has an effect the device decides; the app cannot predict or check the direction. Covered by the
  dialog saying "Open/close" and the card showing the sensor's state afterwards.
- (O7) The fake cloud differing from the real one: the hand-made `possibleActions` of 10, 20, 30, 90 and 950 cannot be
  checked against a real channel, and the valve guard's 409 is unverified. A real device that rejects an action
  answers 4xx, shown as the generic action error.
- (O8) The live suite acting on the real valve. The new live check only reads the valve's state keys and
  `possibleActions`, sends nothing, and prints no caption, id or host; `STOP` on the safe shutter stays the only live
  action.
- (O9) Personal data reaching the repository through fixtures: three more state keys pass the sanitiser, and the
  recorded valve is edited by hand. The keys are bools with no identifier; hand-made entries use placeholder ids and
  captions; the gitleaks pre-commit hook and the sanitiser test still apply.
- (O10) A stolen token now reaches locks and a valve through the app's scopes. Token handling is unchanged (secure
  storage, exactly `channels_r`, `channels_ea`, `locations_r`, M1 threats T1–T9); the cloud already allowed these
  actions to any client holding the token, and the app adds no capability to it.

> Superseded by channel-writes design §11 · 2026-12-03: the token also holds `channels_rw` (ADR-0014; channel-writes
> threats).
>
> Superseded by scenes-groups-schedules plan T22 · 2026-12-08: the token now holds the eight scopes of ADR-0016 and,
> through scenes and channel groups, can also reach locks, gates and valves (scenes-groups-schedules threats G1).
>
> Superseded by cloud-schedules design §11 · 2026-12-08: the token holds the ten scopes of ADR-0018; through scenes,
> groups and schedules it can also reach locks, gates and valves (cloud-schedules threats).
>
> Superseded by management-token design §11 · 2026-12-23: the token holds the fourteen scopes of ADR-0024; the four new
> ones only read.

The engineer added no threats. The design does not change.

Accepted: O1 — there is no PIN or biometric check; anyone holding the unlocked phone can confirm an opening.
Accepted: O3 — gate, garage door, lock and `OPEN_CLOSE` pending clears on the next refresh without proof of movement;
the card shows the sensor's value.
Accepted: O6 — the app cannot predict or check which way an `OPEN_CLOSE` moves the gate or door.
Accepted: O7 — the hand-made `possibleActions` for 10, 20, 30, 90 and 950 and the valve guard's status code are
unchecked against a real device; a mismatch shows as an action error.
