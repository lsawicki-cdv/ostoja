import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ostoja_mobile/domain/entities/channel.dart';
import 'package:ostoja_mobile/domain/entities/channel_function.dart';
import 'package:ostoja_mobile/domain/entities/channel_state.dart';
import 'package:ostoja_mobile/domain/entities/location.dart';
import 'package:ostoja_mobile/domain/entities/user_icon.dart';
import 'package:ostoja_mobile/entry/flutter/icons/channel_icon.dart';
import 'package:ostoja_mobile/entry/flutter/ui/theme.dart';

import '../../support/channel_actions.dart';

Channel ch(ChannelFunction f, ChannelState s) => Channel(
  id: 1,
  caption: 'c',
  location: const Location(id: 1, caption: 'l'),
  function: f,
  state: s,
  online: true,
  actions: actionsFor(f),
);

void main() {
  int index(ChannelFunction f, ChannelState s, [int count = 3]) =>
      userIconImageIndex(ch(f, s), count);

  test('light is 1 when on, else 0', () {
    const f = ChannelFunction.dimmer;
    expect(index(f, const LightState(on: true)), 1);
    expect(index(f, const LightState(on: false)), 0);
    expect(index(f, const LightState()), 0);
  });

  test('switch is 1 when on, else 0', () {
    expect(index(ChannelFunction.powerSwitch, const SwitchState(on: true)), 1);
    expect(index(ChannelFunction.powerSwitch, const SwitchState(on: false)), 0);
    expect(index(ChannelFunction.powerSwitch, const SwitchState()), 0);
  });

  test('binary is 1 when hi, else 0', () {
    expect(index(ChannelFunction.doorSensor, const BinaryState(hi: true)), 1);
    expect(index(ChannelFunction.doorSensor, const BinaryState(hi: false)), 0);
  });

  test('shutter is 1 only when fully shut', () {
    expect(
      index(
        ChannelFunction.rollerShutter,
        const ShutterState(shutPercent: 100),
      ),
      1,
    );
    expect(
      index(ChannelFunction.rollerShutter, const ShutterState(shutPercent: 99)),
      0,
    );
    expect(index(ChannelFunction.rollerShutter, const ShutterState()), 0);
  });

  test('tank is 0 at fill 0 or null, 2 at 100, else 1', () {
    expect(index(ChannelFunction.waterTank, const TankState(fillLevel: 0)), 0);
    expect(index(ChannelFunction.waterTank, const TankState()), 0);
    expect(index(ChannelFunction.waterTank, const TankState(fillLevel: 50)), 1);
    expect(
      index(ChannelFunction.waterTank, const TankState(fillLevel: 100)),
      2,
    );
  });

  test('humidity and temperature is 1, other climate and thermostat 0', () {
    expect(
      index(ChannelFunction.humidityAndTemperature, const ClimateState()),
      1,
    );
    expect(index(ChannelFunction.thermometer, const ClimateState()), 0);
    expect(index(ChannelFunction.thermostat, const ThermostatState()), 0);
    expect(index(ChannelFunction.windSensor, const ScalarState()), 0);
  });

  test('an index beyond the images falls back to 0', () {
    expect(
      index(ChannelFunction.powerSwitch, const SwitchState(on: true), 1),
      0,
    );
    expect(
      index(ChannelFunction.waterTank, const TankState(fillLevel: 100), 2),
      0,
    );
  });

  group('backdrop', () {
    final png = base64Decode(
      'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR4nGP4z8DwHwAFAAH/'
      'iZk9HQAAAABJRU5ErkJggg==',
    );
    final channel = ch(
      ChannelFunction.powerSwitch,
      const SwitchState(on: true),
    );

    Future<void> pump(WidgetTester t, Brightness b, UserIcon? icon) =>
        t.pumpWidget(
          MaterialApp(
            theme: ostojaTheme(b),
            home: ChannelIcon(channel: channel, userIcon: icon),
          ),
        );

    Finder backdrop() => find.descendant(
      of: find.byType(ChannelIcon),
      matching: find.byWidgetPredicate(
        (w) =>
            w is DecoratedBox &&
            w.decoration is BoxDecoration &&
            (w.decoration as BoxDecoration).color == iconBackdrop() &&
            (w.decoration as BoxDecoration).borderRadius != null,
      ),
    );

    testWidgets('dark mode puts a user icon on a rounded backdrop', (t) async {
      await pump(t, Brightness.dark, UserIcon(id: 1, images: [png]));
      expect(backdrop(), findsOneWidget);
      expect(
        find.descendant(of: backdrop(), matching: find.byType(Image)),
        findsOneWidget,
      );
    });

    testWidgets('light mode has no backdrop', (t) async {
      await pump(t, Brightness.light, UserIcon(id: 1, images: [png]));
      expect(backdrop(), findsNothing);
      expect(find.byType(Image), findsOneWidget);
    });

    testWidgets('a built-in icon has no backdrop in dark mode', (t) async {
      await pump(t, Brightness.dark, null);
      expect(backdrop(), findsNothing);
      expect(find.byType(Icon), findsOneWidget);
    });

    testWidgets('a decode error falls back to the built-in icon', (t) async {
      await pump(
        t,
        Brightness.light,
        UserIcon(
          id: 1,
          images: [
            Uint8List.fromList([1, 2, 3]),
          ],
        ),
      );
      await t.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 200)),
      );
      await t.pump();
      expect(find.byType(Icon), findsOneWidget);
    });
  });

  test('valve is 1 when closed, else 0', () {
    const f = ChannelFunction.valve;
    expect(index(f, const ValveState(closed: true)), 1);
    expect(index(f, const ValveState(closed: false)), 0);
    expect(index(f, const ValveState()), 0);
  });
}
