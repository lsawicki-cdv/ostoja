# Threats — lighting-controls

Status: approved
Approved-by: Łukasz Sawicki · 2026-11-30
Risk-accepted-by: Łukasz Sawicki · 2026-11-30
Reads: docs/sdd/design/lighting-controls.md, docs/sdd/psp.md, docs/sdd/threats/mobile-app-foundation.md,
docs/sdd/threats/sensors-meters-icons.md, docs/sdd/threats/ux-refresh.md, docs/sdd/threats/cover-controls.md,
docs/adr/0012-controls-offered-from-possible-actions.md,
docs/sdd/research/2026-11-30-control-breadth/research.md

Tier L1 threat discussion, 2026-11-30, between the engineer (Łukasz Sawicki, Tech Lead) and Claude. The trust
boundaries (phone ↔ Supla Cloud, repository, live suite) are unchanged and M1's T1–T9, sensors-meters-icons' S1–S8,
sensor-history's H1–H11, ux-refresh's U1–U5 and cover-controls' C1–C8 still hold; the feature adds actions on five
light functions and the staircase timer (research K14: low risk, light output only), one action
(`SET_RGBW_PARAMETERS`) and new state keys from the cloud. Threats named:

- (L1) An unintended light change from a stray slider release, for example brightness to 0 (off) or 100. Covered by
  sending nothing while dragging and nothing when the released value equals the reported one, one action per
  release, controls disabled offline, and `SetLight` refusing values out of range. No confirmation step.
- (L2) A wrong state leading to a wrong decision: junk or out-of-range levels, or a 200/205 light lit only by its RGB
  part looking off. Covered by out-of-range values shown as unknown, wrongly typed keys failing the reply
  (`ServerError`, poll backoff), both levels on the value line of 200 and 205, and each slider resetting when its
  reported value changes.
- (L3) A malformed or hostile `possibleActions`. Covered by ADR-0012 as in cover-controls C4: unknown names ignored, a
  bad list gives no controls; the worst case is hidden controls, never extra ones.
- (L4) The fake cloud differing from the real one: the hand-made `possibleActions` of the six functions, the light
  state keys (`hue` included, design §12) and the fake's `SET_RGBW_PARAMETERS` rules rest on the research only; the
  live suite cannot check them, as the account has no light. A mismatch shows as a 400 action error or as "unknown"
  values.
- (L5) Personal data reaching the repository through the hand-edited fixtures. Covered by invented entries
  ("Channel `<id>`", placeholder ids), the gitleaks pre-commit hook, and the sanitiser test that keeps them equal to
  `addHandmade`.
- (L6) The live suite acting on a real device. Unchanged: it sends only `STOP` to the safe roller shutter and nothing
  to lights.
- (L7) A staircase timer whose run time ends before the next refresh never reports "on", so its card shows "Not
  confirmed by the device" although the light came on.
- (L8) A light that reports a hue or level a little off the request after its own conversion (for example rounding
  to RGB) clears "pending" only within 2 points or 2 degrees; beyond that it shows "Not confirmed by the device".
- (L9) Many requests from rapid slider releases: one request per release, paced by the user, no automatic repeat; a
  cloud rate-limit reply shows as the action error.

The engineer added no threats. The design does not change.

Accepted: L1 — a slider release changes the light at once, without a confirmation step (low risk class).
Accepted: L4 — the hand-made `possibleActions`, the light state keys and the fake's light rules are unchecked against
a real device; a mismatch shows as an action error or "unknown".
Accepted: L7 — a staircase timer shorter than the refresh may show "Not confirmed by the device".
Accepted: L8 — a light that reports values more than 2 points or 2 degrees off the request shows "Not confirmed by
the device".
