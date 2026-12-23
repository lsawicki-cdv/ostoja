import 'package:flutter_test/flutter_test.dart';
import 'package:ostoja_mobile/domain/entities/channel_state.dart';

void main() {
  lightStateTests();

  group('ThermostatState', () {
    test('states differing in one new field are not equal', () {
      const base = ThermostatState(mode: ThermostatMode.heat);
      expect(base, const ThermostatState(mode: ThermostatMode.heat));
      expect(base, isNot(const ThermostatState(mode: ThermostatMode.cool)));
      expect(
        const ThermostatState(scheduleRunning: true),
        isNot(const ThermostatState(scheduleRunning: false)),
      );
      expect(
        const ThermostatState(temporaryChange: true),
        isNot(const ThermostatState()),
      );
      expect(
        const ThermostatState(targetCool: 24),
        isNot(const ThermostatState(targetCool: 25)),
      );
    });

    test('states differing only in heating or cooling are not equal', () {
      expect(
        const ThermostatState(heating: true),
        isNot(const ThermostatState(heating: false)),
      );
      expect(
        const ThermostatState(cooling: true),
        isNot(const ThermostatState()),
      );
    });

    test('activity needs the flag and an on mode', () {
      for (final schedule in [true, false]) {
        expect(
          ThermostatState(
            mode: ThermostatMode.heat,
            heating: true,
            scheduleRunning: schedule,
          ).activity,
          ThermostatActivity.heating,
        );
      }
      expect(
        const ThermostatState(
          mode: ThermostatMode.cool,
          cooling: true,
        ).activity,
        ThermostatActivity.cooling,
      );
      expect(
        const ThermostatState(
          mode: ThermostatMode.heatCool,
          heating: true,
          cooling: true,
        ).activity,
        ThermostatActivity.heating,
      );
      for (final mode in [ThermostatMode.off, ThermostatMode.notSet, null]) {
        expect(
          ThermostatState(mode: mode, heating: true).activity,
          isNull,
          reason: '$mode',
        );
        expect(
          ThermostatState(mode: mode, cooling: true).activity,
          isNull,
          reason: '$mode',
        );
      }
      expect(const ThermostatState(mode: ThermostatMode.heat).activity, isNull);
      expect(
        const ThermostatState(
          mode: ThermostatMode.heat,
          heating: false,
          cooling: false,
        ).activity,
        isNull,
      );
    });

    test('isOn follows the mode', () {
      expect(const ThermostatState().isOn, isNull);
      expect(const ThermostatState(mode: ThermostatMode.off).isOn, isFalse);
      expect(const ThermostatState(mode: ThermostatMode.notSet).isOn, isFalse);
      for (final m in [
        ThermostatMode.heat,
        ThermostatMode.cool,
        ThermostatMode.heatCool,
      ]) {
        expect(ThermostatState(mode: m).isOn, isTrue, reason: '$m');
      }
    });
  });

  test('every subtype carries its fields and batteryLevel', () {
    const phase = ElectricityMeterPhase(
      number: 1,
      voltage: 230,
      current: 1.5,
      powerActive: 300,
      totalForwardActiveEnergy: 12.5,
    );
    final states = <ChannelState>[
      const SwitchState(on: true, batteryLevel: 5),
      const ShutterState(shutPercent: 40, batteryLevel: 5),
      const ThermostatState(
        temperature: 20,
        targetTemperature: 21,
        batteryLevel: 5,
      ),
      const ClimateState(temperature: 20, humidity: 50, batteryLevel: 5),
      const ScalarState(value: 3.5, batteryLevel: 5),
      const BinaryState(hi: true, batteryLevel: 5),
      const TankState(
        fillLevel: 80,
        warning: false,
        alarm: true,
        invalidSensor: false,
        batteryLevel: 5,
      ),
      const ElectricityMeterState(
        phases: [phase],
        totalCost: 10,
        pricePerUnit: 0.8,
        currency: 'PLN',
        batteryLevel: 5,
      ),
      const ImpulseCounterState(
        calculatedValue: 7,
        unit: 'm3',
        counter: 70,
        totalCost: 10,
        pricePerUnit: 0.8,
        currency: 'PLN',
        batteryLevel: 5,
      ),
      const UnsupportedState(batteryLevel: 5),
    ];
    expect(states.every((s) => s.batteryLevel == 5), isTrue);
    expect((states[6] as TankState).alarm, isTrue);
    expect((states[7] as ElectricityMeterState).phases.single, phase);
    expect((states[8] as ImpulseCounterState).unit, 'm3');
  });

  test(
    'states of every kind differing only in signalStrength are not equal',
    () {
      final kinds = <ChannelState Function(int?)>[
        (s) => SwitchState(signalStrength: s),
        (s) => LightState(signalStrength: s),
        (s) => ShutterState(signalStrength: s),
        (s) => ThermostatState(signalStrength: s),
        (s) => ClimateState(signalStrength: s),
        (s) => ScalarState(signalStrength: s),
        (s) => BinaryState(signalStrength: s),
        (s) => ValveState(signalStrength: s),
        (s) => TankState(signalStrength: s),
        (s) => ElectricityMeterState(signalStrength: s),
        (s) => ImpulseCounterState(signalStrength: s),
        (s) => UnsupportedState(signalStrength: s),
      ];
      for (final kind in kinds) {
        final state = kind(40);
        final reason = '${state.runtimeType}';
        expect(state.signalStrength, 40, reason: reason);
        expect(state, kind(40), reason: reason);
        expect(state, isNot(kind(41)), reason: reason);
        expect(state, isNot(kind(null)), reason: reason);
      }
    },
  );

  test('shutter states differing in tilt or calibration are not equal', () {
    expect(
      const ShutterState(shutPercent: 1, tiltPercent: 2),
      isNot(const ShutterState(shutPercent: 1, tiltPercent: 3)),
    );
    expect(
      const ShutterState(notCalibrated: true),
      isNot(const ShutterState()),
    );
  });

  test('equal fields mean equal states, and hash alike', () {
    expect(const SwitchState(on: true), const SwitchState(on: true));
    expect(
      const SwitchState(on: true).hashCode,
      const SwitchState(on: true).hashCode,
    );
    expect(const SwitchState(on: true), isNot(const SwitchState(on: false)));
    expect(
      const SwitchState(on: true),
      isNot(const SwitchState(on: true, batteryLevel: 1)),
    );
    expect(const UnsupportedState(), const UnsupportedState());
  });

  test('different subtypes are never equal', () {
    expect(const ScalarState(), isNot(const BinaryState()));
    expect(const UnsupportedState(), isNot(const SwitchState()));
  });

  test('meter states compare their phases by value', () {
    const a = ElectricityMeterState(phases: [ElectricityMeterPhase(number: 1)]);
    const b = ElectricityMeterState(phases: [ElectricityMeterPhase(number: 1)]);
    const c = ElectricityMeterState(phases: [ElectricityMeterPhase(number: 2)]);
    expect(a, b);
    expect(a.hashCode, b.hashCode);
    expect(a, isNot(c));
  });
}

void lightStateTests() {
  test('LightStates differing in one field are not equal', () {
    const base = LightState(
      on: true,
      brightness: 60,
      whiteTemperature: 50,
      hue: 120,
      colorBrightness: 80,
    );
    expect(
      base,
      const LightState(
        on: true,
        brightness: 60,
        whiteTemperature: 50,
        hue: 120,
        colorBrightness: 80,
      ),
    );
    for (final other in const [
      LightState(
        on: false,
        brightness: 60,
        whiteTemperature: 50,
        hue: 120,
        colorBrightness: 80,
      ),
      LightState(
        on: true,
        brightness: 61,
        whiteTemperature: 50,
        hue: 120,
        colorBrightness: 80,
      ),
      LightState(
        on: true,
        brightness: 60,
        whiteTemperature: 51,
        hue: 120,
        colorBrightness: 80,
      ),
      LightState(
        on: true,
        brightness: 60,
        whiteTemperature: 50,
        hue: 121,
        colorBrightness: 80,
      ),
      LightState(
        on: true,
        brightness: 60,
        whiteTemperature: 50,
        hue: 120,
        colorBrightness: 81,
      ),
    ]) {
      expect(other, isNot(base));
    }
  });

  test('ValveState.canOpen is true only with both flags false', () {
    expect(
      const ValveState(manuallyClosed: false, flooding: false).canOpen,
      isTrue,
    );
    expect(
      const ValveState(manuallyClosed: true, flooding: false).canOpen,
      isFalse,
    );
    expect(
      const ValveState(manuallyClosed: false, flooding: true).canOpen,
      isFalse,
    );
    expect(const ValveState(manuallyClosed: false).canOpen, isFalse);
    expect(const ValveState(flooding: false).canOpen, isFalse);
    expect(const ValveState().canOpen, isFalse);
  });

  test('ValveState equality includes every field', () {
    const base = ValveState(
      closed: true,
      manuallyClosed: false,
      flooding: false,
      motorProblem: false,
      batteryLevel: 50,
    );
    expect(
      base,
      const ValveState(
        closed: true,
        manuallyClosed: false,
        flooding: false,
        motorProblem: false,
        batteryLevel: 50,
      ),
    );
    for (final other in const [
      ValveState(
        closed: false,
        manuallyClosed: false,
        flooding: false,
        motorProblem: false,
        batteryLevel: 50,
      ),
      ValveState(
        closed: true,
        manuallyClosed: true,
        flooding: false,
        motorProblem: false,
        batteryLevel: 50,
      ),
      ValveState(
        closed: true,
        manuallyClosed: false,
        flooding: true,
        motorProblem: false,
        batteryLevel: 50,
      ),
      ValveState(
        closed: true,
        manuallyClosed: false,
        flooding: false,
        motorProblem: true,
        batteryLevel: 50,
      ),
      ValveState(
        closed: true,
        manuallyClosed: false,
        flooding: false,
        motorProblem: false,
        batteryLevel: 51,
      ),
    ]) {
      expect(other, isNot(base));
    }
  });
}
