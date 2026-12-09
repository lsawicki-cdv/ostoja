import 'channel_function.dart';

/// The cloud's label for how a schedule repeats; the app never parses it.
enum CloudScheduleMode { once, minutely, daily, crontab, unknown }

enum ScheduleTargetKind { channel, group, scene }

class ScheduleTarget {
  const ScheduleTarget({
    required this.kind,
    required this.id,
    this.caption,
    this.function,
  });

  final ScheduleTargetKind kind;
  final int id;
  final String? caption;

  /// Null for a scene.
  final ChannelFunction? function;
}

class CloudSchedule {
  const CloudSchedule({
    required this.id,
    required this.target,
    required this.mode,
    required this.enabled,
    required this.lastRunFailed,
    this.caption,
    this.nextRun,
  });

  final int id;
  final String? caption;
  final ScheduleTarget target;
  final CloudScheduleMode mode;
  final bool enabled;

  /// The first future run; null when there is none.
  final DateTime? nextRun;

  /// The newest past run failed.
  final bool lastRunFailed;
}
