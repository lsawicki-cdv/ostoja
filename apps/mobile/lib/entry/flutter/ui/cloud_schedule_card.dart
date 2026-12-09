import 'package:flutter/material.dart';

import '../../../domain/entities/cloud_schedule.dart';
import 'channel_card.dart';

/// The shown caption of a schedule.
String scheduleCaption(CloudSchedule s) =>
    s.caption == null || s.caption!.trim().isEmpty
    ? 'Untitled schedule'
    : s.caption!;

String scheduleModeLabel(CloudScheduleMode mode) => switch (mode) {
  CloudScheduleMode.once => 'Once',
  CloudScheduleMode.minutely => 'Repeating',
  CloudScheduleMode.daily => 'Daily',
  CloudScheduleMode.crontab => 'Custom',
  CloudScheduleMode.unknown => 'Schedule',
};

const _weekdays = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
const _months = [
  'Jan',
  'Feb',
  'Mar',
  'Apr',
  'May',
  'Jun',
  'Jul',
  'Aug',
  'Sep',
  'Oct',
  'Nov',
  'Dec',
];

String _two(int n) => n.toString().padLeft(2, '0');

/// A run time in the phone's local time: "today 07:30", "tomorrow 07:30" or
/// "Tue 15 Dec 07:30", judged against [now].
String scheduleWhen(DateTime run, DateTime now) {
  final r = run.toLocal();
  final n = now.toLocal();
  final time = '${_two(r.hour)}:${_two(r.minute)}';
  final days = DateTime.utc(
    r.year,
    r.month,
    r.day,
  ).difference(DateTime.utc(n.year, n.month, n.day)).inDays;
  return switch (days) {
    0 => 'today $time',
    1 => 'tomorrow $time',
    _ => '${_weekdays[r.weekday - 1]} ${r.day} ${_months[r.month - 1]} $time',
  };
}

/// A schedule: caption, mode and next run, last-run failure, and a switch.
class CloudScheduleCard extends StatelessWidget {
  const CloudScheduleCard({
    super.key,
    required this.schedule,
    required this.now,
    required this.busy,
    required this.onChanged,
    this.actionError,
  });

  final CloudSchedule schedule;

  /// The time "today" and "tomorrow" are judged against.
  final DateTime now;
  final bool busy;
  final String? actionError;

  /// Called with the wanted state when the switch is tapped.
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final s = schedule;
    final caption = scheduleCaption(s);
    final label = scheduleModeLabel(s.mode);
    final line = !s.enabled
        ? '$label · Off'
        : s.nextRun == null
        ? '$label · no run in the next days'
        : '$label · next ${scheduleWhen(s.nextRun!, now)}';
    return Card(
      key: Key('schedule-card-${s.id}'),
      color: s.enabled
          ? scheme.surfaceContainer
          : scheme.surfaceContainerLowest,
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(12, 8, 8, 8),
        child: DefaultTextStyle.merge(
          style: TextStyle(
            color: s.enabled ? scheme.onSurface : scheme.onSurfaceVariant,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          caption,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                        ),
                        Text(line),
                        if (s.lastRunFailed)
                          Text(
                            'Last run failed',
                            style: TextStyle(color: scheme.error),
                          ),
                      ],
                    ),
                  ),
                  Semantics(
                    label: 'Schedule: $caption',
                    child: Switch(
                      value: s.enabled,
                      onChanged: busy ? null : onChanged,
                    ),
                  ),
                ],
              ),
              if (actionError != null) ActionErrorLine(actionError!),
            ],
          ),
        ),
      ),
    );
  }
}
