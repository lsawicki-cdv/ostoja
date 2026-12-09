import 'package:flutter_test/flutter_test.dart';
import 'package:ostoja_mobile/domain/entities/cloud_schedule.dart';
import 'package:ostoja_mobile/domain/errors/errors.dart';
import 'package:ostoja_mobile/entry/flutter/channel_texts.dart';
import 'package:ostoja_mobile/entry/flutter/cloud_schedules/cloud_schedule_list_controller.dart';
import 'package:ostoja_mobile/use_cases/disable_cloud_schedule.dart';
import 'package:ostoja_mobile/use_cases/enable_cloud_schedule.dart';
import 'package:ostoja_mobile/use_cases/list_cloud_schedules.dart';

import '../use_cases/fake_cloud_schedule_repository.dart';
import 'channel_list_controller_test.dart' show settle;

CloudSchedule schedule(int id, {bool enabled = false}) => CloudSchedule(
  id: id,
  target: const ScheduleTarget(kind: ScheduleTargetKind.scene, id: 1),
  mode: CloudScheduleMode.daily,
  enabled: enabled,
  lastRunFailed: false,
);

void main() {
  late FakeCloudScheduleRepository repo;
  late CloudScheduleListController controller;
  late List<String> unauthorized;

  setUp(() {
    repo = FakeCloudScheduleRepository()..schedules = [schedule(1)];
    unauthorized = [];
    controller = CloudScheduleListController(
      listCloudSchedules: ListCloudSchedules(repo),
      enableCloudSchedule: EnableCloudSchedule(repo),
      disableCloudSchedule: DisableCloudSchedule(repo),
      onUnauthorized: unauthorized.add,
    );
    controller.poll.onCovered();
  });

  tearDown(() => controller.dispose());

  Future<void> refresh() async {
    try {
      await controller.poll.refreshNow();
    } on DomainError {
      // Shown as the banner.
    }
    await settle();
  }

  int lists() => repo.calls.where((c) => c == 'list').length;

  test('the poll starts hidden: no load until the tab is shown', () async {
    controller.poll.onTopRoute();
    await settle();
    expect(controller.schedules, isNull);
    controller.poll.onTabShown();
    await settle();
    expect(controller.schedules, hasLength(1));
  });

  test('each poll loads the whole list', () async {
    await refresh();
    expect(controller.schedules!.single.id, 1);
    repo.schedules = [schedule(1), schedule(2)];
    await refresh();
    expect(controller.schedules, hasLength(2));
  });

  test('banner on NotReachable and ServerError, cleared by a poll', () async {
    repo.error = const NotReachable('x');
    await refresh();
    expect(controller.banner, cannotReachBanner);
    repo.error = const ServerError('x');
    await refresh();
    expect(controller.banner, serverErrorBanner);
    repo.error = null;
    await refresh();
    expect(controller.banner, isNull);
  });

  test('Unauthorized calls onUnauthorized with its message', () async {
    repo.error = const Unauthorized('token revoked');
    await refresh();
    expect(unauthorized, ['token revoked']);
  });

  test('enable is busy while it runs, then refreshes', () async {
    await refresh();
    repo.readBack = schedule(1, enabled: true);
    final busy = <bool>[];
    controller.addListener(() => busy.add(controller.busy(1)));
    final before = lists();
    await controller.enable(controller.schedules!.single);
    expect(busy.first, isTrue);
    expect(controller.busy(1), isFalse);
    expect(repo.calls, contains('enable 1'));
    expect(lists(), before + 1);
  });

  test('disable is busy while it runs, then refreshes', () async {
    repo.schedules = [schedule(1, enabled: true)];
    await refresh();
    final busy = <bool>[];
    controller.addListener(() => busy.add(controller.busy(1)));
    final before = lists();
    await controller.disable(controller.schedules!.single);
    expect(busy.first, isTrue);
    expect(controller.busy(1), isFalse);
    expect(repo.calls, contains('disable 1'));
    expect(lists(), before + 1);
  });

  test(
    'a rejected change sets actionError without a refresh; success clears it',
    () async {
      await refresh();
      final before = lists();
      repo.error = const ActionRejected('blocked');
      await controller.enable(controller.schedules!.single);
      expect(controller.actionError(1), 'blocked');
      expect(controller.banner, isNull);
      expect(controller.busy(1), isFalse);
      expect(lists(), before);
      repo.error = null;
      repo.readBack = schedule(1, enabled: true);
      await controller.enable(controller.schedules!.single);
      expect(controller.actionError(1), isNull);
    },
  );
}
