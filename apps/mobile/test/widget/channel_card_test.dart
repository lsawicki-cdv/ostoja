import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ostoja_mobile/domain/entities/action_kind.dart';
import 'package:ostoja_mobile/domain/entities/channel.dart';
import 'package:ostoja_mobile/domain/entities/channel_action.dart';
import 'package:ostoja_mobile/domain/entities/channel_function.dart';
import 'package:ostoja_mobile/domain/entities/channel_state.dart';
import 'package:ostoja_mobile/domain/entities/location.dart';
import 'package:ostoja_mobile/entry/flutter/channel_texts.dart';
import 'package:ostoja_mobile/entry/flutter/pending_tracker.dart';
import 'package:ostoja_mobile/entry/flutter/ui/channel_card.dart';
import 'package:ostoja_mobile/entry/flutter/ui/layout.dart';
import 'package:ostoja_mobile/entry/flutter/ui/temperature_tint.dart';
import 'package:ostoja_mobile/entry/flutter/ui/theme.dart';

import '../app_fonts.dart';
import '../support/channel_actions.dart';

Channel _ch(
  ChannelFunction f,
  ChannelState state, {
  bool online = true,
  String caption = 'Cap',
  Set<ActionKind>? actions,
}) => Channel(
  id: 7,
  caption: caption,
  location: const Location(id: 1, caption: 'Home'),
  function: f,
  state: state,
  online: online,
  actions: actions ?? actionsFor(f),
);

const _modes = [Brightness.light, Brightness.dark];

Future<void> _pump(
  WidgetTester tester,
  Channel c, {
  Brightness brightness = Brightness.light,
  PendingStatus? pending,
  String? actionError,
  VoidCallback? onOpenHistory,
  void Function(ChannelAction)? onAction,
  VoidCallback? onOpenThermostat,
  VoidCallback? onOpenMeter,
  VoidCallback? onOpenCover,
  VoidCallback? onOpenLight,
  VoidCallback? onLongPress,
}) => tester.pumpWidget(
  MaterialApp(
    theme: ostojaTheme(brightness),
    home: Scaffold(
      body: SingleChildScrollView(
        child: ChannelCard(
          channel: c,
          pending: pending,
          actionError: actionError,
          onAction: onAction ?? (_) {},
          onOpenThermostat: onOpenThermostat ?? () {},
          onOpenMeter: onOpenMeter ?? () {},
          onOpenHistory: onOpenHistory,
          onOpenCover: onOpenCover ?? () {},
          onOpenLight: onOpenLight ?? () {},
          onLongPress: onLongPress,
        ),
      ),
    ),
  ),
);

Color? _color(WidgetTester tester) =>
    tester.widget<Card>(find.byType(Card)).color;

ColorScheme _scheme(WidgetTester tester) =>
    Theme.of(tester.element(find.byType(Card))).colorScheme;

const _tempState = ThermostatState(
  temperature: 25,
  targetTemperature: 21.5,
  batteryLevel: 80,
);

void main() {
  for (final b in _modes) {
    group('$b', () {
      testWidgets('thermostat shows values, battery, key and label', (
        tester,
      ) async {
        await _pump(
          tester,
          _ch(ChannelFunction.thermostat, _tempState),
          brightness: b,
        );
        final theme = Theme.of(tester.element(find.byType(Card)));
        final primary = tester.widget<Text>(find.text('25.0 °C'));
        expect(
          primary.style?.fontSize,
          theme.textTheme.headlineSmall!.fontSize,
        );
        final secondary = tester.widget<Text>(find.text('target 21.5 °C'));
        expect(secondary.style?.fontSize, theme.textTheme.bodySmall!.fontSize);
        expect(find.text('80 %'), findsOneWidget);
        expect(find.byKey(const Key('channel-card-7')), findsOneWidget);
        expect(find.byIcon(Icons.thermostat), findsOneWidget);
        expect(
          find.bySemanticsLabel('Cap, 25.0 °C, target 21.5 °C'),
          findsOneWidget,
        );
        expect(find.bySemanticsLabel('25.0 °C'), findsNothing);
      });

      for (final (flags, icon, accent, word) in [
        (
          (heating: true, cooling: false),
          Icons.local_fire_department,
          heatingAccent,
          'heating',
        ),
        (
          (heating: false, cooling: true),
          Icons.ac_unit,
          coolingAccent,
          'cooling',
        ),
      ]) {
        testWidgets('thermostat $word shows icon, border and label', (
          tester,
        ) async {
          await _pump(
            tester,
            _ch(
              ChannelFunction.thermostat,
              ThermostatState(
                temperature: 25,
                targetTemperature: 21.5,
                mode: ThermostatMode.heat,
                heating: flags.heating,
                cooling: flags.cooling,
              ),
            ),
            brightness: b,
          );
          final card = tester.widget<Card>(find.byType(Card));
          final shape = card.shape! as RoundedRectangleBorder;
          expect(shape.side.color, accent);
          expect(shape.side.width, 2);
          final row = find.ancestor(
            of: find.text('25.0 °C'),
            matching: find.byType(Row),
          );
          expect(
            find.descendant(of: row.first, matching: find.byIcon(icon)),
            findsOneWidget,
          );
          expect(
            tester.widget<Icon>(find.byIcon(icon)).color,
            tester.widget<Text>(find.text('25.0 °C')).style?.color,
          );
          expect(
            find.bySemanticsLabel('Cap, 25.0 °C, target 21.5 °C, $word'),
            findsOneWidget,
          );
          expect(_color(tester), tintedSurface(_scheme(tester), 25));
        });
      }

      group('thermostat without activity', () {
        for (final (name, channel) in [
          (
            'offline',
            _ch(
              ChannelFunction.thermostat,
              const ThermostatState(
                temperature: 25,
                mode: ThermostatMode.heat,
                heating: true,
              ),
              online: false,
            ),
          ),
          (
            'off with heating true',
            _ch(
              ChannelFunction.thermostat,
              const ThermostatState(
                temperature: 25,
                mode: ThermostatMode.off,
                heating: true,
              ),
            ),
          ),
          (
            'unknown mode',
            _ch(
              ChannelFunction.thermostat,
              const ThermostatState(temperature: 25, heating: true),
            ),
          ),
        ]) {
          testWidgets(name, (tester) async {
            await _pump(tester, channel, brightness: b);
            final shape = tester.widget<Card>(find.byType(Card)).shape;
            expect(
              shape is! RoundedRectangleBorder || shape.side == BorderSide.none,
              isTrue,
            );
            expect(find.byIcon(Icons.local_fire_department), findsNothing);
            expect(find.byIcon(Icons.ac_unit), findsNothing);
            expect(
              find.bySemanticsLabel(RegExp(r', (heating|cooling)$')),
              findsNothing,
            );
          });
        }
      });

      testWidgets('offline is muted with controls disabled', (tester) async {
        await _pump(
          tester,
          _ch(
            ChannelFunction.powerSwitch,
            const SwitchState(on: true),
            online: false,
          ),
          brightness: b,
        );
        expect(_color(tester), _scheme(tester).surfaceContainerLowest);
        expect(find.text('offline'), findsOneWidget);
        expect(tester.widget<Switch>(find.byType(Switch)).onChanged, isNull);
        expect(
          tester.widget<Text>(find.text('on')).style?.color,
          _scheme(tester).onSurfaceVariant,
        );
      });

      testWidgets('shutter exposes its buttons', (tester) async {
        final actions = <ChannelAction>[];
        await _pump(
          tester,
          _ch(ChannelFunction.rollerShutter, const ShutterState()),
          brightness: b,
          onAction: actions.add,
        );
        for (final t in ['Reveal', 'Shut', 'Stop']) {
          expect(find.widgetWithText(TextButton, t), findsOneWidget);
        }
        await tester.tap(find.text('Stop'));
        expect(actions.single, isA<Stop>());
      });
    });
  }

  testWidgets('switch is labelled with the caption and sends actions', (
    tester,
  ) async {
    final actions = <ChannelAction>[];
    await _pump(
      tester,
      _ch(ChannelFunction.powerSwitch, const SwitchState(on: false)),
      onAction: actions.add,
    );
    expect(
      tester.getSemantics(find.byType(Switch)),
      matchesSemantics(
        label: 'Cap',
        hasToggledState: true,
        hasEnabledState: true,
        isEnabled: true,
        hasTapAction: true,
        isFocusable: true,
        hasFocusAction: true,
      ),
    );
    await tester.tap(find.byType(Switch));
    expect(actions.single, isA<TurnOn>());
  });

  testWidgets('a light card has a Switch on LightState.on', (tester) async {
    final actions = <ChannelAction>[];
    await _pump(
      tester,
      _ch(ChannelFunction.dimmer, const LightState(on: true)),
      onAction: actions.add,
    );
    expect(tester.widget<Switch>(find.byType(Switch)).value, isTrue);
    await tester.tap(find.byType(Switch));
    expect(actions.single, isA<TurnOff>());

    actions.clear();
    await _pump(
      tester,
      _ch(ChannelFunction.dimmer, const LightState(on: false)),
      onAction: actions.add,
    );
    await tester.tap(find.byType(Switch));
    expect(actions.single, isA<TurnOn>());
  });

  testWidgets('a light without turnOff shows no Switch', (tester) async {
    await _pump(
      tester,
      _ch(
        ChannelFunction.dimmer,
        const LightState(on: true),
        actions: {ActionKind.turnOn, ActionKind.setLight},
      ),
    );
    expect(find.byType(Switch), findsNothing);
  });

  testWidgets('a staircase timer shows the Switch and no chevron', (
    tester,
  ) async {
    await _pump(
      tester,
      _ch(ChannelFunction.staircaseTimer, const SwitchState(on: true)),
    );
    expect(find.byType(Switch), findsOneWidget);
    expect(find.byIcon(Icons.chevron_right), findsNothing);
  });

  testWidgets('a switch without turnOn in actions shows no Switch', (
    tester,
  ) async {
    await _pump(
      tester,
      _ch(
        ChannelFunction.powerSwitch,
        const SwitchState(on: false),
        actions: {ActionKind.turnOff},
      ),
    );
    expect(find.byType(Switch), findsNothing);
  });

  testWidgets('a switch without turnOff in actions shows no Switch', (
    tester,
  ) async {
    await _pump(
      tester,
      _ch(
        ChannelFunction.powerSwitch,
        const SwitchState(on: false),
        actions: {ActionKind.turnOn},
      ),
    );
    expect(find.byType(Switch), findsNothing);
  });

  testWidgets('a shutter shows only the buttons its actions list', (
    tester,
  ) async {
    await _pump(
      tester,
      _ch(
        ChannelFunction.rollerShutter,
        const ShutterState(),
        actions: {ActionKind.reveal, ActionKind.shut},
      ),
    );
    expect(find.widgetWithText(TextButton, 'Reveal'), findsOneWidget);
    expect(find.widgetWithText(TextButton, 'Shut'), findsOneWidget);
    expect(find.widgetWithText(TextButton, 'Stop'), findsNothing);
  });

  testWidgets('a roller garage door card says Open, Close, Stop', (
    tester,
  ) async {
    await _pump(
      tester,
      _ch(ChannelFunction.rollerGarageDoor, const ShutterState()),
    );
    for (final t in ['Open', 'Close', 'Stop']) {
      expect(find.widgetWithText(TextButton, t), findsOneWidget);
    }
    expect(find.text('Reveal'), findsNothing);
    expect(find.text('Shut'), findsNothing);
  });

  testWidgets('a roller shutter card keeps Reveal, Shut, Stop', (tester) async {
    await _pump(
      tester,
      _ch(ChannelFunction.rollerShutter, const ShutterState()),
    );
    for (final t in ['Reveal', 'Shut', 'Stop']) {
      expect(find.widgetWithText(TextButton, t), findsOneWidget);
    }
  });

  testWidgets('a thermostat without setTemperature has no tap or chevron', (
    tester,
  ) async {
    await _pump(
      tester,
      _ch(ChannelFunction.thermostat, _tempState, actions: {}),
      onOpenThermostat: () => fail('must not open'),
    );
    expect(find.byIcon(Icons.chevron_right), findsNothing);
    expect(tester.widget<InkWell>(find.byType(InkWell)).onTap, isNull);
  });

  group('thermostat switch', () {
    testWidgets('its value is isOn, false when unknown; toggling sends', (
      tester,
    ) async {
      final sent = <ChannelAction>[];
      for (final (mode, value) in [
        (ThermostatMode.heat, true),
        (ThermostatMode.off, false),
        (null, false),
      ]) {
        await _pump(
          tester,
          _ch(ChannelFunction.thermostat, ThermostatState(mode: mode)),
          onAction: sent.add,
        );
        expect(tester.widget<Switch>(find.byType(Switch)).value, value);
        await tester.tap(find.byType(Switch));
      }
      expect(sent.map((a) => a.runtimeType), [TurnOff, TurnOn, TurnOn]);
    });

    testWidgets('a thermostat without turnOff shows no switch', (tester) async {
      await _pump(
        tester,
        _ch(
          ChannelFunction.thermostat,
          _tempState,
          actions: {ActionKind.turnOn, ActionKind.setTemperature},
        ),
      );
      expect(find.byType(Switch), findsNothing);
    });

    testWidgets('a 422 without setTemperatures has no tap or chevron', (
      tester,
    ) async {
      await _pump(
        tester,
        _ch(
          ChannelFunction.thermostatHeatCool,
          const ThermostatState(),
          actions: {},
        ),
        onOpenThermostat: () => fail('must not open'),
      );
      expect(find.byIcon(Icons.chevron_right), findsNothing);
    });

    testWidgets('a 422 with setTemperatures opens the screen', (tester) async {
      var opened = 0;
      await _pump(
        tester,
        _ch(ChannelFunction.thermostatHeatCool, const ThermostatState()),
        onOpenThermostat: () => opened++,
      );
      expect(find.byIcon(Icons.chevron_right), findsOneWidget);
      await tester.tap(find.byKey(const Key('channel-card-7')));
      expect(opened, 1);
    });
  });

  testWidgets('pending and action error lines', (tester) async {
    await _pump(
      tester,
      _ch(ChannelFunction.powerSwitch, const SwitchState(on: true)),
      pending: PendingStatus.notConfirmed,
      actionError: 'Failed',
    );
    expect(find.text('Not confirmed by the device'), findsOneWidget);
    expect(find.text('Failed'), findsOneWidget);
    await _pump(
      tester,
      _ch(ChannelFunction.powerSwitch, const SwitchState(on: true)),
      pending: PendingStatus.pending,
    );
    expect(find.text('pending'), findsOneWidget);
  });

  group('chevron and taps', () {
    bool chevron(WidgetTester t) =>
        find.byIcon(Icons.chevron_right).evaluate().isNotEmpty;

    testWidgets('thermostat', (tester) async {
      var opened = 0;
      await _pump(
        tester,
        _ch(ChannelFunction.thermostat, _tempState),
        onOpenThermostat: () => opened++,
      );
      expect(chevron(tester), isTrue);
      await tester.tap(find.byKey(const Key('channel-card-7')));
      expect(opened, 1);
    });

    testWidgets('meters', (tester) async {
      var opened = 0;
      for (final (f, s) in [
        (ChannelFunction.electricityMeter, const ElectricityMeterState()),
        (ChannelFunction.icGasMeter, const ImpulseCounterState()),
      ]) {
        await _pump(tester, _ch(f, s), onOpenMeter: () => opened++);
        expect(chevron(tester), isTrue);
        await tester.tap(find.byKey(const Key('channel-card-7')));
      }
      expect(opened, 2);
    });

    testWidgets('climate only with onOpenHistory', (tester) async {
      final c = _ch(ChannelFunction.thermometer, const ClimateState());
      await _pump(tester, c);
      expect(chevron(tester), isFalse);
      var opened = 0;
      await _pump(tester, c, onOpenHistory: () => opened++);
      expect(chevron(tester), isTrue);
      await tester.tap(find.byKey(const Key('channel-card-7')));
      expect(opened, 1);
    });

    testWidgets('cover with shutPartially opens the cover screen', (
      tester,
    ) async {
      var opened = 0;
      await _pump(
        tester,
        _ch(ChannelFunction.rollerShutter, const ShutterState()),
        onOpenCover: () => opened++,
      );
      expect(chevron(tester), isTrue);
      await tester.tap(find.byKey(const Key('channel-card-7')));
      expect(opened, 1);
    });

    testWidgets('cover without shutPartially has no tap', (tester) async {
      await _pump(
        tester,
        _ch(
          ChannelFunction.rollerShutter,
          const ShutterState(),
          actions: {ActionKind.reveal, ActionKind.shut, ActionKind.stop},
        ),
      );
      expect(chevron(tester), isFalse);
      final card = find.byKey(const Key('channel-card-7'));
      expect(
        tester
            .widget<InkWell>(
              find.descendant(of: card, matching: find.byType(InkWell)).first,
            )
            .onTap,
        isNull,
      );
    });

    testWidgets('cover card without onOpenCover has no tap', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: ChannelCard(
              channel: _ch(ChannelFunction.rollerShutter, const ShutterState()),
              onAction: (_) {},
              onOpenThermostat: () {},
              onOpenMeter: () {},
            ),
          ),
        ),
      );
      expect(chevron(tester), isFalse);
    });

    testWidgets('light with setLight opens the light screen', (tester) async {
      var opened = 0;
      await _pump(
        tester,
        _ch(ChannelFunction.dimmer, const LightState(on: true)),
        onOpenLight: () => opened++,
      );
      expect(chevron(tester), isTrue);
      expect(find.byType(Switch), findsOneWidget);
      await tester.tap(find.byKey(const Key('channel-card-7')));
      expect(opened, 1);
    });

    testWidgets('light without setLight has no tap or chevron', (tester) async {
      await _pump(
        tester,
        _ch(
          ChannelFunction.dimmer,
          const LightState(on: true),
          actions: {ActionKind.turnOn, ActionKind.turnOff},
        ),
      );
      expect(chevron(tester), isFalse);
      final card = find.byKey(const Key('channel-card-7'));
      expect(
        tester
            .widget<InkWell>(
              find.descendant(of: card, matching: find.byType(InkWell)).first,
            )
            .onTap,
        isNull,
      );
    });

    testWidgets('light card without onOpenLight has no tap', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: ChannelCard(
              channel: _ch(ChannelFunction.dimmer, const LightState(on: true)),
              onAction: (_) {},
              onOpenThermostat: () {},
              onOpenMeter: () {},
            ),
          ),
        ),
      );
      expect(chevron(tester), isFalse);
    });

    testWidgets('switch and sensors have none', (tester) async {
      for (final (f, s) in [
        (ChannelFunction.powerSwitch, const SwitchState()),
        (ChannelFunction.floodSensor, const BinaryState(hi: false)),
      ]) {
        await _pump(tester, _ch(f, s));
        expect(chevron(tester), isFalse);
      }
    });
  });

  group('values', () {
    testWidgets('electricity meter and counter', (tester) async {
      await _pump(
        tester,
        _ch(
          ChannelFunction.electricityMeter,
          const ElectricityMeterState(
            phases: [
              ElectricityMeterPhase(
                number: 1,
                powerActive: 150,
                totalForwardActiveEnergy: 3.75,
              ),
            ],
          ),
        ),
      );
      expect(find.text('3.75 kWh'), findsOneWidget);
      expect(find.text('150 W'), findsOneWidget);
      expect(find.bySemanticsLabel('Cap, 3.75 kWh, 150 W'), findsOneWidget);
      await _pump(
        tester,
        _ch(
          ChannelFunction.icGasMeter,
          const ImpulseCounterState(calculatedValue: 1.5, unit: 'm³'),
        ),
      );
      expect(find.text('1.500 m³'), findsOneWidget);
    });

    testWidgets('humidity and temperature', (tester) async {
      await _pump(
        tester,
        _ch(
          ChannelFunction.humidityAndTemperature,
          const ClimateState(temperature: 20, humidity: 55),
        ),
      );
      expect(find.text('20.0 °C'), findsOneWidget);
      expect(find.text('55 %'), findsOneWidget);
    });
  });

  for (final b in _modes) {
    group('colours $b', () {
      testWidgets('tint on temperature kinds only', (tester) async {
        final tinted = [
          (ChannelFunction.thermostat, const ThermostatState(temperature: 26)),
          (ChannelFunction.thermometer, const ClimateState(temperature: 26)),
          (
            ChannelFunction.humidityAndTemperature,
            const ClimateState(temperature: 26),
          ),
        ];
        for (final (f, s) in tinted) {
          await _pump(tester, _ch(f, s), brightness: b);
          expect(_color(tester), tintedSurface(_scheme(tester), 26));
          expect(_color(tester), isNot(_scheme(tester).surfaceContainer));
        }
        for (final (f, s) in [
          (ChannelFunction.humidity, const ClimateState(temperature: 26)),
          (ChannelFunction.thermostat, const ThermostatState()),
          (ChannelFunction.powerSwitch, const SwitchState(on: true)),
        ]) {
          await _pump(tester, _ch(f, s), brightness: b);
          expect(_color(tester), _scheme(tester).surfaceContainer);
        }
      });

      testWidgets('a flooded valve is an alarm, a hand-closed one is not', (
        tester,
      ) async {
        await _pump(
          tester,
          _ch(ChannelFunction.valve, const ValveState(flooding: true)),
          brightness: b,
        );
        expect(_color(tester), _scheme(tester).errorContainer);
        await _pump(
          tester,
          _ch(ChannelFunction.valve, const ValveState(manuallyClosed: true)),
          brightness: b,
        );
        expect(_color(tester), _scheme(tester).surfaceContainer);
      });

      testWidgets('errorContainer exactly for alarms', (tester) async {
        for (final f in [
          ChannelFunction.floodSensor,
          ChannelFunction.noLiquidSensor,
          ChannelFunction.containerLevelSensor,
        ]) {
          await _pump(
            tester,
            _ch(f, const BinaryState(hi: true)),
            brightness: b,
          );
          expect(_color(tester), _scheme(tester).errorContainer);
          expect(find.text('Alarm'), findsWidgets);
          await _pump(
            tester,
            _ch(f, const BinaryState(hi: false)),
            brightness: b,
          );
          expect(_color(tester), _scheme(tester).surfaceContainer);
        }
        for (final f in [
          ChannelFunction.motionSensor,
          ChannelFunction.mailSensor,
          ChannelFunction.doorSensor,
          ChannelFunction.alarmArmamentSensor,
          ChannelFunction.hotelCardSensor,
        ]) {
          await _pump(
            tester,
            _ch(f, const BinaryState(hi: true)),
            brightness: b,
          );
          expect(_color(tester), _scheme(tester).surfaceContainer);
        }
        for (final s in [
          const TankState(alarm: true),
          const TankState(invalidSensor: true),
          const TankState(alarm: true, warning: true),
        ]) {
          await _pump(tester, _ch(ChannelFunction.waterTank, s), brightness: b);
          expect(_color(tester), _scheme(tester).errorContainer);
        }
      });

      testWidgets('tertiaryContainer for a tank warning', (tester) async {
        await _pump(
          tester,
          _ch(
            ChannelFunction.waterTank,
            const TankState(fillLevel: 5, warning: true),
          ),
          brightness: b,
        );
        expect(_color(tester), _scheme(tester).tertiaryContainer);
        await _pump(
          tester,
          _ch(ChannelFunction.waterTank, const TankState(fillLevel: 50)),
          brightness: b,
        );
        expect(_color(tester), _scheme(tester).surfaceContainer);
      });
    });
  }

  testWidgets('offline alarm keeps the error style and the offline line', (
    tester,
  ) async {
    await _pump(
      tester,
      _ch(
        ChannelFunction.floodSensor,
        const BinaryState(hi: true),
        online: false,
      ),
    );
    expect(_color(tester), _scheme(tester).errorContainer);
    expect(find.text('offline'), findsOneWidget);
  });

  testWidgets('offline tank warning keeps the warning style', (tester) async {
    await _pump(
      tester,
      _ch(
        ChannelFunction.waterTank,
        const TankState(warning: true),
        online: false,
      ),
    );
    expect(_color(tester), _scheme(tester).tertiaryContainer);
    expect(find.text('offline'), findsOneWidget);
  });

  testWidgets('offline without attention is muted', (tester) async {
    await _pump(
      tester,
      _ch(
        ChannelFunction.floodSensor,
        const BinaryState(hi: false),
        online: false,
      ),
    );
    expect(_color(tester), _scheme(tester).surfaceContainerLowest);
  });

  testWidgets('action error is drawn in the card text colour', (tester) async {
    await _pump(
      tester,
      _ch(ChannelFunction.waterTank, const TankState(alarm: true)),
      actionError: 'Failed',
    );
    final style = tester.widget<Text>(find.text('Failed')).style;
    expect(style?.color, isNull);
    expect(find.byIcon(Icons.error_outline), findsOneWidget);
  });

  testWidgets('top row fits a 160 dp card', (tester) async {
    for (final (f, st) in [
      (
        ChannelFunction.powerSwitch,
        const SwitchState(on: true, batteryLevel: 80),
      ),
      (ChannelFunction.thermostat, const ThermostatState(batteryLevel: 80)),
    ]) {
      await tester.pumpWidget(
        MaterialApp(
          theme: ostojaTheme(Brightness.light),
          home: Scaffold(
            body: Align(
              alignment: Alignment.topLeft,
              child: SizedBox(
                width: 160,
                child: ChannelCard(
                  channel: _ch(f, st),
                  onAction: (_) {},
                  onOpenThermostat: () {},
                  onOpenMeter: () {},
                ),
              ),
            ),
          ),
        ),
      );
      expect(tester.takeException(), isNull);
    }
  });

  group('signal', () {
    const bars = [
      Icons.signal_cellular_alt_1_bar,
      Icons.signal_cellular_alt_2_bar,
      Icons.signal_cellular_alt,
    ];

    Channel sw(int? signal, {bool online = true, int? battery}) => _ch(
      ChannelFunction.powerSwitch,
      SwitchState(on: true, signalStrength: signal, batteryLevel: battery),
      online: online,
    );

    void expectNoSignal() {
      for (final icon in bars) {
        expect(find.byIcon(icon), findsNothing);
      }
      expect(find.text('72 %'), findsNothing);
      expect(find.bySemanticsLabel(RegExp('signal')), findsNothing);
    }

    testWidgets('an online card shows it beside the battery', (tester) async {
      await _pump(tester, sw(72, battery: 80));
      expect(find.byIcon(Icons.signal_cellular_alt), findsOneWidget);
      expect(
        tester.getCenter(find.text('72 %')).dy,
        tester.getCenter(find.text('80 %')).dy,
      );
    });

    testWidgets('an offline card shows none', (tester) async {
      await _pump(tester, sw(72, online: false));
      expectNoSignal();
    });

    testWidgets('a card without a value shows none', (tester) async {
      await _pump(tester, sw(null));
      expectNoSignal();
    });

    testWidgets('one, two or three bars', (tester) async {
      for (final (signal, icon) in [
        (0, bars[0]),
        (33, bars[0]),
        (34, bars[1]),
        (66, bars[1]),
        (67, bars[2]),
        (100, bars[2]),
      ]) {
        await _pump(tester, sw(signal));
        expect(find.byIcon(icon), findsOneWidget, reason: '$signal %');
        expect(find.text('$signal %'), findsOneWidget);
      }
    });

    testWidgets('the label ends with it and it is read once', (tester) async {
      final handle = tester.ensureSemantics();
      await _pump(tester, sw(72, battery: 80));
      expect(find.bySemanticsLabel('Cap, on, signal 72 %'), findsOneWidget);
      expect(find.bySemanticsLabel(RegExp('72 %')), findsOneWidget);
      expect(find.bySemanticsLabel(RegExp('80 %')), findsOneWidget);
      handle.dispose();
    });

    testWidgets('the label has it after heating', (tester) async {
      final handle = tester.ensureSemantics();
      await _pump(
        tester,
        _ch(
          ChannelFunction.thermostat,
          const ThermostatState(
            temperature: 25,
            targetTemperature: 21.5,
            mode: ThermostatMode.heat,
            heating: true,
            signalStrength: 72,
          ),
        ),
      );
      expect(
        find.bySemanticsLabel(
          'Cap, 25.0 °C, target 21.5 °C, heating, signal 72 %',
        ),
        findsOneWidget,
      );
      handle.dispose();
    });

    group('with the app fonts', () {
      // The test font is about twice as wide as Inter.
      setUpAll(loadAppFonts);

      testWidgets('fits the narrowest column with battery, switch and arrow', (
        tester,
      ) async {
        // Two columns on a 320 dp screen.
        const width = (320 - 2 * sidePadding - gap) / 2;
        await tester.pumpWidget(
          MaterialApp(
            theme: ostojaTheme(Brightness.light),
            home: Scaffold(
              body: Align(
                alignment: Alignment.topLeft,
                child: SizedBox(
                  width: width,
                  child: ChannelCard(
                    channel: _ch(
                      ChannelFunction.thermostat,
                      const ThermostatState(
                        batteryLevel: 100,
                        signalStrength: 100,
                      ),
                    ),
                    onAction: (_) {},
                    onOpenThermostat: () {},
                    onOpenMeter: () {},
                  ),
                ),
              ),
            ),
          ),
        );
        expect(find.byType(Switch), findsOneWidget);
        expect(find.byIcon(Icons.chevron_right), findsOneWidget);
        expect(find.text('100 %'), findsNWidgets(2));
        expect(tester.takeException(), isNull);
      });
    });
  });

  for (final b in _modes) {
    testWidgets('$b: an offline switch last seen on is disabled, not amber', (
      tester,
    ) async {
      await _pump(
        tester,
        _ch(
          ChannelFunction.powerSwitch,
          const SwitchState(on: true),
          online: false,
        ),
        brightness: b,
      );
      final control = tester.widget<Switch>(find.byType(Switch));
      expect(control.value, isTrue);
      expect(control.onChanged, isNull);
      expect(
        find.byType(Switch),
        isNot(paints..rrect(color: const Color(0xFFF2A93B))),
      );
    });
  }

  group('long press', () {
    testWidgets('calls onLongPress, also when offline', (tester) async {
      var pressed = 0;
      await _pump(
        tester,
        _ch(ChannelFunction.powerSwitch, const SwitchState(), online: false),
        onLongPress: () => pressed++,
      );
      await tester.longPress(find.text('Cap'));
      expect(pressed, 1);
    });

    testWidgets('the semantics offer a long press with hint Rename', (
      tester,
    ) async {
      final handle = tester.ensureSemantics();
      await _pump(
        tester,
        _ch(ChannelFunction.powerSwitch, const SwitchState()),
        onLongPress: () {},
      );
      final data = tester
          .getSemantics(find.bySemanticsLabel(RegExp('^Cap, ')))
          .getSemanticsData();
      expect(data.hasAction(SemanticsAction.longPress), isTrue);
      expect(data.hint, 'Rename');
      handle.dispose();
    });
  });

  group('caption semantics node', () {
    String label(Channel c) => '${c.caption}, ${tileValueText(c)}';

    SemanticsNode node(WidgetTester t, Channel c) =>
        t.getSemantics(find.bySemanticsLabel(label(c)));

    bool hasTap(SemanticsNode n) =>
        n.getSemanticsData().hasAction(SemanticsAction.tap);

    bool isButton(SemanticsNode n) =>
        n.getSemanticsData().flagsCollection.isButton;

    testWidgets('tappable cards are one labelled button that opens', (
      tester,
    ) async {
      final handle = tester.ensureSemantics();
      var opened = 0;
      void open() => opened++;
      final cards = [
        (
          _ch(ChannelFunction.thermometer, const ClimateState(temperature: 20)),
          () => _pump(
            tester,
            _ch(
              ChannelFunction.thermometer,
              const ClimateState(temperature: 20),
            ),
            onOpenHistory: open,
          ),
        ),
        (
          _ch(ChannelFunction.thermostat, _tempState),
          () => _pump(
            tester,
            _ch(ChannelFunction.thermostat, _tempState),
            onOpenThermostat: open,
          ),
        ),
        (
          _ch(ChannelFunction.icGasMeter, const ImpulseCounterState()),
          () => _pump(
            tester,
            _ch(ChannelFunction.icGasMeter, const ImpulseCounterState()),
            onOpenMeter: open,
          ),
        ),
      ];
      for (final (c, pump) in cards) {
        opened = 0;
        await pump();
        expect(find.bySemanticsLabel(label(c)), findsOneWidget);
        final n = node(tester, c);
        expect(hasTap(n), isTrue);
        expect(isButton(n), isTrue);
        tester.semantics.tap(find.semantics.byLabel(label(c)));
        expect(opened, 1);
      }
      handle.dispose();
    });

    testWidgets('a read-only card has neither tap nor button', (tester) async {
      final handle = tester.ensureSemantics();
      final c = _ch(ChannelFunction.pumpSwitch, const SwitchState());
      await _pump(tester, c);
      expect(find.bySemanticsLabel(label(c)), findsOneWidget);
      final n = node(tester, c);
      expect(hasTap(n), isFalse);
      expect(isButton(n), isFalse);
      handle.dispose();
    });

    testWidgets('the switch and shutter buttons keep their own nodes', (
      tester,
    ) async {
      final handle = tester.ensureSemantics();
      final sw = _ch(ChannelFunction.powerSwitch, const SwitchState(on: true));
      await _pump(tester, sw);
      expect(find.bySemanticsLabel(label(sw)), findsOneWidget);
      expect(hasTap(tester.getSemantics(find.byType(Switch))), isTrue);
      final sh = _ch(ChannelFunction.rollerShutter, const ShutterState());
      await _pump(tester, sh);
      expect(find.bySemanticsLabel(label(sh)), findsOneWidget);
      for (final t in ['Reveal', 'Shut', 'Stop']) {
        final n = tester.getSemantics(find.widgetWithText(TextButton, t));
        expect(hasTap(n), isTrue);
      }
      handle.dispose();
    });
  });

  testWidgets('meets the labelled tap target guideline', (tester) async {
    final handle = tester.ensureSemantics();
    await _pump(
      tester,
      _ch(ChannelFunction.powerSwitch, const SwitchState(on: true)),
    );
    await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
    await _pump(
      tester,
      _ch(ChannelFunction.rollerShutter, const ShutterState()),
    );
    await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
    handle.dispose();
  });

  group('open and close buttons', () {
    Set<String> labels(WidgetTester tester) => {
      for (final b in tester.widgetList<TextButton>(find.byType(TextButton)))
        (b.child! as Text).data!,
    };

    testWidgets('a gate shows the kinds it offers', (tester) async {
      await _pump(tester, _ch(ChannelFunction.gate, const BinaryState()));
      expect(labels(tester), {'Open', 'Close', 'Open/close'});
      await _pump(
        tester,
        _ch(
          ChannelFunction.gate,
          const BinaryState(),
          actions: {ActionKind.openClose},
        ),
      );
      expect(labels(tester), {'Open/close'});
    });

    testWidgets('a lock shows Open', (tester) async {
      await _pump(tester, _ch(ChannelFunction.doorLock, const BinaryState()));
      expect(labels(tester), {'Open'});
    });

    testWidgets('buttons are disabled offline', (tester) async {
      await _pump(
        tester,
        _ch(ChannelFunction.gate, const BinaryState(), online: false),
      );
      for (final b in tester.widgetList<TextButton>(find.byType(TextButton))) {
        expect(b.onPressed, isNull);
      }
    });

    bool enabled(WidgetTester tester, String label) =>
        tester
            .widget<TextButton>(find.widgetWithText(TextButton, label))
            .onPressed !=
        null;

    testWidgets('a valve with both flags false can open and close', (
      tester,
    ) async {
      await _pump(
        tester,
        _ch(
          ChannelFunction.valve,
          const ValveState(manuallyClosed: false, flooding: false),
        ),
      );
      expect(enabled(tester, 'Open'), isTrue);
      expect(enabled(tester, 'Close'), isTrue);
      expect(find.text('Open it at the valve'), findsNothing);
    });

    for (final (name, state) in [
      ('flooding', const ValveState(manuallyClosed: false, flooding: true)),
      (
        'closed by hand',
        const ValveState(manuallyClosed: true, flooding: false),
      ),
      ('a missing flag', const ValveState(manuallyClosed: false)),
    ]) {
      testWidgets('a valve with $name cannot be opened', (tester) async {
        await _pump(tester, _ch(ChannelFunction.valve, state));
        expect(enabled(tester, 'Open'), isFalse);
        expect(enabled(tester, 'Close'), isTrue);
        expect(find.text('Open it at the valve'), findsOneWidget);
      });
    }
  });
}
