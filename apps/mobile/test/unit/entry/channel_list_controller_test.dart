import 'dart:async';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:ostoja_mobile/domain/entities/channel.dart';
import 'package:ostoja_mobile/domain/entities/channel_action.dart';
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
import 'package:ostoja_mobile/use_cases/prune_history.dart';
import 'package:ostoja_mobile/use_cases/refresh_channel_states.dart';
import 'package:ostoja_mobile/use_cases/set_thermostat_temperature.dart';

import '../use_cases/fake_channel_repository.dart';
import '../../support/channel_actions.dart';

Channel channel(int id, int? iconId) => Channel(
  id: id,
  caption: 'c$id',
  location: const Location(id: 1, caption: 'Home'),
  function: ChannelFunction.powerSwitch,
  state: const SwitchState(on: true),
  online: true,
  actions: actionsFor(ChannelFunction.powerSwitch),
  userIconId: iconId,
);

class FakeLoadIcons implements LoadUserIcons {
  int calls = 0;
  final failures = <Object>[];
  Completer<void>? hang;

  @override
  Future<Map<int, UserIcon>> call(List<Channel> channels) async {
    calls++;
    if (hang != null) await hang!.future;
    if (failures.isNotEmpty) throw failures.removeAt(0);
    return {
      5: UserIcon(id: 5, images: [Uint8List(1)]),
    };
  }
}

class FakePrune implements PruneHistory {
  final calls = <List<Channel>>[];
  Object? error;

  @override
  Future<void> call(List<Channel> channels, DateTime now) async {
    calls.add(channels);
    if (error != null) throw error!;
  }
}

Future<void> settle() => Future<void>.delayed(Duration.zero);

void main() {
  late FakeChannelRepository repo;
  late FakeLoadIcons icons;
  late FakePrune prune;
  late ChannelListController controller;
  late List<String> unauthorized;

  setUp(() {
    repo = FakeChannelRepository()..channels = [channel(1, 5)];
    icons = FakeLoadIcons();
    prune = FakePrune();
    unauthorized = [];
    controller = ChannelListController(
      listChannels: ListChannels(repo),
      refreshStates: RefreshChannelStates(repo),
      loadUserIcons: icons,
      pruneHistory: prune,
      executeAction: ExecuteChannelAction(repo),
      setTemperature: SetThermostatTemperature(repo),
      tracker: PendingTracker(),
      onUnauthorized: unauthorized.add,
    );
    controller.poll.onCovered();
  });

  Future<void> refresh() async {
    await controller.poll.refreshNow();
    await settle();
  }

  tearDown(() => controller.dispose());

  test('a Conflict from an action sets no banner', () async {
    await refresh();
    repo.error = const Conflict('changed');
    await controller.act(repo.channels.single, const TurnOn());
    expect(controller.banner, isNull);
  });

  test('history is pruned once, after the first successful load', () async {
    repo.error = const NotReachable('x');
    await refresh();
    expect(prune.calls, isEmpty);
    repo.error = null;
    await refresh();
    expect(prune.calls, hasLength(1));
    expect(prune.calls.single.single.id, 1);
    await refresh();
    await refresh();
    expect(prune.calls, hasLength(1));
  });

  test('a prune failure shows no banner and never signs out', () async {
    prune.error = const Unauthorized('x');
    await refresh();
    await refresh();
    expect(prune.calls, hasLength(1));
    expect(controller.banner, isNull);
    expect(unauthorized, isEmpty);
  });

  test('icons load after the first successful load, once', () async {
    var notified = 0;
    controller.addListener(() => notified++);
    expect(controller.icons, isEmpty);
    await refresh();
    expect(controller.icons.keys, {5});
    expect(icons.calls, 1);
    await refresh();
    await refresh();
    expect(icons.calls, 1);
    expect(notified, greaterThan(0));
  });

  test('no icon load while the first load fails', () async {
    repo.error = const NotReachable('x');
    await refresh();
    expect(icons.calls, 0);
  });

  test(
    'after a failure, one more load after the next poll, then none',
    () async {
      icons.failures.addAll([const NotReachable('x'), const ServerError('x')]);
      await refresh();
      expect(icons.calls, 1);
      expect(controller.icons, isEmpty);
      await refresh();
      expect(icons.calls, 2);
      await refresh();
      await refresh();
      expect(icons.calls, 2);
      expect(controller.icons, isEmpty);
    },
  );

  test('a retry that succeeds keeps the icons and stops', () async {
    icons.failures.add(const NotReachable('x'));
    await refresh();
    await refresh();
    expect(controller.icons.keys, {5});
    await refresh();
    expect(icons.calls, 2);
  });

  test('an icon error shows no banner and never signs out', () async {
    icons.failures.addAll([const Unauthorized('x'), const Unauthorized('x')]);
    await refresh();
    await refresh();
    expect(controller.banner, isNull);
    expect(unauthorized, isEmpty);
  });

  test('a new controller starts with no icons and loads again', () async {
    await refresh();
    expect(controller.icons.keys, {5});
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
    expect(other.icons, isEmpty);
    await other.poll.refreshNow();
    await settle();
    expect(other.icons.keys, {5});
    expect(icons.calls, 2);
    other.dispose();
  });

  test('a hanging icon request does not hold up polling', () async {
    icons.hang = Completer<void>();
    await controller.poll.refreshNow();
    await settle();
    await controller.poll.refreshNow();
    await controller.poll.refreshNow();
    expect(icons.calls, 1);
    expect(controller.channels, isNotNull);
    icons.hang!.complete();
    await settle();
    expect(controller.icons.keys, {5});
  });
}
