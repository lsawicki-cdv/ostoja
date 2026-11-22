import 'package:flutter_test/flutter_test.dart';
import 'package:ostoja_mobile/domain/entities/channel_function.dart';
import 'package:ostoja_mobile/domain/entities/history.dart';
import 'package:ostoja_mobile/domain/errors/errors.dart';
import 'package:ostoja_mobile/use_cases/sync_channel_history.dart';

import 'fake_history.dart';

void main() {
  final now = DateTime.utc(2026, 6, 15, 12);
  final nowSecs = now.millisecondsSinceEpoch ~/ 1000;
  final cutoff = nowSecs - const Duration(days: 30).inSeconds;
  late FakeHistoryStore store;
  late FakeMeasurementLogs logs;
  late SyncChannelHistory sync;

  setUp(() {
    store = FakeHistoryStore();
    logs = FakeMeasurementLogs();
    sync = SyncChannelHistory(logs, store, () => now);
  });

  HistorySample s(int at, [double t = 1]) =>
      HistorySample(at: at, temperature: t);

  Future<List<HistorySample>> go(List<HistorySample> stored) =>
      sync(1, ChannelFunction.thermometer, stored);

  test('with nothing stored fetches after now - 30 d', () async {
    logs.rows = [s(nowSecs - 3600)];
    final r = await go([]);
    expect(logs.calls.single, (1, ChannelFunction.thermometer, cutoff));
    expect(r, [s(nowSecs - 3600)]);
    expect(store.writes.single.$2, r);
  });

  test('with stored samples fetches after the newest', () async {
    final newest = nowSecs - 3600;
    logs.rows = [s(nowSecs - 1200, 5)];
    final r = await go([s(newest - 600), s(newest)]);
    expect(logs.calls.single.$3, newest);
    expect(r.map((x) => x.at), [newest - 600, newest, nowSecs - 1200]);
  });

  test('uses the cutoff when the newest stored is older', () async {
    await go([s(cutoff - 5000)]);
    expect(logs.calls.single.$3, cutoff);
  });

  test('no fetch when the newest is under 10 minutes old', () async {
    final stored = [s(nowSecs - 599)];
    final r = await go(stored);
    expect(logs.calls, isEmpty);
    expect(store.writes, isEmpty);
    expect(r, stored);
  });

  test('fetches at exactly 10 minutes', () async {
    await go([s(nowSecs - 600)]);
    expect(logs.calls, hasLength(1));
  });

  test('drops samples older than the cutoff before writing', () async {
    logs.rows = [s(nowSecs - 3600)];
    final r = await go([s(cutoff - 1), s(cutoff + 10)]);
    expect(r.map((x) => x.at), [cutoff + 10, nowSecs - 3600]);
    expect(store.writes.single.$2, r);
  });

  test('drops fetched samples later than now + 10 min (H4)', () async {
    logs.rows = [
      s(nowSecs - 3600),
      s(nowSecs + 600),
      s(nowSecs + 601),
      s(nowSecs + 86400),
    ];
    final r = await go([]);
    expect(r.map((x) => x.at), [nowSecs - 3600, nowSecs + 600]);
    expect(store.writes.single.$2, r);
  });

  test('a stored future sample does not stop the fetch (H4)', () async {
    final newest = nowSecs - 3600;
    logs.rows = [s(nowSecs - 1200, 5)];
    final r = await go([s(newest), s(nowSecs + 601), s(nowSecs + 86400)]);
    expect(logs.calls.single.$3, newest);
    expect(r.map((x) => x.at), [newest, nowSecs - 1200]);
  });

  test('only future samples stored: fetches after the cutoff', () async {
    await go([s(nowSecs + 86400)]);
    expect(logs.calls.single.$3, cutoff);
  });

  test('a failed fetch rethrows and writes nothing', () async {
    logs.error = const NotReachable('x');
    await expectLater(go([s(cutoff + 1)]), throwsA(isA<NotReachable>()));
    expect(store.writes, isEmpty);
  });

  test('a throwing write still returns the merged samples', () async {
    store.writeError = StateError('disk');
    logs.rows = [s(nowSecs - 3600)];
    final r = await go([]);
    expect(r, [s(nowSecs - 3600)]);
  });
}
