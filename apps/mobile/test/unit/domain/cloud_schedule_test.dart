import 'package:flutter_test/flutter_test.dart';
import 'package:ostoja_mobile/domain/entities/channel_function.dart';
import 'package:ostoja_mobile/domain/entities/cloud_schedule.dart';

void main() {
  test('holds its values as given', () {
    final next = DateTime.utc(2026, 12, 9, 6);
    final schedule = CloudSchedule(
      id: 4,
      caption: 'Morning',
      target: const ScheduleTarget(
        kind: ScheduleTargetKind.channel,
        id: 7,
        caption: 'Lamp',
        function: ChannelFunction.thermometer,
      ),
      mode: CloudScheduleMode.daily,
      enabled: true,
      nextRun: next,
      lastRunFailed: true,
    );
    expect(schedule.id, 4);
    expect(schedule.caption, 'Morning');
    expect(schedule.target.kind, ScheduleTargetKind.channel);
    expect(schedule.target.id, 7);
    expect(schedule.target.caption, 'Lamp');
    expect(schedule.mode, CloudScheduleMode.daily);
    expect(schedule.enabled, isTrue);
    expect(schedule.nextRun, next);
    expect(schedule.lastRunFailed, isTrue);
  });

  test('can be built as a constant, with no caption or next run', () {
    const schedule = CloudSchedule(
      id: 1,
      target: ScheduleTarget(kind: ScheduleTargetKind.scene, id: 2),
      mode: CloudScheduleMode.once,
      enabled: false,
      lastRunFailed: false,
    );
    expect(schedule.caption, isNull);
    expect(schedule.nextRun, isNull);
  });

  test('a scene target has no function', () {
    const target = ScheduleTarget(kind: ScheduleTargetKind.scene, id: 2);
    expect(target.function, isNull);
    expect(target.caption, isNull);
  });

  test('modes', () {
    expect(CloudScheduleMode.values, [
      CloudScheduleMode.once,
      CloudScheduleMode.minutely,
      CloudScheduleMode.daily,
      CloudScheduleMode.crontab,
      CloudScheduleMode.unknown,
    ]);
  });
}
