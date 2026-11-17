import 'package:flutter_test/flutter_test.dart';
import 'package:ostoja_mobile/domain/entities/channel.dart';
import 'package:ostoja_mobile/domain/entities/channel_function.dart';
import 'package:ostoja_mobile/domain/entities/channel_state.dart';
import 'package:ostoja_mobile/domain/entities/location.dart';
import 'package:ostoja_mobile/entry/flutter/icons/channel_icon.dart';

Channel ch(ChannelFunction f, ChannelState s) => Channel(
  id: 1,
  caption: 'c',
  location: const Location(id: 1, caption: 'l'),
  function: f,
  state: s,
  online: true,
);

void main() {
  int index(ChannelFunction f, ChannelState s, [int count = 3]) =>
      userIconImageIndex(ch(f, s), count);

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
}
