# Charts findings: Flutter charting libraries (RQ5) and public Supla API cross-check (RQ3/RQ4)

Category: flutter-charts. Access date for all sources: 2026-11-17. Evidence only; no recommendation.
Method note: pub.dev figures come from the pub.dev JSON API (`https://pub.dev/api/packages/<pkg>` and `/score`) and the package pages; GitHub counts from `https://api.github.com/repos/<owner>/<repo>` (open_issues_count includes open PRs).

## 1. Comparison table

| Option | Licence | Latest version, published | Likes / pub points / 30-day downloads | Open issues (GitHub) | Source |
| --- | --- | --- | --- | --- | --- |
| fl_chart | MIT (OSI-approved) | 1.3.1, 2026-11-09; min Flutter 3.27.4 | 7209 / 160 / 2,373,785 | 328 (issues+PRs; page showed 294 issues, 34 PRs); 7.6k stars; pushed 2026-11-14 | https://pub.dev/packages/fl_chart , https://github.com/imaNNeo/fl_chart |
| syncfusion_flutter_charts | Commercial; pub.dev shows `license:unknown`; Syncfusion Commercial or Community licence required | 35.1.46, 2026-11-11; Flutter >=3.35.1 | 3643 / 150 / 270,033 | 10 (issues+PRs; page showed 9 issues, 1 PR); 1.8k stars; pushed 2026-11-03 | https://pub.dev/packages/syncfusion_flutter_charts , https://github.com/syncfusion/flutter-widgets |
| graphic | MIT | 2.7.0, 2026-02-25; Flutter >=3.16 | 904 / 160 / 40,910 | 85 (page: 84 issues); 1.8k stars; last push 2026-02-25 | https://pub.dev/packages/graphic , https://github.com/entronad/graphic |
| community_charts_flutter | Apache-2.0 | 1.0.4, 2024-05-15; "Forked from google/charts" | 223 / 150 / 49,089 | not gathered for the fork | https://pub.dev/packages/community_charts_flutter |
| google/charts (original) | n/a (archived) | repo archived 2025-11-26, read-only; last push 2022-11-09 | stars 2771 | 481 | https://github.com/google/charts |
| d_chart (extra) | Apache-2.0 | 3.0.0, 2025-04-26 | 205 / 150 | not gathered | https://pub.dev/packages/d_chart |
| interactive_chart (extra) | MIT | 0.3.6, 2025-06-09 | 181 / 150 | not gathered | https://pub.dev/packages/interactive_chart |
| CustomPainter baseline | Flutter framework (BSD-3 per Flutter repo; not re-verified here) | n/a | n/a | n/a | https://api.flutter.dev/flutter/rendering/CustomPainter-class.html (not fetched) |

Confidence: High for the version, date, likes, points and licence tags (pub.dev API, two sources agree with page). High for the archive status of google/charts (repository banner). Medium for issue counts (snapshot, include PRs). The CustomPainter row is Low (not fetched).

## 2. Licence evidence

- fl_chart is MIT: https://pub.dev/packages/fl_chart (tags `license:mit`, `license:osi-approved`). Confidence High. MIT is compatible with an Apache-2.0 project (general knowledge, not sourced here; Low).
- graphic is MIT: https://pub.dev/packages/graphic . Confidence High.
- community_charts_flutter is Apache-2.0: https://pub.dev/packages/community_charts_flutter . Confidence High.
- syncfusion_flutter_charts: pub.dev says "This is a commercial package" and requires a Syncfusion Commercial License or the free Community License; licence tag is `unknown`: https://pub.dev/packages/syncfusion_flutter_charts , https://github.com/syncfusion/flutter-widgets (README states the same). The LICENSE file URL I tried (`.../flutter-widgets/master/LICENSE`) returned 404, so the licence text itself was not read. Confidence High for "not an open-source licence"; Low for the full legal terms.
- Syncfusion Community License terms (https://www.syncfusion.com/products/communitylicense): fewer than USD 1 million annual gross revenue; 5 or fewer developers; 10 or fewer employees; never received more than USD 3,000,000 outside funding; tax-funded organisations excluded; open-source projects allowed "but you must first register by contacting Syncfusion"; eligibility is ongoing ("continues until you or your company are ineligible"), after which a paid licence is needed; if another organisation takes over development it needs paid licences; clients receiving an app may use it only internally, not white-label or distribute. Flutter is described as an add-on for UI Component Suite users. Confidence High (official page; fetched via summariser, so wording partly paraphrased). Open question for design: whether an Apache-2.0 open-source distribution that bundles a proprietary dependency is acceptable (not answered by the sources).

## 3. Maintenance evidence

- fl_chart: very active; 1.3.1 on 2026-11-09 and repository push 2026-11-14. Changelog https://pub.dev/packages/fl_chart/changelog . Confidence High.
- syncfusion_flutter_charts: releases monthly-style version 35.x on 2026-11-11 (pub.dev API). Confidence High.
- graphic: last release 2.7.0 on 2026-02-25; previous 2.6.0 about 17 months before the page snapshot (https://pub.dev/packages/graphic/versions , relative ages only). Confidence Medium.
- community_charts_flutter: last release 2024-05-15 (about 18 months old); upstream google/charts archived on 2025-11-26 with README "This project is no longer maintained" (https://github.com/google/charts). Confidence High.

## 4. Feature evidence

### Time axis
- fl_chart: no DateTime axis in the docs fetched; the changelog never mentions DateTime (https://github.com/imaNNeo/fl_chart/blob/main/CHANGELOG.md). Line chart docs describe numeric `minX/maxX` ("providing it is more performant") (https://github.com/imaNNeo/fl_chart/blob/main/repo_files/documentations/line_chart.md). So "no evidence found" of a native time axis; x values are doubles, labels via `SideTitles`. Confidence Medium (absence of evidence; queries: changelog, line_chart.md, web search "fl_chart zoom pan time axis DateTime support issue" returned no fl_chart hits).
- syncfusion: `DateTimeAxis` with `intervalType` (auto, years, months, days, hours, minutes, seconds, milliseconds), `interval`, `minimum`/`maximum`, `rangePadding`, `dateFormat` (intl) : https://help.syncfusion.com/flutter/cartesian-charts/axis-types . Confidence High.
- graphic: README lists declarative grammar, interaction, animation; time scale not mentioned in the page fetched (https://pub.dev/packages/graphic). Confidence Low (the project site graphic.entronad.org did not resolve; a time scale may exist but was not confirmed).

### Zoom / pan
- fl_chart: 0.70.0 added scroll and zoom for axis-based charts (LineChart, BarChart, ScatterChart) via `FlTransformationConfig`; 0.70.1 added `panEnabled`/`scaleEnabled`; 0.71.0 fixed initial zoom in scrollable LineChart; 1.3.1 skips off-screen dots of a zoomed LineChart (https://pub.dev/packages/fl_chart/changelog). Confidence High.
- syncfusion: zoom/pan docs page (`/zooming-and-panning`) returned 404, so features not confirmed from docs. Forum threads show reported problems with DateTime axis zoom/pan (axis labels not scrolling with panning, pinch-zoom shifting the view): https://www.syncfusion.com/forums/183958/panning-changes-unintentionally-when-pinching-the-graph-zooming-out , https://www.syncfusion.com/forums/155355/zooming-and-panning-using-a-datetimeaxis . Confidence Low-Medium (user forum posts, older, versions unknown).
- graphic: README mentions "scaling the coordinate" and selection; panning not mentioned (https://github.com/entronad/graphic). Confidence Low.
- interactive_chart / d_chart: not investigated beyond version and licence.

### Large data / performance
- fl_chart: no benchmark or point-count claim found. Performance changes in the changelog: 1.3.0 faster touched-spot calculation in LineChart; 1.3.1 five performance items (skip off-screen dots when zoomed, clip with `save()` rather than offscreen layer, skip rebuild for same-spot touches). https://pub.dev/packages/fl_chart/changelog . Confidence Medium. No thousands-of-points evidence found.
- syncfusion: `FastLineSeries` is recommended "when there are a large number of points" (https://help.syncfusion.com/flutter/cartesian-charts/chart-types/fast-line-chart); the page gives no numeric limit. Vendor blog on rendering optimisations: https://www.syncfusion.com/blogs/?p=127612 (seen in search results only, not fetched). A FlutterFlow thread reports a DateTime-related hang in a different widget (not applicable): https://community.flutterflow.io/discussions/post/using-datetime-values-with-the-chart-widget-can-cause-a-hang-a-4uOjbLpaZ4lG6ea . Confidence Medium.
- graphic, community_charts_flutter: no evidence found. General downsampling advice (not Flutter-specific) exists in search results; not relied on.

### Widget-test friendliness
- No library-specific testing documentation was found for fl_chart, syncfusion or graphic (query: "flutter chart widget test golden test fl_chart OR syncfusion CustomPaint finder semantics"). Confidence Low: gap.
- General patterns for CustomPaint-based widgets: golden files (https://medium.com/flutter-community/testing-custompaint-widgets-in-flutter-using-golden-image-files-889fe3bdf9ca), cross-platform golden font differences and the Alchemist package (https://verygood.ventures/blog/alchemist-golden-tests-tutorial/), and `CustomPainterSemantics` tests in the Flutter repo (https://flutter.googlesource.com/mirrors/flutter/+/HEAD/packages/flutter/test/widgets/custom_painter_test.dart). Confidence Medium for the general statements.
- fl_chart 1.1.1 changelog lists `mockito` and `very_good_analysis` as dev dependencies of the package itself (https://pub.dev/packages/fl_chart/changelog); this says nothing about consumer testing.

## 5. Public Supla API cross-check (RQ3/RQ4)

The interactive page https://svr1.supla.org/api-docs/docs.html (fetched) is a JS app; the summariser could not see endpoints. The source spec is public: https://github.com/SUPLA/supla-cloud/blob/master/config/supla-api-docs.yaml (raw, fetched, 70,825 bytes, master at access date).

- `GET /channels/{id}/measurement-logs`: "Supported channel functions: `THERMOMETER` and `HUMIDITYANDTEMPERATURE`. Logs ordered by date, descending." Query `limit` (1 to 5000, default 5000) and `offset`. Response header `X-Total-Count` = total logs for the channel. Items: `date_timestamp` (integer), `temperature` (Celsius), `humidity` (percent, only for HUMIDITYANDTEMPERATURE). 400 "The requested function is not available on this channel" for others. (yaml lines about 372-440.)
- `GET /channels/{id}/measurement-logs-csv`: same two functions, zipped CSV, descending (yaml about 326-370).
- No time-range, `order` or aggregation parameter is documented. The spec documents no other function (humidity-only, pressure, wind, rain, electricity meter, impulse counter), which does not exclude that the cloud serves more; that belongs to the cloud-history-icons category (code). Contradiction risk: the brief expects per-function shapes beyond temperature/humidity.
- `GET /user-icons` with `include=images` (images as Base64 array in the `UserIcon` schema), filters `function[]` and `ids[]`; `GET /user-icons/{id}/{imageIndex}` returns `image/*` binary; POST/DELETE exist (yaml about 1243-1345, schema about 2380-2392). The number of images per icon equals the function's `possibleVisualStates` count (POST description). Image format and size are not stated.
- Scopes: the yaml lists OAuth scopes (for example `channels_r: Channels (Read)`, `channels_rw` at lines about 2436-2442); the grep did not tie measurement-logs or user-icons paths to a scope in the spec. Required scope for these endpoints: no evidence found in the public docs (the cloud controllers are the source).
Confidence: High for what the yaml states; Low for completeness of the spec versus the running cloud.

## 6. Gaps and open questions for design
- Is the Syncfusion Community licence (registration for open-source projects) acceptable for an Apache-2.0 repository? Legal text not read.
- Native time-axis handling in fl_chart (doubles/epoch with custom labels) and graphic needs confirmation by a probe or spike.
- No benchmark for thousands of points in any candidate; would need a spike on target devices.
- Widget-test approach per library unverified.
- graphic time scale, exact zoom/pan: project site unreachable.

## Rejected Information

| Information | Source | Why rejected | Re-include if |
| --- | --- | --- | --- |
| FlutterFlow "Chart widget hangs with DateTime values" | https://community.flutterflow.io/discussions/post/using-datetime-values-with-the-chart-widget-can-cause-a-hang-a-4uOjbLpaZ4lG6ea | Different widget, not fl_chart | A candidate turns out to wrap it |
| General large-data advice (LTTB downsampling above 2000 points, MUI, DevExpress) | search results for "fl_chart performance large dataset" | Not Flutter or not a candidate library | Design considers client-side downsampling |
| Syncfusion forum threads on candle/pie charts and annotations | syncfusion.com/forums results | Unrelated chart types | Design needs those series |
| pub.dev score "downloadCount30Days" as popularity beyond likes | https://pub.dev/api/packages/fl_chart/score | Used only as supplementary column | n/a |
| Syncfusion vendor blog on performance | https://www.syncfusion.com/blogs/?p=127612 | Seen in search only, vendor marketing, not fetched | A benchmark is needed |
| Supla `supla-api-docs.yaml` details for functions other than measurement-logs/user-icons | same yaml | Out of category (cloud categories own them) | Cross-check requested |
