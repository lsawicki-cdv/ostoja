import 'channel_state.dart';

/// A thermostat program: the mode and setpoints (°C) it applies.
class Program {
  const Program({required this.mode, this.heat, this.cool});

  final ThermostatMode mode;
  final double? heat;
  final double? cool;

  @override
  bool operator ==(Object other) =>
      other is Program &&
      other.mode == mode &&
      other.heat == heat &&
      other.cool == cool;

  @override
  int get hashCode => Object.hash(mode, heat, cool);
}

/// A run of equal quarters in one day. [start] and [end] are minutes of the
/// day, [end] exclusive; [program] 0 means off.
class ScheduleRange {
  const ScheduleRange({
    required this.start,
    required this.end,
    required this.program,
  });

  final int start;
  final int end;
  final int program;

  @override
  bool operator ==(Object other) =>
      other is ScheduleRange &&
      other.start == start &&
      other.end == end &&
      other.program == program;

  @override
  int get hashCode => Object.hash(start, end, program);

  @override
  String toString() => 'ScheduleRange($start-$end, program $program)';
}

class WeeklySchedule {
  const WeeklySchedule({
    required this.quarters,
    required this.programs,
    this.source,
  });

  /// 672 program numbers, a quarter of an hour each, Monday 00:00 first.
  final List<int> quarters;
  final Map<int, Program> programs;

  /// The `weeklySchedule` JSON as the adapter decoded it; opaque here. Null
  /// for a schedule built in tests.
  final Object? source;

  WeeklySchedule copyWith({List<int>? quarters, Map<int, Program>? programs}) =>
      WeeklySchedule(
        quarters: quarters ?? this.quarters,
        programs: programs ?? this.programs,
        source: source,
      );

  /// The day's ranges for [weekday] (`DateTime.monday`..`DateTime.sunday`).
  List<ScheduleRange> day(int weekday) {
    final first = (weekday - 1) * 96;
    final ranges = <ScheduleRange>[];
    var start = 0;
    for (var i = 1; i <= 96; i++) {
      if (i == 96 || quarters[first + i] != quarters[first + start]) {
        ranges.add(
          ScheduleRange(
            start: start * 15,
            end: i * 15,
            program: quarters[first + start],
          ),
        );
        start = i;
      }
    }
    return ranges;
  }
}
