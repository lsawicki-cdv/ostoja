import 'dart:async';

import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ostoja_mobile/domain/entities/channel.dart';
import 'package:ostoja_mobile/domain/entities/channel_action.dart';
import 'package:ostoja_mobile/domain/entities/channel_function.dart';
import 'package:ostoja_mobile/domain/entities/channel_state.dart';
import 'package:ostoja_mobile/domain/entities/weekly_schedule.dart';
import 'package:ostoja_mobile/domain/entities/history.dart';
import 'package:ostoja_mobile/domain/entities/location.dart';
import 'package:ostoja_mobile/domain/entities/user_icon.dart';
import 'package:ostoja_mobile/domain/errors/errors.dart';
import 'package:ostoja_mobile/domain/repositories/channel_repository.dart';
import 'package:ostoja_mobile/domain/repositories/measurement_log_repository.dart';
import 'package:ostoja_mobile/domain/repositories/user_icon_repository.dart';
import 'package:ostoja_mobile/entry/flutter/channel_texts.dart';
import 'package:ostoja_mobile/entry/flutter/channels/channel_list_controller.dart';
import 'package:ostoja_mobile/entry/flutter/history/history_controller.dart';
import 'package:ostoja_mobile/entry/flutter/history/history_screen.dart';
import 'package:ostoja_mobile/entry/flutter/pending_tracker.dart';
import 'package:ostoja_mobile/entry/flutter/ui/layout.dart';
import 'package:ostoja_mobile/use_cases/build_history_chart.dart';
import 'package:ostoja_mobile/use_cases/execute_channel_action.dart';
import 'package:ostoja_mobile/use_cases/list_channels.dart';
import 'package:ostoja_mobile/use_cases/load_user_icons.dart';
import 'package:ostoja_mobile/use_cases/read_stored_history.dart';
import 'package:ostoja_mobile/use_cases/refresh_channel_states.dart';
import 'package:ostoja_mobile/use_cases/rename_channel.dart';
import 'package:ostoja_mobile/use_cases/save_schedule.dart';
import 'package:ostoja_mobile/use_cases/set_thermostat_temperature.dart';
import 'package:ostoja_mobile/use_cases/sync_channel_history.dart';

import '../unit/use_cases/fake_history.dart';
import '../support/channel_actions.dart';

class FakeRepo implements ChannelRepository, UserIconRepository {
  @override
  Future<Map<int, UserIcon>> userIcons(Set<int> ids) async => {};

  List<Channel> channels = [];
  int stateCalls = 0;
  Object? statesFailure;

  @override
  Future<List<Channel>> listChannels() async => channels;

  @override
  Future<Map<int, ({ChannelState state, bool online})>> channelStates(
    Map<int, ChannelFunction> functions,
  ) async {
    stateCalls++;
    if (statesFailure != null) throw statesFailure!;
    return {for (final c in channels) c.id: (state: c.state, online: c.online)};
  }

  @override
  Future<void> rename(int channelId, String caption) async =>
      throw UnimplementedError();

  @override
  Future<void> saveSchedule(int channelId, WeeklySchedule schedule) async =>
      throw UnimplementedError();

  @override
  Future<void> execute(int channelId, ChannelAction action) async {}
}

/// Holds the sync until [gate] completes.
class GatedLogs implements MeasurementLogRepository {
  GatedLogs(this.inner, this.gate);

  final FakeMeasurementLogs inner;
  final Future<void> gate;

  @override
  Future<List<HistorySample>> measurementLogs(
    int channelId,
    ChannelFunction function, {
    required int afterTimestamp,
  }) async {
    await gate;
    return inner.measurementLogs(
      channelId,
      function,
      afterTimestamp: afterTimestamp,
    );
  }
}

void main() {
  final now = DateTime.fromMillisecondsSinceEpoch(2000000 * 1000);
  final nowSecs = now.millisecondsSinceEpoch ~/ 1000;
  late FakeRepo repo;
  late FakeHistoryStore store;
  late FakeMeasurementLogs logs;
  late PendingTracker tracker;
  late ChannelListController list;
  late HistoryController history;
  late List<String> events;

  HistorySample t(int ago, double temp, {double? h}) =>
      HistorySample(at: nowSecs - ago, temperature: temp, humidity: h);
  HistorySample total(int ago, double v) =>
      HistorySample(at: nowSecs - ago, total: v);

  ChannelListController newList() => ChannelListController(
    listChannels: ListChannels(repo),
    refreshStates: RefreshChannelStates(repo),
    loadUserIcons: LoadUserIcons(repo),
    executeAction: ExecuteChannelAction(repo),
    setTemperature: SetThermostatTemperature(repo),
    renameChannel: RenameChannel(repo),
    saveSchedule: SaveSchedule(repo),
    tracker: tracker,
    onUnauthorized: (_) {},
  );

  setUp(() {
    repo = FakeRepo();
    store = FakeHistoryStore();
    logs = FakeMeasurementLogs();
    tracker = PendingTracker();
    events = [];
  });

  Future<void> pumpScreen(
    WidgetTester tester,
    ChannelFunction function, {
    ChannelState state = const ClimateState(temperature: 20, humidity: 40),
    Future<void>? gate,
    bool listFails = false,
  }) async {
    repo.channels = [
      Channel(
        id: 7,
        caption: 'Garden',
        location: const Location(id: 1, caption: 'Home'),
        function: function,
        state: state,
        online: true,
        actions: actionsFor(function),
      ),
    ];
    list = newList();
    await list.poll.refreshNow();
    if (listFails) {
      repo.statesFailure = const NotReachable('down');
      await list.poll.refreshNow();
    }
    list.poll.onCovered();
    history = HistoryController(
      channelId: 7,
      function: function,
      read: ReadStoredHistory(store, () => now),
      sync: SyncChannelHistory(
        gate == null ? logs : GatedLogs(logs, gate),
        store,
        () => now,
      ),
      build: const BuildHistoryChart(),
      now: () => now,
      onCovered: () {},
      onUnauthorized: (r) => events.add(r),
    );
    await tester.pumpWidget(
      MaterialApp(
        home: HistoryScreen(history: history, list: list, channelId: 7),
      ),
    );
    await tester.pump();
    await tester.pump();
  }

  void screenTest(String name, Future<void> Function(WidgetTester) body) {
    testWidgets(name, (tester) async {
      await body(tester);
      await tester.pumpWidget(const SizedBox());
      history.dispose();
      list.dispose();
      tracker.dispose();
    });
  }

  for (final (width, cap) in [
    (1600.0, 720.0),
    (840.0, 720.0),
    (839.0, 839.0),
  ]) {
    screenTest('content is $cap dp wide at $width dp', (tester) async {
      tester.view.physicalSize = Size(width, 1400);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await pumpScreen(tester, ChannelFunction.thermometer);
      final column = find
          .descendant(of: find.byType(WideCap), matching: find.byType(Column))
          .first;
      expect(tester.getSize(column).width, cap);
      expect(tester.getCenter(column).dx, width / 2);
    });
  }

  screenTest('title is the caption; 24 h chip is selected', (tester) async {
    await pumpScreen(tester, ChannelFunction.thermometer);
    expect(find.text('Garden'), findsOneWidget);
    for (final label in ['24 h', '7 d', '30 d']) {
      expect(find.widgetWithText(ChoiceChip, label), findsOneWidget);
    }
    expect(
      tester
          .widget<ChoiceChip>(find.widgetWithText(ChoiceChip, '24 h'))
          .selected,
      isTrue,
    );
    expect(
      tester
          .widget<ChoiceChip>(find.widgetWithText(ChoiceChip, '7 d'))
          .selected,
      isFalse,
    );
  });

  screenTest('toggle only for a humidity-and-temperature sensor', (
    tester,
  ) async {
    await pumpScreen(tester, ChannelFunction.thermometer);
    expect(find.text('Humidity'), findsNothing);
    await tester.pumpWidget(const SizedBox());
    history.dispose();
    list.dispose();
    await pumpScreen(tester, ChannelFunction.humidityAndTemperature);
    expect(find.text('Temperature'), findsOneWidget);
    expect(find.text('Humidity'), findsOneWidget);
  });

  screenTest('temperature summary has 1 decimal', (tester) async {
    store.files[7] = [t(7200, 10), t(3600, 20.25), t(60, 15)];
    await pumpScreen(tester, ChannelFunction.thermometer);
    expect(
      find.text('Min 10.0 °C · Max 20.3 °C · Latest 15.0 °C'),
      findsOneWidget,
    );
  });

  screenTest('humidity summary has 0 decimals', (tester) async {
    store.files[7] = [t(7200, 10, h: 40), t(60, 15, h: 55)];
    await pumpScreen(tester, ChannelFunction.humidityAndTemperature);
    await tester.tap(find.text('Humidity'));
    await tester.pump();
    expect(find.text('Min 40 % · Max 55 % · Latest 55 %'), findsOneWidget);
  });

  screenTest('tapping a chip or the toggle makes no repository call', (
    tester,
  ) async {
    store.files[7] = [t(3 * 86400, 10, h: 30), t(60, 15, h: 55)];
    await pumpScreen(tester, ChannelFunction.humidityAndTemperature);
    final calls = logs.calls.length;
    expect(find.textContaining('Min 15.0'), findsOneWidget);
    await tester.tap(find.text('7 d'));
    await tester.pump();
    expect(find.textContaining('Min 10.0'), findsOneWidget);
    await tester.tap(find.text('Humidity'));
    await tester.pump();
    expect(find.textContaining('Min 30 %'), findsOneWidget);
    expect(logs.calls.length, calls);
  });

  screenTest('line axis spans the range ending at now; chart is in a card', (
    tester,
  ) async {
    store.files[7] = [t(7200, 10), t(60, 12)];
    await pumpScreen(tester, ChannelFunction.thermometer);
    final data = tester.widget<LineChart>(find.byType(LineChart)).data;
    expect(data.maxX, nowSecs);
    expect(data.minX, nowSecs - 24 * 3600);
    expect(
      find.ancestor(of: find.byType(LineChart), matching: find.byType(Card)),
      findsOneWidget,
    );
  });

  screenTest('summary uses titleMedium', (tester) async {
    store.files[7] = [total(7200, 10), total(3600, 11.5), total(60, 12.25)];
    await pumpScreen(
      tester,
      ChannelFunction.electricityMeter,
      state: const ElectricityMeterState(phases: []),
    );
    final text = tester.widget<Text>(find.text('Total 2.25 kWh'));
    final theme = Theme.of(tester.element(find.text('Total 2.25 kWh')));
    expect(text.style, theme.textTheme.titleMedium);
  });

  screenTest('bar tooltip shows the formatted amount without Total', (
    tester,
  ) async {
    store.files[7] = [total(7200, 10), total(3600, 11.5), total(60, 12.25)];
    await pumpScreen(
      tester,
      ChannelFunction.electricityMeter,
      state: const ElectricityMeterState(phases: []),
    );
    final data = tester.widget<BarChart>(find.byType(BarChart)).data;
    final group = data.barGroups.lastWhere((g) => g.barRods.isNotEmpty);
    final item = data.barTouchData.touchTooltipData.getTooltipItem(
      group,
      data.barGroups.indexOf(group),
      group.barRods.first,
      0,
    )!;
    expect(item.text, endsWith('\n0.75 kWh'));
    expect(item.text, isNot(contains('Total')));
  });

  screenTest('electricity meter summary: total in kWh, 2 decimals', (
    tester,
  ) async {
    store.files[7] = [total(7200, 10), total(3600, 11.5), total(60, 12.25)];
    await pumpScreen(
      tester,
      ChannelFunction.electricityMeter,
      state: const ElectricityMeterState(phases: []),
    );
    expect(find.text('Total 2.25 kWh'), findsOneWidget);
  });

  screenTest('impulse counter summary uses the unit, 3 decimals', (
    tester,
  ) async {
    store.files[7] = [total(3600, 1), total(60, 1.5)];
    await pumpScreen(
      tester,
      ChannelFunction.icWaterMeter,
      state: const ImpulseCounterState(unit: 'm³'),
    );
    expect(find.text('Total 0.500 m³'), findsOneWidget);
  });

  screenTest('impulse counter without a unit shows none', (tester) async {
    store.files[7] = [total(3600, 1), total(60, 1.5)];
    await pumpScreen(
      tester,
      ChannelFunction.icWaterMeter,
      state: const ImpulseCounterState(),
    );
    expect(find.text('Total 0.500'), findsOneWidget);
  });

  screenTest('spinner while nothing is stored and the sync runs', (
    tester,
  ) async {
    final gate = Completer<void>();
    await pumpScreen(tester, ChannelFunction.thermometer, gate: gate.future);
    expect(find.byType(CircularProgressIndicator), findsOneWidget);
    logs.rows = [t(60, 21)];
    gate.complete();
    await tester.pump();
    await tester.pump();
    expect(find.byType(CircularProgressIndicator), findsNothing);
    expect(find.textContaining('Latest 21.0 °C'), findsOneWidget);
  });

  screenTest('stored samples show before the sync returns', (tester) async {
    store.files[7] = [t(3600, 18), t(60, 19)];
    final gate = Completer<void>();
    await pumpScreen(tester, ChannelFunction.thermometer, gate: gate.future);
    expect(find.byType(CircularProgressIndicator), findsNothing);
    expect(find.textContaining('Latest 19.0 °C'), findsOneWidget);
    gate.complete();
    await tester.pump();
  });

  screenTest('a sync error shows M1 banner over the stored chart', (
    tester,
  ) async {
    store.files[7] = [t(7200, 18), t(3600, 19)];
    logs.error = const NotReachable('down');
    await pumpScreen(tester, ChannelFunction.thermometer);
    expect(find.text(cannotReachBanner), findsOneWidget);
    expect(find.textContaining('Latest 19.0 °C'), findsOneWidget);
  });

  screenTest('nothing stored and a failed sync: banner over empty text', (
    tester,
  ) async {
    logs.error = const ServerError('boom');
    await pumpScreen(tester, ChannelFunction.thermometer);
    expect(find.text(serverErrorBanner), findsOneWidget);
    expect(find.text('No history for this period'), findsOneWidget);
    expect(find.byType(CircularProgressIndicator), findsNothing);
  });

  screenTest('the list banner shows when the sync did not fail', (
    tester,
  ) async {
    store.files[7] = [t(60, 19)];
    await pumpScreen(tester, ChannelFunction.thermometer, listFails: true);
    expect(find.text(cannotReachBanner), findsOneWidget);
  });

  screenTest('calls poll.onTopRoute after the first frame', (tester) async {
    store.files[7] = [t(60, 19)];
    await pumpScreen(tester, ChannelFunction.thermometer);
    final calls = repo.stateCalls;
    await tester.pump(const Duration(seconds: 11));
    expect(repo.stateCalls, greaterThan(calls));
  });
}
