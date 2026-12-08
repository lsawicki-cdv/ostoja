import 'package:flutter_test/flutter_test.dart';
import 'package:ostoja_mobile/domain/entities/cloud_schedule.dart';
import 'package:ostoja_mobile/domain/errors/errors.dart';
import 'package:ostoja_mobile/use_cases/enable_cloud_schedule.dart';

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

  group('EnableCloudSchedule', () {
    test('refuses a schedule already on and sends nothing', () async {
      await expectLater(
        EnableCloudSchedule(repo)(schedule(enabled: true)),
        throwsA(
          isA<ActionRejected>().having(
            (e) => e.message,
            'message',
            'The schedule is already on.',
          ),
        ),
      );
      expect(repo.calls, isEmpty);
    });

    test('enables, then reads back; returns when it is on', () async {
      repo.readBack = schedule(enabled: true);
      await EnableCloudSchedule(repo)(schedule(enabled: false));
      expect(repo.calls, ['enable 7', 'schedule 7']);
    });

    test('throws when the read-back is still off', () async {
      repo.readBack = schedule(enabled: false);
      await expectLater(
        EnableCloudSchedule(repo)(schedule(enabled: false)),
        throwsA(
          isA<ActionRejected>().having(
            (e) => e.message,
            'message',
            'The cloud left it off: it has no future run.',
          ),
        ),
      );
      expect(repo.calls, ['enable 7', 'schedule 7']);
    });

    test('passes errors of enable through, without reading back', () async {
      repo.error = const ServerError('x');
      await expectLater(
        EnableCloudSchedule(repo)(schedule(enabled: false)),
        throwsA(isA<ServerError>()),
      );
      expect(repo.calls, ['enable 7']);
    });

    test('passes errors of the read-back through', () async {
      final failing = _FailingRead();
      await expectLater(
        EnableCloudSchedule(failing)(schedule(enabled: false)),
        throwsA(isA<NotReachable>()),
      );
    });
  });
}

class _FailingRead extends FakeCloudScheduleRepository {
  @override
  Future<CloudSchedule> schedule(int id) async => throw const NotReachable('x');
}
