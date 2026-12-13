import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ostoja_mobile/domain/entities/action_kind.dart';
import 'package:ostoja_mobile/domain/entities/channel.dart';
import 'package:ostoja_mobile/domain/entities/channel_function.dart';
import 'package:ostoja_mobile/domain/entities/channel_group.dart';
import 'package:ostoja_mobile/domain/entities/channel_state.dart';
import 'package:ostoja_mobile/domain/entities/history.dart';
import 'package:ostoja_mobile/domain/entities/location.dart';
import 'package:ostoja_mobile/domain/entities/weekly_schedule.dart';
import 'package:ostoja_mobile/entry/flutter/channel_texts.dart';

import '../../support/channel_actions.dart';

Channel _channel(ChannelFunction function, ChannelState state) => Channel(
  id: 1,
  caption: 'C',
  location: const Location(id: 1, caption: 'Home'),
  function: function,
  state: state,
  online: true,
  actions: actionsFor(function),
);

void main() {
  final thermostat = _channel(
    ChannelFunction.thermostat,
    const ThermostatState(temperature: 21, targetTemperature: 21.5),
  );
  final noTarget = _channel(
    ChannelFunction.thermostat,
    const ThermostatState(temperature: 21),
  );
  final both = _channel(
    ChannelFunction.humidityAndTemperature,
    const ClimateState(temperature: 20.5, humidity: 45),
  );
  final humidity = _channel(
    ChannelFunction.humidity,
    const ClimateState(humidity: 45),
  );
  final thermometer = _channel(
    ChannelFunction.thermometer,
    const ClimateState(temperature: 19),
  );
  final meter = _channel(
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
  );
  final counter = _channel(
    ChannelFunction.icWaterMeter,
    const ImpulseCounterState(calculatedValue: 0.5, unit: 'm³'),
  );
  final light = _channel(
    ChannelFunction.lightSwitch,
    const SwitchState(on: true),
  );

  group('card texts', () {
    test('thermostat', () {
      expect(cardPrimary(thermostat), '21.0 °C');
      expect(cardSecondary(thermostat), 'target 21.5 °C');
      expect(cardSecondary(noTarget), 'no target set');
    });

    test('thermostat off, schedule and heat/cool lines', () {
      String? line(ChannelFunction f, ThermostatState s) =>
          cardSecondary(_channel(f, s));
      const t = ChannelFunction.thermostat;
      const hc = ChannelFunction.thermostatHeatCool;
      for (final m in [ThermostatMode.off, ThermostatMode.notSet]) {
        expect(line(t, ThermostatState(mode: m, targetTemperature: 21)), 'off');
      }
      expect(
        line(
          t,
          const ThermostatState(
            mode: ThermostatMode.heat,
            targetTemperature: 21,
          ),
        ),
        'target 21.0 °C',
      );
      expect(
        line(
          t,
          const ThermostatState(
            mode: ThermostatMode.heat,
            scheduleRunning: true,
            targetTemperature: 21,
          ),
        ),
        'schedule, target 21.0 °C',
      );
      const heat20 = 20.0;
      expect(
        line(
          hc,
          const ThermostatState(
            mode: ThermostatMode.heat,
            targetTemperature: heat20,
            targetCool: 24,
          ),
        ),
        'heat 20.0 °C',
      );
      expect(
        line(
          hc,
          const ThermostatState(
            mode: ThermostatMode.cool,
            targetTemperature: heat20,
            targetCool: 24,
          ),
        ),
        'cool 24.0 °C',
      );
      for (final m in [ThermostatMode.heatCool, null]) {
        expect(
          line(
            hc,
            ThermostatState(mode: m, targetTemperature: heat20, targetCool: 24),
          ),
          'heat 20.0 °C, cool 24.0 °C',
        );
      }
      expect(
        line(hc, const ThermostatState(mode: ThermostatMode.heatCool)),
        'no target set',
      );
      expect(
        line(
          hc,
          const ThermostatState(mode: ThermostatMode.heatCool, targetCool: 24),
        ),
        'cool 24.0 °C',
      );
      expect(
        line(
          hc,
          const ThermostatState(
            mode: ThermostatMode.heat,
            scheduleRunning: true,
            targetTemperature: heat20,
          ),
        ),
        'schedule, heat 20.0 °C',
      );
    });

    test('a 422 has the thermostat icon', () {
      expect(builtInIcon(ChannelFunction.thermostatHeatCool), Icons.thermostat);
    });

    test('climate', () {
      expect(cardPrimary(both), '20.5 °C');
      expect(cardSecondary(both), '45 %');
      expect(cardPrimary(humidity), '45 %');
      expect(cardSecondary(humidity), isNull);
      expect(cardPrimary(thermometer), '19.0 °C');
      expect(cardSecondary(thermometer), isNull);
    });

    test('electricity meter and impulse counter', () {
      expect(cardPrimary(meter), '3.75 kWh');
      expect(cardSecondary(meter), '150 W');
      expect(cardPrimary(counter), '0.500 m³');
      expect(cardSecondary(counter), isNull);
    });

    test('every other kind', () {
      expect(cardPrimary(light), 'on');
      expect(cardSecondary(light), isNull);
    });
  });

  group('tileValueText', () {
    test('is today\'s tile value line', () {
      expect(tileValueText(thermostat), '21.0 °C, target 21.5 °C');
      expect(tileValueText(noTarget), '21.0 °C, no target set');
      expect(tileValueText(both), '20.5 °C, 45 %');
      expect(tileValueText(humidity), '45 %');
      expect(tileValueText(thermometer), '19.0 °C');
      expect(tileValueText(meter), '3.75 kWh, 150 W');
      expect(
        tileValueText(meter),
        '${cardPrimary(meter)}, ${cardSecondary(meter)}',
      );
      expect(tileValueText(counter), '0.500 m³');
      expect(tileValueText(light), 'on');
      expect(
        tileValueText(
          _channel(
            ChannelFunction.rollerShutter,
            const ShutterState(shutPercent: 40),
          ),
        ),
        'Shut 40 %',
      );
    });
  });

  group('light value line', () {
    String line(ChannelFunction f, LightState s) =>
        tileValueText(_channel(f, s));

    test('off, unknown and levels', () {
      const dimmer = ChannelFunction.dimmer;
      expect(line(dimmer, const LightState(on: false)), 'off');
      expect(line(dimmer, const LightState()), 'unknown');
      expect(line(dimmer, const LightState(on: true)), 'on');
      expect(
        line(dimmer, const LightState(on: true, brightness: 60)),
        'on, 60 %',
      );
      expect(
        line(
          ChannelFunction.dimmerCct,
          const LightState(on: true, brightness: 60),
        ),
        'on, 60 %',
      );
      expect(
        line(
          ChannelFunction.rgbLighting,
          const LightState(on: true, colorBrightness: 80),
        ),
        'on, colour 80 %',
      );
      expect(
        line(
          ChannelFunction.dimmerAndRgb,
          const LightState(on: true, brightness: 60, colorBrightness: 80),
        ),
        'on, 60 %, colour 80 %',
      );
      expect(
        line(
          ChannelFunction.dimmerCctAndRgb,
          const LightState(on: true, brightness: 60, colorBrightness: 80),
        ),
        'on, 60 %, colour 80 %',
      );
      expect(
        line(
          ChannelFunction.dimmerAndRgb,
          const LightState(on: true, brightness: 0, colorBrightness: 80),
        ),
        'on, 0 %, colour 80 %',
      );
    });

    test('staircase timer and icons', () {
      String timer(bool? on) => tileValueText(
        _channel(ChannelFunction.staircaseTimer, SwitchState(on: on)),
      );
      expect(
        (timer(true), timer(false), timer(null)),
        ('on', 'off', 'unknown'),
      );
      for (final f in [
        ChannelFunction.dimmer,
        ChannelFunction.dimmerCct,
        ChannelFunction.rgbLighting,
        ChannelFunction.dimmerAndRgb,
        ChannelFunction.dimmerCctAndRgb,
      ]) {
        expect(builtInIcon(f), Icons.lightbulb, reason: f.name);
      }
      expect(
        builtInIcon(ChannelFunction.staircaseTimer),
        Icons.power_settings_new,
      );
    });
  });

  group('shutter value line', () {
    String line(ShutterState s) =>
        tileValueText(_channel(ChannelFunction.facadeBlind, s));

    test('position, tilt and calibration', () {
      expect(line(const ShutterState(shutPercent: 40)), 'Shut 40 %');
      expect(
        line(const ShutterState(shutPercent: 40, tiltPercent: 20)),
        'Shut 40 %, tilt 20 %',
      );
      expect(line(const ShutterState()), 'unknown');
      expect(line(const ShutterState(tiltPercent: 20)), 'unknown, tilt 20 %');
      expect(line(const ShutterState(notCalibrated: true)), 'Not calibrated');
    });
  });

  group('formatHistoryAmount', () {
    test('energy, counter with and without a unit', () {
      expect(formatHistoryAmount(2.25, HistoryKind.energy), '2.25 kWh');
      expect(
        formatHistoryAmount(0.5, HistoryKind.counter, unit: 'm³'),
        '0.500 m³',
      );
      expect(formatHistoryAmount(0.5, HistoryKind.counter), '0.500');
      expect(formatHistoryAmount(0.5, HistoryKind.counter, unit: ''), '0.500');
    });

    test('historySummary for meters is Total plus the amount', () {
      const bars = HistoryBars(bars: [], total: 2.25);
      expect(
        historySummary(bars, kind: HistoryKind.energy, humidity: false),
        'Total ${formatHistoryAmount(2.25, HistoryKind.energy)}',
      );
      expect(
        historySummary(
          bars,
          kind: HistoryKind.counter,
          humidity: false,
          unit: 'm³',
        ),
        'Total 2.250 m³',
      );
    });
  });

  group('thermostatStateLine', () {
    String line(ThermostatState s, [ChannelFunction? f, bool online = true]) =>
        thermostatStateLine(f ?? ChannelFunction.thermostat, s, online: online);

    test('appends heating or cooling while online', () {
      const heat = ThermostatMode.heat;
      const cool = ThermostatMode.cool;
      const hc = ChannelFunction.thermostatHeatCool;
      expect(
        line(
          const ThermostatState(
            mode: heat,
            scheduleRunning: false,
            heating: true,
          ),
        ),
        'Manual · heating',
      );
      expect(
        line(
          const ThermostatState(
            mode: cool,
            scheduleRunning: true,
            cooling: true,
          ),
        ),
        'Schedule · cooling',
      );
      expect(
        line(
          const ThermostatState(
            mode: heat,
            scheduleRunning: false,
            heating: true,
          ),
          hc,
        ),
        'Manual, heat · heating',
      );
      expect(
        line(const ThermostatState(mode: heat, heating: true)),
        'unknown · heating',
      );
      expect(
        line(const ThermostatState(mode: ThermostatMode.off, heating: true)),
        'Off',
      );
      expect(
        line(
          const ThermostatState(
            mode: heat,
            scheduleRunning: false,
            heating: true,
          ),
          null,
          false,
        ),
        'Manual',
      );
    });

    test('420 reads off, schedule, manual or unknown', () {
      for (final m in [ThermostatMode.off, ThermostatMode.notSet]) {
        expect(line(ThermostatState(mode: m)), 'Off');
      }
      const heat = ThermostatMode.heat;
      expect(
        line(const ThermostatState(mode: heat, scheduleRunning: true)),
        'Schedule',
      );
      expect(
        line(
          const ThermostatState(
            mode: heat,
            scheduleRunning: true,
            temporaryChange: true,
          ),
        ),
        'Schedule, temporary change',
      );
      expect(
        line(const ThermostatState(mode: heat, scheduleRunning: false)),
        'Manual',
      );
      expect(line(const ThermostatState(scheduleRunning: false)), 'unknown');
      expect(line(const ThermostatState(mode: heat)), 'unknown');
    });

    test('422 adds its mode, except when off or unknown', () {
      const hc = ChannelFunction.thermostatHeatCool;
      ThermostatState s(ThermostatMode? m, bool? sched) =>
          ThermostatState(mode: m, scheduleRunning: sched);
      expect(line(s(ThermostatMode.heat, false), hc), 'Manual, heat');
      expect(line(s(ThermostatMode.cool, true), hc), 'Schedule, cool');
      expect(
        line(s(ThermostatMode.heatCool, false), hc),
        'Manual, heat and cool',
      );
      expect(line(s(ThermostatMode.off, false), hc), 'Off');
      expect(line(s(ThermostatMode.notSet, true), hc), 'Off');
      expect(line(s(ThermostatMode.heat, null), hc), 'unknown');
      expect(line(s(null, false), hc), 'unknown');
    });
  });

  group('scheduleRangeText', () {
    const schedule = WeeklySchedule(
      quarters: [],
      programs: {
        1: Program(mode: ThermostatMode.heat, heat: 21.0, cool: 25.0),
        2: Program(mode: ThermostatMode.cool, heat: 18.0, cool: 26.0),
        3: Program(mode: ThermostatMode.heatCool, heat: 20.0, cool: 24.0),
        4: Program(mode: ThermostatMode.heat),
        5: Program(mode: ThermostatMode.heatCool, heat: 20.0),
      },
    );
    String text(int program, [int start = 360, int end = 480]) =>
        scheduleRangeText(
          ScheduleRange(start: start, end: end, program: program),
          schedule,
        );

    test('a heat program shows its heat setpoint', () {
      expect(text(1), '06:00–08:00  Program 1 · 21.0 °C');
    });

    test('a cool program shows its cool setpoint', () {
      expect(text(2), '06:00–08:00  Program 2 · 26.0 °C');
    });

    test('a heat-and-cool program shows both', () {
      expect(text(3), '06:00–08:00  Program 3 · heat 20.0 °C, cool 24.0 °C');
    });

    test('a missing setpoint is left out', () {
      expect(text(4), '06:00–08:00  Program 4');
      expect(text(5), '06:00–08:00  Program 5 · heat 20.0 °C');
      expect(text(9), '06:00–08:00  Program 9');
    });

    test('program 0 is off and the day ends at 24:00', () {
      expect(text(0, 1320, 1440), '22:00–24:00  off');
    });
  });

  group('programText', () {
    test('HEAT and COOL show the setpoint the mode uses', () {
      expect(
        programText(1, const Program(mode: ThermostatMode.heat, heat: 21)),
        'Program 1 · 21.0 °C',
      );
      expect(
        programText(
          2,
          const Program(mode: ThermostatMode.cool, heat: 18, cool: 26),
        ),
        'Program 2 · 26.0 °C',
      );
    });

    test('HEAT_COOL shows both', () {
      expect(
        programText(
          3,
          const Program(mode: ThermostatMode.heatCool, heat: 20, cool: 24),
        ),
        'Program 3 · heat 20.0 °C, cool 24.0 °C',
      );
    });

    test('NOT_SET and OFF show only the number', () {
      expect(
        programText(4, const Program(mode: ThermostatMode.notSet)),
        'Program 4',
      );
      expect(
        programText(5, const Program(mode: ThermostatMode.off, heat: 20)),
        'Program 5',
      );
    });
  });

  group('open and close functions', () {
    test('a gate reads Closed, Open or a dash', () {
      for (final (hi, text) in [
        (true, 'Closed'),
        (false, 'Open'),
        (null, '—'),
      ]) {
        final c = _channel(ChannelFunction.gate, BinaryState(hi: hi));
        expect(tileValueText(c), text);
        expect(cardSecondary(c), isNull);
      }
    });

    test('a valve reads Closed, Open or a dash', () {
      for (final (closed, text) in [
        (true, 'Closed'),
        (false, 'Open'),
        (null, '—'),
      ]) {
        final c = _channel(ChannelFunction.valve, ValveState(closed: closed));
        expect(cardPrimary(c), text);
      }
    });

    test('a valve secondary line is the first true flag', () {
      String? line(ValveState s) =>
          cardSecondary(_channel(ChannelFunction.valve, s));
      expect(
        line(
          const ValveState(
            flooding: true,
            manuallyClosed: true,
            motorProblem: true,
          ),
        ),
        'Flood alarm',
      );
      expect(
        line(const ValveState(manuallyClosed: true, motorProblem: true)),
        'Closed by hand',
      );
      expect(line(const ValveState(motorProblem: true)), 'Motor problem');
      expect(
        line(
          const ValveState(
            flooding: false,
            manuallyClosed: false,
            motorProblem: false,
          ),
        ),
        isNull,
      );
      expect(line(const ValveState()), isNull);
    });

    test('the valve secondary line is in the value text', () {
      final c = _channel(
        ChannelFunction.valve,
        const ValveState(closed: true, flooding: true),
      );
      expect(tileValueText(c), 'Closed, Flood alarm');
    });

    test('built-in icons by function', () {
      expect(builtInIcon(ChannelFunction.gatewayLock), Icons.lock);
      expect(builtInIcon(ChannelFunction.doorLock), Icons.lock);
      expect(builtInIcon(ChannelFunction.gate), Icons.fence);
      expect(builtInIcon(ChannelFunction.garageDoor), Icons.garage);
      expect(builtInIcon(ChannelFunction.rollerGarageDoor), Icons.garage);
      expect(builtInIcon(ChannelFunction.valve), Icons.plumbing);
    });
  });

  group('actionLabel', () {
    test('covers say Reveal, Shut, Stop', () {
      const f = ChannelFunction.rollerShutter;
      expect(actionLabel(f, ActionKind.reveal), 'Reveal');
      expect(actionLabel(f, ActionKind.shut), 'Shut');
      expect(actionLabel(f, ActionKind.stop), 'Stop');
    });

    test('the roller garage door says Open, Close, Stop', () {
      const f = ChannelFunction.rollerGarageDoor;
      expect(actionLabel(f, ActionKind.reveal), 'Open');
      expect(actionLabel(f, ActionKind.shut), 'Close');
      expect(actionLabel(f, ActionKind.stop), 'Stop');
    });

    test('open, close and open/close', () {
      const f = ChannelFunction.gate;
      expect(actionLabel(f, ActionKind.open), 'Open');
      expect(actionLabel(f, ActionKind.close), 'Close');
      expect(actionLabel(f, ActionKind.openClose), 'Open/close');
    });

    test('shutPartially is Set position', () {
      for (final f in [
        ChannelFunction.rollerShutter,
        ChannelFunction.rollerGarageDoor,
      ]) {
        expect(actionLabel(f, ActionKind.shutPartially), 'Set position');
      }
    });
  });

  group('groupSummaryText', () {
    ChannelGroup group(ChannelFunction f, List<GroupMember> members) =>
        ChannelGroup(
          id: 1,
          caption: 'G',
          location: const Location(id: 1, caption: 'Home'),
          function: f,
          actions: const {},
          members: members,
        );
    GroupMember member(ChannelState s, {bool online = true}) =>
        GroupMember(channelId: 1, online: online, state: s);
    const on = SwitchState(on: true);

    test('counts active of known', () {
      final g = group(ChannelFunction.powerSwitch, [
        member(on),
        member(on),
        member(const SwitchState(on: false)),
      ]);
      expect(groupSummaryText(g.summary), '2 of 3 on');
    });

    test('adds the offline count', () {
      final g = group(ChannelFunction.valve, [
        for (var i = 0; i < 3; i++) member(const ValveState(closed: true)),
        member(const ValveState(), online: false),
      ]);
      expect(groupSummaryText(g.summary), '3 of 3 closed · 1 offline');
    });

    test('says All offline when every member is offline', () {
      final g = group(ChannelFunction.powerSwitch, [
        member(on, online: false),
        member(on, online: false),
      ]);
      expect(groupSummaryText(g.summary), 'All offline');
    });

    test('says No state without members or a value', () {
      expect(
        groupSummaryText(group(ChannelFunction.powerSwitch, []).summary),
        'No state',
      );
      final g = group(ChannelFunction.thermometer, [
        member(const ClimateState(temperature: 20)),
      ]);
      expect(groupSummaryText(g.summary), 'No state');
    });
  });
}
