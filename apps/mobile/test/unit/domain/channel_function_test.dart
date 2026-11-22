import 'package:flutter_test/flutter_test.dart';
import 'package:ostoja_mobile/domain/entities/channel_action.dart';
import 'package:ostoja_mobile/domain/entities/channel_function.dart';
import 'package:ostoja_mobile/domain/entities/history.dart';
import 'package:ostoja_mobile/domain/entities/state_kind.dart';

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

  test('every G1 and G2 id maps to its function and kind', () {
    const expected = {
      40: (ChannelFunction.thermometer, StateKind.climate),
      42: (ChannelFunction.humidity, StateKind.climate),
      45: (ChannelFunction.humidityAndTemperature, StateKind.climate),
      50: (ChannelFunction.openingSensorGateway, StateKind.binary),
      60: (ChannelFunction.gateSensor, StateKind.binary),
      70: (ChannelFunction.garageDoorSensor, StateKind.binary),
      80: (ChannelFunction.noLiquidSensor, StateKind.binary),
      100: (ChannelFunction.doorSensor, StateKind.binary),
      110: (ChannelFunction.rollerShutter, StateKind.shutter),
      120: (ChannelFunction.rollerShutterSensor, StateKind.binary),
      125: (ChannelFunction.roofWindowSensor, StateKind.binary),
      130: (ChannelFunction.powerSwitch, StateKind.switchKind),
      140: (ChannelFunction.lightSwitch, StateKind.switchKind),
      210: (ChannelFunction.depthSensor, StateKind.scalar),
      220: (ChannelFunction.distanceSensor, StateKind.scalar),
      230: (ChannelFunction.windowSensor, StateKind.binary),
      235: (ChannelFunction.hotelCardSensor, StateKind.binary),
      236: (ChannelFunction.alarmArmamentSensor, StateKind.binary),
      240: (ChannelFunction.mailSensor, StateKind.binary),
      250: (ChannelFunction.windSensor, StateKind.scalar),
      260: (ChannelFunction.pressureSensor, StateKind.scalar),
      270: (ChannelFunction.rainSensor, StateKind.scalar),
      280: (ChannelFunction.weightSensor, StateKind.scalar),
      310: (ChannelFunction.electricityMeter, StateKind.electricityMeter),
      315: (ChannelFunction.icElectricityMeter, StateKind.impulseCounter),
      320: (ChannelFunction.icGasMeter, StateKind.impulseCounter),
      330: (ChannelFunction.icWaterMeter, StateKind.impulseCounter),
      340: (ChannelFunction.icHeatMeter, StateKind.impulseCounter),
      420: (ChannelFunction.thermostat, StateKind.thermostat),
      960: (ChannelFunction.pumpSwitch, StateKind.switchKind),
      970: (ChannelFunction.heatOrColdSourceSwitch, StateKind.switchKind),
      980: (ChannelFunction.container, StateKind.tank),
      981: (ChannelFunction.septicTank, StateKind.tank),
      982: (ChannelFunction.waterTank, StateKind.tank),
      990: (ChannelFunction.containerLevelSensor, StateKind.binary),
      1000: (ChannelFunction.floodSensor, StateKind.binary),
      1010: (ChannelFunction.motionSensor, StateKind.binary),
      1020: (ChannelFunction.binarySensor, StateKind.binary),
    };
    expected.forEach((id, e) {
      expect(ChannelFunction.fromId(id), e.$1, reason: '$id');
      expect(e.$1.kind, e.$2, reason: '$id');
    });
    expect(ChannelFunction.values.length, expected.length + 1);
  });

  test('unsupported has the unsupported kind', () {
    expect(ChannelFunction.fromId(290).kind, StateKind.unsupported);
  });

  test('any other id maps to unsupported', () {
    for (final id in [0, 1, 41, 290, 999, -1]) {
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

  test('historyKind is set for climate and meter functions only', () {
    const expected = {
      ChannelFunction.thermometer: HistoryKind.temperature,
      ChannelFunction.humidity: HistoryKind.humidity,
      ChannelFunction.humidityAndTemperature: HistoryKind.climate,
      ChannelFunction.electricityMeter: HistoryKind.energy,
      ChannelFunction.icElectricityMeter: HistoryKind.counter,
      ChannelFunction.icGasMeter: HistoryKind.counter,
      ChannelFunction.icWaterMeter: HistoryKind.counter,
      ChannelFunction.icHeatMeter: HistoryKind.counter,
    };
    for (final f in ChannelFunction.values) {
      expect(f.historyKind, expected[f], reason: f.name);
    }
    expect(ChannelFunction.thermostat.historyKind, isNull);
    expect(ChannelFunction.unsupported.historyKind, isNull);
  });
}
