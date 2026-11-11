import 'package:fake_async/fake_async.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ostoja_mobile/domain/entities/channel.dart';
import 'package:ostoja_mobile/domain/entities/channel_action.dart';
import 'package:ostoja_mobile/domain/entities/channel_function.dart';
import 'package:ostoja_mobile/domain/entities/channel_state.dart';
import 'package:ostoja_mobile/domain/entities/location.dart';
import 'package:ostoja_mobile/entry/flutter/pending_tracker.dart';

Channel channel(int id, ChannelFunction f, ChannelState s) => Channel(
  id: id,
  caption: 'c$id',
  location: const Location(id: 1, caption: 'Home'),
  function: f,
  state: s,
  online: true,
);

void main() {
  const thirty = Duration(seconds: 30);

  test('switch pending clears on a refresh with matching on', () {
    final t = PendingTracker()..start(1, const TurnOn());
    expect(t.statusOf(1), PendingStatus.pending);
    t.onRefresh([
      channel(1, ChannelFunction.powerSwitch, const ChannelState(on: false)),
    ]);
    expect(t.statusOf(1), PendingStatus.pending);
    t.onRefresh([
      channel(1, ChannelFunction.powerSwitch, const ChannelState(on: true)),
    ]);
    expect(t.statusOf(1), isNull);
  });

  test('thermostat pending clears when target matches within 0.05 C', () {
    final t = PendingTracker()..start(2, const SetTemperature(21.5));
    t.onRefresh([
      channel(
        2,
        ChannelFunction.thermostat,
        const ChannelState(targetTemperature: 21.0),
      ),
    ]);
    expect(t.statusOf(2), PendingStatus.pending);
    t.onRefresh([channel(2, ChannelFunction.thermostat, const ChannelState())]);
    expect(t.statusOf(2), PendingStatus.pending);
    t.onRefresh([
      channel(
        2,
        ChannelFunction.thermostat,
        const ChannelState(targetTemperature: 21.54),
      ),
    ]);
    expect(t.statusOf(2), isNull);
  });

  test('shutter pending clears at the first refresh after the action', () {
    final t = PendingTracker()..start(3, const Shut());
    t.onRefresh([
      channel(3, ChannelFunction.rollerShutter, const ChannelState()),
    ]);
    expect(t.statusOf(3), isNull);
  });

  test('refresh without the channel leaves pending untouched', () {
    final t = PendingTracker()..start(1, const TurnOn());
    t.onRefresh([]);
    expect(t.statusOf(1), PendingStatus.pending);
  });

  test('after 30 s without a match the entry is not confirmed', () {
    fakeAsync((async) {
      final t = PendingTracker()..start(1, const TurnOn());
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
      final t = PendingTracker()..start(1, const TurnOn());
      async.elapse(thirty);
      t.onRefresh([
        channel(1, ChannelFunction.powerSwitch, const ChannelState(on: true)),
      ]);
      expect(t.statusOf(1), isNull);
      t.dispose();
    });
  });

  test('a new action restarts pending and its 30 s window', () {
    fakeAsync((async) {
      final t = PendingTracker()..start(1, const TurnOn());
      async.elapse(thirty);
      t.start(1, const TurnOff());
      expect(t.statusOf(1), PendingStatus.pending);
      async.elapse(const Duration(seconds: 29));
      expect(t.statusOf(1), PendingStatus.pending);
      async.elapse(const Duration(seconds: 1));
      expect(t.statusOf(1), PendingStatus.notConfirmed);
      t.dispose();
    });
  });
}
