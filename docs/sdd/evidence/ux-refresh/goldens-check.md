# Goldens check (T1): A1 and A4

## A1: alchemist with Flutter 3.47.9 and fl_chart 1.3.1

- `alchemist` 0.15.0 resolved as asked (no fallback needed) and works with Flutter 3.47.9.
- CI goldens of `ErrorBanner` and of `HistoryChartView` (line with a gap, bars; `fl_chart` 1.3.1) render, and the chart
  shows lines and bars in the image.
- Local: `just goldens` then `just check` twice; the PNG hashes were the same after each regeneration, and
  `git status` showed no change to the images after the second run.
- CI (Linux runner): the CI run for `d3af41c` passed (`just ci`, including both goldens, compared against the
  committed images without regeneration), as reported by the engineer on 2026-11-22. A1 holds.

## A4: wall time of `just check`

- Before (HEAD edc6e09, no goldens): 11.5 s.
- After (with two golden files and the guard test): 12.5 to 13.0 s.
- The golden step adds about 1 to 1.5 s, well under the one-minute target.

## A2: tint strength and text contrast

- The strengths 22 % (light) and 28 % (dark) passed: `onSurface` over the tinted surface keeps at least 4.5:1 on
  every stop (16, 19, 24, 27 °C) in both brightnesses (`temperature_tint_test.dart`). No strength was lowered.

## A4 (T15): wall time of `just check` with the screen goldens

- With the five screen goldens (list, thermostat, meter, history, sign-in; light and dark), the guideline tests and the
  fixture guard: 14.8 s wall time (HEAD of T15, `just check` passing). Under the one-minute target, so the goldens stay
  in `just check`. A4 holds.
