import 'package:flutter_test/flutter_test.dart';
import 'package:ostoja_mobile/domain/entities/cloud_schedule.dart';
import 'package:ostoja_mobile/domain/errors/errors.dart';
import 'package:ostoja_mobile/use_cases/list_cloud_schedules.dart';

import 'fake_cloud_schedule_repository.dart';

void main() {
  late FakeCloudScheduleRepository repo;
  setUp(() => repo = FakeCloudScheduleRepository());

  group('ListCloudSchedules', () {
    test('returns the repository list', () async {
      final s = CloudSchedule(
        id: 1,
        target: const ScheduleTarget(kind: ScheduleTargetKind.scene, id: 2),
        mode: CloudScheduleMode.daily,
        enabled: true,
        lastRunFailed: false,
      );
      repo.schedules = [s];
      expect(await ListCloudSchedules(repo)(), [s]);
    });

    test('lets domain errors through', () async {
      repo.error = const Unauthorized('x');
      await expectLater(
        ListCloudSchedules(repo)(),
        throwsA(isA<Unauthorized>()),
      );
    });
  });
}
