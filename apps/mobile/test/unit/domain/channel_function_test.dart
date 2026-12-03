import 'package:flutter_test/flutter_test.dart';
import 'package:ostoja_mobile/domain/entities/action_kind.dart';
import 'package:ostoja_mobile/domain/entities/channel_function.dart';
import 'package:ostoja_mobile/domain/entities/history.dart';
import 'package:ostoja_mobile/domain/entities/state_kind.dart';

const lights = [
  ChannelFunction.dimmer,
  ChannelFunction.dimmerCct,
  ChannelFunction.rgbLighting,
  ChannelFunction.dimmerAndRgb,
  ChannelFunction.dimmerCctAndRgb,
];

const covers = [
  ChannelFunction.rollerShutter,
  ChannelFunction.roofWindow,
  ChannelFunction.facadeBlind,
  ChannelFunction.terraceAwning,
  ChannelFunction.projectorScreen,
  ChannelFunction.curtain,
  ChannelFunction.verticalBlind,
];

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
      115: (ChannelFunction.roofWindow, StateKind.shutter),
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
      422: (ChannelFunction.thermostatHeatCool, StateKind.thermostat),
      960: (ChannelFunction.pumpSwitch, StateKind.switchKind),
      970: (ChannelFunction.heatOrColdSourceSwitch, StateKind.switchKind),
      900: (ChannelFunction.facadeBlind, StateKind.shutter),
      910: (ChannelFunction.terraceAwning, StateKind.shutter),
      920: (ChannelFunction.projectorScreen, StateKind.shutter),
      930: (ChannelFunction.curtain, StateKind.shutter),
      940: (ChannelFunction.verticalBlind, StateKind.shutter),
      980: (ChannelFunction.container, StateKind.tank),
      981: (ChannelFunction.septicTank, StateKind.tank),
      982: (ChannelFunction.waterTank, StateKind.tank),
      990: (ChannelFunction.containerLevelSensor, StateKind.binary),
      1000: (ChannelFunction.floodSensor, StateKind.binary),
      1010: (ChannelFunction.motionSensor, StateKind.binary),
      1020: (ChannelFunction.binarySensor, StateKind.binary),
      180: (ChannelFunction.dimmer, StateKind.light),
      185: (ChannelFunction.dimmerCct, StateKind.light),
      190: (ChannelFunction.rgbLighting, StateKind.light),
      200: (ChannelFunction.dimmerAndRgb, StateKind.light),
      205: (ChannelFunction.dimmerCctAndRgb, StateKind.light),
      300: (ChannelFunction.staircaseTimer, StateKind.switchKind),
    };
    expected.forEach((id, e) {
      expect(ChannelFunction.fromId(id), e.$1, reason: '$id');
      expect(e.$1.kind, e.$2, reason: '$id');
    });
    // The six open and close functions are checked in their own group.
    expect(ChannelFunction.values.length, expected.length + 7);
  });

  test('hasTilt only for facade and vertical blinds', () {
    for (final f in ChannelFunction.values) {
      expect(
        f.hasTilt,
        f == ChannelFunction.facadeBlind || f == ChannelFunction.verticalBlind,
        reason: f.name,
      );
    }
  });

  test('light parts by function', () {
    for (final f in ChannelFunction.values) {
      expect(
        f.hasDimmer,
        const {
          ChannelFunction.dimmer,
          ChannelFunction.dimmerCct,
          ChannelFunction.dimmerAndRgb,
          ChannelFunction.dimmerCctAndRgb,
        }.contains(f),
        reason: f.name,
      );
      expect(
        f.hasCct,
        f == ChannelFunction.dimmerCct || f == ChannelFunction.dimmerCctAndRgb,
        reason: f.name,
      );
      expect(
        f.hasRgb,
        const {
          ChannelFunction.rgbLighting,
          ChannelFunction.dimmerAndRgb,
          ChannelFunction.dimmerCctAndRgb,
        }.contains(f),
        reason: f.name,
      );
    }
  });

  test('unsupported has the unsupported kind', () {
    expect(ChannelFunction.fromId(290).kind, StateKind.unsupported);
  });

  test('any other id maps to unsupported', () {
    for (final id in [0, 1, 41, 290, 999, -1]) {
      expect(ChannelFunction.fromId(id), ChannelFunction.unsupported);
    }
  });

  test('actions supported per function', () {
    Set<ActionKind> supported(ChannelFunction f) => {
      for (final k in ActionKind.values)
        if (f.supports(k)) k,
    };

    expect(supported(ChannelFunction.powerSwitch), {
      ActionKind.turnOn,
      ActionKind.turnOff,
    });
    expect(supported(ChannelFunction.lightSwitch), {
      ActionKind.turnOn,
      ActionKind.turnOff,
    });
    for (final f in covers) {
      expect(supported(f), {
        ActionKind.reveal,
        ActionKind.shut,
        ActionKind.stop,
        ActionKind.shutPartially,
      }, reason: f.name);
    }
    expect(supported(ChannelFunction.thermostat), {
      ActionKind.turnOn,
      ActionKind.turnOff,
      ActionKind.switchToProgram,
      ActionKind.switchToManual,
      ActionKind.setTemperature,
    });
    expect(supported(ChannelFunction.thermostatHeatCool), {
      ActionKind.turnOn,
      ActionKind.turnOff,
      ActionKind.switchToProgram,
      ActionKind.switchToManual,
      ActionKind.setTemperatures,
    });
    for (final f in lights) {
      expect(supported(f), {
        ActionKind.turnOn,
        ActionKind.turnOff,
        ActionKind.setLight,
      }, reason: f.name);
    }
    expect(supported(ChannelFunction.staircaseTimer), {
      ActionKind.turnOn,
      ActionKind.turnOff,
    });
    for (final f in ChannelFunction.values.where(
      (f) => !{
        ChannelFunction.powerSwitch,
        ChannelFunction.lightSwitch,
        ChannelFunction.thermostat,
        ChannelFunction.thermostatHeatCool,
        ChannelFunction.staircaseTimer,
        ...lights,
        ...covers,
        ChannelFunction.rollerGarageDoor,
        ChannelFunction.gatewayLock,
        ChannelFunction.gate,
        ChannelFunction.garageDoor,
        ChannelFunction.doorLock,
        ChannelFunction.valve,
      }.contains(f),
    )) {
      expect(supported(f), isEmpty, reason: '$f');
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

  group('open and close functions', () {
    const six = {
      10: (ChannelFunction.gatewayLock, StateKind.binary),
      20: (ChannelFunction.gate, StateKind.binary),
      30: (ChannelFunction.garageDoor, StateKind.binary),
      90: (ChannelFunction.doorLock, StateKind.binary),
      500: (ChannelFunction.valve, StateKind.valve),
      950: (ChannelFunction.rollerGarageDoor, StateKind.shutter),
    };

    test('ids map to their function and kind', () {
      six.forEach((id, e) {
        expect(ChannelFunction.fromId(id), e.$1);
        expect(e.$1.kind, e.$2);
      });
      expect(ChannelFunction.rollerGarageDoor.hasTilt, isFalse);
      expect(
        {
          for (final k in ActionKind.values)
            if (ChannelFunction.rollerGarageDoor.supports(k)) k,
        },
        {
          ActionKind.reveal,
          ActionKind.shut,
          ActionKind.stop,
          ActionKind.shutPartially,
        },
      );
    });

    test('supports the open and close kinds per function', () {
      Set<ActionKind> supported(ChannelFunction f) => {
        for (final k in ActionKind.values)
          if (f.supports(k)) k,
      };
      const all = {ActionKind.open, ActionKind.close, ActionKind.openClose};
      expect(supported(ChannelFunction.gatewayLock), {ActionKind.open});
      expect(supported(ChannelFunction.doorLock), {ActionKind.open});
      expect(supported(ChannelFunction.gate), all);
      expect(supported(ChannelFunction.garageDoor), all);
      expect(supported(ChannelFunction.valve), {
        ActionKind.open,
        ActionKind.close,
      });
    });

    test('needsConfirmation is true except stop, only on the six', () {
      for (final f in ChannelFunction.values) {
        for (final k in ActionKind.values) {
          final expected =
              six.values.any((e) => e.$1 == f) && k != ActionKind.stop;
          expect(f.needsConfirmation(k), expected, reason: '$f $k');
        }
      }
    });
  });
}
