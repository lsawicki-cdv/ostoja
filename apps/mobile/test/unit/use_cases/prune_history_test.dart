import 'package:flutter_test/flutter_test.dart';
import 'package:ostoja_mobile/domain/entities/channel.dart';
import 'package:ostoja_mobile/domain/entities/channel_function.dart';
import 'package:ostoja_mobile/domain/entities/channel_state.dart';
import 'package:ostoja_mobile/domain/entities/history.dart';
import 'package:ostoja_mobile/domain/entities/location.dart';
import 'package:ostoja_mobile/use_cases/prune_history.dart';

import 'fake_history.dart';
import '../../support/channel_actions.dart';

void main() {
  final now = DateTime.utc(2026, 6, 15, 12);
  final nowSecs = now.millisecondsSinceEpoch ~/ 1000;
  final cutoff = nowSecs - const Duration(days: 30).inSeconds;

  Channel ch(int id, ChannelFunction f) => Channel(
    id: id,
    caption: 'c',
    location: const Location(id: 1, caption: 'l'),
    function: f,
    state: const SwitchState(),
    online: true,
    actions: actionsFor(f),
  );

  HistorySample s(int at) => HistorySample(at: at, temperature: 1);

  test('retains history channels only and trims old samples', () async {
    final store = FakeHistoryStore()
      ..files[1] = [s(cutoff - 1), s(cutoff), s(nowSecs)]
      ..files[2] = [s(cutoff - 5)]
      ..files[9] = [s(nowSecs)];
    await PruneHistory(store)([
      ch(1, ChannelFunction.thermometer),
      ch(2, ChannelFunction.humidity),
      ch(3, ChannelFunction.thermostat),
      ch(4, ChannelFunction.electricityMeter),
    ], now);
    expect(store.retained.single, {1, 2, 4});
    expect(store.files[1], [s(cutoff), s(nowSecs)]);
    expect(store.files.containsKey(2), isFalse);
    expect(store.files.containsKey(9), isFalse);
    // 2 is rewritten empty (deleted); 4 has no readable file and is deleted.
    expect(store.writes.map((w) => w.$1), [1, 2, 4]);
    expect(store.writes[1].$2, isEmpty);
    expect(store.writes.last.$2, isEmpty);
  });
}
