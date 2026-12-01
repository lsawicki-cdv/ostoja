import 'package:flutter/material.dart';

import '../../../domain/entities/weekly_schedule.dart';
import '../channel_texts.dart';

const _dayNames = [
  'Monday',
  'Tuesday',
  'Wednesday',
  'Thursday',
  'Friday',
  'Saturday',
  'Sunday',
];

/// A thermostat's weekly schedule as loaded, read-only: no controls, no
/// refresh.
class ScheduleScreen extends StatelessWidget {
  const ScheduleScreen({super.key, required this.schedule});

  final WeeklySchedule schedule;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context).textTheme;
    return Scaffold(
      appBar: AppBar(title: const Text('Schedule')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          for (var i = 0; i < 7; i++) ...[
            Text(_dayNames[i], style: theme.titleMedium),
            for (final range in schedule.day(DateTime.monday + i))
              Text(scheduleRangeText(range, schedule)),
            const SizedBox(height: 16),
          ],
        ],
      ),
    );
  }
}
