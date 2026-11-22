import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ostoja_mobile/domain/entities/history.dart';
import 'package:ostoja_mobile/entry/flutter/history/history_chart.dart';
import 'package:ostoja_mobile/use_cases/build_history_chart.dart';

int _secs(DateTime t) => t.millisecondsSinceEpoch ~/ 1000;

void main() {
  // Run under TZ=Europe/Warsaw (the justfile recipes set it).
  final now = DateTime(2026, 1, 15, 10, 30);

  group('historyBarSlots', () {
    test('24 h: 25 hour slots, partial first slot included', () {
      final slots = historyBarSlots(HistoryRange.day, now);
      expect(slots, hasLength(25));
      expect(slots.first, _secs(DateTime(2026, 1, 14, 10)));
      expect(slots.last, _secs(DateTime(2026, 1, 15, 10)));
    });

    test('7 d and 30 d: 8 and 31 day slots', () {
      final week = historyBarSlots(HistoryRange.week, now);
      expect(week, hasLength(8));
      expect(week.first, _secs(DateTime(2026, 1, 8)));
      expect(week.last, _secs(DateTime(2026, 1, 15)));
      final month = historyBarSlots(HistoryRange.month, now);
      expect(month, hasLength(31));
      expect(month.first, _secs(DateTime(2025, 12, 16)));
    });

    test('DST: 23 and 25 hour days under Europe/Warsaw', () {
      final spring = DateTime(2026, 3, 29, 12);
      final springDay = historyBarSlots(
        HistoryRange.week,
        spring,
      ).where((s) => s >= _secs(DateTime(2026, 3, 29)));
      expect(springDay, hasLength(1));
      final hoursSpring = historyBarSlots(HistoryRange.day, spring);
      expect(hoursSpring, hasLength(25));
      final gap = hoursSpring.indexWhere(
        (s) => s == _secs(DateTime(2026, 3, 29, 3)),
      );
      expect(hoursSpring[gap] - hoursSpring[gap - 1], 3600);
      // The local day of 29 March lasts 23 hours.
      final days = historyBarSlots(HistoryRange.week, DateTime(2026, 3, 30, 5));
      final i = days.indexOf(_secs(DateTime(2026, 3, 29)));
      expect(days[i + 1] - days[i], 23 * 3600);
      final fall = historyBarSlots(
        HistoryRange.week,
        DateTime(2026, 10, 26, 5),
      );
      final j = fall.indexOf(_secs(DateTime(2026, 10, 25)));
      expect(fall[j + 1] - fall[j], 25 * 3600);
    });

    for (final (range, at) in [
      (HistoryRange.day, DateTime(2026, 3, 29, 12)),
      (HistoryRange.week, DateTime(2026, 3, 30, 5)),
      (HistoryRange.month, DateTime(2026, 11, 2, 5)),
      (HistoryRange.week, DateTime(2026, 10, 26, 5)),
    ]) {
      test('every BuildHistoryChart bucket start is a slot: $range $at', () {
        final end = _secs(at);
        final times = [
          for (var t = end - range.length.inSeconds - 7200; t <= end; t += 1800)
            t,
        ];
        // Strictly increasing totals so every bucket has a bar.
        final rising = [
          for (var i = 0; i < times.length; i++)
            HistorySample(at: times[i], total: i.toDouble()),
        ];
        final chart = const BuildHistoryChart()(
          rising,
          HistoryKind.energy,
          range,
          now: at,
        ) as HistoryBars;
        final slots = historyBarSlots(range, at);
        expect(chart.bars, isNotEmpty);
        for (final (start, _) in chart.bars) {
          expect(slots, contains(start));
        }
        expect(slots.toSet(), hasLength(slots.length));
      });
    }
  });

  Widget view(HistoryChart chart, HistoryRange range) => MaterialApp(
    home: Scaffold(
      body: SizedBox(
        width: 320,
        height: 200,
        child: HistoryChartView(
          chart: chart,
          range: range,
          now: now,
          format: (v) => 'v$v',
        ),
      ),
    ),
  );

  testWidgets('line: minX / maxX span the range, labels at quarters', (
    tester,
  ) async {
    await tester.pumpWidget(
      view(
        const HistoryLine(points: [(1000, 1.0)], min: 1, max: 1, latest: 1),
        HistoryRange.week,
      ),
    );
    final data = tester.widget<LineChart>(find.byType(LineChart)).data;
    expect(data.maxX, _secs(now));
    expect(data.minX, _secs(now) - 7 * 86400);
    expect(data.titlesData.bottomTitles.sideTitles.interval, 7 * 86400 / 4);
  });

  testWidgets('bars: every slot is a group; empty slots have no bar', (
    tester,
  ) async {
    final slots = historyBarSlots(HistoryRange.week, now);
    await tester.pumpWidget(
      view(
        HistoryBars(bars: [(slots[2], 1.5), (slots[7], 0.5)], total: 2),
        HistoryRange.week,
      ),
    );
    final data = tester.widget<BarChart>(find.byType(BarChart)).data;
    expect(data.barGroups, hasLength(8));
    final withBars = [
      for (final g in data.barGroups)
        if (g.barRods.isNotEmpty) g.x,
    ];
    expect(withBars, [2, 7]);
    expect(data.barGroups[2].barRods.single.toY, 1.5);
    expect(data.titlesData.bottomTitles.sideTitles.interval, 2);
  });

  testWidgets('bars: a bucket outside the slots is not drawn', (tester) async {
    await tester.pumpWidget(
      view(const HistoryBars(bars: [(5, 1.0)], total: 1), HistoryRange.week),
    );
    final data = tester.widget<BarChart>(find.byType(BarChart)).data;
    expect(data.barGroups.every((g) => g.barRods.isEmpty), isTrue);
  });
}
