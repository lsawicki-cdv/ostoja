import 'package:alchemist/alchemist.dart';
import 'package:flutter/material.dart';
import 'package:ostoja_mobile/domain/entities/history.dart';
import 'package:ostoja_mobile/entry/flutter/history/history_chart.dart';

import 'themed.dart';

final _now = DateTime(2026, 1, 8, 12);
const _day = 86400;
const _start = 1767225600; // 2026-01-01 00:00 UTC, a made-up window

Widget _chart(HistoryChart chart) => SizedBox(
  width: 320,
  height: 200,
  child: HistoryChartView(
    chart: chart,
    range: HistoryRange.week,
    now: _now,
    format: (v) => v.toStringAsFixed(1),
  ),
);

void main() {
  goldenTest(
    'history chart',
    fileName: 'history_chart',
    builder: () => GoldenTestGroup(
      children: [
        for (final MapEntry(:key, :value) in inBothThemes(
          _chart(
            HistoryLine(
              points: [
                for (var i = 0; i < 7; i++)
                  (_start + i * _day, i == 3 ? null : 18.0 + i * 1.5),
              ],
              min: 18,
              max: 27,
              latest: 27,
            ),
          ),
        ).entries)
          GoldenTestScenario(name: 'line with a gap, $key', child: value),
        for (final MapEntry(:key, :value) in inBothThemes(
          _chart(
            HistoryBars(
              bars: [
                for (final (i, at) in historyBarSlots(
                  HistoryRange.week,
                  _now,
                ).indexed)
                  (at, 1.0 + i * 0.5),
              ],
              total: 17.5,
            ),
          ),
        ).entries)
          GoldenTestScenario(name: 'bars, $key', child: value),
      ],
    ),
  );
}
