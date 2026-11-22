# 0011. Golden tests with `alchemist`

Date: 2026-11-22
Status: proposed
Feature: ux-refresh

## Context

ADR-0003 set the test strategy: unit and widget tests with fakes, integration against the fake cloud, a live suite,
and Patrol for UX. None of these checks how screens look; widget tests find texts, and ADR-0008 left the chart's
drawing to Patrol and the eye. Feature ux-refresh changes every screen's look and adds a dark theme, a temperature tint
and a drawn dial, which text finders cannot check. Flutter's own `matchesGoldenFile` renders real fonts differently
per platform; `golden_toolkit` is discontinued; `alchemist` (MIT, maintained) renders platform-independent "CI"
goldens (research 2026-11-22 K16).

## Decision

- Golden tests use `alchemist` CI goldens (text drawn as blocks, so images match on every platform), as a dev
  dependency of `apps/mobile`.
- Golden files live in `apps/mobile/test/goldens/` and are committed; `just check` compares them, and `just goldens`
  regenerates them.
- Goldens cover each main screen in light and dark, built from in-memory fakes with made-up captions and values, never
  fixture or account data.

## Consequences

- Visual regressions in layout, colour and the dial show up in `just check` and CI.
- A deliberate visual change updates the images in the same commit; reviewers look at the image diff.
- CI goldens do not show real glyphs, so text rendering is still checked by the widget text finders and Patrol.
- One more dev dependency, pinned in `pubspec.lock` and scanned by Trivy.
