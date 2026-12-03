import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:ostoja_mobile/domain/entities/channel_function.dart';
import 'package:ostoja_mobile/domain/entities/history.dart';
import 'package:ostoja_mobile/domain/errors/errors.dart';
import 'package:ostoja_mobile/entry/flutter/history/history_controller.dart';
import 'package:ostoja_mobile/use_cases/build_history_chart.dart';
import 'package:ostoja_mobile/use_cases/read_stored_history.dart';
import 'package:ostoja_mobile/use_cases/sync_channel_history.dart';

import '../use_cases/fake_history.dart';

void main() {
  final now = DateTime.fromMillisecondsSinceEpoch(2000000 * 1000);
  final nowSecs = now.millisecondsSinceEpoch ~/ 1000;
  late FakeHistoryStore store;
  late FakeMeasurementLogs logs;
  late List<String> events;

  HistorySample sample(int ago, double t, {double? h}) =>
      HistorySample(at: nowSecs - ago, temperature: t, humidity: h);

  HistoryController make({
    ChannelFunction function = ChannelFunction.humidityAndTemperature,
  }) => HistoryController(
    channelId: 7,
    function: function,
    read: ReadStoredHistory(store, () => now),
    sync: SyncChannelHistory(logs, store, () => now),
    build: const BuildHistoryChart(),
    now: () => now,
    onCovered: () => events.add('covered'),
    onUnauthorized: (r) => events.add('unauthorized:$r'),
  );

  setUp(() {
    store = FakeHistoryStore();
    logs = FakeMeasurementLogs();
    events = [];
  });

  test('shows stored samples before the sync completes', () async {
    store.files[7] = [sample(3600, 20, h: 40)];
    final gate = Completer<void>();
    logs.rows = [sample(60, 22, h: 41)];
    final c = HistoryController(
      channelId: 7,
      function: ChannelFunction.humidityAndTemperature,
      read: ReadStoredHistory(store, () => now),
      sync: SyncChannelHistory(_Gated(logs, gate.future), store, () => now),
      build: const BuildHistoryChart(),
      now: () => now,
      onCovered: () {},
      onUnauthorized: (_) {},
    );
    final done = c.start();
    await Future<void>.delayed(Duration.zero);
    expect(c.samples, hasLength(1));
    expect(c.loading, isFalse);
    gate.complete();
    await done;
    expect(c.samples, hasLength(2));
    expect(c.banner, isNull);
  });

  test('loading only while nothing is stored and the sync runs', () async {
    final gate = Completer<void>();
    final c = HistoryController(
      channelId: 7,
      function: ChannelFunction.thermometer,
      read: ReadStoredHistory(store, () => now),
      sync: SyncChannelHistory(_Gated(logs, gate.future), store, () => now),
      build: const BuildHistoryChart(),
      now: () => now,
      onCovered: () {},
      onUnauthorized: (_) {},
    );
    final done = c.start();
    await Future<void>.delayed(Duration.zero);
    expect(c.loading, isTrue);
    gate.complete();
    await done;
    expect(c.loading, isFalse);
  });

  test('NotReachable keeps stored samples and sets the banner', () async {
    store.files[7] = [sample(3600, 20)];
    logs.error = const NotReachable('down');
    final c = make();
    await c.start();
    expect(c.samples, hasLength(1));
    expect(
      c.banner,
      'Cannot reach the Supla Cloud. Showing the last known state.',
    );
    expect(c.loading, isFalse);
  });

  test('ServerError sets the banner', () async {
    logs.error = const ServerError('500');
    final c = make();
    await c.start();
    expect(c.banner, 'The Supla Cloud had a server error. Will retry.');
    expect(c.loading, isFalse);
  });

  test('a Conflict sets no banner', () async {
    logs.error = const Conflict('changed');
    final c = make();
    await c.start();
    expect(c.banner, isNull);
    expect(c.loading, isFalse);
  });

  test('Unauthorized calls onCovered, then onUnauthorized', () async {
    logs.error = const Unauthorized('token revoked');
    await make().start();
    expect(events, ['covered', 'unauthorized:token revoked']);
  });

  test('range and series rebuild the chart without a request', () async {
    store.files[7] = [sample(3600, 20, h: 40), sample(1800, 22, h: 50)];
    final c = make();
    await c.start();
    final calls = logs.calls.length;
    expect(c.range, HistoryRange.day);
    expect(c.series, HistorySeries.temperature);
    expect((c.chart as HistoryLine).latest, 22);
    c.series = HistorySeries.humidity;
    expect((c.chart as HistoryLine).latest, 50);
    c.range = HistoryRange.week;
    expect(c.range, HistoryRange.week);
    expect(c.chart, isA<HistoryLine>());
    expect(logs.calls.length, calls);
  });

  test('now is the time of the last chart build, not the clock', () async {
    var clock = now;
    final c = HistoryController(
      channelId: 7,
      function: ChannelFunction.humidityAndTemperature,
      read: ReadStoredHistory(store, () => now),
      sync: SyncChannelHistory(logs, store, () => now),
      build: const BuildHistoryChart(),
      now: () => clock,
      onCovered: () {},
      onUnauthorized: (_) {},
    );
    await c.start();
    clock = now.add(const Duration(minutes: 5));
    expect(c.now, now);
    c.range = HistoryRange.week;
    expect(c.now, clock);
  });

  test('series does not matter for a thermometer', () async {
    store.files[7] = [sample(3600, 20, h: 40)];
    final c = make(function: ChannelFunction.thermometer);
    await c.start();
    c.series = HistorySeries.humidity;
    expect((c.chart as HistoryLine).latest, 20);
  });

  test('a late sync result after dispose is ignored', () async {
    final gate = Completer<void>();
    var notified = 0;
    final c = HistoryController(
      channelId: 7,
      function: ChannelFunction.thermometer,
      read: ReadStoredHistory(store, () => now),
      sync: SyncChannelHistory(_Gated(logs, gate.future), store, () => now),
      build: const BuildHistoryChart(),
      now: () => now,
      onCovered: () {},
      onUnauthorized: (_) {},
    );
    logs.rows = [sample(60, 22)];
    final done = c.start();
    await Future<void>.delayed(Duration.zero);
    c.addListener(() => notified++);
    c.dispose();
    gate.complete();
    await done;
    expect(notified, 0);
    expect(c.samples, isEmpty);
  });
}

class _Gated extends FakeMeasurementLogs {
  _Gated(this._inner, this._gate);

  final FakeMeasurementLogs _inner;
  final Future<void> _gate;

  @override
  Future<List<HistorySample>> measurementLogs(
    int channelId,
    ChannelFunction function, {
    required int afterTimestamp,
  }) async {
    await _gate;
    return _inner.measurementLogs(
      channelId,
      function,
      afterTimestamp: afterTimestamp,
    );
  }
}
