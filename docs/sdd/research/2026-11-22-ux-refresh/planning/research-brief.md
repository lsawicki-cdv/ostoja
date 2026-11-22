# Research brief — ux-refresh

Status: draft
Feature: ux-refresh · Tier: L1 (docs/sdd/psp.md) · Branch: `ux-refresh` (from `sensor-history`, not yet merged)
Research type: **mixed** (internal: the Ostoja Flutter app's screens, theme and tests; external: the tado app as a
reference, Material 3 / Flutter design guidance)

Classification self-check: the question names an external product (tado) and asks how it presents a smart-home
heating app, which needs current public sources → type set to mixed.

## Goal

Gather the evidence needed to design an app-wide UX refresh of the Ostoja Android app, using the tado app
(Google Play `com.tado`) as a reference for feel and patterns, not as something to copy. The engineer's words:
"improve the UX of the app, take as a reference https://play.google.com/store/apps/details?id=com.tado&hl=en,
but I don't want a copy paste, just something similar".

## Research questions

1. **tado app UX, as publicly described**: overall structure and navigation (home, rooms/zones, tabs, settings);
   how a room/zone card shows temperature, humidity, target and state; the thermostat control (dial, stepper,
   presets, schedules, away/home); history and graphs (day view, heating periods, overlays); notifications and
   status messages; visual language (colour, typography, iconography, spacing, cards, motion, dark mode). Sources:
   the Play Store listing and its screenshots' descriptions, tado's own public help/support pages and product
   pages, public reviews and UX write-ups. Describe patterns in our own words; record what users praise and
   complain about.
2. **What not to copy**: tado's name, logo, colours, illustrations, icon set, fonts and distinctive layouts are
   their brand and IP; which elements are generic smart-home/Material patterns (room cards, big temperature
   readout, circular dial, bottom navigation) and which are distinctively tado's.
3. **Ostoja today**: every screen and widget (`apps/mobile/lib/entry/flutter/`: sign-in, channel list by location,
   `ChannelTile` per state kind, `ChannelIcon`, thermostat, meter, history screens, `ErrorBanner`, `channel_texts.dart`),
   the current `ThemeData` (Material 2/3, colours, no dark theme), how tests find widgets (texts, keys), which
   widget and Patrol tests would be affected by layout and text changes, and the open notes left for this feature
   (history chart x axis spans only the data; `_channel()`, post-frame `onTopRoute` and "Total" formatting
   duplicated across history, meter and thermostat screens).
4. **Flutter means**: Material 3 in the pinned Flutter version (`ColorScheme.fromSeed`, dynamic colour, dark theme,
   `NavigationBar`, cards, `SegmentedButton`, typography), packages for a circular thermostat dial or gauge
   (licence, maintenance) versus a `CustomPainter`, animation guidance, accessibility (contrast, text scale,
   semantics, touch targets) and how layout changes affect widget/golden tests.
5. **Feature fit with Supla**: which tado-like features have a Supla counterpart already in the app (thermostat
   target, history, offline state, battery) and which need later milestones (schedules and modes M3, notifications
   M6, geofencing/away none) — so the design can stay within data the app already has.

## Scope

- In: the Ostoja repository (`apps/mobile`, `docs/`), public web pages about the tado app (Play Store, tado
  website and help centre, reviews, articles), Material 3 and Flutter documentation, pub.dev.
- Out: design decisions (which patterns to adopt), any code, the tado API, reverse engineering or installing the
  tado APK, downloading or committing tado screenshots or assets.

## Constraints

- Every finding cites a URL (with access date) or `file:line`.
- No tado image, icon, logo or text is copied into the repository; findings describe patterns in our own words.
- No token, cloud host, captions or ids.

## Success criteria

- Each question answered with sourced findings and a confidence level, contradictions listed.
- A clear list of generic patterns versus tado-distinctive elements.
- A list of Ostoja widgets and tests a redesign would touch.
