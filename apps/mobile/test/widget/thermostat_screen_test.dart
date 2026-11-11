import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ostoja_mobile/domain/entities/channel.dart';
import 'package:ostoja_mobile/domain/entities/channel_action.dart';
import 'package:ostoja_mobile/domain/entities/channel_function.dart';
import 'package:ostoja_mobile/domain/entities/channel_state.dart';
import 'package:ostoja_mobile/domain/entities/location.dart';
import 'package:ostoja_mobile/domain/repositories/channel_repository.dart';
import 'package:ostoja_mobile/entry/flutter/channels/channel_list_controller.dart';
import 'package:ostoja_mobile/entry/flutter/pending_tracker.dart';
import 'package:ostoja_mobile/entry/flutter/thermostat/thermostat_screen.dart';
import 'package:ostoja_mobile/use_cases/execute_channel_action.dart';
import 'package:ostoja_mobile/use_cases/list_channels.dart';
import 'package:ostoja_mobile/use_cases/refresh_channel_states.dart';
import 'package:ostoja_mobile/use_cases/set_thermostat_temperature.dart';

class FakeRepo implements ChannelRepository {
  List<Channel> channels = [];
  int stateCalls = 0;
  final executed = <(int, ChannelAction)>[];

  @override
  Future<List<Channel>> listChannels() async => channels;

  @override
  Future<Map<int, ({ChannelState state, bool online})>> channelStates() async {
    stateCalls++;
    return {for (final c in channels) c.id: (state: c.state, online: c.online)};
  }

  @override
  Future<void> execute(int channelId, ChannelAction action) async =>
      executed.add((channelId, action));
}

Channel thermostat({
  double? target = 21.0,
  bool online = true,
  ({double min, double max})? range = (min: 10.0, max: 25.0),
}) => Channel(
  id: 7,
  caption: 'Bedroom',
  location: const Location(id: 1, caption: 'Home'),
  function: ChannelFunction.thermostat,
  state: ChannelState(temperature: 19.5, targetTemperature: target),
  online: online,
  temperatureRange: range,
);

void main() {
  late FakeRepo repo;
  late PendingTracker tracker;
  late ChannelListController controller;

  Future<void> pump(WidgetTester tester, Channel channel) async {
    repo.channels = [channel];
    controller = ChannelListController(
      listChannels: ListChannels(repo),
      refreshStates: RefreshChannelStates(repo),
      executeAction: ExecuteChannelAction(repo),
      setTemperature: SetThermostatTemperature(repo),
      tracker: tracker,
      onUnauthorized: (_) {},
    );
    await controller.poll.refreshNow();
    controller.poll.onCovered();
    await tester.pumpWidget(
      MaterialApp(
        home: ThermostatScreen(controller: controller, channelId: channel.id),
      ),
    );
    await tester.pump();
  }

  setUp(() {
    repo = FakeRepo();
    tracker = PendingTracker();
  });

  // Disposes before the test ends: pending timers fail the test otherwise.
  void screenTest(
    String name,
    Future<void> Function(WidgetTester tester) body,
  ) {
    testWidgets(name, (tester) async {
      await body(tester);
      await tester.pumpWidget(const SizedBox());
      controller.dispose();
      tracker.dispose();
    });
  }

  final plus = find.byKey(const Key('target-up'));
  final minus = find.byKey(const Key('target-down'));
  final confirm = find.byKey(const Key('target-confirm'));

  screenTest('shows current and target temperature', (tester) async {
    await pump(tester, thermostat());
    expect(find.text('Bedroom'), findsOneWidget);
    expect(find.text('Current 19.5 °C'), findsOneWidget);
    expect(find.text('Target 21.0 °C'), findsOneWidget);
  });

  screenTest('stepper moves by 0.5 within the range', (tester) async {
    await pump(tester, thermostat(target: 24.5));
    await tester.tap(plus);
    await tester.pump();
    expect(find.text('Target 25.0 °C'), findsOneWidget);
    expect(find.byKey(const Key('target-up')), findsOneWidget);
    expect(tester.widget<IconButton>(plus).onPressed, isNull);
    await tester.tap(minus);
    await tester.pump();
    expect(find.text('Target 24.5 °C'), findsOneWidget);
  });

  screenTest('stepper stops at the range minimum', (tester) async {
    await pump(tester, thermostat(target: 10.0));
    expect(tester.widget<IconButton>(minus).onPressed, isNull);
  });

  screenTest('stepper uses 5 to 30 °C without a range', (tester) async {
    await pump(tester, thermostat(target: 5.0, range: null));
    expect(tester.widget<IconButton>(minus).onPressed, isNull);
    for (var i = 0; i < 50; i++) {
      await tester.tap(plus);
      await tester.pump();
    }
    expect(find.text('Target 30.0 °C'), findsOneWidget);
    expect(tester.widget<IconButton>(plus).onPressed, isNull);
  });

  screenTest('confirm sends the temperature and marks it pending', (
    tester,
  ) async {
    await pump(tester, thermostat());
    await tester.tap(plus);
    await tester.pump();
    await tester.tap(confirm);
    await tester.pump();
    final sent = repo.executed.single;
    expect(sent.$1, 7);
    expect((sent.$2 as SetTemperature).celsius, 21.5);
    expect(tracker.statusOf(7), PendingStatus.pending);
    expect(find.text('pending'), findsOneWidget);
  });

  screenTest('says not confirmed after 30 s without a match', (tester) async {
    await pump(tester, thermostat());
    await tester.tap(plus);
    await tester.pump();
    await tester.tap(confirm);
    await tester.pump();
    await tester.pump(PendingTracker.timeout);
    expect(find.text('Not confirmed by the device'), findsOneWidget);
    expect(find.text('pending'), findsNothing);
  });

  screenTest('offline disables the stepper', (tester) async {
    await pump(tester, thermostat(online: false));
    expect(find.text('offline'), findsOneWidget);
    expect(tester.widget<IconButton>(plus).onPressed, isNull);
    expect(tester.widget<IconButton>(minus).onPressed, isNull);
    expect(tester.widget<FilledButton>(confirm).onPressed, isNull);
  });

  screenTest('null target shows no target set and disables the stepper', (
    tester,
  ) async {
    await pump(tester, thermostat(target: null));
    expect(find.text('no target set'), findsOneWidget);
    expect(tester.widget<IconButton>(plus).onPressed, isNull);
    expect(tester.widget<IconButton>(minus).onPressed, isNull);
    expect(tester.widget<FilledButton>(confirm).onPressed, isNull);
  });

  screenTest('refreshes states while shown', (tester) async {
    await pump(tester, thermostat());
    expect(repo.stateCalls, 1);
    await tester.pump(const Duration(seconds: 10));
    expect(repo.stateCalls, 2);
  });
}
