import 'package:fake_async/fake_async.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ostoja_mobile/domain/entities/channel.dart';
import 'package:ostoja_mobile/domain/entities/channel_action.dart';
import 'package:ostoja_mobile/domain/entities/channel_function.dart';
import 'package:ostoja_mobile/domain/entities/channel_group.dart';
import 'package:ostoja_mobile/domain/entities/channel_state.dart';
import 'package:ostoja_mobile/domain/entities/location.dart';
import 'package:ostoja_mobile/entry/flutter/pending_tracker.dart';

import '../../support/channel_actions.dart';

Channel channel(int id, ChannelFunction f, ChannelState s) => Channel(
  id: id,
  caption: 'c$id',
  location: const Location(id: 1, caption: 'Home'),
  function: f,
  state: s,
  online: true,
  actions: actionsFor(f),
);

ChannelGroup chGroup(ChannelFunction f, List<GroupMember> members) =>
    ChannelGroup(
      id: 9,
      caption: 'g',
      location: const Location(id: 1, caption: 'Home'),
      function: f,
      actions: actionsFor(f),
      members: members,
    );

GroupMember member(ChannelState s, {bool online = true}) =>
    GroupMember(channelId: 1, online: online, state: s);

void main() {
  const thirty = Duration(seconds: 30);

  test('switch pending clears on a refresh with matching on', () {
    final t = PendingTracker()..start(1, const TurnOn(), afterGeneration: 0);
    expect(t.statusOf(1), PendingStatus.pending);
    t.onRefresh(startedAt: 1, [
      channel(1, ChannelFunction.powerSwitch, const SwitchState(on: false)),
    ]);
    expect(t.statusOf(1), PendingStatus.pending);
    t.onRefresh(startedAt: 1, [
      channel(1, ChannelFunction.powerSwitch, const SwitchState(on: true)),
    ]);
    expect(t.statusOf(1), isNull);
  });

  test('light pending clears only on a matching on', () {
    for (final (action, on) in [
      (const TurnOn(), true),
      (const TurnOff(), false),
    ]) {
      final t = PendingTracker()..start(1, action, afterGeneration: 0);
      t.onRefresh(startedAt: 1, [
        channel(1, ChannelFunction.dimmer, LightState(on: !on)),
      ]);
      expect(t.statusOf(1), PendingStatus.pending);
      t.onRefresh(startedAt: 1, [
        channel(1, ChannelFunction.dimmer, LightState(on: on)),
      ]);
      expect(t.statusOf(1), isNull);
    }
  });

  test('thermostat pending clears when target matches within 0.05 C', () {
    final t = PendingTracker()
      ..start(2, const SetTemperature(21.5), afterGeneration: 0);
    t.onRefresh(startedAt: 1, [
      channel(
        2,
        ChannelFunction.thermostat,
        const ThermostatState(targetTemperature: 21.0),
      ),
    ]);
    expect(t.statusOf(2), PendingStatus.pending);
    t.onRefresh(startedAt: 1, [
      channel(2, ChannelFunction.thermostat, const ThermostatState()),
    ]);
    expect(t.statusOf(2), PendingStatus.pending);
    t.onRefresh(startedAt: 1, [
      channel(
        2,
        ChannelFunction.thermostat,
        const ThermostatState(targetTemperature: 21.54),
      ),
    ]);
    expect(t.statusOf(2), isNull);
  });

  test('open, close and open-close clear on the first refresh', () {
    for (final action in [const Open(), const Close(), const OpenClose()]) {
      for (final hi in [null, true, false]) {
        final t = PendingTracker()..start(3, action, afterGeneration: 0);
        t.onRefresh(startedAt: 1, [
          channel(3, ChannelFunction.powerSwitch, BinaryState(hi: hi)),
        ]);
        expect(t.statusOf(3), isNull);
      }
    }
  });

  bool clears(ChannelAction a, ThermostatState s) {
    final t = PendingTracker()..start(2, a, afterGeneration: 0);
    t.onRefresh(startedAt: 1, [channel(2, ChannelFunction.thermostat, s)]);
    return t.statusOf(2) == null;
  }

  test('schedule and manual pending clear on scheduleRunning', () {
    for (final (action, running) in [
      (const SwitchToProgram(), true),
      (const SwitchToManual(), false),
    ]) {
      expect(clears(action, ThermostatState(scheduleRunning: running)), isTrue);
      expect(
        clears(action, ThermostatState(scheduleRunning: !running)),
        isFalse,
      );
      expect(clears(action, const ThermostatState()), isFalse);
    }
  });

  test('heat/cool pending clears when each sent target matches', () {
    final both = SetTemperatures(heat: 20, cool: 24);
    expect(
      clears(
        both,
        const ThermostatState(targetTemperature: 20.02, targetCool: 24),
      ),
      isTrue,
    );
    expect(
      clears(
        both,
        const ThermostatState(targetTemperature: 20, targetCool: 25),
      ),
      isFalse,
    );
    expect(
      clears(
        both,
        const ThermostatState(targetTemperature: 19, targetCool: 24),
      ),
      isFalse,
    );
    final cool = SetTemperatures(cool: 24);
    expect(clears(cool, const ThermostatState(targetCool: 24)), isTrue);
    expect(clears(cool, const ThermostatState(targetTemperature: 24)), isFalse);
  });

  test('thermostat on/off pending clears on isOn', () {
    for (final (action, on) in [
      (const TurnOn(), true),
      (const TurnOff(), false),
    ]) {
      final wrong = on ? ThermostatMode.off : ThermostatMode.heat;
      final right = on ? ThermostatMode.heat : ThermostatMode.off;
      final t = PendingTracker()..start(2, action, afterGeneration: 0);
      for (final s in [ThermostatState(mode: wrong), const ThermostatState()]) {
        t.onRefresh(startedAt: 1, [channel(2, ChannelFunction.thermostat, s)]);
        expect(t.statusOf(2), PendingStatus.pending);
      }
      t.onRefresh(startedAt: 1, [
        channel(2, ChannelFunction.thermostat, ThermostatState(mode: right)),
      ]);
      expect(t.statusOf(2), isNull);
    }
  });

  test('shutter pending clears at the first refresh after the action', () {
    final t = PendingTracker()..start(3, const Shut(), afterGeneration: 0);
    t.onRefresh(startedAt: 1, [
      channel(3, ChannelFunction.rollerShutter, const ShutterState()),
    ]);
    expect(t.statusOf(3), isNull);
  });

  test('ShutPartially with a percent clears within 2 points of it', () {
    final t = PendingTracker()
      ..start(3, ShutPartially(percent: 40), afterGeneration: 0);
    for (final state in [
      const ShutterState(shutPercent: 37),
      const ShutterState(),
    ]) {
      t.onRefresh(startedAt: 1, [
        channel(3, ChannelFunction.rollerShutter, state),
      ]);
      expect(t.statusOf(3), PendingStatus.pending);
    }
    for (final percent in [38, 42]) {
      t.start(3, ShutPartially(percent: 40), afterGeneration: 0);
      t.onRefresh(startedAt: 1, [
        channel(
          3,
          ChannelFunction.rollerShutter,
          ShutterState(shutPercent: percent),
        ),
      ]);
      expect(t.statusOf(3), isNull);
    }
  });

  group('SetLight', () {
    bool confirmed(SetLight action, ChannelState state) {
      final t = PendingTracker()..start(3, action, afterGeneration: 0);
      t.onRefresh(startedAt: 1, [
        channel(3, ChannelFunction.dimmerCctAndRgb, state),
      ]);
      return t.statusOf(3) == null;
    }

    test('brightness is confirmed within 2 points', () {
      final a = SetLight(brightness: 40);
      expect(confirmed(a, const LightState(brightness: 38)), isTrue);
      expect(confirmed(a, const LightState(brightness: 42)), isTrue);
      expect(confirmed(a, const LightState(brightness: 37)), isFalse);
      expect(confirmed(a, const LightState()), isFalse);
    });

    test('whiteTemperature is confirmed within 2 points', () {
      final a = SetLight(whiteTemperature: 30);
      expect(confirmed(a, const LightState(whiteTemperature: 28)), isTrue);
      expect(confirmed(a, const LightState(whiteTemperature: 32)), isTrue);
      expect(confirmed(a, const LightState(whiteTemperature: 33)), isFalse);
      expect(confirmed(a, const LightState()), isFalse);
    });

    test('hue is compared around the circle', () {
      final a = SetLight(hue: 1, colorBrightness: 80);
      const cb = 80;
      expect(
        confirmed(a, const LightState(hue: 359, colorBrightness: cb)),
        isTrue,
      );
      expect(
        confirmed(a, const LightState(hue: 3, colorBrightness: cb)),
        isTrue,
      );
      expect(
        confirmed(a, const LightState(hue: 4, colorBrightness: cb)),
        isFalse,
      );
      expect(
        confirmed(a, const LightState(hue: 1, colorBrightness: 77)),
        isFalse,
      );
      expect(confirmed(a, const LightState(hue: 1)), isFalse);
    });

    test('a non-light state never confirms it', () {
      expect(confirmed(SetLight(brightness: 40), const SwitchState()), isFalse);
    });
  });

  test('tilt-only ShutPartially clears at the next refresh', () {
    final t = PendingTracker()
      ..start(3, ShutPartially(tilt: 20), afterGeneration: 0);
    t.onRefresh(startedAt: 1, [
      channel(3, ChannelFunction.rollerShutter, const ShutterState()),
    ]);
    expect(t.statusOf(3), isNull);
  });

  test('refresh without the channel leaves pending untouched', () {
    final t = PendingTracker()..start(1, const TurnOn(), afterGeneration: 0);
    t.onRefresh([], startedAt: 1);
    expect(t.statusOf(1), PendingStatus.pending);
  });

  test('after 30 s without a match the entry is not confirmed', () {
    fakeAsync((async) {
      final t = PendingTracker()..start(1, const TurnOn(), afterGeneration: 0);
      var notified = 0;
      t.addListener(() => notified++);
      async.elapse(thirty - const Duration(seconds: 1));
      expect(t.statusOf(1), PendingStatus.pending);
      async.elapse(const Duration(seconds: 1));
      expect(t.statusOf(1), PendingStatus.notConfirmed);
      expect(notified, 1);
      t.dispose();
    });
  });

  test('not confirmed clears on a matching refresh', () {
    fakeAsync((async) {
      final t = PendingTracker()..start(1, const TurnOn(), afterGeneration: 0);
      async.elapse(thirty);
      t.onRefresh(startedAt: 1, [
        channel(1, ChannelFunction.powerSwitch, const SwitchState(on: true)),
      ]);
      expect(t.statusOf(1), isNull);
      t.dispose();
    });
  });

  test('a new action restarts pending and its 30 s window', () {
    fakeAsync((async) {
      final t = PendingTracker()..start(1, const TurnOn(), afterGeneration: 0);
      async.elapse(thirty);
      t.start(1, const TurnOff(), afterGeneration: 0);
      expect(t.statusOf(1), PendingStatus.pending);
      async.elapse(const Duration(seconds: 29));
      expect(t.statusOf(1), PendingStatus.pending);
      async.elapse(const Duration(seconds: 1));
      expect(t.statusOf(1), PendingStatus.notConfirmed);
      t.dispose();
    });
  });

  test('a refresh not newer than the action does not clear a shutter', () {
    final t = PendingTracker()..start(3, const Shut(), afterGeneration: 2);
    final c = channel(3, ChannelFunction.rollerShutter, const ShutterState());
    t.onRefresh([c], startedAt: 2);
    expect(t.statusOf(3), PendingStatus.pending);
    t.onRefresh([c], startedAt: 3);
    expect(t.statusOf(3), isNull);
  });

  test('Open and Close on a valve are confirmed by closed', () {
    for (final (action, closed) in [
      (const Open(), false),
      (const Close(), true),
    ]) {
      for (final (seen, confirmed) in [
        (closed, true),
        (!closed, false),
        (null, false),
      ]) {
        final t = PendingTracker()..start(4, action, afterGeneration: 0);
        t.onRefresh(startedAt: 1, [
          channel(4, ChannelFunction.valve, ValveState(closed: seen)),
        ]);
        expect(
          t.statusOf(4),
          confirmed ? isNull : PendingStatus.pending,
          reason: '$action seen $seen',
        );
        t.dispose();
      }
    }
  });

  group('onGroupRefresh', () {
    const on = SwitchState(on: true);
    const off = SwitchState(on: false);
    final sw = ChannelFunction.powerSwitch;

    test('TurnOn needs every online member on, ignoring offline ones', () {
      final t = PendingTracker()..start(9, const TurnOn(), afterGeneration: 0);
      t.onGroupRefresh(startedAt: 1, [
        chGroup(sw, [member(on), member(off)]),
      ]);
      expect(t.statusOf(9), PendingStatus.pending);
      t.onGroupRefresh(startedAt: 1, [
        chGroup(sw, [member(on), member(off, online: false)]),
      ]);
      expect(t.statusOf(9), isNull);
    });

    test('a group with no online member stays pending, then times out', () {
      fakeAsync((async) {
        final t = PendingTracker()
          ..start(9, const TurnOn(), afterGeneration: 0);
        t.onGroupRefresh(startedAt: 1, [
          chGroup(sw, [member(on, online: false)]),
        ]);
        expect(t.statusOf(9), PendingStatus.pending);
        async.elapse(thirty);
        expect(t.statusOf(9), PendingStatus.notConfirmed);
      });
    });

    test('a refresh not newer than the action does not confirm', () {
      final t = PendingTracker()..start(9, const TurnOn(), afterGeneration: 3);
      t.onGroupRefresh(startedAt: 3, [
        chGroup(sw, [member(on)]),
      ]);
      expect(t.statusOf(9), PendingStatus.pending);
    });

    test('a valve group Close needs every online member closed', () {
      final t = PendingTracker()..start(9, const Close(), afterGeneration: 0);
      t.onGroupRefresh(startedAt: 1, [
        chGroup(ChannelFunction.valve, [
          member(const ValveState(closed: true)),
          member(const ValveState(closed: false)),
        ]),
      ]);
      expect(t.statusOf(9), PendingStatus.pending);
      t.onGroupRefresh(startedAt: 1, [
        chGroup(ChannelFunction.valve, [
          member(const ValveState(closed: true)),
          member(const ValveState(closed: false), online: false),
        ]),
      ]);
      expect(t.statusOf(9), isNull);
    });

    test('a shutter group Shut is confirmed by the next refresh', () {
      final t = PendingTracker()..start(9, const Shut(), afterGeneration: 0);
      t.onGroupRefresh(startedAt: 1, [
        chGroup(ChannelFunction.rollerShutter, [member(const ShutterState())]),
      ]);
      expect(t.statusOf(9), isNull);
    });
  });
}
