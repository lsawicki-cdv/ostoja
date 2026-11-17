import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:ostoja_mobile/domain/entities/channel.dart';
import 'package:ostoja_mobile/domain/entities/channel_function.dart';
import 'package:ostoja_mobile/domain/entities/channel_state.dart';
import 'package:ostoja_mobile/domain/entities/location.dart';
import 'package:ostoja_mobile/domain/entities/user_icon.dart';
import 'package:ostoja_mobile/domain/errors/errors.dart';
import 'package:ostoja_mobile/entry/flutter/channels/channel_list_controller.dart';
import 'package:ostoja_mobile/entry/flutter/pending_tracker.dart';
import 'package:ostoja_mobile/use_cases/execute_channel_action.dart';
import 'package:ostoja_mobile/use_cases/list_channels.dart';
import 'package:ostoja_mobile/use_cases/load_user_icons.dart';
import 'package:ostoja_mobile/use_cases/refresh_channel_states.dart';
import 'package:ostoja_mobile/use_cases/set_thermostat_temperature.dart';

import '../use_cases/fake_channel_repository.dart';

Channel channel(int id, int? iconId) => Channel(
  id: id,
  caption: 'c$id',
  location: const Location(id: 1, caption: 'Home'),
  function: ChannelFunction.powerSwitch,
  state: const SwitchState(on: true),
  online: true,
  userIconId: iconId,
);

class FakeLoadIcons implements LoadUserIcons {
  int calls = 0;
  final failures = <Object>[];

  @override
  Future<Map<int, UserIcon>> call(List<Channel> channels) async {
    calls++;
    if (failures.isNotEmpty) throw failures.removeAt(0);
    return {
      5: UserIcon(id: 5, images: [Uint8List(1)]),
    };
  }
}

void main() {
  late FakeChannelRepository repo;
  late FakeLoadIcons icons;
  late ChannelListController controller;
  late List<String> unauthorized;

  setUp(() {
    repo = FakeChannelRepository()..channels = [channel(1, 5)];
    icons = FakeLoadIcons();
    unauthorized = [];
    controller = ChannelListController(
      listChannels: ListChannels(repo),
      refreshStates: RefreshChannelStates(repo),
      loadUserIcons: icons,
      executeAction: ExecuteChannelAction(repo),
      setTemperature: SetThermostatTemperature(repo),
      tracker: PendingTracker(),
      onUnauthorized: unauthorized.add,
    );
    controller.poll.onCovered();
  });

  tearDown(() => controller.dispose());

  test('icons load after the first successful load, once', () async {
    var notified = 0;
    controller.addListener(() => notified++);
    expect(controller.icons, isEmpty);
    await controller.poll.refreshNow();
    expect(controller.icons.keys, {5});
    expect(icons.calls, 1);
    await controller.poll.refreshNow();
    await controller.poll.refreshNow();
    expect(icons.calls, 1);
    expect(notified, greaterThan(0));
  });

  test('no icon load while the first load fails', () async {
    repo.error = const NotReachable('x');
    await controller.poll.refreshNow();
    expect(icons.calls, 0);
  });

  test(
    'after a failure, one more load after the next poll, then none',
    () async {
      icons.failures.addAll([const NotReachable('x'), const ServerError('x')]);
      await controller.poll.refreshNow();
      expect(icons.calls, 1);
      expect(controller.icons, isEmpty);
      await controller.poll.refreshNow();
      expect(icons.calls, 2);
      await controller.poll.refreshNow();
      await controller.poll.refreshNow();
      expect(icons.calls, 2);
      expect(controller.icons, isEmpty);
    },
  );

  test('a retry that succeeds keeps the icons and stops', () async {
    icons.failures.add(const NotReachable('x'));
    await controller.poll.refreshNow();
    await controller.poll.refreshNow();
    expect(controller.icons.keys, {5});
    await controller.poll.refreshNow();
    expect(icons.calls, 2);
  });

  test('an icon error shows no banner and never signs out', () async {
    icons.failures.addAll([const Unauthorized('x'), const Unauthorized('x')]);
    await controller.poll.refreshNow();
    await controller.poll.refreshNow();
    expect(controller.banner, isNull);
    expect(unauthorized, isEmpty);
  });

  test('the icons are dropped with the controller', () async {
    final other = ChannelListController(
      listChannels: ListChannels(repo),
      refreshStates: RefreshChannelStates(repo),
      loadUserIcons: icons,
      executeAction: ExecuteChannelAction(repo),
      setTemperature: SetThermostatTemperature(repo),
      tracker: PendingTracker(),
      onUnauthorized: (_) {},
    );
    other.poll.onCovered();
    await controller.poll.refreshNow();
    expect(other.icons, isEmpty);
    other.dispose();
  });
}
