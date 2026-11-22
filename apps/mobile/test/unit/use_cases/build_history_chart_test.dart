import 'package:flutter_test/flutter_test.dart';
import 'package:ostoja_mobile/domain/entities/history.dart';
import 'package:ostoja_mobile/use_cases/build_history_chart.dart';

const build = BuildHistoryChart();
final now = DateTime(2026, 6, 15, 12, 30);

int secs(DateTime t) => t.millisecondsSinceEpoch ~/ 1000;
int ago(Duration d) => secs(now.subtract(d));

HistorySample temp(int at, double? t, {double? h}) =>
    HistorySample(at: at, temperature: t, humidity: h);
HistorySample total(int at, double v) => HistorySample(at: at, total: v);

HistoryLine line(HistoryChart c) => c as HistoryLine;
HistoryBars bars(HistoryChart c) => c as HistoryBars;

void main() {
  group('line', () {
    test('24 h uses every sample and breaks the line after 30 min', () {
      final a = ago(const Duration(hours: 3));
      final b = a + 600;
      final c = b + 31 * 60;
      final chart = line(
        build(
          [temp(a, 20), temp(b, 21), temp(c, 22)],
          HistoryKind.temperature,
          HistoryRange.day,
          now: now,
        ),
      );
      expect(chart.points, [(a, 20.0), (b, 21.0), (b + 1, null), (c, 22.0)]);
      expect(chart.min, 20);
      expect(chart.max, 22);
      expect(chart.latest, 22);
    });

    test('exactly 30 min does not break the line', () {
      final a = ago(const Duration(hours: 3));
      final chart = line(
        build(
          [temp(a, 20), temp(a + 1800, 21)],
          HistoryKind.temperature,
          HistoryRange.day,
          now: now,
        ),
      );
      expect(chart.points.length, 2);
    });

    test('ignores samples outside the range', () {
      final chart = line(
        build(
          [
            temp(ago(const Duration(hours: 25)), 5),
            temp(ago(const Duration(hours: 1)), 20),
          ],
          HistoryKind.temperature,
          HistoryRange.day,
          now: now,
        ),
      );
      expect(chart.points.length, 1);
      expect(chart.min, 20);
    });

    test('7 d averages per local hour and an empty hour is a null point', () {
      final h1 = DateTime(2026, 6, 14, 8);
      final h3 = DateTime(2026, 6, 14, 10);
      final chart = line(
        build(
          [
            temp(secs(h1) + 60, 10),
            temp(secs(h1) + 1800, 20),
            temp(secs(h3) + 60, 30),
          ],
          HistoryKind.temperature,
          HistoryRange.week,
          now: now,
        ),
      );
      expect(chart.points, [
        (secs(h1), 15.0),
        (secs(DateTime(2026, 6, 14, 9)), null),
        (secs(h3), 30.0),
      ]);
      expect(chart.min, 10);
      expect(chart.max, 30);
      expect(chart.latest, 30);
    });

    test('30 d averages per local hour', () {
      final h = DateTime(2026, 6, 1, 8);
      final chart = line(
        build(
          [temp(secs(h) + 60, 10), temp(secs(h) + 120, 12)],
          HistoryKind.temperature,
          HistoryRange.month,
          now: now,
        ),
      );
      expect(chart.points, [(secs(h), 11.0)]);
    });

    test('climate picks the series, other kinds ignore it', () {
      final at = ago(const Duration(hours: 1));
      final s = [temp(at, 20, h: 55)];
      double? v(HistoryKind k, HistorySeries series) =>
          line(build(s, k, HistoryRange.day, series: series, now: now)).latest;
      expect(v(HistoryKind.climate, HistorySeries.temperature), 20);
      expect(v(HistoryKind.climate, HistorySeries.humidity), 55);
      expect(v(HistoryKind.humidity, HistorySeries.temperature), 55);
      expect(v(HistoryKind.temperature, HistorySeries.humidity), 20);
    });

    test('empty range has no points and null stats', () {
      final chart = line(
        build([], HistoryKind.temperature, HistoryRange.day, now: now),
      );
      expect(chart.points, isEmpty);
      expect(chart.min, isNull);
      expect(chart.max, isNull);
      expect(chart.latest, isNull);
    });
  });

  group('bars', () {
    test('24 h per local hour, first interval uses the sample before', () {
      final h10 = DateTime(2026, 6, 15, 10);
      final h11 = DateTime(2026, 6, 15, 11);
      final chart = bars(
        build(
          [
            total(ago(const Duration(hours: 30)), 90), // oldest: adds nothing
            total(ago(const Duration(hours: 25)), 100), // before the range
            total(ago(const Duration(hours: 23)), 101), // first in range
            total(secs(h10) + 60, 103),
            total(secs(h10) + 600, 103.5),
            total(secs(h11) + 60, 104),
          ],
          HistoryKind.energy,
          HistoryRange.day,
          now: now,
        ),
      );
      final first = DateTime.fromMillisecondsSinceEpoch(
        ago(const Duration(hours: 23)) * 1000,
      );
      final firstHour = secs(
        DateTime(first.year, first.month, first.day, first.hour),
      );
      expect(chart.bars, [
        (firstHour, 1.0),
        (secs(h10), 2.5),
        (secs(h11), 0.5),
      ]);
      expect(chart.total, 4.0);
    });

    test('7 d and 30 d per local day', () {
      final d1 = DateTime(2026, 6, 10, 9);
      final d2 = DateTime(2026, 6, 11, 9);
      for (final r in [HistoryRange.week, HistoryRange.month]) {
        final chart = bars(
          build(
            [
              total(secs(d1) - 3600, 10),
              total(secs(d1), 12),
              total(secs(d1) + 600, 13),
              total(secs(d2), 16),
            ],
            HistoryKind.counter,
            r,
            now: now,
          ),
        );
        expect(chart.bars, [
          (secs(DateTime(2026, 6, 10)), 3.0),
          (secs(DateTime(2026, 6, 11)), 3.0),
        ]);
        expect(chart.total, 6.0);
      }
    });

    test('a negative difference counts as 0', () {
      final t = ago(const Duration(hours: 2));
      final chart = bars(
        build(
          [total(t - 600, 500), total(t, 5), total(t + 600, 6)],
          HistoryKind.energy,
          HistoryRange.day,
          now: now,
        ),
      );
      expect(chart.total, 1.0);
    });

    test('a sample without a total adds nothing', () {
      final t = ago(const Duration(hours: 2));
      final chart = bars(
        build(
          [total(t, 5), HistorySample(at: t + 600)],
          HistoryKind.energy,
          HistoryRange.day,
          now: now,
        ),
      );
      expect(chart.total, 0);
    });

    test('no samples in the range gives no bars and total 0', () {
      final chart = bars(
        build(
          [total(ago(const Duration(days: 3)), 5)],
          HistoryKind.energy,
          HistoryRange.day,
          now: now,
        ),
      );
      expect(chart.bars, isEmpty);
      expect(chart.total, 0);
    });
  });
}
