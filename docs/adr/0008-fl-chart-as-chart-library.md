# 0008. fl_chart as the app's chart library

Date: 2026-11-22
Status: accepted
Feature: sensor-history

## Context

Feature sensor-history (milestone M2b) draws line charts of temperature and humidity and bar charts of meter
consumption in the Flutter app. Later milestones may chart too (M3 dimmer levels, M7 home-screen widgets). The
repository is Apache-2.0 and the app has few dependencies. The candidates (research 2026-11-17 K20) were fl_chart
(MIT, very active, numeric x axis only), syncfusion_flutter_charts (time axis, but a commercial licence or a
community licence that needs registration for open-source projects and limits revenue and team size), graphic (MIT,
time scale not confirmed, last release 2026-02) and community_charts_flutter (Apache-2.0, upstream google/charts
archived), or drawing by hand with `CustomPainter`.

## Decision

- The app uses `fl_chart` (MIT) for every chart. Time is drawn as a numeric axis in Unix seconds with labels the app
  formats in local time.
- Chart data (points, buckets, totals) is built in a pure use case; the fl_chart widget only draws it, so the data
  is tested without the library.

## Consequences

- No licence terms beyond MIT; the dependency is pinned in `pubspec.lock` and scanned by Trivy like the others.
- The app formats time labels itself, as fl_chart has no date-time axis.
- Widget tests check the texts around a chart (summary, empty state), not its pixels; the drawing is checked in the
  Patrol suite and by eye.
- Moving to another library later touches only the chart widgets in `entry/flutter/`.
