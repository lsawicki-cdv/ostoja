import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ostoja_mobile/domain/entities/channel.dart';
import 'package:ostoja_mobile/domain/entities/channel_action.dart';
import 'package:ostoja_mobile/domain/entities/channel_function.dart';
import 'package:ostoja_mobile/domain/entities/channel_state.dart';
import 'package:ostoja_mobile/domain/entities/weekly_schedule.dart';
import 'package:ostoja_mobile/domain/entities/location.dart';
import 'package:ostoja_mobile/domain/entities/user_icon.dart';
import 'package:ostoja_mobile/domain/errors/errors.dart';
import 'package:ostoja_mobile/domain/repositories/channel_repository.dart';
import 'package:ostoja_mobile/domain/repositories/user_icon_repository.dart';
import 'package:ostoja_mobile/entry/flutter/channels/channel_list_controller.dart';
import 'package:ostoja_mobile/entry/flutter/channels/channel_list_screen.dart';
import 'package:ostoja_mobile/entry/flutter/meters/meter_screen.dart';
import 'package:ostoja_mobile/entry/flutter/pending_tracker.dart';
import 'package:ostoja_mobile/entry/flutter/ui/layout.dart';
import 'package:ostoja_mobile/use_cases/execute_channel_action.dart';
import 'package:ostoja_mobile/use_cases/list_channels.dart';
import 'package:ostoja_mobile/use_cases/load_user_icons.dart';
import 'package:ostoja_mobile/use_cases/refresh_channel_states.dart';
import 'package:ostoja_mobile/use_cases/rename_channel.dart';
import 'package:ostoja_mobile/use_cases/save_schedule.dart';
import 'package:ostoja_mobile/use_cases/set_thermostat_temperature.dart';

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

Channel meter(ChannelFunction function, ChannelState state) => Channel(
  id: 5,
  caption: 'Main meter',
  location: const Location(id: 1, caption: 'Home'),
  function: function,
  state: state,
  online: true,
  actions: actionsFor(function),
);

const electricity = ElectricityMeterState(
  phases: [
    ElectricityMeterPhase(
      number: 1,
      voltage: 230.5,
      current: 1.25,
      powerActive: 288,
      totalForwardActiveEnergy: 10.5,
    ),
    ElectricityMeterPhase(
      number: 3,
      voltage: 231,
      current: 0.5,
      powerActive: 100,
      totalForwardActiveEnergy: 2,
    ),
  ],
);

void main() {
  late FakeRepo repo;
  late PendingTracker tracker;
  late ChannelListController controller;

  ChannelListController newController() => ChannelListController(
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
    tracker = PendingTracker();
  });

  var historyOpened = 0;

  Future<void> pumpScreen(WidgetTester tester, Channel channel) async {
    repo.channels = [channel];
    controller = newController();
    await controller.poll.refreshNow();
    controller.poll.onCovered();
    await tester.pumpWidget(
      MaterialApp(
        home: MeterScreen(
          controller: controller,
          channelId: channel.id,
          onOpenHistory: () => historyOpened++,
        ),
      ),
    );
    await tester.pump();
  }

  // Disposes before the test ends: pending timers fail the test otherwise.
  void screenTest(String name, Future<void> Function(WidgetTester) body) {
    testWidgets(name, (tester) async {
      await body(tester);
      await tester.pumpWidget(const SizedBox());
      controller.dispose();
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
      await pumpScreen(
        tester,
        meter(ChannelFunction.electricityMeter, electricity),
      );
      final column = find
          .descendant(of: find.byType(WideCap), matching: find.byType(Column))
          .first;
      expect(tester.getSize(column).width, cap);
      expect(tester.getCenter(column).dx, width / 2);
    });
  }

  screenTest('shows each phase with voltage, current, power and energy', (
    tester,
  ) async {
    await pumpScreen(
      tester,
      meter(ChannelFunction.electricityMeter, electricity),
    );
    expect(find.text('Main meter'), findsOneWidget);
    expect(find.text('Phase 1'), findsOneWidget);
    expect(find.text('Voltage 230.5 V'), findsOneWidget);
    expect(find.text('Current 1.250 A'), findsOneWidget);
    expect(find.text('Power 288 W'), findsOneWidget);
    expect(find.text('Energy 10.50 kWh'), findsOneWidget);
    expect(find.text('Phase 3'), findsOneWidget);
    expect(find.textContaining('Price'), findsNothing);
    expect(find.textContaining('Total cost'), findsNothing);
  });

  screenTest('shows the counter value, unit and raw counter', (tester) async {
    await pumpScreen(
      tester,
      meter(
        ChannelFunction.icWaterMeter,
        const ImpulseCounterState(
          calculatedValue: 12.3456,
          unit: 'm³',
          counter: 12345,
        ),
      ),
    );
    expect(find.text('Value 12.346 m³'), findsOneWidget);
    expect(find.text('Counter 12345'), findsOneWidget);
    expect(find.textContaining('Price'), findsNothing);
  });

  screenTest('shows price and cost with the currency of a counter', (
    tester,
  ) async {
    await pumpScreen(
      tester,
      meter(
        ChannelFunction.icWaterMeter,
        const ImpulseCounterState(
          calculatedValue: 1,
          counter: 1,
          pricePerUnit: 4.5,
          totalCost: 9.25,
          currency: 'PLN',
        ),
      ),
    );
    expect(find.text('Price per unit 4.5000 PLN'), findsOneWidget);
    expect(find.text('Total cost 9.25 PLN'), findsOneWidget);
  });

  screenTest('shows price and cost of an electricity meter', (tester) async {
    await pumpScreen(
      tester,
      meter(
        ChannelFunction.electricityMeter,
        const ElectricityMeterState(
          phases: [ElectricityMeterPhase(number: 1)],
          pricePerUnit: 0.8,
          totalCost: 12,
          currency: 'EUR',
        ),
      ),
    );
    expect(find.text('Price per unit 0.8000 EUR'), findsOneWidget);
    expect(find.text('Total cost 12.00 EUR'), findsOneWidget);
    expect(find.text('Voltage —'), findsOneWidget);
  });

  screenTest('hides price and cost of an unpriced electricity meter', (
    tester,
  ) async {
    await pumpScreen(
      tester,
      meter(
        ChannelFunction.electricityMeter,
        const ElectricityMeterState(
          phases: [ElectricityMeterPhase(number: 1)],
          pricePerUnit: 0,
          totalCost: 0,
        ),
      ),
    );
    expect(find.text('Phase 1'), findsOneWidget);
    expect(find.textContaining('Price'), findsNothing);
    expect(find.textContaining('Total cost'), findsNothing);
  });

  screenTest('hides price and cost of an unpriced impulse counter', (
    tester,
  ) async {
    await pumpScreen(
      tester,
      meter(
        ChannelFunction.icWaterMeter,
        const ImpulseCounterState(
          calculatedValue: 1,
          counter: 1,
          pricePerUnit: 0,
          totalCost: 0,
        ),
      ),
    );
    expect(find.text('Counter 1'), findsOneWidget);
    expect(find.textContaining('Price'), findsNothing);
    expect(find.textContaining('Total cost'), findsNothing);
  });

  screenTest('shows the error banner when a refresh fails', (tester) async {
    await pumpScreen(
      tester,
      meter(ChannelFunction.electricityMeter, electricity),
    );
    repo.statesFailure = const NotReachable('down');
    await controller.poll.refreshNow();
    await tester.pump();
    expect(find.byKey(const Key('error-banner')), findsOneWidget);
  });

  screenTest('values update when the controller refreshes', (tester) async {
    await pumpScreen(
      tester,
      meter(ChannelFunction.electricityMeter, electricity),
    );
    repo.channels = [
      meter(
        ChannelFunction.electricityMeter,
        const ElectricityMeterState(
          phases: [ElectricityMeterPhase(number: 1, voltage: 240)],
        ),
      ),
    ];
    await controller.poll.refreshNow();
    await tester.pump();
    expect(find.text('Voltage 240.0 V'), findsOneWidget);
    expect(find.text('Phase 3'), findsNothing);
  });

  screenTest('the History button calls its callback', (tester) async {
    historyOpened = 0;
    await pumpScreen(
      tester,
      meter(ChannelFunction.electricityMeter, electricity),
    );
    await tester.tap(find.text('History'));
    expect(historyOpened, 1);
  });

  screenTest('groups phases and price into cards', (tester) async {
    await pumpScreen(
      tester,
      meter(
        ChannelFunction.electricityMeter,
        const ElectricityMeterState(
          phases: [
            ElectricityMeterPhase(number: 1),
            ElectricityMeterPhase(number: 2),
          ],
          pricePerUnit: 0.8,
          totalCost: 12,
          currency: 'EUR',
        ),
      ),
    );
    expect(find.byType(Card), findsNWidgets(3));
    for (final text in ['Phase 1', 'Phase 2', 'Price per unit 0.8000 EUR']) {
      expect(
        find.ancestor(of: find.text(text), matching: find.byType(Card)),
        findsOneWidget,
      );
    }
    expect(
      find.descendant(
        of: find.byType(Card).at(2),
        matching: find.text('Total cost 12.00 EUR'),
      ),
      findsOneWidget,
    );
  });

  screenTest('the History button is a full-width tonal button', (tester) async {
    await pumpScreen(
      tester,
      meter(ChannelFunction.electricityMeter, electricity),
    );
    final button = find.widgetWithText(FilledButton, 'History');
    expect(button, findsOneWidget);
    expect(
      tester.getSize(button).width,
      tester.getSize(find.byType(ListView)).width - 32,
    );
  });

  testWidgets('tapping a meter tile opens the screen; polling stays at 10 s', (
    tester,
  ) async {
    repo.channels = [meter(ChannelFunction.electricityMeter, electricity)];
    final observer = RouteObserver<ModalRoute<void>>();
    controller = newController();
    await tester.pumpWidget(
      MaterialApp(
        navigatorObservers: [observer],
        home: Builder(
          builder: (context) => ChannelListScreen(
            controller: controller,
            routeObserver: observer,
            onOpenThermostat: (_) {},
            onOpenMeter: (c) => Navigator.push(
              context,
              MaterialPageRoute<void>(
                builder: (_) =>
                    MeterScreen(controller: controller, channelId: c.id),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(seconds: 10));
    await tester.pump(const Duration(seconds: 10));
    expect(repo.stateCalls, 2);

    await tester.tap(find.text('Main meter'));
    await tester.pumpAndSettle(const Duration(milliseconds: 100));
    expect(find.byType(MeterScreen), findsOneWidget);
    final atPush = repo.stateCalls;
    await tester.pump(const Duration(seconds: 10));
    expect(repo.stateCalls, atPush + 1);
    await tester.pump(const Duration(seconds: 10));
    expect(repo.stateCalls, atPush + 2);

    tester.state<NavigatorState>(find.byType(Navigator)).pop();
    await tester.pumpAndSettle(const Duration(milliseconds: 100));
    final atPop = repo.stateCalls;
    expect(atPop, greaterThan(atPush + 2));
    await tester.pump(const Duration(seconds: 10));
    expect(repo.stateCalls, atPop + 1);

    await tester.pumpWidget(const SizedBox());
    controller.dispose();
    tracker.dispose();
  });

  testWidgets('an impulse counter tile opens the screen too', (tester) async {
    repo.channels = [
      meter(
        ChannelFunction.icWaterMeter,
        const ImpulseCounterState(calculatedValue: 1),
      ),
    ];
    final opened = <Channel>[];
    controller = newController();
    await tester.pumpWidget(
      MaterialApp(
        home: ChannelListScreen(
          controller: controller,
          onOpenThermostat: (_) {},
          onOpenMeter: opened.add,
        ),
      ),
    );
    await tester.pump();
    await tester.tap(find.text('Main meter'));
    expect(opened.single.id, 5);
    await tester.pumpWidget(const SizedBox());
    controller.dispose();
    tracker.dispose();
  });
}
