import 'package:flutter_test/flutter_test.dart';
import 'package:ostoja_mobile/domain/entities/channel_function.dart';
import 'package:ostoja_mobile/domain/entities/history.dart';
import 'package:ostoja_mobile/use_cases/read_stored_history.dart';

import 'fake_history.dart';

void main() {
  final now = DateTime.utc(2026, 6, 15, 12);
  final nowSecs = now.millisecondsSinceEpoch ~/ 1000;
  final cutoff = nowSecs - const Duration(days: 30).inSeconds;
  final store = FakeHistoryStore();
  final read = ReadStoredHistory(store, () => now);

  setUp(() {
    store.files.clear();
    store.readError = null;
  });

  Future<List<HistorySample>> go() => read(1, ChannelFunction.thermometer);

  test('drops samples older than 30 days', () async {
    store.files[1] = [
      HistorySample(at: cutoff - 1, temperature: 1),
      HistorySample(at: cutoff, temperature: 2),
      HistorySample(at: nowSecs, temperature: 3),
    ];
    final r = await go();
    expect(r.map((s) => s.temperature), [2, 3]);
  });

  test('returns an empty list for no file', () async {
    expect(await go(), isEmpty);
  });

  test('returns an empty list when the read throws', () async {
    store.readError = StateError('boom');
    expect(await go(), isEmpty);
  });
}
