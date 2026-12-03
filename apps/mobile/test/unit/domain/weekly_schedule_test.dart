import 'package:flutter_test/flutter_test.dart';
import 'package:ostoja_mobile/domain/entities/channel_state.dart';
import 'package:ostoja_mobile/domain/entities/weekly_schedule.dart';

WeeklySchedule _schedule(List<int> quarters) => WeeklySchedule(
  quarters: quarters,
  programs: const {1: Program(mode: ThermostatMode.heat, heat: 21)},
);

void main() {
  test('copyWith keeps the source', () {
    final s = WeeklySchedule(
      quarters: List.filled(672, 0),
      programs: const {},
      source: const {'a': 1},
    );
    final c = s.copyWith(quarters: List.filled(672, 1));
    expect(c.source, same(s.source));
    expect(c.quarters.first, 1);
  });

  test('day merges runs of equal quarters', () {
    final q = List.filled(672, 0);
    for (var i = 24; i < 32; i++) {
      q[i] = 1; // Monday 06:00-08:00
    }
    expect(_schedule(q).day(DateTime.monday), const [
      ScheduleRange(start: 0, end: 360, program: 0),
      ScheduleRange(start: 360, end: 480, program: 1),
      ScheduleRange(start: 480, end: 1440, program: 0),
    ]);
  });

  test('adjacent equal quarters merge into one range', () {
    final q = List.filled(672, 1);
    expect(_schedule(q).day(DateTime.tuesday), const [
      ScheduleRange(start: 0, end: 1440, program: 1),
    ]);
  });

  test('day(sunday) reads quarters 576 to 671', () {
    final q = List.filled(672, 0);
    q[671] = 1;
    q[576] = 1;
    expect(_schedule(q).day(DateTime.sunday), const [
      ScheduleRange(start: 0, end: 15, program: 1),
      ScheduleRange(start: 15, end: 1425, program: 0),
      ScheduleRange(start: 1425, end: 1440, program: 1),
    ]);
  });
}
