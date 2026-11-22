/// One measurement-log row. [at] is Unix seconds; [total] is the cumulative
/// counter of a meter (kWh for an electricity meter, the counter's unit for an
/// impulse counter).
class HistorySample {
  const HistorySample({
    required this.at,
    this.temperature,
    this.humidity,
    this.total,
  });

  final int at;
  final double? temperature;
  final double? humidity;
  final double? total;

  @override
  bool operator ==(Object other) =>
      other is HistorySample &&
      other.at == at &&
      other.temperature == temperature &&
      other.humidity == humidity &&
      other.total == total;

  @override
  int get hashCode => Object.hash(at, temperature, humidity, total);
}

/// What a channel's history holds.
enum HistoryKind { temperature, humidity, climate, energy, counter }

/// The length of the history window shown.
enum HistoryRange {
  day(Duration(hours: 24)),
  week(Duration(days: 7)),
  month(Duration(days: 30));

  const HistoryRange(this.length);

  final Duration length;
}

/// Which line a `climate` channel draws.
enum HistorySeries { temperature, humidity }

/// A chart ready to draw.
sealed class HistoryChart {
  const HistoryChart();
}

/// A line over time; a null value is a gap.
class HistoryLine extends HistoryChart {
  const HistoryLine({required this.points, this.min, this.max, this.latest});

  final List<(int at, double? value)> points;
  final double? min;
  final double? max;
  final double? latest;

  @override
  bool operator ==(Object other) =>
      other is HistoryLine &&
      _listEquals(other.points, points) &&
      other.min == min &&
      other.max == max &&
      other.latest == latest;

  @override
  int get hashCode => Object.hash(Object.hashAll(points), min, max, latest);
}

/// Consumption per bucket; [total] is the sum of the bars.
class HistoryBars extends HistoryChart {
  const HistoryBars({required this.bars, required this.total});

  final List<(int start, double value)> bars;
  final double total;

  @override
  bool operator ==(Object other) =>
      other is HistoryBars &&
      _listEquals(other.bars, bars) &&
      other.total == total;

  @override
  int get hashCode => Object.hash(Object.hashAll(bars), total);
}

bool _listEquals<T>(List<T> a, List<T> b) {
  if (a.length != b.length) return false;
  for (var i = 0; i < a.length; i++) {
    if (a[i] != b[i]) return false;
  }
  return true;
}
