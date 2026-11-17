import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ostoja_mobile/domain/entities/channel.dart';
import 'package:ostoja_mobile/domain/entities/channel_action.dart';
import 'package:ostoja_mobile/domain/entities/channel_function.dart';
import 'package:ostoja_mobile/domain/entities/channel_state.dart';
import 'package:ostoja_mobile/domain/entities/location.dart';
import 'package:ostoja_mobile/domain/errors/errors.dart';
import 'package:ostoja_mobile/domain/repositories/channel_repository.dart';
import 'package:ostoja_mobile/domain/entities/user_icon.dart';
import 'package:ostoja_mobile/domain/repositories/user_icon_repository.dart';
import 'package:ostoja_mobile/entry/flutter/channels/channel_list_controller.dart';
import 'package:ostoja_mobile/entry/flutter/channels/channel_list_screen.dart';
import 'package:ostoja_mobile/entry/flutter/pending_tracker.dart';
import 'package:ostoja_mobile/use_cases/execute_channel_action.dart';
import 'package:ostoja_mobile/use_cases/list_channels.dart';
import 'package:ostoja_mobile/use_cases/load_user_icons.dart';
import 'package:ostoja_mobile/use_cases/refresh_channel_states.dart';
import 'package:ostoja_mobile/use_cases/set_thermostat_temperature.dart';

const home = Location(id: 1, caption: 'Home');
const garage = Location(id: 2, caption: 'Garage');

Channel ch(
  int id,
  String caption,
  ChannelFunction f, {
  Location location = home,
  ChannelState? state,
  bool online = true,
}) => Channel(
  id: id,
  caption: caption,
  location: location,
  function: f,
  state: state ?? _emptyState(f),
  online: online,
);

ChannelState _emptyState(ChannelFunction f) => switch (f) {
  ChannelFunction.thermostat => const ThermostatState(),
  ChannelFunction.rollerShutter => const ShutterState(),
  ChannelFunction.thermometer => const ClimateState(),
  ChannelFunction.unsupported => const UnsupportedState(),
  _ => const SwitchState(),
};

class FakeRepo implements ChannelRepository, UserIconRepository {
  @override
  Future<Map<int, UserIcon>> userIcons(Set<int> ids) async => {};

  List<Channel> channels = [];
  Object? listFailure;
  Object? statesFailure;
  Object? executeFailure;
  int stateCalls = 0;
  final stateGates = <Future<void>>[];
  final executed = <(int, ChannelAction)>[];

  @override
  Future<List<Channel>> listChannels() async {
    if (listFailure != null) throw listFailure!;
    return channels;
  }

  @override
  Future<Map<int, ({ChannelState state, bool online})>> channelStates(
    Map<int, ChannelFunction> functions,
  ) async {
    stateCalls++;
    if (stateGates.isNotEmpty) await stateGates.removeAt(0);
    if (statesFailure != null) throw statesFailure!;
    return {for (final c in channels) c.id: (state: c.state, online: c.online)};
  }

  @override
  Future<void> execute(int channelId, ChannelAction action) async {
    if (executeFailure != null) throw executeFailure!;
    executed.add((channelId, action));
  }
}

void main() {
  late FakeRepo repo;
  late PendingTracker tracker;
  late ChannelListController controller;
  late List<String> unauthorized;
  late List<Channel> opened;

  Future<void> pump(WidgetTester tester, List<Channel> channels) async {
    repo.channels = channels;
    controller = ChannelListController(
      listChannels: ListChannels(repo),
      refreshStates: RefreshChannelStates(repo),
      loadUserIcons: LoadUserIcons(repo),
      executeAction: ExecuteChannelAction(repo),
      setTemperature: SetThermostatTemperature(repo),
      tracker: tracker,
      onUnauthorized: unauthorized.add,
    );
    await tester.pumpWidget(
      MaterialApp(
        home: ChannelListScreen(
          controller: controller,
          onOpenThermostat: opened.add,
        ),
      ),
    );
    await tester.pump();
  }

  setUp(() {
    repo = FakeRepo();
    tracker = PendingTracker();
    unauthorized = [];
    opened = [];
  });

  // Disposes before the test ends: pending poll timers fail the test otherwise.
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

  screenTest('groups channels by location', (tester) async {
    await pump(tester, [
      ch(1, 'Lamp', ChannelFunction.lightSwitch),
      ch(2, 'Door', ChannelFunction.powerSwitch, location: garage),
      ch(3, 'Plug', ChannelFunction.powerSwitch),
    ]);
    expect(find.text('Home'), findsOneWidget);
    expect(find.text('Garage'), findsOneWidget);
    final y = tester.getTopLeft;
    expect(y(find.text('Lamp')).dy, lessThan(y(find.text('Plug')).dy));
    expect(y(find.text('Plug')).dy, lessThan(y(find.text('Garage')).dy));
    expect(y(find.text('Garage')).dy, lessThan(y(find.text('Door')).dy));
  });

  screenTest('unsupported function is listed with a label', (tester) async {
    await pump(tester, [ch(1, 'Gate', ChannelFunction.unsupported)]);
    expect(find.text('Gate'), findsOneWidget);
    expect(find.text('unsupported in this version'), findsOneWidget);
  });

  screenTest('read-only tiles show values and no control', (tester) async {
    await pump(tester, [
      ch(
        1,
        'Temp',
        ChannelFunction.thermometer,
        state: const ClimateState(temperature: 21.5),
      ),
      ch(
        2,
        'Pump',
        ChannelFunction.pumpSwitch,
        state: const SwitchState(on: true),
      ),
      ch(3, 'Source', ChannelFunction.heatOrColdSourceSwitch),
    ]);
    expect(find.textContaining('21.5'), findsOneWidget);
    expect(find.text('on'), findsOneWidget);
    expect(find.text('unknown'), findsOneWidget);
    expect(find.byType(Switch), findsNothing);
  });

  screenTest('switch toggle executes the action and refreshes', (tester) async {
    await pump(tester, [
      ch(
        1,
        'Lamp',
        ChannelFunction.lightSwitch,
        state: const SwitchState(on: false),
      ),
    ]);
    final before = repo.stateCalls;
    await tester.tap(find.byType(Switch));
    await tester.pump();
    await tester.pump();
    expect(repo.executed.single.$1, 1);
    expect(repo.executed.single.$2, isA<TurnOn>());
    expect(repo.stateCalls, greaterThan(before));
    expect(find.text('pending'), findsOneWidget);
  });

  screenTest('shutter buttons reveal, shut and stop', (tester) async {
    await pump(tester, [ch(1, 'Blind', ChannelFunction.rollerShutter)]);
    for (final label in ['Reveal', 'Shut', 'Stop']) {
      await tester.tap(find.text(label));
      await tester.pump();
    }
    expect(repo.executed.map((e) => e.$2).toList(), [
      isA<Reveal>(),
      isA<Shut>(),
      isA<Stop>(),
    ]);
  });

  screenTest('thermostat tile shows current and target and opens detail', (
    tester,
  ) async {
    final t = ch(
      1,
      'Heat',
      ChannelFunction.thermostat,
      state: const ThermostatState(temperature: 20.5, targetTemperature: 22),
    );
    await pump(tester, [t]);
    expect(find.textContaining('20.5'), findsOneWidget);
    expect(find.textContaining('22.0'), findsOneWidget);
    await tester.tap(find.text('Heat'));
    expect(opened.single.id, 1);
  });

  screenTest('thermostat without a target shows no target set', (tester) async {
    await pump(tester, [
      ch(
        1,
        'Heat',
        ChannelFunction.thermostat,
        state: const ThermostatState(temperature: 20.5),
      ),
    ]);
    expect(find.textContaining('no target set'), findsOneWidget);
  });

  screenTest('offline channel is greyed with disabled controls', (
    tester,
  ) async {
    await pump(tester, [
      ch(
        1,
        'Lamp',
        ChannelFunction.lightSwitch,
        online: false,
        state: const SwitchState(on: true),
      ),
      ch(2, 'Blind', ChannelFunction.rollerShutter, online: false),
    ]);
    expect(find.textContaining('offline'), findsNWidgets(2));
    expect(tester.widget<Switch>(find.byType(Switch)).onChanged, isNull);
    expect(
      tester
          .widget<TextButton>(find.widgetWithText(TextButton, 'Stop'))
          .onPressed,
      isNull,
    );
    expect(find.byType(Opacity), findsWidgets);
  });

  screenTest('NotReachable shows a banner and keeps the last state', (
    tester,
  ) async {
    await pump(tester, [ch(1, 'Lamp', ChannelFunction.lightSwitch)]);
    repo.statesFailure = const NotReachable('down');
    await controller.poll.refreshNow();
    await tester.pump();
    expect(find.byKey(const Key('error-banner')), findsOneWidget);
    expect(find.text('Lamp'), findsOneWidget);
  });

  screenTest('ServerError shows a banner, cleared on success', (tester) async {
    await pump(tester, [ch(1, 'Lamp', ChannelFunction.lightSwitch)]);
    repo.statesFailure = const ServerError('500');
    await controller.poll.refreshNow();
    await tester.pump();
    expect(find.byKey(const Key('error-banner')), findsOneWidget);
    repo.statesFailure = null;
    await controller.poll.refreshNow();
    await tester.pump();
    expect(find.byKey(const Key('error-banner')), findsNothing);
  });

  screenTest('a first load that fails with ServerError shows the banner', (
    tester,
  ) async {
    repo.listFailure = const ServerError('bad body');
    await pump(tester, []);
    await tester.pump();
    expect(find.byKey(const Key('error-banner')), findsOneWidget);
    expect(find.byType(CircularProgressIndicator), findsNothing);
  });

  screenTest('ActionRejected shows on the control', (tester) async {
    await pump(tester, [ch(1, 'Lamp', ChannelFunction.lightSwitch)]);
    repo.executeFailure = const ActionRejected('Not allowed');
    await tester.tap(find.byType(Switch));
    await tester.pump();
    await tester.pump();
    expect(find.text('Not allowed'), findsOneWidget);
    expect(find.byKey(const Key('error-banner')), findsNothing);
  });

  screenTest('Unauthorized navigates to sign-in with the reason', (
    tester,
  ) async {
    repo.listFailure = const Unauthorized('Token revoked');
    await pump(tester, []);
    expect(unauthorized, ['Token revoked']);
  });

  screenTest('Unauthorized on an action navigates to sign-in', (tester) async {
    await pump(tester, [ch(1, 'Lamp', ChannelFunction.lightSwitch)]);
    repo.executeFailure = const Unauthorized('Expired');
    await tester.tap(find.byType(Switch));
    await tester.pump();
    expect(unauthorized, ['Expired']);
  });

  screenTest('a poll in flight before a shutter action does not clear it', (
    tester,
  ) async {
    await pump(tester, [ch(1, 'Blind', ChannelFunction.rollerShutter)]);
    final stale = Completer<void>();
    final followUp = Completer<void>();
    repo.stateGates.addAll([stale.future, followUp.future]);
    unawaited(controller.poll.refreshNow());
    await tester.tap(find.text('Shut'));
    await tester.pump();
    stale.complete();
    await tester.pump();
    expect(find.text('pending'), findsOneWidget);
    followUp.complete();
    await tester.pump();
    expect(find.text('pending'), findsNothing);
  });

  screenTest('a tile says not confirmed after 30 s without a match', (
    tester,
  ) async {
    await pump(tester, [ch(1, 'Lamp', ChannelFunction.lightSwitch)]);
    await tester.tap(find.byType(Switch));
    await tester.pump();
    await tester.pump(PendingTracker.timeout);
    expect(find.text('Not confirmed by the device'), findsOneWidget);
    expect(find.text('pending'), findsNothing);
  });

  screenTest('Unauthorized on a poll stops polling and reports once', (
    tester,
  ) async {
    await pump(tester, [ch(1, 'Lamp', ChannelFunction.lightSwitch)]);
    repo.statesFailure = const Unauthorized('Revoked');
    await controller.poll.refreshNow();
    await tester.pump();
    final calls = repo.stateCalls;
    await tester.pump(const Duration(seconds: 70));
    expect(unauthorized, ['Revoked']);
    expect(repo.stateCalls, calls);
  });
}
