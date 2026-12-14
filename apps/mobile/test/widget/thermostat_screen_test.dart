import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ostoja_mobile/domain/entities/action_kind.dart';
import 'package:ostoja_mobile/domain/entities/channel.dart';
import 'package:ostoja_mobile/domain/entities/channel_action.dart';
import 'package:ostoja_mobile/domain/entities/channel_function.dart';
import 'package:ostoja_mobile/domain/entities/channel_state.dart';
import 'package:ostoja_mobile/domain/entities/location.dart';
import 'package:ostoja_mobile/domain/entities/weekly_schedule.dart';
import 'package:ostoja_mobile/entry/flutter/thermostat/schedule_screen.dart';
import 'package:ostoja_mobile/domain/errors/errors.dart';
import 'package:ostoja_mobile/domain/repositories/channel_repository.dart';
import 'package:ostoja_mobile/domain/entities/user_icon.dart';
import 'package:ostoja_mobile/domain/repositories/user_icon_repository.dart';
import 'package:ostoja_mobile/entry/flutter/channels/channel_list_controller.dart';
import 'package:ostoja_mobile/entry/flutter/channels/channel_list_screen.dart';
import 'package:ostoja_mobile/entry/flutter/pending_tracker.dart';
import 'package:ostoja_mobile/entry/flutter/thermostat/thermostat_screen.dart';
import 'package:ostoja_mobile/entry/flutter/ui/layout.dart';
import 'package:ostoja_mobile/entry/flutter/ui/temperature_dial.dart';
import 'package:ostoja_mobile/entry/flutter/ui/temperature_tint.dart';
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
  Object? executeFailure;
  final executed = <(int, ChannelAction)>[];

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
  Future<void> execute(int channelId, ChannelAction action) async {
    if (executeFailure != null) throw executeFailure!;
    executed.add((channelId, action));
  }
}

class SpySetTemperature extends SetThermostatTemperature {
  SpySetTemperature(super.repo);
  final calls = <(int, double)>[];

  @override
  Future<void> call(int channelId, double celsius) async =>
      calls.add((channelId, celsius));
}

Channel thermostat({
  double? target = 21.0,
  double? temperature = 19.5,
  bool online = true,
  ({double min, double max})? range = (min: 10.0, max: 25.0),
  ThermostatMode? mode = ThermostatMode.heat,
  bool? scheduleRunning = false,
  bool temporaryChange = false,
  bool? heating,
  Set<ActionKind>? actions,
  WeeklySchedule? schedule,
}) => Channel(
  id: 7,
  caption: 'Bedroom',
  location: const Location(id: 1, caption: 'Home'),
  function: ChannelFunction.thermostat,
  state: ThermostatState(
    temperature: temperature,
    targetTemperature: target,
    mode: mode,
    scheduleRunning: scheduleRunning,
    temporaryChange: temporaryChange,
    heating: heating,
  ),
  online: online,
  actions: actions ?? actionsFor(ChannelFunction.thermostat),
  temperatureRange: range,
  schedule: schedule,
);

Channel heatCool({
  double? heat = 20.0,
  double? cool = 24.0,
  bool online = true,
  ThermostatMode? mode = ThermostatMode.heatCool,
  double? offset,
}) => Channel(
  id: 8,
  caption: 'Loft',
  location: const Location(id: 1, caption: 'Home'),
  function: ChannelFunction.thermostatHeatCool,
  state: ThermostatState(
    temperature: 21.0,
    targetTemperature: heat,
    targetCool: cool,
    mode: mode,
    scheduleRunning: false,
  ),
  online: online,
  actions: actionsFor(ChannelFunction.thermostatHeatCool),
  temperatureRange: (min: 10.0, max: 25.0),
  heatCoolOffset: offset,
);

void main() {
  late FakeRepo repo;
  late PendingTracker tracker;
  late ChannelListController controller;

  Future<void> pump(
    WidgetTester tester,
    Channel channel, {
    SetThermostatTemperature? setTemperature,
    double width = 800,
  }) async {
    // Tall enough for the state line, switch, selector and dial.
    tester.view.physicalSize = Size(width, 1400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    repo.channels = [channel];
    controller = ChannelListController(
      listChannels: ListChannels(repo),
      refreshStates: RefreshChannelStates(repo),
      loadUserIcons: LoadUserIcons(repo),
      executeAction: ExecuteChannelAction(repo),
      setTemperature: setTemperature ?? SetThermostatTemperature(repo),
      renameChannel: RenameChannel(repo),
      saveSchedule: SaveSchedule(repo),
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

  for (final (width, cap) in [
    (1600.0, 720.0),
    (840.0, 720.0),
    (839.0, 839.0),
  ]) {
    screenTest('content is $cap dp wide at $width dp', (tester) async {
      await pump(tester, thermostat(), width: width);
      final column = find
          .descendant(of: find.byType(WideCap), matching: find.byType(Column))
          .first;
      expect(tester.getSize(column).width, cap);
      expect(tester.getCenter(column).dx, width / 2);
    });
  }

  screenTest('shows current and target temperature', (tester) async {
    await pump(tester, thermostat());
    expect(find.text('Bedroom'), findsOneWidget);
    expect(find.text('Current 19.5 °C'), findsOneWidget);
    expect(find.text('Target 21.0 °C'), findsOneWidget);
  });

  screenTest('shows a dash for a null current temperature', (tester) async {
    await pump(tester, thermostat(temperature: null));
    expect(find.text('Current —'), findsOneWidget);
  });

  screenTest('stepper moves by 0.1 within the range', (tester) async {
    await pump(tester, thermostat(target: 24.9));
    await tester.tap(plus);
    await tester.pump();
    expect(find.text('Target 25.0 °C'), findsOneWidget);
    expect(find.byKey(const Key('target-up')), findsOneWidget);
    expect(tester.widget<IconButton>(plus).onPressed, isNull);
    await tester.tap(minus);
    await tester.pump();
    expect(find.text('Target 24.9 °C'), findsOneWidget);
  });

  screenTest('stepper stops at the range minimum', (tester) async {
    await pump(tester, thermostat(target: 10.0));
    expect(tester.widget<IconButton>(minus).onPressed, isNull);
  });

  screenTest('stepper uses 5 to 30 °C without a range', (tester) async {
    await pump(tester, thermostat(target: 5.0, range: null));
    expect(tester.widget<IconButton>(minus).onPressed, isNull);
    for (var i = 0; i < 250; i++) {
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
    expect(find.byType(AlertDialog), findsNothing);
    final sent = repo.executed.single;
    expect(sent.$1, 7);
    expect((sent.$2 as SetTemperature).celsius, 21.1);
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

  screenTest('NotReachable shows the controller banner', (tester) async {
    await pump(tester, thermostat());
    expect(find.byKey(const Key('error-banner')), findsNothing);
    repo.statesFailure = const NotReachable('down');
    await controller.poll.refreshNow();
    await tester.pump();
    expect(find.byKey(const Key('error-banner')), findsOneWidget);
    expect(find.text(controller.banner!), findsOneWidget);
    expect(find.text('Current 19.5 °C'), findsOneWidget);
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

  screenTest('confirm goes through SetThermostatTemperature', (tester) async {
    final spy = SpySetTemperature(repo);
    await pump(tester, thermostat(), setTemperature: spy);
    await tester.tap(plus);
    await tester.pump();
    await tester.tap(confirm);
    await tester.pump();
    expect(spy.calls, [(7, 21.1)]);
    expect(repo.executed, isEmpty);
  });

  screenTest('a reported target on the 0.1 grid shows as is', (tester) async {
    await pump(tester, thermostat(target: 21.3));
    expect(find.text('Target 21.3 °C'), findsOneWidget);
    expect(tester.widget<FilledButton>(confirm).onPressed, isNull);
  });

  screenTest('a reported target off the 0.1 grid rounds and enables confirm', (
    tester,
  ) async {
    await pump(tester, thermostat(target: 21.37));
    expect(find.text('Target 21.4 °C'), findsOneWidget);
    expect(tester.widget<FilledButton>(confirm).onPressed, isNotNull);
  });

  screenTest('a start beyond the range snaps inside it', (tester) async {
    await pump(tester, thermostat(target: 24.8, range: (min: 10.0, max: 24.8)));
    expect(find.text('Target 24.8 °C'), findsOneWidget);
    expect(tester.widget<IconButton>(plus).onPressed, isNull);
  });

  screenTest('the last step clamps to an off-grid maximum', (tester) async {
    await pump(tester, thermostat(target: 24.7, range: (min: 10.0, max: 24.8)));
    await tester.tap(plus);
    await tester.pump();
    expect(find.text('Target 24.8 °C'), findsOneWidget);
    expect(tester.widget<IconButton>(plus).onPressed, isNull);
  });

  screenTest('the last step clamps to an off-grid minimum', (tester) async {
    await pump(tester, thermostat(target: 10.3, range: (min: 10.2, max: 25.0)));
    await tester.tap(minus);
    await tester.pump();
    expect(find.text('Target 10.2 °C'), findsOneWidget);
    expect(tester.widget<IconButton>(minus).onPressed, isNull);
  });

  screenTest('a changed remote target replaces the chosen value', (
    tester,
  ) async {
    await pump(tester, thermostat());
    await tester.tap(plus);
    await tester.pump();
    expect(find.text('Target 21.1 °C'), findsOneWidget);
    repo.channels = [thermostat(target: 18.0)];
    await tester.pump(const Duration(seconds: 10));
    await tester.pump();
    expect(find.text('Target 18.0 °C'), findsOneWidget);
  });

  screenTest('confirm is enabled only when the value differs', (tester) async {
    await pump(tester, thermostat());
    expect(tester.widget<FilledButton>(confirm).onPressed, isNull);
    await tester.tap(plus);
    await tester.pump();
    expect(tester.widget<FilledButton>(confirm).onPressed, isNotNull);
    await tester.tap(minus);
    await tester.pump();
    expect(tester.widget<FilledButton>(confirm).onPressed, isNull);
  });

  final dial = find.byType(TemperatureDial);
  final card = find.byKey(const Key('thermostat-card'));

  screenTest('tapping the dial sets the target; confirm sends it once', (
    tester,
  ) async {
    await pump(tester, thermostat());
    // Right of the centre is 22.5 °C on a 10-25 °C range.
    await tester.tapAt(tester.getCenter(dial) + const Offset(80, 0));
    await tester.pump();
    expect(find.text('Target 22.5 °C'), findsOneWidget);
    expect(repo.executed, isEmpty);
    await tester.tap(confirm);
    await tester.pump();
    expect((repo.executed.single.$2 as SetTemperature).celsius, 22.5);
  });

  screenTest('the dial gets a 5 to 30 °C range without temperatureRange', (
    tester,
  ) async {
    await pump(tester, thermostat(range: null));
    final range = tester.widget<TemperatureDial>(dial).range;
    expect((range.min, range.max), (5.0, 30.0));
  });

  screenTest('the card is tinted by the measured temperature', (tester) async {
    await pump(tester, thermostat(temperature: 26.0));
    final scheme = Theme.of(tester.element(card)).colorScheme;
    expect(tester.widget<Card>(card).color, tintedSurface(scheme, 26.0));
  });

  screenTest('an offline card uses the offline style, with the line below the '
      'dial', (tester) async {
    await pump(tester, thermostat(online: false));
    final scheme = Theme.of(tester.element(card)).colorScheme;
    expect(tester.widget<Card>(card).color, scheme.surfaceContainerLowest);
    expect(
      tester.getTopLeft(find.text('offline')).dy,
      greaterThanOrEqualTo(tester.getBottomLeft(dial).dy),
    );
    expect(tester.widget<TemperatureDial>(dial).enabled, isFalse);
  });

  final onOff = find.byKey(const Key('thermostat-switch'));
  final modeSelector = find.byKey(const Key('thermostat-mode'));
  bool? switchValue(WidgetTester t) => t.widget<Switch>(onOff).value;
  String stateLine(WidgetTester t) =>
      t.widget<Text>(find.byKey(const Key('thermostat-state'))).data!;
  bool selectorEnabled(WidgetTester t) =>
      t.widget<SegmentedButton<bool>>(modeSelector).onSelectionChanged != null;

  screenTest('shows the state line', (tester) async {
    await pump(tester, thermostat());
    expect(stateLine(tester), 'Manual');
  });

  screenTest('the state line adds the word while online', (tester) async {
    await pump(tester, thermostat(heating: true));
    expect(stateLine(tester), 'Manual · heating');
  });

  screenTest('the state line has no word while offline', (tester) async {
    await pump(tester, thermostat(heating: true, online: false));
    expect(stateLine(tester), 'Manual');
  });

  screenTest('the state line says schedule with a temporary change', (
    tester,
  ) async {
    await pump(
      tester,
      thermostat(scheduleRunning: true, temporaryChange: true),
    );
    expect(stateLine(tester), 'Schedule, temporary change');
  });

  screenTest('the switch sends TurnOff and then TurnOn, with pending', (
    tester,
  ) async {
    await pump(tester, thermostat());
    expect(switchValue(tester), isTrue);
    await tester.tap(onOff);
    await tester.pump();
    expect(repo.executed.single.$2, isA<TurnOff>());
    expect(find.text('pending'), findsOneWidget);
    repo.executed.clear();
    repo.channels = [thermostat(mode: ThermostatMode.off)];
    await tester.pump(const Duration(seconds: 10));
    await tester.pump();
    expect(switchValue(tester), isFalse);
    expect(stateLine(tester), 'Off');
    await tester.tap(onOff);
    await tester.pump();
    expect(repo.executed.single.$2, isA<TurnOn>());
  });

  screenTest('the switch and selector are absent without their actions', (
    tester,
  ) async {
    await pump(tester, thermostat(actions: {ActionKind.setTemperature}));
    expect(onOff, findsNothing);
    expect(modeSelector, findsNothing);
  });

  screenTest('the switch is disabled offline', (tester) async {
    await pump(tester, thermostat(online: false));
    expect(tester.widget<Switch>(onOff).onChanged, isNull);
  });

  screenTest('the selector shows the reported choice and sends the other', (
    tester,
  ) async {
    await pump(tester, thermostat());
    expect(find.text('Schedule'), findsOneWidget);
    expect(find.text('Manual'), findsWidgets);
    expect(tester.widget<SegmentedButton<bool>>(modeSelector).selected, {
      false,
    });
    await tester.tap(
      find.descendant(of: modeSelector, matching: find.text('Schedule')),
    );
    await tester.pump();
    expect(repo.executed.single.$2, isA<SwitchToProgram>());
    expect(find.text('pending'), findsOneWidget);
  });

  screenTest('the selector sends SwitchToManual from schedule', (tester) async {
    await pump(tester, thermostat(scheduleRunning: true));
    expect(tester.widget<SegmentedButton<bool>>(modeSelector).selected, {true});
    await tester.tap(
      find.descendant(of: modeSelector, matching: find.text('Manual')),
    );
    await tester.pump();
    expect(repo.executed.single.$2, isA<SwitchToManual>());
  });

  screenTest('tapping the selected segment sends nothing', (tester) async {
    await pump(tester, thermostat());
    await tester.tap(
      find.descendant(of: modeSelector, matching: find.text('Manual')),
    );
    await tester.pump();
    expect(tester.takeException(), isNull);
    expect(repo.executed, isEmpty);
  });

  screenTest('the selector is enabled when online, on and known', (
    tester,
  ) async {
    await pump(tester, thermostat());
    expect(selectorEnabled(tester), isTrue);
  });

  final disabledSelector = {
    'offline': thermostat(online: false),
    'off': thermostat(mode: ThermostatMode.off),
    'unknown mode': thermostat(mode: null),
    'unknown schedule': thermostat(scheduleRunning: null),
  };
  for (final e in disabledSelector.entries) {
    screenTest('the selector is disabled: ${e.key}', (tester) async {
      await pump(tester, e.value);
      expect(selectorEnabled(tester), isFalse);
    });
  }

  final offChannels = {
    'off': thermostat(mode: ThermostatMode.off),
    'not set': thermostat(mode: ThermostatMode.notSet),
    'unknown mode': thermostat(mode: null),
  };
  for (final e in offChannels.entries) {
    screenTest('the target controls are disabled: ${e.key}', (tester) async {
      await pump(tester, e.value);
      expect(tester.widget<IconButton>(plus).onPressed, isNull);
      expect(tester.widget<IconButton>(minus).onPressed, isNull);
      expect(tester.widget<FilledButton>(confirm).onPressed, isNull);
      expect(tester.widget<TemperatureDial>(dial).enabled, isFalse);
    });
  }

  screenTest('in schedule mode the dial still sends SetTemperature', (
    tester,
  ) async {
    await pump(tester, thermostat(scheduleRunning: true));
    await tester.tap(plus);
    await tester.pump();
    await tester.tap(confirm);
    await tester.pump();
    expect((repo.executed.single.$2 as SetTemperature).celsius, 21.1);
  });

  screenTest('an action error shows for the switch', (tester) async {
    await pump(tester, thermostat());
    repo.executeFailure = const ActionRejected('no');
    await tester.tap(onOff);
    await tester.pump();
    await tester.pump();
    expect(find.text('no'), findsOneWidget);
    expect(find.text('pending'), findsNothing);
  });

  testWidgets('polling stays at 10 s across push and pop', (tester) async {
    repo.channels = [thermostat()];
    final observer = RouteObserver<ModalRoute<void>>();
    controller = ChannelListController(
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
    await tester.pumpWidget(
      MaterialApp(
        navigatorObservers: [observer],
        home: Builder(
          builder: (context) => ChannelListScreen(
            controller: controller,
            routeObserver: observer,
            onOpenMeter: (_) {},
            onOpenThermostat: (c) => Navigator.push(
              context,
              MaterialPageRoute<void>(
                builder: (_) =>
                    ThermostatScreen(controller: controller, channelId: c.id),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pump();
    // The first poll loads the list; states are refreshed every 10 s after.
    expect(repo.stateCalls, 0);
    await tester.pump(const Duration(seconds: 10));
    expect(repo.stateCalls, 1);
    await tester.pump(const Duration(seconds: 10));
    expect(repo.stateCalls, 2);

    await tester.tap(find.text('Bedroom'));
    await tester.pumpAndSettle(const Duration(milliseconds: 100));
    final atPush = repo.stateCalls;
    await tester.pump(const Duration(seconds: 10));
    expect(repo.stateCalls, atPush + 1);
    await tester.pump(const Duration(seconds: 10));
    expect(repo.stateCalls, atPush + 2);

    tester.state<NavigatorState>(find.byType(Navigator)).pop();
    await tester.pumpAndSettle(const Duration(milliseconds: 100));
    final atPop = repo.stateCalls;
    expect(atPop, greaterThan(atPush + 2)); // immediate refresh on return
    await tester.pump(const Duration(seconds: 10));
    expect(repo.stateCalls, atPop + 1);
    await tester.pump(const Duration(seconds: 10));
    expect(repo.stateCalls, atPop + 2);

    await tester.pumpWidget(const SizedBox());
    controller.dispose();
    tracker.dispose();
  });

  group('heat/cool thermostat', () {
    final targets = find.byKey(const Key('targets-confirm'));
    Finder k(String key) => find.byKey(Key(key));
    bool enabled(WidgetTester t, String key) =>
        t.widget<IconButton>(k(key)).onPressed != null;

    screenTest('state line ends in the mode and the controls show', (
      tester,
    ) async {
      await pump(tester, heatCool());
      expect(find.text('Manual, heat and cool'), findsOneWidget);
      expect(k('thermostat-switch'), findsOneWidget);
      expect(k('thermostat-mode'), findsOneWidget);
      expect(find.byType(TemperatureDial), findsNothing);
      expect(find.text('Heat 20.0 °C'), findsOneWidget);
      expect(find.text('Cool 24.0 °C'), findsOneWidget);
    });

    screenTest('heat mode shows only the heat row', (tester) async {
      await pump(tester, heatCool(mode: ThermostatMode.heat));
      expect(find.text('Manual, heat'), findsOneWidget);
      expect(k('heat-up'), findsOneWidget);
      expect(k('cool-up'), findsNothing);
    });

    screenTest('cool mode shows only the cool row', (tester) async {
      await pump(tester, heatCool(mode: ThermostatMode.cool));
      expect(find.text('Manual, cool'), findsOneWidget);
      expect(k('heat-up'), findsNothing);
      expect(k('cool-up'), findsOneWidget);
    });

    screenTest('off shows both rows disabled', (tester) async {
      await pump(tester, heatCool(mode: ThermostatMode.off));
      expect(k('heat-up'), findsOneWidget);
      expect(k('cool-up'), findsOneWidget);
      expect(enabled(tester, 'heat-up'), isFalse);
      expect(enabled(tester, 'cool-down'), isFalse);
      expect(tester.widget<FilledButton>(targets).onPressed, isNull);
    });

    screenTest('an unknown mode shows both rows disabled', (tester) async {
      await pump(tester, heatCool(mode: null));
      expect(k('heat-up'), findsOneWidget);
      expect(k('cool-up'), findsOneWidget);
      expect(enabled(tester, 'heat-up'), isFalse);
      expect(tester.widget<FilledButton>(targets).onPressed, isNull);
    });

    screenTest('rows step by 0.1 within the range', (tester) async {
      await pump(tester, heatCool(heat: 10.0, cool: 25.0));
      expect(enabled(tester, 'heat-down'), isFalse);
      expect(enabled(tester, 'cool-up'), isFalse);
      await tester.tap(k('heat-up'));
      await tester.tap(k('cool-down'));
      await tester.pump();
      expect(find.text('Heat 10.1 °C'), findsOneWidget);
      expect(find.text('Cool 24.9 °C'), findsOneWidget);
    });

    screenTest('a null target shows no target set and cannot step', (
      tester,
    ) async {
      await pump(tester, heatCool(heat: null));
      expect(find.text('Heat: no target set'), findsOneWidget);
      expect(enabled(tester, 'heat-up'), isFalse);
      expect(enabled(tester, 'heat-down'), isFalse);
      expect(enabled(tester, 'cool-up'), isTrue);
    });

    screenTest('confirm sends only the changed value', (tester) async {
      await pump(tester, heatCool());
      expect(tester.widget<FilledButton>(targets).onPressed, isNull);
      await tester.tap(k('cool-up'));
      await tester.pump();
      await tester.tap(targets);
      await tester.pump();
      final sent = repo.executed.single.$2 as SetTemperatures;
      expect(sent.heat, isNull);
      expect(sent.cool, 24.1);
      expect(tracker.statusOf(8), PendingStatus.pending);
    });

    screenTest('confirm sends both when both changed', (tester) async {
      await pump(tester, heatCool());
      await tester.tap(k('heat-down'));
      await tester.tap(k('cool-up'));
      await tester.pump();
      await tester.tap(targets);
      await tester.pump();
      final sent = repo.executed.single.$2 as SetTemperatures;
      expect(sent.heat, 19.9);
      expect(sent.cool, 24.1);
    });

    screenTest('confirm is disabled while offline', (tester) async {
      await pump(tester, heatCool(online: false));
      expect(enabled(tester, 'heat-up'), isFalse);
      expect(tester.widget<FilledButton>(targets).onPressed, isNull);
    });

    screenTest('heat too close to cool blocks confirm and says why', (
      tester,
    ) async {
      await pump(tester, heatCool(heat: 20.0, cool: 23.0, offset: 2.0));
      expect(find.textContaining('Heat must be at least'), findsNothing);
      await tester.tap(k('heat-up'));
      await tester.pump();
      expect(find.text('Heat 20.1 °C'), findsOneWidget);
      for (var i = 0; i < 9; i++) {
        await tester.tap(k('heat-up'));
        await tester.pump();
      }
      expect(find.text('Heat 21.0 °C'), findsOneWidget);
      expect(
        find.text('Heat must be at least 2.0 °C below cool'),
        findsNothing,
      );
      await tester.tap(k('heat-up'));
      await tester.pump();
      expect(
        find.text('Heat must be at least 2.0 °C below cool'),
        findsOneWidget,
      );
      expect(tester.widget<FilledButton>(targets).onPressed, isNull);
    });

    screenTest('the gap rule treats a missing offset as 0', (tester) async {
      await pump(tester, heatCool(heat: 23.0, cool: 23.0));
      await tester.tap(k('heat-up'));
      await tester.pump();
      expect(find.textContaining('Heat must be at least 0.0'), findsOneWidget);
      expect(tester.widget<FilledButton>(targets).onPressed, isNull);
    });

    screenTest('the gap rule does not apply with one row', (tester) async {
      await pump(
        tester,
        heatCool(heat: 24.0, cool: 20.0, mode: ThermostatMode.heat),
      );
      await tester.tap(k('heat-up'));
      await tester.pump();
      expect(find.textContaining('Heat must be at least'), findsNothing);
      expect(tester.widget<FilledButton>(targets).onPressed, isNotNull);
    });

    screenTest('a new reported target resets its row only', (tester) async {
      await pump(tester, heatCool());
      await tester.tap(k('heat-up'));
      await tester.tap(k('cool-up'));
      await tester.pump();
      repo.channels = [heatCool(heat: 20.0, cool: 22.0)];
      await controller.poll.refreshNow();
      await tester.pump();
      expect(find.text('Heat 20.1 °C'), findsOneWidget);
      expect(find.text('Cool 22.0 °C'), findsOneWidget);
    });
  });

  final scheduleButton = find.byKey(const Key('thermostat-schedule'));

  screenTest('no Schedule button without a schedule', (tester) async {
    await pump(tester, thermostat());
    expect(scheduleButton, findsNothing);
  });

  screenTest('the Schedule button opens the schedule screen', (tester) async {
    await pump(
      tester,
      thermostat(
        schedule: WeeklySchedule(
          quarters: List.filled(672, 0),
          programs: const {},
        ),
      ),
    );
    await tester.tap(scheduleButton);
    await tester.pumpAndSettle();
    expect(find.byType(ScheduleScreen), findsOneWidget);
  });
}
