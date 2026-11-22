import 'dart:math';

const maxHistoryLimit = 10000;
const _step = 600;
const _window = 31 * 24 * 3600;

/// Synthetic `measurement-logs` rows, ascending, one per 10 minutes over the
/// last 31 days before [now], all later than [after], at most [limit]. Null
/// for a function without history. Computed per request, never stored.
List<Map<String, Object?>>? historyRows(
  int function, {
  required int after,
  required int limit,
  required DateTime now,
}) {
  final row = switch (function) {
    40 => (int t) => {'temperature': _wave(t, 21, 3)},
    42 => (int t) => {'humidity': _wave(t, 50, 10)},
    45 => (int t) => {
      'temperature': _wave(t, 21, 3),
      'humidity': _wave(t, 50, 10),
    },
    310 => (int t) => {
      'phase1_fae': t ~/ _step * 50,
      'phase2_fae': null,
      'phase3_fae': null,
    },
    315 ||
    320 ||
    330 ||
    340 => (int t) => {'calculated_value': t / _step / 100},
    _ => null,
  };
  if (row == null) return null;
  final newest = now.millisecondsSinceEpoch ~/ 1000 ~/ _step * _step;
  final first = max(newest - _window + _step, after ~/ _step * _step + _step);
  return [
    for (var t = first; t <= newest && (t - first) ~/ _step < limit; t += _step)
      {'date_timestamp': t, ...row(t)},
  ];
}

double _wave(int t, double mid, double amplitude) => double.parse(
  (mid + amplitude * sin(2 * pi * t / 86400)).toStringAsFixed(1),
);
