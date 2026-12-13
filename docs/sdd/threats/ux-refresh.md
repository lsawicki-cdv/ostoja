# Threats — ux-refresh

Status: approved
Approved-by: Łukasz Sawicki · 2026-11-22
Risk-accepted-by: Łukasz Sawicki · 2026-11-22
Reads: docs/sdd/design/ux-refresh.md, docs/sdd/psp.md, docs/sdd/threats/mobile-app-foundation.md,
docs/sdd/threats/sensors-meters-icons.md, docs/sdd/threats/sensor-history.md,
docs/adr/0010-ostoja-ui-kit-and-theme.md, docs/adr/0011-golden-tests-with-alchemist.md

Tier L1 threat discussion, 2026-11-22, between the engineer (Łukasz Sawicki, Tech Lead and author of the design) and
Claude. The design changes only how the app looks: no new data, action, request, storage or permission, so the trust
boundaries (phone ↔ Supla Cloud, app-private storage, repository, live suite) are unchanged, and M1's T1–T9,
sensors-meters-icons' S1–S8 and sensor-history's H1–H11 still hold. The discussion covered the repository (golden
images), the user's reading of the screen, and the supply chain. Threats named:

- (U1) Personal data reaching the repository through golden images: a golden rendered from fixture or account data
  would commit captions and readings, and gitleaks does not read images. Covered by building goldens only from
  in-memory fakes with made-up captions and values (ADR-0011), and by `alchemist` CI goldens drawing text as blocks.
- (U2) An accidental or wrong thermostat target from the dial (a stray drag, a snapping or rounding error). Covered
  by sending nothing before Confirm, M1's pending and "Not confirmed by the device" rules, unit tests for the
  angle-to-temperature mapping, 0.5 °C snapping and range clamping, and the dial being disabled offline or without a
  target.
- (U3) Misreading state from colour: the cool-to-warm tint shows the measured temperature and can be mistaken for
  "heating on"; alarm states (flood, no-liquid, container level, tank) must stay visible in both themes. Covered by
  attention styles winning over the tint, text with every state, a contrast unit test, accessibility guideline checks
  and goldens in light and dark. Accepted risk S5 of sensors-meters-icons (an unknown binary value reads "OK") is
  unchanged.
- (U4) Supply chain through the new `alchemist` dependency. Covered by it being a dev dependency, not shipped in the
  app, pinned in `pubspec.lock` and scanned by Trivy.
- (U5) Screen-reader labels exposing captions and values to accessibility services. They expose only the text already
  shown on screen; no change in exposure.

The engineer added no threats.

Change the plan carries beyond the approved design:

- (U1) A test fails if any golden test file imports the fake-cloud fixtures or `package:supla_fake_cloud`, so goldens
  can only be built from in-memory fakes.

Accepted: U3 — the temperature tint is informational and can be mistaken for the thermostat's heating state, which
the app does not read until M3; every card also shows its values and state as text.

> Superseded by thermostat-refinements design §11 · 2026-12-13: the app now reads the heating state and shows it with
> an icon, a border and a word; the tint stays informational (thermostat-refinements design §2 G1, G2).
