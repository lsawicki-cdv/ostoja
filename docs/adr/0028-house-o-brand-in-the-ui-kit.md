# 0028. The House-O brand kit in the UI kit: exact kit colours, Space Grotesk and Inter

Date: 2026-12-29
Status: proposed, supersedes ADR-0010
Feature: ostoja-branding

## Context

ADR-0010 gave the app its UI kit in `lib/entry/flutter/ui/` and a theme derived from one seed colour, a teal picked
before Ostoja had a brand. The House-O brand kit v1 (GitHub issue #40) now names a mark, nine colours with their roles
and two typefaces, for the app and for later Ostoja parts. `ColorScheme.fromSeed` softens its seed, so a new seed alone
would not show the kit's colours. The kit names light roles only, apart from Green Dark for "dark surfaces", and the app
also has a dark theme.

## Decision

- The app's look stays in `apps/mobile/lib/entry/flutter/ui/`, as in ADR-0010: the theme, the temperature tint, the
  cards, the temperature dial and the channel screen hook. Screens compose these widgets and read colours and text
  styles only from the theme; no colour literal outside `ui/`. The kit uses `package:flutter/material.dart` until a
  Flutter upgrade deprecates it.
- `theme.dart` holds the brand colours as constants. Each scheme is derived from Ostoja Green, and the roles that the
  kit names are then set to the kit's exact colours. In the dark theme only the app bar and the switches are set.
- Amber means "a device or schedule that is on". On a light surface it never carries text or a meaning by itself,
  because its contrast is 2:1.
- The logo, app bar titles, big headings and big readings use Space Grotesk; everything else, section headers included,
  uses Inter. Both are bundled, with Roboto Regular as the last fallback, and no font is fetched at run time.
- The mark is one SVG in the repository. Every icon and in-app picture of it, the reversed one included, is made from
  that file by a recipe and committed. The app gets no SVG package.

## Consequences

- One place still changes the look, and a new role is either the kit's or derived, never invented in a screen.
- A pair of colours set by hand has no contrast guarantee from Material, so tests check them.
- The app is up to 1 MB larger. A font update is a file change with a licence check.
- Later Ostoja parts (the Rust cloud's pages, devices) can take the mark and the colours from here.
