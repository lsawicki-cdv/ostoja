import 'package:flutter_test/flutter_test.dart';
import 'package:ostoja_mobile/domain/entities/channel_action.dart';
import 'package:ostoja_mobile/domain/entities/channel_function.dart';

void main() {
  test('cloud function ids map to their functions', () {
    expect(ChannelFunction.fromId(40), ChannelFunction.thermometer);
    expect(ChannelFunction.fromId(45), ChannelFunction.humidityAndTemperature);
    expect(ChannelFunction.fromId(110), ChannelFunction.rollerShutter);
    expect(ChannelFunction.fromId(130), ChannelFunction.powerSwitch);
    expect(ChannelFunction.fromId(140), ChannelFunction.lightSwitch);
    expect(ChannelFunction.fromId(420), ChannelFunction.thermostat);
    expect(ChannelFunction.fromId(960), ChannelFunction.pumpSwitch);
    expect(ChannelFunction.fromId(970), ChannelFunction.heatOrColdSourceSwitch);
  });

  test('any other id maps to unsupported', () {
    for (final id in [0, 1, 41, 100, 999, -1]) {
      expect(ChannelFunction.fromId(id), ChannelFunction.unsupported);
    }
  });

  test('controllable and read-only functions', () {
    const controllable = {
      ChannelFunction.powerSwitch,
      ChannelFunction.lightSwitch,
      ChannelFunction.rollerShutter,
      ChannelFunction.thermostat,
    };
    for (final f in ChannelFunction.values) {
      expect(f.isControllable, controllable.contains(f), reason: '$f');
    }
    expect(ChannelFunction.thermometer.isControllable, isFalse);
    expect(ChannelFunction.pumpSwitch.isControllable, isFalse);
    expect(ChannelFunction.unsupported.isControllable, isFalse);
  });

  test('actions offered in the UI per function', () {
    final actions = <ChannelAction>[
      const TurnOn(),
      const TurnOff(),
      const Reveal(),
      const Shut(),
      const Stop(),
      const SetTemperature(21),
    ];
    Set<Type> offered(ChannelFunction f) =>
        actions.where(f.offers).map((a) => a.runtimeType).toSet();

    expect(offered(ChannelFunction.powerSwitch), {TurnOn, TurnOff});
    expect(offered(ChannelFunction.lightSwitch), {TurnOn, TurnOff});
    expect(offered(ChannelFunction.rollerShutter), {Reveal, Shut, Stop});
    expect(offered(ChannelFunction.thermostat), {SetTemperature});
    for (final f in [
      ChannelFunction.thermometer,
      ChannelFunction.humidityAndTemperature,
      ChannelFunction.pumpSwitch,
      ChannelFunction.heatOrColdSourceSwitch,
      ChannelFunction.unsupported,
    ]) {
      expect(offered(f), isEmpty, reason: '$f');
    }
  });
}
