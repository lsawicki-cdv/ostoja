# Threats — cover-controls

Status: approved
Approved-by: Łukasz Sawicki · 2026-11-30
Risk-accepted-by: Łukasz Sawicki · 2026-11-30
Reads: docs/sdd/design/cover-controls.md, docs/sdd/psp.md, docs/sdd/threats/mobile-app-foundation.md,
docs/sdd/threats/sensors-meters-icons.md, docs/sdd/threats/ux-refresh.md,
docs/adr/0012-controls-offered-from-possible-actions.md,
docs/sdd/research/2026-11-30-control-breadth/research.md

Tier L1 threat discussion, 2026-11-30, between the engineer (Łukasz Sawicki, Tech Lead) and Claude. The trust
boundaries (phone ↔ Supla Cloud, repository, live suite) are unchanged and M1's T1–T9, sensors-meters-icons' S1–S8,
sensor-history's H1–H11 and ux-refresh's U1–U5 still hold; the feature adds actions with a physical effect on six more
kinds of cover (research K14: medium risk, moving parts) and a new cloud input, `possibleActions`. Threats named:

- (C1) An unintended or wrong move (crushing, damage) from a stray tap, a slider drag or a wrong value. Covered by
  sending nothing before Set, one action per Set, absolute values 0–100 only (`ShutPartially` refuses anything else,
  so no relative move), Set disabled offline and for an uncalibrated cover, and the pending and "Not confirmed by the
  device" lines. Reveal and Shut stay one tap on the card without confirmation, as for the roller shutter since M1.
- (C2) A wrong state leading to a wrong decision: an uncalibrated cover the cloud reports as 0 %, a junk or
  out-of-range position, or a stale value on the screen. Covered by "Not calibrated", out-of-range values shown as
  unknown, wrongly typed keys failing the reply (`ServerError`, poll backoff), and each slider resetting when its
  reported value changes.
- (C3) A tilt-only Set clears "pending" at the next refresh without checking the tilt, because some blinds never
  report the requested tilt (design §4), so a tilt that did not happen can look done.
- (C4) A malformed or hostile `possibleActions` from the cloud. Covered by tolerant parsing to an empty set, unknown
  names ignored, and controls limited to what the app supports for the function (ADR-0012): the worst case is hidden
  controls, never extra ones.
- (C5) The fake cloud differing from the real one: the hand-made `possibleActions` of six functions cannot be checked
  against a real channel. A real device that rejects an action answers 400, shown as the action error.
- (C6) Personal data reaching the repository through the hand-edited fixtures. Covered by invented entries
  ("Channel `<id>`", placeholder ids, no account data), the gitleaks pre-commit hook, and the sanitiser test that keeps
  them equal to `addHandmade`.
- (C7) The live suite moving a real cover. It still sends only `STOP` to the safe roller shutter; the new check only
  reads the safe shutter's `possibleActions` names and prints no caption, id or host.
- (C8) `possibleActions` going stale within a session (a device changed in the cloud): a removed action answers 400,
  shown as the action error; the next sign-in or app start reads the new list.

> Superseded by channel-writes design §11 · 2026-12-03: the list is also read again after each rename, schedule save
> and schedule conflict (channel-writes design §5.4).

The engineer added no threats. The design does not change.

Accepted: C1 — Reveal and Shut send at once from the card without a confirmation step, as for the roller shutter
today; a cover in motion can be stopped from the card or the screen.
Accepted: C3 — a tilt-only move clears "pending" without confirming the tilt; the card shows the reported tilt.
Accepted: C5 — the hand-made `possibleActions` for 115 and 900–940 are unchecked against a real device; a mismatch
shows as an action error.
