import 'package:flutter_test/flutter_test.dart';
import 'package:ostoja_mobile/domain/entities/action_kind.dart';
import 'package:ostoja_mobile/domain/entities/channel_action.dart';
import 'package:ostoja_mobile/domain/entities/channel_function.dart';
import 'package:ostoja_mobile/domain/entities/channel_group.dart';
import 'package:ostoja_mobile/domain/entities/channel_state.dart';
import 'package:ostoja_mobile/domain/entities/location.dart';
import 'package:ostoja_mobile/domain/errors/errors.dart';
import 'package:ostoja_mobile/entry/flutter/channel_texts.dart';
import 'package:ostoja_mobile/entry/flutter/groups/group_list_controller.dart';
import 'package:ostoja_mobile/entry/flutter/pending_tracker.dart';
import 'package:ostoja_mobile/use_cases/execute_group_action.dart';
import 'package:ostoja_mobile/use_cases/list_channel_groups.dart';

import '../use_cases/fake_channel_group_repository.dart';
import 'channel_list_controller_test.dart' show FakeLoadIcons, settle;

ChannelGroup group(int id, {int? iconId, bool on = false}) => ChannelGroup(
  id: id,
  caption: 'g$id',
  location: const Location(id: 1, caption: 'Home'),
  function: ChannelFunction.powerSwitch,
  actions: const {ActionKind.turnOn, ActionKind.turnOff},
  members: [
    GroupMember(channelId: 1, online: true, state: SwitchState(on: on)),
  ],
  userIconId: iconId,
);

void main() {
  late FakeChannelGroupRepository repo;
  late FakeLoadIcons icons;
  late PendingTracker tracker;
  late GroupListController controller;
  late List<String> unauthorized;

  setUp(() {
    repo = FakeChannelGroupRepository()..groups = [group(1, iconId: 5)];
    icons = FakeLoadIcons();
    tracker = PendingTracker();
    unauthorized = [];
    controller = GroupListController(
      listGroups: ListChannelGroups(repo),
      executeAction: ExecuteGroupAction(repo),
      loadUserIcons: icons,
      tracker: tracker,
      onUnauthorized: unauthorized.add,
    );
    controller.poll.onCovered();
  });

  tearDown(() {
    controller.dispose();
    tracker.dispose();
  });

  Future<void> refresh() async {
    try {
      await controller.poll.refreshNow();
    } on DomainError {
      // Shown as the banner.
    }
    await settle();
  }

  test('the poll starts hidden: no load until the tab is shown', () async {
    controller.poll.onTopRoute();
    await settle();
    expect(controller.groups, isNull);
    controller.poll.onTabShown();
    await settle();
    expect(controller.groups, hasLength(1));
  });

  test('each poll loads the whole list', () async {
    await refresh();
    repo.groups = [group(1), group(2)];
    await refresh();
    expect(controller.groups, hasLength(2));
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

  test(
    'act executes, starts the tracker, refreshes; a match confirms',
    () async {
      await refresh();
      repo.groups = [group(1, on: true)];
      await controller.act(controller.groups!.single, const TurnOn());
      expect(repo.executed.single.$1, 1);
      expect(repo.executed.single.$2, isA<TurnOn>());
      // The refresh after the action started later and saw the member on.
      expect(tracker.statusOf(1), isNull);
      expect(
        controller.groups!.single.members.single.state,
        isA<SwitchState>(),
      );
    },
  );

  test('a poll feeds the tracker: no match leaves the entry pending', () async {
    await refresh();
    await controller.act(controller.groups!.single, const TurnOn());
    expect(tracker.statusOf(1), PendingStatus.pending);
    repo.groups = [group(1, on: true)];
    await refresh();
    expect(tracker.statusOf(1), isNull);
  });

  test(
    'a rejected action sets actionError, a later success clears it',
    () async {
      await refresh();
      repo.error = const ActionRejected('no');
      await controller.act(controller.groups!.single, const TurnOn());
      expect(controller.actionError(1), 'no');
      expect(tracker.statusOf(1), isNull);
      repo.error = null;
      await controller.act(controller.groups!.single, const TurnOn());
      expect(controller.actionError(1), isNull);
    },
  );

  test('icons load after the first load with the list ids, once', () async {
    repo.groups = [group(1, iconId: 5), group(2)];
    await refresh();
    expect(icons.asked.single, [5, null]);
    expect(controller.icons.keys, {5});
    await refresh();
    expect(icons.calls, 1);
  });

  test('a failed icon load is retried once after the next poll', () async {
    icons.failures.addAll([const NotReachable('x'), const NotReachable('x')]);
    await refresh();
    expect(icons.calls, 1);
    expect(controller.banner, isNull);
    await refresh();
    expect(icons.calls, 2);
    await refresh();
    expect(icons.calls, 2);
  });
}
