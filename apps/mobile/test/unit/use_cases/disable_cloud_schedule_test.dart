import 'package:flutter_test/flutter_test.dart';
import 'package:ostoja_mobile/domain/entities/cloud_schedule.dart';
import 'package:ostoja_mobile/domain/errors/errors.dart';
import 'package:ostoja_mobile/use_cases/disable_cloud_schedule.dart';

import 'fake_cloud_schedule_repository.dart';

CloudSchedule schedule({required bool enabled}) => CloudSchedule(
  id: 7,
  target: const ScheduleTarget(kind: ScheduleTargetKind.scene, id: 2),
  mode: CloudScheduleMode.daily,
  enabled: enabled,
  lastRunFailed: false,
);

void main() {
  late FakeCloudScheduleRepository repo;
  setUp(() => repo = FakeCloudScheduleRepository());

  group('DisableCloudSchedule', () {
    test('refuses a schedule already off and sends nothing', () async {
      await expectLater(
        DisableCloudSchedule(repo)(schedule(enabled: false)),
        throwsA(
          isA<ActionRejected>().having(
            (e) => e.message,
            'message',
            'The schedule is already off.',
          ),
        ),
      );
      expect(repo.calls, isEmpty);
    });

    test('disables a schedule that is on, once', () async {
      await DisableCloudSchedule(repo)(schedule(enabled: true));
      expect(repo.calls, ['disable 7']);
    });

    test('passes errors through', () async {
      repo.error = const ServerError('x');
      await expectLater(
        DisableCloudSchedule(repo)(schedule(enabled: true)),
        throwsA(isA<ServerError>()),
      );
    });
  });
}
