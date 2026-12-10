import 'dart:async';

import 'package:fake_async/fake_async.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ostoja_mobile/domain/entities/channel.dart';
import 'package:ostoja_mobile/domain/entities/channel_function.dart';
import 'package:ostoja_mobile/domain/entities/channel_state.dart';
import 'package:ostoja_mobile/domain/entities/cloud_account.dart';
import 'package:ostoja_mobile/domain/entities/live_event.dart';
import 'package:ostoja_mobile/domain/entities/location.dart';
import 'package:ostoja_mobile/domain/entities/user_icon.dart';
import 'package:ostoja_mobile/domain/repositories/user_icon_repository.dart';
import 'package:ostoja_mobile/entry/flutter/channels/channel_list_controller.dart';
import 'package:ostoja_mobile/entry/flutter/live_controller.dart';
import 'package:ostoja_mobile/entry/flutter/pending_tracker.dart';
import 'package:ostoja_mobile/use_cases/execute_channel_action.dart';
import 'package:ostoja_mobile/use_cases/list_channels.dart';
import 'package:ostoja_mobile/use_cases/load_user_icons.dart';
import 'package:ostoja_mobile/use_cases/refresh_channel_states.dart';
import 'package:ostoja_mobile/use_cases/rename_channel.dart';
import 'package:ostoja_mobile/use_cases/save_schedule.dart';
import 'package:ostoja_mobile/use_cases/set_thermostat_temperature.dart';

import '../../support/channel_actions.dart';
import '../use_cases/fake_channel_repository.dart';

Channel ch(
  int id, {
  ChannelFunction fn = ChannelFunction.powerSwitch,
  bool on = false,
}) => Channel(
  id: id,
  caption: 'c$id',
  location: const Location(id: 1, caption: 'Home'),
  function: fn,
  state: SwitchState(on: on),
  online: true,
  actions: actionsFor(fn),
);

class Harness {
  Harness() {
    list = ChannelListController(
      listChannels: ListChannels(repo),
      refreshStates: RefreshChannelStates(repo),
      loadUserIcons: LoadUserIcons(_NoIcons()),
      executeAction: ExecuteChannelAction(repo),
      setTemperature: SetThermostatTemperature(repo),
      renameChannel: RenameChannel(repo),
      saveSchedule: SaveSchedule(repo),
      tracker: PendingTracker(),
      onUnauthorized: (_) {},
    );
    list.poll.onCovered();
    live = LiveController(
      list: list,
      account: CloudAccount(
        baseUrl: Uri.parse('https://x.example'),
        token: 't',
      ),
      watch: (account, fns) {
        calls.add(fns);
        final c = StreamController<LiveEvent>();
        c.onCancel = () => cancels++;
        sources.add(c);
        return c.stream;
      },
    );
  }

  final repo = FakeChannelRepository();
  late final ChannelListController list;
  late final LiveController live;
  final calls = <Map<int, ChannelFunction>>[];
  final sources = <StreamController<LiveEvent>>[];
  int cancels = 0;

  void load(FakeAsync a) {
    list.poll.refreshNow();
    a.flushMicrotasks();
  }

  void emit(FakeAsync a, LiveEvent e) {
    sources.last.add(e);
    a.flushMicrotasks();
  }

  bool get slow => list.poll.interval == const Duration(seconds: 60);
}

class _NoIcons implements UserIconRepository {
  @override
  Future<Map<int, UserIcon>> userIcons(Set<int> ids) async => {};
}

void run(void Function(FakeAsync a, Harness h) body, {List<Channel>? chs}) {
  fakeAsync((a) {
    final h = Harness()..repo.channels = chs ?? [ch(1)];
    body(a, h);
    h.live.dispose();
    h.list.dispose();
  });
}

void main() {
  test('no subscription before the first load, one after it', () {
    run((a, h) {
      a.flushMicrotasks();
      expect(h.calls, isEmpty);
      h.load(a);
      expect(h.calls, [
        {1: ChannelFunction.powerSwitch},
      ]);
    });
  });

  test('a load that changes ids or functions resubscribes', () {
    run((a, h) {
      h.load(a);
      h.load(a);
      expect(h.calls, hasLength(1));
      h.repo.channels = [ch(1), ch(2)];
      h.list.poll.refreshNow();
      a.flushMicrotasks();
      h.list.reload();
      a.flushMicrotasks();
      expect(h.calls, hasLength(2));
      expect(h.cancels, 1);
      h.repo.channels = [ch(1, fn: ChannelFunction.lightSwitch), ch(2)];
      h.list.reload();
      a.flushMicrotasks();
      expect(h.calls, hasLength(3));
      expect(h.cancels, 2);
    });
  });

  test('LiveValues reach applyLive', () {
    run((a, h) {
      h.load(a);
      h.emit(
        a,
        const LiveValues({1: (state: SwitchState(on: true), online: true)}),
      );
      expect(h.list.channels!.single.state, const SwitchState(on: true));
    });
  });

  test('connected slows only when every channel is covered', () {
    run((a, h) {
      h.load(a);
      expect(h.slow, isFalse);
      h.emit(a, const LiveConnected());
      expect(h.slow, isTrue);
      h.repo.channels = [ch(1), ch(2, fn: ChannelFunction.thermostat)];
      h.list.reload();
      a.flushMicrotasks();
      expect(h.slow, isFalse);
    });
  });

  test('stopped, pause and dispose clear slow', () {
    run((a, h) {
      h.load(a);
      h.emit(a, const LiveConnected());
      h.emit(a, const LiveStopped('x', retry: false));
      expect(h.slow, isFalse);
    });
    run((a, h) {
      h.load(a);
      h.emit(a, const LiveConnected());
      h.live.onPaused();
      expect(h.slow, isFalse);
    });
    run((a, h) {
      h.load(a);
      h.emit(a, const LiveConnected());
      h.live.dispose();
      expect(h.slow, isFalse);
    });
  });

  test('retry back-off doubles to 60 s and connect resets it', () {
    run((a, h) {
      h.load(a);
      var n = 1;
      for (final s in [2, 4, 8, 16, 32, 60, 60]) {
        h.emit(a, const LiveStopped('x', retry: true));
        a.elapse(Duration(seconds: s) - const Duration(milliseconds: 1));
        expect(h.calls, hasLength(n), reason: 'before $s');
        a.elapse(const Duration(milliseconds: 1));
        expect(h.calls, hasLength(++n), reason: 'at $s');
      }
      h.emit(a, const LiveConnected());
      h.emit(a, const LiveStopped('x', retry: true));
      a.elapse(const Duration(seconds: 2));
      expect(h.calls, hasLength(n + 1));
    });
  });

  test('retry false never resubscribes, not even on resume', () {
    run((a, h) {
      h.load(a);
      h.emit(a, const LiveStopped('x', retry: false));
      a.elapse(const Duration(minutes: 5));
      h.live.onPaused();
      h.live.onResumed();
      h.load(a);
      expect(h.calls, hasLength(1));
    });
  });

  test('pause cancels subscription and timer, resume resubscribes', () {
    run((a, h) {
      h.load(a);
      h.live.onPaused();
      expect(h.cancels, 1);
      h.live.onResumed();
      expect(h.calls, hasLength(2));
      h.emit(a, const LiveStopped('x', retry: true));
      h.live.onPaused();
      a.elapse(const Duration(minutes: 5));
      expect(h.calls, hasLength(2));
      h.live.onResumed();
      expect(h.calls, hasLength(3));
    });
  });

  test('a load during the back-off does not subscribe before the timer', () {
    run((a, h) {
      h.load(a);
      h.emit(a, const LiveStopped('x', retry: true));
      h.repo.channels = [ch(1), ch(2)];
      h.list.reload();
      a.flushMicrotasks();
      h.load(a);
      a.elapse(const Duration(seconds: 1));
      expect(h.calls, hasLength(1));
      a.elapse(const Duration(seconds: 1));
      expect(h.calls, hasLength(2));
      expect(h.calls.last.keys, [1, 2]);
    });
  });

  test('a stream error stays off, slow cleared', () {
    run((a, h) {
      h.load(a);
      h.emit(a, const LiveConnected());
      h.sources.last.addError(StateError('x'));
      a.flushMicrotasks();
      expect(h.slow, isFalse);
      a.elapse(const Duration(minutes: 5));
      h.live.onPaused();
      h.live.onResumed();
      h.load(a);
      expect(h.calls, hasLength(1));
    });
  });

  test('a stream that ends without LiveStopped stays off', () {
    run((a, h) {
      h.load(a);
      h.emit(a, const LiveConnected());
      h.sources.last.close();
      a.flushMicrotasks();
      expect(h.slow, isFalse);
      h.live.onPaused();
      h.live.onResumed();
      h.load(a);
      a.elapse(const Duration(minutes: 5));
      expect(h.calls, hasLength(1));
    });
  });

  test('resume does not reset the back-off', () {
    run((a, h) {
      h.load(a);
      h.emit(a, const LiveStopped('x', retry: true));
      a.elapse(const Duration(seconds: 2));
      h.emit(a, const LiveStopped('x', retry: true));
      h.live.onPaused();
      h.live.onResumed();
      expect(h.calls, hasLength(3));
      h.emit(a, const LiveStopped('x', retry: true));
      a.elapse(const Duration(seconds: 7));
      expect(h.calls, hasLength(3));
      a.elapse(const Duration(seconds: 1));
      expect(h.calls, hasLength(4));
    });
  });

  test('nothing runs after dispose', () {
    run((a, h) {
      h.load(a);
      h.emit(a, const LiveStopped('x', retry: true));
      h.live.dispose();
      h.sources.last.add(
        const LiveValues({1: (state: SwitchState(on: true), online: true)}),
      );
      h.list.reload();
      a.flushMicrotasks();
      a.elapse(const Duration(minutes: 5));
      h.live.onResumed();
      expect(h.calls, hasLength(1));
      expect(h.slow, isFalse);
      expect(h.list.channels!.single.state, const SwitchState(on: false));
    });
  });
}
