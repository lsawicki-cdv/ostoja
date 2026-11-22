import '../domain/entities/history.dart';

/// Turns stored samples into a chart for one range, in local time.
class BuildHistoryChart {
  const BuildHistoryChart();

  static const _maxLineGap = 30 * 60;
  static const _hour = 3600;

  /// [samples] must be sorted by time.
  HistoryChart call(
    List<HistorySample> samples,
    HistoryKind kind,
    HistoryRange range, {
    HistorySeries series = HistorySeries.temperature,
    required DateTime now,
  }) {
    final end = now.millisecondsSinceEpoch ~/ 1000;
    final start = end - range.length.inSeconds;
    return switch (kind) {
      HistoryKind.energy ||
      HistoryKind.counter => _bars(samples, range, start, end),
      _ => _line(samples, kind, range, series, start, end),
    };
  }

  HistoryLine _line(
    List<HistorySample> samples,
    HistoryKind kind,
    HistoryRange range,
    HistorySeries series,
    int start,
    int end,
  ) {
    final humidity = switch (kind) {
      HistoryKind.humidity => true,
      HistoryKind.climate => series == HistorySeries.humidity,
      _ => false,
    };
    final values = <(int, double)>[];
    for (final s in samples) {
      final v = humidity ? s.humidity : s.temperature;
      if (v != null && s.at >= start && s.at <= end) values.add((s.at, v));
    }
    if (values.isEmpty) return const HistoryLine(points: []);

    final points = range == HistoryRange.day
        ? _everyPoint(values)
        : _hourlyPoints(values);
    final all = values.map((e) => e.$2);
    return HistoryLine(
      points: points,
      min: all.reduce((a, b) => a < b ? a : b),
      max: all.reduce((a, b) => a > b ? a : b),
      latest: values.last.$2,
    );
  }

  List<(int, double?)> _everyPoint(List<(int, double)> values) {
    final points = <(int, double?)>[];
    for (var i = 0; i < values.length; i++) {
      if (i > 0 && values[i].$1 - values[i - 1].$1 > _maxLineGap) {
        points.add((values[i - 1].$1 + 1, null));
      }
      points.add(values[i]);
    }
    return points;
  }

  List<(int, double?)> _hourlyPoints(List<(int, double)> values) {
    final sums = <int, (double, int)>{};
    for (final (at, v) in values) {
      final key = _hourStart(at);
      final (sum, n) = sums[key] ?? (0.0, 0);
      sums[key] = (sum + v, n + 1);
    }
    final keys = sums.keys.toList()..sort();
    final points = <(int, double?)>[];
    for (var i = 0; i < keys.length; i++) {
      if (i > 0) {
        for (var t = keys[i - 1] + _hour; t < keys[i]; t += _hour) {
          points.add((t, null));
        }
      }
      final (sum, n) = sums[keys[i]]!;
      points.add((keys[i], sum / n));
    }
    return points;
  }

  HistoryBars _bars(
    List<HistorySample> samples,
    HistoryRange range,
    int start,
    int end,
  ) {
    final perBucket = <int, double>{};
    for (var i = 1; i < samples.length; i++) {
      final later = samples[i];
      final earlier = samples[i - 1].total;
      final laterTotal = later.total;
      if (later.at < start || later.at > end) continue;
      if (earlier == null || laterTotal == null) continue;
      final diff = laterTotal - earlier;
      final key = range == HistoryRange.day
          ? _hourStart(later.at)
          : _dayStart(later.at);
      perBucket[key] = (perBucket[key] ?? 0) + (diff > 0 ? diff : 0);
    }
    final keys = perBucket.keys.toList()..sort();
    final bars = [for (final k in keys) (k, perBucket[k]!)];
    return HistoryBars(
      bars: bars,
      total: bars.fold(0.0, (sum, b) => sum + b.$2),
    );
  }

  static DateTime _local(int at) =>
      DateTime.fromMillisecondsSinceEpoch(at * 1000);

  static int _hourStart(int at) {
    final t = _local(at);
    return DateTime(t.year, t.month, t.day, t.hour).millisecondsSinceEpoch ~/
        1000;
  }

  static int _dayStart(int at) {
    final t = _local(at);
    return DateTime(t.year, t.month, t.day).millisecondsSinceEpoch ~/ 1000;
  }
}
