# 0010. Ostoja UI kit and theme in `lib/entry/flutter/ui/`

Date: 2026-11-22
Status: superseded by ADR-0028
Feature: ux-refresh

## Context

Until feature ux-refresh the app had no theme (Flutter's default Material 3 light scheme), one `ListTile` per channel,
and each channel screen repeated its own channel lookup and polling hook. The refresh gives the app an own look with a
card per channel, a temperature tint, a circular thermostat dial and a dark theme. Later milestones add more controls
(M3: dimmers, gates, thermostat modes) and home-screen widgets (M7), which should look the same. The options were a
small shared UI kit the screens compose, restyling each screen in place, or the kit plus moving to the standalone
`material_ui` package now. For the dial, maintained packages either lack screen-reader support or need a commercial
licence (research 2026-11-22 K15).

## Decision

- The app's look lives in `apps/mobile/lib/entry/flutter/ui/`: `theme.dart` (light and dark `ThemeData` from one seed
  colour, `ThemeMode.system`), `temperature_tint.dart` (an own cool-to-warm scale), `channel_card.dart` (the card for
  every channel kind), `temperature_dial.dart` (a `CustomPainter` dial with explicit slider semantics) and
  `channel_screen.dart` (the shared lookup and polling hook for channel screens).
- Screens compose these widgets and read colours and text styles only from the theme; no colour literal outside
  `ui/`.
- The kit uses `package:flutter/material.dart` until a Flutter upgrade deprecates it; the move to `material_ui` is a
  later change.

## Consequences

- One place to change the look; new card kinds and controls in M3 extend `ChannelCard`.
- The dial is own code: it needs its own tests for gestures, snapping and semantics, and no third-party licence.
- The kit stays in the Framework layer; domain and use cases are unaffected, and the architecture test still holds.
- Migrating to `material_ui` later touches the kit and every screen's import.
