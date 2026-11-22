# Goldens check (T1): A1 and A4

## A1: alchemist with Flutter 3.47.9 and fl_chart 1.3.1

- `alchemist` 0.15.0 resolved as asked (no fallback needed) and works with Flutter 3.47.9.
- CI goldens of `ErrorBanner` and of `HistoryChartView` (line with a gap, bars; `fl_chart` 1.3.1) render, and the chart
  shows lines and bars in the image.
- Local: `just goldens` then `just check` twice; the PNG hashes were the same after each regeneration, and
  `git status` showed no change to the images after the second run.
- CI (Linux runner): pending. The coordinator fills this in after the push: the CI job result and whether the images
  matched without regeneration.

## A4: wall time of `just check`

- Before (HEAD edc6e09, no goldens): 11.5 s.
- After (with two golden files and the guard test): 12.5 to 13.0 s.
- The golden step adds about 1 to 1.5 s, well under the one-minute target.
