import 'dart:async';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:ostoja_mobile/domain/entities/channel.dart';
import 'package:ostoja_mobile/domain/entities/channel_action.dart';
import 'package:ostoja_mobile/domain/entities/channel_function.dart';
import 'package:ostoja_mobile/domain/entities/channel_state.dart';
import 'package:ostoja_mobile/domain/entities/location.dart';
import 'package:ostoja_mobile/domain/entities/user_icon.dart';
import 'package:ostoja_mobile/domain/entities/weekly_schedule.dart';
import 'package:ostoja_mobile/domain/errors/errors.dart';
import 'package:ostoja_mobile/entry/flutter/channels/channel_list_controller.dart';
import 'package:ostoja_mobile/entry/flutter/pending_tracker.dart';
import 'package:ostoja_mobile/use_cases/execute_channel_action.dart';
import 'package:ostoja_mobile/use_cases/list_channels.dart';
import 'package:ostoja_mobile/use_cases/load_user_icons.dart';
import 'package:ostoja_mobile/use_cases/prune_history.dart';
import 'package:ostoja_mobile/use_cases/refresh_channel_states.dart';
import 'package:ostoja_mobile/use_cases/rename_channel.dart';
import 'package:ostoja_mobile/use_cases/save_schedule.dart';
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
  final asked = <List<int?>>[];
  final failures = <Object>[];
  Completer<void>? hang;

  @override
  Future<Map<int, UserIcon>> call(Iterable<int?> ids) async {
    calls++;
    asked.add(ids.toList());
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

class FakeSaveSchedule implements SaveSchedule {
  final saved = <(Channel, WeeklySchedule)>[];
  Object? error;

  @override
  Future<void> call(Channel channel, WeeklySchedule edited) async {
    if (error != null) throw error!;
    saved.add((channel, edited));
  }
}

/// A repository whose list loads and state refreshes wait for the test.
class GatedRepository extends FakeChannelRepository {
  final lists = <Completer<List<Channel>>>[];
  final refreshes = <Completer<void>>[];
  bool gateLists = false;
  bool gateRefreshes = false;
  int listCalls = 0;

  @override
  Future<List<Channel>> listChannels() {
    listCalls++;
    if (!gateLists) return super.listChannels();
    final c = Completer<List<Channel>>();
    lists.add(c);
    return c.future;
  }

  @override
  Future<Map<int, ({ChannelState state, bool online})>> channelStates(
    Map<int, ChannelFunction> functions,
  ) async {
    if (gateRefreshes) {
      final c = Completer<void>();
      refreshes.add(c);
      await c.future;
    }
    return super.channelStates(functions);
  }
}

Future<void> settle() => Future<void>.delayed(Duration.zero);

void main() {
  late GatedRepository repo;
  late FakeSaveSchedule saveSchedule;
  late FakeLoadIcons icons;
  late FakePrune prune;
  late ChannelListController controller;
  late List<String> unauthorized;

  setUp(() {
    repo = GatedRepository()..channels = [channel(1, 5)];
    saveSchedule = FakeSaveSchedule();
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
      renameChannel: RenameChannel(repo),
      saveSchedule: saveSchedule,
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

  group('applyLive', () {
    Map<int, ({ChannelState state, bool online})> pushed(
      bool on, {
      bool online = true,
    }) => {1: (state: SwitchState(on: on), online: online)};

    test('with no change does not notify or bump the generation', () async {
      await refresh();
      var notified = 0;
      controller.addListener(() => notified++);
      final before = controller.channels;
      controller.applyLive(pushed(true));
      expect(notified, 0);
      expect(identical(controller.channels, before), isTrue);
    });

    test(
      'with a change replaces channels, keeps the banner, confirms',
      () async {
        await refresh();
        repo.error = const NotReachable('x');
        await refresh();
        expect(controller.banner, isNotNull);
        final banner = controller.banner;
        var notified = 0;
        controller.addListener(() => notified++);
        controller.applyLive(pushed(false));
        expect(notified, 1);
        expect((controller.channels!.single.state as SwitchState).on, isFalse);
        expect(controller.banner, banner);
      },
    );

    test('an online change alone counts', () async {
      await refresh();
      controller.applyLive(pushed(true, online: false));
      expect(controller.channels!.single.online, isFalse);
    });

    test('a poll that started before it drops its result', () async {
      await refresh();
      repo.gateRefreshes = true;
      repo.states = {1: (state: const SwitchState(on: true), online: true)};
      final polling = controller.poll.refreshNow();
      await settle();
      controller.applyLive(pushed(false));
      repo.refreshes.single.complete();
      await polling;
      expect((controller.channels!.single.state as SwitchState).on, isFalse);
    });

    // Starts a poll, lets a push replace the list, then fails the poll.
    Future<void> failedPollDroppedBy(
      void Function() replace,
      Object error,
    ) async {
      repo.gateRefreshes = true;
      final polling = controller.poll.refreshNow();
      await settle();
      replace();
      repo.error = error;
      repo.refreshes.last.complete();
      await polling;
      await settle();
    }

    test('a poll dropped by a push still signs out on Unauthorized', () async {
      await refresh();
      await failedPollDroppedBy(
        () => controller.applyLive(pushed(false)),
        const Unauthorized('revoked'),
      );
      expect(unauthorized, ['revoked']);
      expect((controller.channels!.single.state as SwitchState).on, isFalse);
    });

    test('a poll dropped by a push still counts NotReachable', () async {
      await refresh();
      var on = false;
      for (var i = 0; i < 3; i++) {
        expect(controller.poll.interval, const Duration(seconds: 10));
        await failedPollDroppedBy(
          () => controller.applyLive(pushed(on)),
          const NotReachable('x'),
        );
        on = !on;
      }
      expect(controller.poll.interval, const Duration(seconds: 60));
      expect(controller.banner, isNotNull);
      // The last push (false) is kept.
      expect((controller.channels!.single.state as SwitchState).on, isFalse);
    });

    test('a poll dropped by a reload with an error changes nothing', () async {
      await refresh();
      repo.gateLists = true;
      repo.gateRefreshes = true;
      final polling = controller.poll.refreshNow();
      await settle();
      final reloading = controller.reload();
      await settle();
      repo.lists.single.complete([channel(1, 5)]);
      await reloading;
      final kept = controller.channels;
      repo.error = const Unauthorized('revoked');
      repo.refreshes.single.complete();
      await polling;
      await settle();
      expect(unauthorized, isEmpty);
      expect(controller.banner, isNull);
      expect(identical(controller.channels, kept), isTrue);
      expect(controller.poll.interval, const Duration(seconds: 10));
    });

    test('a pushed state confirms a pending action', () async {
      await refresh();
      await controller.act(repo.channels.single, const TurnOff());
      expect(controller.tracker.statusOf(1), PendingStatus.pending);
      controller.applyLive(pushed(false));
      expect(controller.tracker.statusOf(1), isNull);
    });
  });

  group('pending after a push', () {
    Channel of(int id, ChannelFunction f, ChannelState s) => Channel(
      id: id,
      caption: 'c$id',
      location: const Location(id: 1, caption: 'Home'),
      function: f,
      state: s,
      online: true,
      actions: actionsFor(f),
    );

    const thermo = 4;
    Map<int, ({ChannelState state, bool online})> climate(double t) => {
      thermo: (state: ClimateState(temperature: t), online: true),
    };

    setUp(() async {
      repo.channels = [
        of(1, ChannelFunction.powerSwitch, const SwitchState(on: true)),
        of(2, ChannelFunction.gate, const BinaryState(hi: true)),
        of(
          3,
          ChannelFunction.rollerShutter,
          const ShutterState(shutPercent: 0),
        ),
        of(
          thermo,
          ChannelFunction.thermometer,
          const ClimateState(temperature: 20),
        ),
      ];
      await refresh();
      repo.gateRefreshes = true;
    });

    // Acts without waiting for the gated refresh that follows the 202.
    Future<void> actOn(int id, ChannelAction action) async {
      final channel = repo.channels.firstWhere((c) => c.id == id);
      unawaited(controller.act(channel, action));
      await settle();
    }

    test('a push without the channel leaves its pending action', () async {
      await actOn(2, const Open());
      await actOn(3, const Shut());
      controller.applyLive(climate(21));
      expect(controller.tracker.statusOf(2), PendingStatus.pending);
      expect(controller.tracker.statusOf(3), PendingStatus.pending);
    });

    test('a push that carries the shutter confirms its Shut', () async {
      await actOn(3, const Shut());
      controller.applyLive({
        3: (state: const ShutterState(shutPercent: 100), online: true),
      });
      expect(controller.tracker.statusOf(3), isNull);
    });

    test('an unchanged channel in a changed pack confirms itself', () async {
      await actOn(3, const Shut());
      controller.applyLive({
        ...climate(21),
        3: (state: const ShutterState(shutPercent: 0), online: true),
      });
      expect(controller.tracker.statusOf(3), isNull);
    });

    test('a poll dropped by a push still confirms, keeps the list', () async {
      await actOn(3, const Shut());
      controller.applyLive(climate(21));
      final pushedList = controller.channels;
      expect(controller.tracker.statusOf(3), PendingStatus.pending);
      repo.refreshes.single.complete();
      await settle();
      expect(controller.tracker.statusOf(3), isNull);
      expect(identical(controller.channels, pushedList), isTrue);
    });

    test('a poll dropped by a reload leaves the tracker alone', () async {
      await actOn(1, const TurnOff());
      repo.gateLists = true;
      final reloading = controller.reload();
      await settle();
      repo.states = {1: (state: const SwitchState(on: false), online: true)};
      repo.lists.single.complete([...repo.channels]);
      await reloading;
      repo.refreshes.single.complete();
      await settle();
      expect(controller.tracker.statusOf(1), PendingStatus.pending);
    });
  });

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

  test('the icon load gets the channels\' userIconIds', () async {
    repo.channels = [channel(1, 5), channel(2, null)];
    await refresh();
    expect(icons.asked.single, [5, null]);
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
      renameChannel: RenameChannel(repo),
      saveSchedule: SaveSchedule(repo),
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

  group('writes', () {
    final edited = WeeklySchedule(quarters: List.filled(672, 0), programs: {});

    List<Channel> renamed(String caption) => [
      Channel(
        id: 1,
        caption: caption,
        location: const Location(id: 1, caption: 'Home'),
        function: ChannelFunction.powerSwitch,
        state: const SwitchState(on: true),
        online: true,
        actions: actionsFor(ChannelFunction.powerSwitch),
      ),
    ];

    test('rename writes, then reload replaces the list', () async {
      await refresh();
      repo.channels = renamed('New');
      await controller.rename(controller.channels!.single, 'New');
      expect(repo.renamed, [(1, 'New')]);
      expect(controller.channels!.single.caption, 'New');
    });

    test('saveSchedule writes, then reload replaces the list', () async {
      await refresh();
      final loaded = controller.channels!.single;
      repo.channels = renamed('After');
      await controller.saveSchedule(loaded, edited);
      expect(saveSchedule.saved, [(loaded, edited)]);
      expect(controller.channels!.single.caption, 'After');
    });

    test(
      'write done, reload fails: banner, next poll lists and clears',
      () async {
        await refresh();
        final loaded = controller.channels!.single;
        repo.gateLists = true;
        final done = controller.rename(loaded, 'New');
        await settle();
        repo.lists.single.completeError(const NotReachable('x'));
        await done;
        expect(controller.banner, isNotNull);
        expect(repo.renamed, hasLength(1));
        repo.gateLists = false;
        repo.channels = renamed('New');
        final before = repo.listCalls;
        await refresh();
        expect(repo.listCalls, before + 1);
        expect(controller.banner, isNull);
        expect(controller.channels!.single.caption, 'New');
        final after = repo.listCalls;
        await refresh();
        expect(repo.listCalls, after);
      },
    );

    test(
      'a poll started before reload and ending after it is dropped',
      () async {
        await refresh();
        var notified = 0;
        controller.addListener(() => notified++);
        repo.gateRefreshes = true;
        final poll = controller.poll.refreshNow();
        await settle();
        repo.channels = renamed('New');
        await controller.rename(controller.channels!.single, 'New');
        final replaced = controller.channels;
        final seen = notified;
        controller.tracker.start(1, const TurnOn(), afterGeneration: 0);
        repo.refreshes.single.complete();
        await poll;
        await settle();
        expect(controller.channels, same(replaced));
        expect(notified, seen);
        expect(controller.tracker.statusOf(1), isNotNull);
        expect(controller.channels!.single.caption, 'New');
      },
    );

    test(
      'a poll started during reload and ending after it is dropped',
      () async {
        await refresh();
        repo.gateLists = true;
        repo.gateRefreshes = true;
        final write = controller.rename(controller.channels!.single, 'New');
        await settle();
        final poll = controller.poll.refreshNow();
        await settle();
        repo.channels = renamed('New');
        repo.lists.single.complete([...repo.channels]);
        await write;
        final replaced = controller.channels;
        controller.tracker.start(1, const TurnOn(), afterGeneration: 0);
        repo.refreshes.single.complete();
        await poll;
        await settle();
        expect(controller.channels, same(replaced));
        expect(controller.tracker.statusOf(1), isNotNull);
        expect(controller.channels!.single.caption, 'New');
      },
    );

    test('a poll ending before the reload is replaced by it', () async {
      await refresh();
      repo.gateLists = true;
      final write = controller.rename(controller.channels!.single, 'New');
      await settle();
      await refresh();
      repo.channels = renamed('New');
      repo.lists.single.complete([...repo.channels]);
      await write;
      expect(controller.channels!.single.caption, 'New');
    });

    test('of two overlapping reloads only the later one is kept', () async {
      await refresh();
      repo.gateLists = true;
      final first = controller.reload();
      final second = controller.reload();
      await settle();
      repo.lists[1].complete(renamed('second'));
      await second;
      repo.lists[0].complete(renamed('first'));
      await first;
      expect(controller.channels!.single.caption, 'second');
    });

    test('a failed reload keeps a state-only poll from clearing it', () async {
      await refresh();
      repo.gateRefreshes = true;
      final poll = controller.poll.refreshNow();
      await settle();
      repo.gateLists = true;
      final reload = controller.reload();
      await settle();
      repo.lists.single.completeError(const NotReachable('x'));
      await reload;
      expect(controller.banner, isNotNull);
      repo.refreshes.single.complete();
      await poll;
      await settle();
      expect(controller.banner, isNotNull);
      repo.gateLists = false;
      repo.gateRefreshes = false;
      final before = repo.listCalls;
      await refresh();
      expect(repo.listCalls, before + 1);
      expect(controller.banner, isNull);
    });

    test('a full poll started before a failed reload keeps the flag', () async {
      await refresh();
      repo.gateLists = true;
      final first = controller.reload();
      await settle();
      repo.lists.single.completeError(const NotReachable('x'));
      await first;
      final poll = controller.poll.refreshNow();
      await settle();
      final second = controller.reload();
      await settle();
      repo.lists[2].completeError(const NotReachable('y'));
      await second;
      repo.lists[1].complete(repo.channels);
      await poll;
      await settle();
      expect(controller.banner, isNotNull);
      repo.gateLists = false;
      final before = repo.listCalls;
      await refresh();
      expect(repo.listCalls, before + 1);
    });

    test('Conflict whose reload fails is rethrown, reload pending', () async {
      await refresh();
      saveSchedule.error = const Conflict('changed');
      repo.gateLists = true;
      final write = controller.saveSchedule(
        controller.channels!.single,
        edited,
      );
      final thrown = expectLater(write, throwsA(isA<Conflict>()));
      await settle();
      repo.lists.single.completeError(const NotReachable('x'));
      await thrown;
      expect(controller.banner, isNotNull);
      repo.gateLists = false;
      final before = repo.listCalls;
      await refresh();
      expect(repo.listCalls, before + 1);
    });

    test('of two overlapping reloads a stale error is ignored', () async {
      await refresh();
      repo.gateLists = true;
      final first = controller.reload();
      final second = controller.reload();
      await settle();
      repo.lists[1].complete(renamed('second'));
      await second;
      repo.lists[0].completeError(const Unauthorized('gone'));
      await first;
      expect(unauthorized, isEmpty);
      expect(controller.banner, isNull);
    });

    test('Conflict reloads and is rethrown', () async {
      await refresh();
      saveSchedule.error = const Conflict('changed');
      repo.channels = renamed('Newer');
      await expectLater(
        controller.saveSchedule(controller.channels!.single, edited),
        throwsA(isA<Conflict>()),
      );
      expect(controller.channels!.single.caption, 'Newer');
      expect(controller.banner, isNull);
    });

    test('Unauthorized from a write signs out and is rethrown', () async {
      await refresh();
      saveSchedule.error = const Unauthorized('gone');
      await expectLater(
        controller.saveSchedule(controller.channels!.single, edited),
        throwsA(isA<Unauthorized>()),
      );
      expect(unauthorized, ['gone']);
    });

    for (final error in <Object>[
      const ActionRejected('no'),
      const NotReachable('x'),
      const ServerError('x'),
      const InvalidSchedule('x'),
    ]) {
      test('${error.runtimeType} is rethrown with no banner', () async {
        await refresh();
        saveSchedule.error = error;
        await expectLater(
          controller.saveSchedule(controller.channels!.single, edited),
          throwsA(isA<Object>()),
        );
        expect(controller.banner, isNull);
        expect(controller.actionError(1), isNull);
        expect(unauthorized, isEmpty);
      });
    }

    test('InvalidCaption is rethrown with no banner', () async {
      await refresh();
      await expectLater(
        controller.rename(controller.channels!.single, '  '),
        throwsA(isA<InvalidCaption>()),
      );
      expect(controller.banner, isNull);
      expect(repo.renamed, isEmpty);
    });
  });
}
