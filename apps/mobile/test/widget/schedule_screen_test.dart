import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ostoja_mobile/domain/entities/channel_state.dart';
import 'package:ostoja_mobile/domain/entities/weekly_schedule.dart';
import 'package:ostoja_mobile/entry/flutter/thermostat/schedule_screen.dart';

void main() {
  testWidgets('shows seven days, Monday first, with their ranges and no '
      'controls', (tester) async {
    tester.view.physicalSize = const Size(800, 3000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    // Monday: off until 06:00, program 1 until 22:00, off after; the rest off.
    final quarters = List.filled(672, 0);
    for (var i = 24; i < 88; i++) {
      quarters[i] = 1;
    }
    await tester.pumpWidget(
      MaterialApp(
        home: ScheduleScreen(
          schedule: WeeklySchedule(
            quarters: quarters,
            programs: const {1: Program(mode: ThermostatMode.heat, heat: 21.0)},
          ),
        ),
      ),
    );

    const days = [
      'Monday',
      'Tuesday',
      'Wednesday',
      'Thursday',
      'Friday',
      'Saturday',
      'Sunday',
    ];
    final tops = [for (final d in days) tester.getTopLeft(find.text(d)).dy];
    expect(tops, [...tops]..sort());
    expect(find.text('00:00–06:00  off'), findsOneWidget);
    expect(find.text('06:00–22:00  Program 1 · 21.0 °C'), findsOneWidget);
    expect(find.text('22:00–24:00  off'), findsOneWidget);
    expect(find.text('00:00–24:00  off'), findsNWidgets(6));
    expect(find.byType(Switch), findsNothing);
    expect(find.byType(IconButton), findsNothing);
    expect(find.byType(FilledButton), findsNothing);
  });
}
