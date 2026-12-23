import 'package:flutter_test/flutter_test.dart';
import 'package:ostoja_mobile/domain/entities/channel.dart';
import 'package:ostoja_mobile/domain/entities/channel_function.dart';
import 'package:ostoja_mobile/domain/entities/channel_state.dart';
import 'package:ostoja_mobile/domain/entities/location.dart';
import 'package:ostoja_mobile/use_cases/apply_live_values.dart';

import '../../support/channel_actions.dart';

Channel _channel(
  int id,
  ChannelFunction function,
  ChannelState state, {
  bool online = true,
}) => Channel(
  id: id,
  caption: 'Ch $id',
  location: const Location(id: 1, caption: 'Hall'),
  function: function,
  state: state,
  online: online,
  actions: actionsFor(function),
  userIconId: 7,
);

void main() {
  const apply = ApplyLiveValues();

  test('a switch takes on and online, keeps the battery', () {
    final result = apply(
      [
        _channel(
          1,
          ChannelFunction.powerSwitch,
          const SwitchState(on: false, batteryLevel: 40),
        ),
      ],
      {1: (state: const SwitchState(on: true), online: false)},
    );
    expect(result.single.state, const SwitchState(on: true, batteryLevel: 40));
    expect(result.single.online, isFalse);
  });

  test('a shutter keeps tilt, calibration and battery', () {
    final result = apply(
      [
        _channel(
          1,
          ChannelFunction.rollerShutter,
          const ShutterState(
            shutPercent: 10,
            tiltPercent: 30,
            notCalibrated: true,
            batteryLevel: 50,
          ),
        ),
      ],
      {1: (state: const ShutterState(shutPercent: 80), online: true)},
    );
    expect(
      result.single.state,
      const ShutterState(
        shutPercent: 80,
        tiltPercent: 30,
        notCalibrated: true,
        batteryLevel: 50,
      ),
    );
  });

  test('a shutter pushed without a position keeps it but takes online', () {
    final result = apply(
      [
        _channel(
          1,
          ChannelFunction.rollerShutter,
          const ShutterState(shutPercent: 10),
        ),
      ],
      {1: (state: const ShutterState(), online: false)},
    );
    expect(result.single.state, const ShutterState(shutPercent: 10));
    expect(result.single.online, isFalse);
  });

  test('a dimmer takes on and brightness, keeps colour fields', () {
    final result = apply(
      [
        _channel(
          1,
          ChannelFunction.dimmer,
          const LightState(
            on: false,
            brightness: 5,
            whiteTemperature: 20,
            hue: 100,
            colorBrightness: 60,
            batteryLevel: 70,
          ),
        ),
      ],
      {1: (state: const LightState(on: true, brightness: 90), online: true)},
    );
    expect(
      result.single.state,
      const LightState(
        on: true,
        brightness: 90,
        whiteTemperature: 20,
        hue: 100,
        colorBrightness: 60,
        batteryLevel: 70,
      ),
    );
  });

  test('a climate channel takes temperature and humidity, null included', () {
    final result = apply(
      [
        _channel(
          1,
          ChannelFunction.humidityAndTemperature,
          const ClimateState(temperature: 20, humidity: 50, batteryLevel: 9),
        ),
      ],
      {1: (state: const ClimateState(temperature: 21.5), online: true)},
    );
    expect(
      result.single.state,
      const ClimateState(temperature: 21.5, batteryLevel: 9),
    );
  });

  for (final (function, current, pushed)
      in <(ChannelFunction, ChannelState, ChannelState)>[
        (
          ChannelFunction.powerSwitch,
          const SwitchState(on: false, signalStrength: 60),
          const SwitchState(on: true),
        ),
        (
          ChannelFunction.rollerShutter,
          const ShutterState(shutPercent: 10, signalStrength: 60),
          const ShutterState(shutPercent: 80),
        ),
        (
          ChannelFunction.dimmer,
          const LightState(on: false, signalStrength: 60),
          const LightState(on: true),
        ),
        (
          ChannelFunction.humidityAndTemperature,
          const ClimateState(temperature: 20, signalStrength: 60),
          const ClimateState(temperature: 21),
        ),
      ]) {
    test('a ${function.name} keeps the signal', () {
      final result = apply(
        [_channel(1, function, current)],
        {1: (state: pushed, online: true)},
      );
      expect(result.single.state, isNot(current));
      expect(result.single.state.signalStrength, 60);
    });
  }

  test('an uncovered channel is returned unchanged', () {
    final thermostat = _channel(
      1,
      ChannelFunction.thermostat,
      const ThermostatState(targetTemperature: 21),
    );
    final result = apply(
      [thermostat],
      {1: (state: const ThermostatState(targetTemperature: 5), online: false)},
    );
    expect(result.single, same(thermostat));
  });

  test('a channel without a pushed value is unchanged', () {
    final c = _channel(
      1,
      ChannelFunction.powerSwitch,
      const SwitchState(on: true),
    );
    expect(
      apply([c], {2: (state: const SwitchState(), online: true)}).single,
      same(c),
    );
  });

  test('keeps the order and the other fields', () {
    final result = apply(
      [
        _channel(2, ChannelFunction.powerSwitch, const SwitchState(on: false)),
        _channel(1, ChannelFunction.powerSwitch, const SwitchState(on: false)),
      ],
      {1: (state: const SwitchState(on: true), online: true)},
    );
    expect(result.map((c) => c.id), [2, 1]);
    expect(result[1].caption, 'Ch 1');
    expect(result[1].location.caption, 'Hall');
    expect(result[1].actions, actionsFor(ChannelFunction.powerSwitch));
    expect(result[1].userIconId, 7);
  });

  for (final (function, state, pushed) in [
    (
      ChannelFunction.pumpSwitch,
      const SwitchState(on: false),
      const SwitchState(on: true),
    ),
    (
      ChannelFunction.heatOrColdSourceSwitch,
      const SwitchState(on: false),
      const SwitchState(on: true),
    ),
    (
      ChannelFunction.facadeBlind,
      const ShutterState(shutPercent: 10),
      const ShutterState(shutPercent: 80),
    ),
    (
      ChannelFunction.rgbLighting,
      const LightState(on: false),
      const LightState(on: true),
    ),
  ]) {
    test('an uncovered ${function.name} is left unchanged', () {
      final channels = [_channel(1, function, state)];
      final result = apply(channels, {1: (state: pushed, online: false)});
      expect(result.single, same(channels.single));
    });
  }
}
