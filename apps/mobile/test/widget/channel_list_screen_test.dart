import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ostoja_mobile/domain/entities/action_kind.dart';
import 'package:ostoja_mobile/domain/entities/channel.dart';
import 'package:ostoja_mobile/domain/entities/channel_action.dart';
import 'package:ostoja_mobile/domain/entities/channel_function.dart';
import 'package:ostoja_mobile/domain/entities/channel_state.dart';
import 'package:ostoja_mobile/domain/entities/weekly_schedule.dart';
import 'package:ostoja_mobile/entry/flutter/channel_texts.dart';
import 'package:ostoja_mobile/entry/flutter/icons/channel_icon.dart';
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
import 'package:ostoja_mobile/use_cases/rename_channel.dart';
import 'package:ostoja_mobile/use_cases/save_schedule.dart';
import 'package:ostoja_mobile/use_cases/set_thermostat_temperature.dart';

import '../support/channel_actions.dart';

final _png = base64Decode(
  'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mNkYPhfDwAChwGA60e6kgAAAABJRU5ErkJggg==',
);

const home = Location(id: 1, caption: 'Home');
const garage = Location(id: 2, caption: 'Garage');

Channel ch(
  int id,
  String caption,
  ChannelFunction f, {
  Location location = home,
  ChannelState? state,
  bool online = true,
  int? userIconId,
  Set<ActionKind>? actions,
}) => Channel(
  id: id,
  caption: caption,
  location: location,
  function: f,
  state: state ?? _emptyState(f),
  online: online,
  actions: actions ?? actionsFor(f),
  userIconId: userIconId,
);

ChannelState _emptyState(ChannelFunction f) => switch (f) {
  ChannelFunction.thermostat => const ThermostatState(),
  ChannelFunction.rollerShutter ||
  ChannelFunction.rollerGarageDoor => const ShutterState(),
  ChannelFunction.thermometer => const ClimateState(),
  ChannelFunction.unsupported => const UnsupportedState(),
  _ => const SwitchState(),
};

class FakeRepo implements ChannelRepository, UserIconRepository {
  @override
  Future<Map<int, UserIcon>> userIcons(Set<int> ids) async => icons;

  Map<int, UserIcon> icons = {};

  List<Channel> channels = [];
  Object? listFailure;
  Object? statesFailure;
  Object? executeFailure;
  Object? renameFailure;
  final renamed = <(int, String)>[];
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
  Future<void> rename(int channelId, String caption) async {
    if (renameFailure != null) throw renameFailure!;
    renamed.add((channelId, caption));
  }

  @override
  Future<void> saveSchedule(int channelId, WeeklySchedule schedule) async =>
      throw UnimplementedError();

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
  late List<Channel> openedMeters;
  late List<Channel> openedHistory;
  late List<Channel> openedCovers;
  late List<Channel> openedLights;

  Future<void> pump(
    WidgetTester tester,
    List<Channel> channels, {
    double width = 800,
  }) async {
    repo.channels = channels;
    // Tall enough that the lazy list builds every tile.
    tester.view.physicalSize = Size(width, 4000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    controller = ChannelListController(
      listChannels: ListChannels(repo),
      refreshStates: RefreshChannelStates(repo),
      loadUserIcons: LoadUserIcons(repo),
      executeAction: ExecuteChannelAction(repo),
      setTemperature: SetThermostatTemperature(repo),
      renameChannel: RenameChannel(repo),
      saveSchedule: SaveSchedule(repo),
      tracker: tracker,
      onUnauthorized: unauthorized.add,
    );
    await tester.pumpWidget(
      MaterialApp(
        home: ChannelListScreen(
          controller: controller,
          onOpenThermostat: opened.add,
          onOpenMeter: openedMeters.add,
          onOpenHistory: openedHistory.add,
          onOpenCover: openedCovers.add,
          onOpenLight: openedLights.add,
        ),
      ),
    );
    await tester.pump();
  }

  Finder inCard(int id, Finder f) =>
      find.descendant(of: find.byKey(Key('channel-card-$id')), matching: f);

  setUp(() {
    repo = FakeRepo();
    tracker = PendingTracker();
    unauthorized = [];
    opened = [];
    openedMeters = [];
    openedHistory = [];
    openedCovers = [];
    openedLights = [];
  });

  // Disposes before the test ends: pending poll timers fail the test otherwise.
  void screenTest(
    String name,
    Future<void> Function(WidgetTester tester) body,
  ) {
    testWidgets(name, (tester) async {
      final semantics = tester.ensureSemantics();
      await body(tester);
      semantics.dispose();
      await tester.pumpWidget(const SizedBox());
      controller.dispose();
      tracker.dispose();
    });
  }

  screenTest('long press on an offline card opens the rename sheet', (
    tester,
  ) async {
    await pump(tester, [
      ch(1, 'Lamp', ChannelFunction.powerSwitch, online: false),
    ]);
    await tester.longPress(find.text('Lamp'));
    await tester.pumpAndSettle();
    expect(find.text('Rename'), findsOneWidget);
  });

  screenTest('renaming from the sheet saves and closes the dialog', (
    tester,
  ) async {
    await pump(tester, [ch(1, 'Lamp', ChannelFunction.powerSwitch)]);
    await tester.longPress(find.text('Lamp'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Rename'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), '  Desk lamp ');
    await tester.pump();
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();
    expect(repo.renamed, [(1, 'Desk lamp')]);
    expect(find.byType(AlertDialog), findsNothing);
  });

  screenTest('every tile has the built-in icon of its function', (
    tester,
  ) async {
    final functions = [
      ChannelFunction.powerSwitch,
      ChannelFunction.rollerShutter,
      ChannelFunction.thermostat,
      ChannelFunction.thermometer,
      ChannelFunction.humidity,
      ChannelFunction.windSensor,
      ChannelFunction.pressureSensor,
      ChannelFunction.rainSensor,
      ChannelFunction.weightSensor,
      ChannelFunction.depthSensor,
      ChannelFunction.doorSensor,
      ChannelFunction.waterTank,
      ChannelFunction.electricityMeter,
      ChannelFunction.icGasMeter,
      ChannelFunction.icHeatMeter,
      ChannelFunction.icWaterMeter,
      ChannelFunction.unsupported,
    ];
    await pump(tester, [
      for (final (i, f) in functions.indexed) ch(i + 1, 'c$i', f),
    ]);
    final expected = {
      ChannelFunction.powerSwitch: Icons.power_settings_new,
      ChannelFunction.rollerShutter: Icons.blinds,
      ChannelFunction.thermostat: Icons.thermostat,
      ChannelFunction.thermometer: Icons.thermostat,
      ChannelFunction.humidity: Icons.water_drop,
      ChannelFunction.windSensor: Icons.air,
      ChannelFunction.pressureSensor: Icons.speed,
      ChannelFunction.rainSensor: Icons.umbrella,
      ChannelFunction.weightSensor: Icons.scale,
      ChannelFunction.depthSensor: Icons.straighten,
      ChannelFunction.doorSensor: Icons.sensors,
      ChannelFunction.waterTank: Icons.propane_tank,
      ChannelFunction.electricityMeter: Icons.bolt,
      ChannelFunction.icGasMeter: Icons.local_fire_department,
      ChannelFunction.icHeatMeter: Icons.local_fire_department,
      ChannelFunction.icWaterMeter: Icons.water,
      ChannelFunction.unsupported: Icons.help_outline,
    };
    for (final (i, f) in functions.indexed) {
      final leading = find.descendant(
        of: find.byKey(Key('channel-card-${i + 1}')),
        matching: find.byIcon(expected[f]!),
      );
      expect(leading, findsWidgets, reason: '$f');
      expect(builtInIcon(f), expected[f]);
    }
    expect(find.byType(ChannelIcon), findsNWidgets(functions.length));
  });

  screenTest('shows a loaded user icon, decoded to fit the tile box', (
    tester,
  ) async {
    repo.icons = {
      7: UserIcon(id: 7, images: [_png]),
    };
    await pump(tester, [
      ch(1, 'Lamp', ChannelFunction.lightSwitch, userIconId: 7),
    ]);
    await tester.pump();
    final image = tester.widget<Image>(
      find.descendant(
        of: find.byType(ChannelIcon),
        matching: find.byType(Image),
      ),
    );
    expect(image.image, isA<ResizeImage>());
    final resized = image.image as ResizeImage;
    expect(resized.policy, ResizeImagePolicy.fit);
    expect(resized.width, ChannelIcon.size);
    expect(resized.height, ChannelIcon.size);
    expect(image.fit, BoxFit.contain);
    expect(find.byIcon(Icons.power_settings_new), findsNothing);
  });

  testWidgets('an undecodable user image falls back to the built-in icon', (
    tester,
  ) async {
    repo.icons = {
      7: UserIcon(
        id: 7,
        images: [
          Uint8List.fromList([1, 2, 3]),
        ],
      ),
    };
    await pump(tester, [
      ch(1, 'Lamp', ChannelFunction.lightSwitch, userIconId: 7),
    ]);
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 200)),
    );
    await tester.pump();
    await tester.pump();
    expect(find.byIcon(Icons.power_settings_new), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
    controller.dispose();
    tracker.dispose();
  });

  screenTest('groups channels by location', (tester) async {
    await pump(tester, [
      ch(1, 'Lamp', ChannelFunction.lightSwitch),
      ch(2, 'Door', ChannelFunction.powerSwitch, location: garage),
      ch(3, 'Plug', ChannelFunction.powerSwitch),
    ]);
    expect(find.text('Home'), findsOneWidget);
    expect(find.text('Garage'), findsOneWidget);
    final y = tester.getTopLeft;
    Finder card(int id) => find.byKey(Key('channel-card-$id'));
    // Section Home: header, then Lamp and Plug side by side; then Garage.
    expect(y(find.text('Home')).dy, lessThan(y(card(1)).dy));
    expect(y(card(1)).dy, y(card(3)).dy);
    expect(y(card(1)).dx, lessThan(y(card(3)).dx));
    expect(y(card(3)).dy, lessThan(y(find.text('Garage')).dy));
    expect(y(find.text('Garage')).dy, lessThan(y(card(2)).dy));
  });

  for (final (width, columns) in [
    (360.0, 2),
    (599.0, 2),
    (600.0, 3),
    (839.0, 3),
    (840.0, 3),
    (900.0, 3),
    (1600.0, 6),
  ]) {
    screenTest('$columns columns at $width dp', (tester) async {
      await pump(tester, [
        for (var i = 1; i <= 6; i++)
          ch(i, 'Lamp$i', ChannelFunction.powerSwitch),
      ], width: width);
      final tops = {
        for (var i = 1; i <= 6; i++)
          tester.getTopLeft(find.byKey(Key('channel-card-$i'))).dy,
      };
      expect(tops.length, 6 ~/ columns);
      expect(
        tester.getTopLeft(find.byKey(const Key('channel-card-1'))).dy,
        tester.getTopLeft(find.byKey(Key('channel-card-$columns'))).dy,
      );
    });
  }

  screenTest('a shutter card takes a row of its own', (tester) async {
    await pump(tester, [
      ch(1, 'Lamp', ChannelFunction.powerSwitch),
      ch(2, 'Blind', ChannelFunction.rollerShutter),
      ch(3, 'Plug', ChannelFunction.powerSwitch),
    ], width: 360);
    final y = tester.getTopLeft;
    final blind = find.byKey(const Key('channel-card-2'));
    expect(
      y(find.byKey(const Key('channel-card-1'))).dy,
      lessThan(y(blind).dy),
    );
    expect(
      y(blind).dy,
      lessThan(y(find.byKey(const Key('channel-card-3'))).dy),
    );
    expect(tester.getSize(blind).width, 360 - 2 * 16);
  });

  screenTest('a shutter card spans the row in a wide window', (tester) async {
    await pump(tester, [
      ch(1, 'Lamp1', ChannelFunction.powerSwitch),
      ch(2, 'Lamp2', ChannelFunction.powerSwitch),
      ch(3, 'Blind', ChannelFunction.rollerShutter),
      ch(4, 'Lamp4', ChannelFunction.powerSwitch),
    ], width: 1600);
    final y = tester.getTopLeft;
    final blind = find.byKey(const Key('channel-card-3'));
    expect(
      y(find.byKey(const Key('channel-card-2'))).dy,
      lessThan(y(blind).dy),
    );
    expect(
      y(blind).dy,
      lessThan(y(find.byKey(const Key('channel-card-4'))).dy),
    );
    expect(tester.getSize(blind).width, 1600 - 2 * 16);
  });

  screenTest('a shutter without stop is row-wide too', (tester) async {
    await pump(tester, [
      ch(
        1,
        'Blind',
        ChannelFunction.rollerShutter,
        actions: {ActionKind.reveal, ActionKind.shut},
      ),
    ], width: 360);
    expect(
      tester.getSize(find.byKey(const Key('channel-card-1'))).width,
      360 - 2 * 16,
    );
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

  screenTest('scalar tiles show value, unit and decimals', (tester) async {
    ScalarState v(double x) => ScalarState(value: x);
    await pump(tester, [
      ch(1, 'Wind', ChannelFunction.windSensor, state: v(3.46)),
      ch(2, 'Press', ChannelFunction.pressureSensor, state: v(1012.4)),
      ch(3, 'Rain', ChannelFunction.rainSensor, state: v(1.234)),
      ch(4, 'Light', ChannelFunction.weightSensor, state: v(1999)),
      ch(5, 'Heavy', ChannelFunction.weightSensor, state: v(2500)),
      ch(6, 'Depth', ChannelFunction.depthSensor, state: v(1.5)),
      ch(7, 'Dist', ChannelFunction.distanceSensor, state: v(0.256)),
      ch(8, 'Empty', ChannelFunction.windSensor, state: const ScalarState()),
    ]);
    for (final t in [
      '3.5 m/s',
      '1012 hPa',
      '1.23 mm',
      '1999 g',
      '2.50 kg',
      '1.50 m',
      '0.26 m',
      '—',
    ]) {
      expect(find.text(t), findsOneWidget, reason: t);
    }
  });

  screenTest('humidity-only shows only humidity', (tester) async {
    await pump(tester, [
      ch(
        1,
        'Hum',
        ChannelFunction.humidity,
        state: const ClimateState(temperature: 20, humidity: 55),
      ),
    ]);
    expect(find.text('55 %'), findsOneWidget);
    expect(find.textContaining('°C'), findsNothing);
  });

  screenTest('binary labels per function for hi true and false', (
    tester,
  ) async {
    const cases = {
      ChannelFunction.doorSensor: ('Closed', 'Open'),
      ChannelFunction.floodSensor: ('Alarm', 'OK'),
      ChannelFunction.noLiquidSensor: ('Alarm', 'OK'),
      ChannelFunction.containerLevelSensor: ('Alarm', 'OK'),
      ChannelFunction.motionSensor: ('Motion', 'No motion'),
      ChannelFunction.mailSensor: ('Mail', 'Empty'),
      ChannelFunction.hotelCardSensor: ('Card in', 'No card'),
      ChannelFunction.alarmArmamentSensor: ('Armed', 'Disarmed'),
      ChannelFunction.binarySensor: ('On', 'Off'),
    };
    for (final hi in [true, false]) {
      var id = 1;
      await pump(tester, [
        for (final e in cases.entries)
          ch(id++, e.key.name, e.key, state: BinaryState(hi: hi)),
      ]);
      for (final e in cases.entries) {
        final label = hi ? e.value.$1 : e.value.$2;
        final tile = find.byKey(
          Key('channel-card-${cases.keys.toList().indexOf(e.key) + 1}'),
        );
        expect(
          find.descendant(of: tile, matching: find.text(label)),
          findsOneWidget,
          reason: '${e.key.name} $hi',
        );
      }
      await tester.pumpWidget(const SizedBox());
      controller.dispose();
    }
    await pump(tester, [
      ch(1, 'Door', ChannelFunction.doorSensor, state: const BinaryState()),
    ]);
    expect(inCard(1, find.text('—')), findsOneWidget);
  });

  screenTest('tank shows level, warning, alarm and sensor error', (t) async {
    await pump(t, [
      ch(
        1,
        'Ok',
        ChannelFunction.waterTank,
        state: const TankState(fillLevel: 60),
      ),
      ch(
        2,
        'Warn',
        ChannelFunction.container,
        state: const TankState(fillLevel: 20, warning: true),
      ),
      ch(
        3,
        'Alarm',
        ChannelFunction.septicTank,
        state: const TankState(fillLevel: 5, warning: true, alarm: true),
      ),
      ch(
        4,
        'Bad',
        ChannelFunction.waterTank,
        state: const TankState(fillLevel: 5, invalidSensor: true),
      ),
      ch(5, 'None', ChannelFunction.waterTank, state: const TankState()),
    ]);
    expect(find.text('60 %'), findsOneWidget);
    expect(find.text('20 %, Warning'), findsOneWidget);
    expect(find.text('5 %, Alarm'), findsOneWidget);
    expect(find.text('Sensor error'), findsOneWidget);
    expect(inCard(5, find.text('—')), findsOneWidget);
  });

  screenTest('meter tiles show totals, counter value and unit', (tester) async {
    await pump(tester, [
      ch(
        1,
        'Mains',
        ChannelFunction.electricityMeter,
        state: const ElectricityMeterState(
          phases: [
            ElectricityMeterPhase(
              number: 1,
              powerActive: 100,
              totalForwardActiveEnergy: 1.5,
            ),
            ElectricityMeterPhase(
              number: 2,
              powerActive: 50.4,
              totalForwardActiveEnergy: 2.25,
            ),
          ],
        ),
      ),
      ch(
        2,
        'Gas',
        ChannelFunction.icGasMeter,
        state: const ImpulseCounterState(calculatedValue: 12.3456, unit: 'm³'),
      ),
      ch(
        3,
        'Water',
        ChannelFunction.icWaterMeter,
        state: const ImpulseCounterState(calculatedValue: 7),
      ),
      ch(
        4,
        'Heat',
        ChannelFunction.icHeatMeter,
        state: const ImpulseCounterState(),
      ),
      ch(
        5,
        'Bare',
        ChannelFunction.electricityMeter,
        state: const ElectricityMeterState(),
      ),
    ]);
    expect(find.bySemanticsLabel('Mains, 3.75 kWh, 150 W'), findsOneWidget);
    expect(find.text('12.346 m³'), findsOneWidget);
    expect(find.text('7.000'), findsOneWidget);
    expect(inCard(4, find.text('—')), findsOneWidget);
    expect(find.bySemanticsLabel('Bare, —, —'), findsOneWidget);
  });

  screenTest('battery is shown only when reported', (tester) async {
    await pump(tester, [
      ch(
        1,
        'Door',
        ChannelFunction.doorSensor,
        state: const BinaryState(hi: true, batteryLevel: 83),
      ),
      ch(
        2,
        'Window',
        ChannelFunction.windowSensor,
        state: const BinaryState(hi: true),
      ),
    ]);
    expect(find.text('83 %'), findsOneWidget);
    expect(find.byIcon(Icons.battery_full), findsOneWidget);
  });

  screenTest('offline new-kind tile is greyed and labelled', (tester) async {
    await pump(tester, [
      ch(
        1,
        'Door',
        ChannelFunction.doorSensor,
        state: const BinaryState(hi: true),
        online: false,
      ),
    ]);
    expect(find.text('offline'), findsOneWidget);
    final card = tester.widget<Card>(find.byKey(const Key('channel-card-1')));
    final scheme = Theme.of(tester.element(find.byType(Scaffold))).colorScheme;
    expect(card.color, scheme.surfaceContainerLowest);
  });

  screenTest('a null temperature or humidity shows a dash', (tester) async {
    await pump(tester, [
      ch(1, 'Temp', ChannelFunction.thermometer),
      ch(
        2,
        'Both',
        ChannelFunction.humidityAndTemperature,
        state: const ClimateState(temperature: 20),
      ),
      ch(3, 'Stat', ChannelFunction.thermostat),
    ]);
    expect(inCard(1, find.text('—')), findsOneWidget);
    expect(find.bySemanticsLabel('Both, 20.0 °C, —'), findsOneWidget);
    expect(find.bySemanticsLabel('Stat, —, no target set'), findsOneWidget);
    expect(find.text('unknown'), findsNothing);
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

  screenTest('opening a roller garage door sends Reveal once confirmed', (
    tester,
  ) async {
    await pump(tester, [ch(1, 'Door', ChannelFunction.rollerGarageDoor)]);
    await tester.tap(find.widgetWithText(TextButton, 'Open'));
    await tester.pumpAndSettle();
    expect(repo.executed, isEmpty);
    expect(find.text('Open Door?'), findsOneWidget);
    await tester.tap(
      find.descendant(
        of: find.byType(AlertDialog),
        matching: find.text('Open'),
      ),
    );
    await tester.pumpAndSettle();
    expect(repo.executed.map((e) => e.$2).toList(), [isA<Reveal>()]);
  });

  screenTest('cancelling the dialog sends nothing, Stop sends at once', (
    tester,
  ) async {
    await pump(tester, [ch(1, 'Door', ChannelFunction.rollerGarageDoor)]);
    await tester.tap(find.widgetWithText(TextButton, 'Close'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();
    expect(repo.executed, isEmpty);
    await tester.tap(find.widgetWithText(TextButton, 'Stop'));
    await tester.pump();
    await tester.pump();
    expect(find.byType(AlertDialog), findsNothing);
    expect(repo.executed.map((e) => e.$2).toList(), [isA<Stop>()]);
  });

  screenTest('gate, lock and valve cards span the full row', (tester) async {
    await pump(tester, [
      ch(1, 'Gate', ChannelFunction.gate, state: const BinaryState()),
      ch(2, 'Lock', ChannelFunction.doorLock, state: const BinaryState()),
      ch(
        3,
        'Valve',
        ChannelFunction.valve,
        state: const ValveState(manuallyClosed: false, flooding: false),
      ),
      ch(
        4,
        'Cover',
        ChannelFunction.rollerShutter,
        actions: {ActionKind.reveal, ActionKind.shut},
        state: const ShutterState(),
      ),
      ch(5, 'Lamp', ChannelFunction.lightSwitch),
    ]);
    final width = tester.getSize(find.byType(ListView)).width - 32;
    for (final id in [1, 2, 3, 4]) {
      expect(
        tester.getSize(find.byKey(Key('channel-card-$id'))).width,
        width,
        reason: 'channel $id',
      );
    }
    expect(
      tester.getSize(find.byKey(const Key('channel-card-5'))).width,
      lessThan(width),
    );
  });

  screenTest('confirming Open on a gate and a valve sends one Open each', (
    tester,
  ) async {
    await pump(tester, [
      ch(1, 'Gate', ChannelFunction.gate, state: const BinaryState()),
      ch(
        2,
        'Valve',
        ChannelFunction.valve,
        state: const ValveState(manuallyClosed: false, flooding: false),
      ),
    ]);
    for (final caption in ['Gate', 'Valve']) {
      final card = find.ancestor(
        of: find.text(caption),
        matching: find.byType(Card),
      );
      await tester.tap(find.descendant(of: card, matching: find.text('Open')));
      await tester.pumpAndSettle();
      await tester.tap(
        find.descendant(
          of: find.byType(AlertDialog),
          matching: find.text('Open'),
        ),
      );
      await tester.pumpAndSettle();
    }
    expect(repo.executed.map((e) => e.$1).toList(), [1, 2]);
    expect(repo.executed.map((e) => e.$2).toList(), [isA<Open>(), isA<Open>()]);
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

  screenTest('tapping a shutter card opens the cover screen', (tester) async {
    await pump(tester, [ch(1, 'Blind', ChannelFunction.rollerShutter)]);
    await tester.tap(find.text('Blind'));
    expect(openedCovers.single.id, 1);
  });

  screenTest('tapping a light card opens the light screen', (tester) async {
    await pump(tester, [
      ch(
        1,
        'Hall',
        ChannelFunction.dimmer,
        state: const LightState(on: true, brightness: 60),
      ),
    ]);
    await tester.tap(find.text('Hall'));
    expect(openedLights.single.id, 1);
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
    final scheme = Theme.of(tester.element(find.byType(Scaffold))).colorScheme;
    for (final id in [1, 2]) {
      expect(
        tester.widget<Card>(find.byKey(Key('channel-card-$id'))).color,
        scheme.surfaceContainerLowest,
      );
    }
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

  screenTest('tapping a climate tile opens its history, also offline', (
    tester,
  ) async {
    await pump(tester, [
      ch(1, 'Thermo', ChannelFunction.thermometer),
      ch(
        2,
        'Humid',
        ChannelFunction.humidity,
        state: const ClimateState(humidity: 40),
        online: false,
      ),
      ch(
        3,
        'Both',
        ChannelFunction.humidityAndTemperature,
        state: const ClimateState(temperature: 20, humidity: 40),
      ),
    ]);
    for (final caption in ['Thermo', 'Humid', 'Both']) {
      await tester.tap(find.text(caption));
    }
    expect(openedHistory.map((c) => c.caption), ['Thermo', 'Humid', 'Both']);
  });

  screenTest('other read-only tiles do not open history', (tester) async {
    await pump(tester, [
      ch(
        1,
        'Wind',
        ChannelFunction.windSensor,
        state: const ScalarState(value: 3),
      ),
      ch(2, 'Lamp', ChannelFunction.powerSwitch),
    ]);
    await tester.tap(find.text('Wind'));
    await tester.tap(find.text('Lamp'));
    expect(openedHistory, isEmpty);
  });
}
