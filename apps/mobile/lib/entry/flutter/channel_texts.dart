import 'package:flutter/material.dart';

import '../../domain/entities/action_kind.dart';
import '../../domain/entities/channel.dart';
import '../../domain/entities/channel_function.dart';
import '../../domain/entities/channel_group.dart';
import '../../domain/entities/channel_state.dart';
import '../../domain/entities/history.dart';
import '../../domain/entities/state_kind.dart';
import '../../domain/entities/weekly_schedule.dart';
import 'pending_tracker.dart';

/// Banners for a failed refresh or history sync.
const cannotReachBanner =
    'Cannot reach the Supla Cloud. Showing the last known state.';
const serverErrorBanner = 'The Supla Cloud had a server error. Will retry.';

/// Shown for a value the cloud reported no reading for.
const noValue = '—';

/// Texts the channel card and the thermostat screen share.
String formatTemperature(double? celsius) =>
    celsius == null ? noValue : '${celsius.toStringAsFixed(1)} °C';

String formatHumidity(double? percent) =>
    percent == null ? noValue : '${percent.toStringAsFixed(0)} %';

/// Value with the unit and decimals of the function; weight switches to kg
/// from 2000 g.
String formatScalar(ChannelFunction function, double? value) {
  if (value == null) return noValue;
  return switch (function) {
    ChannelFunction.windSensor => '${value.toStringAsFixed(1)} m/s',
    ChannelFunction.pressureSensor => '${value.toStringAsFixed(0)} hPa',
    ChannelFunction.rainSensor => '${value.toStringAsFixed(2)} mm',
    ChannelFunction.weightSensor =>
      value >= 2000
          ? '${(value / 1000).toStringAsFixed(2)} kg'
          : '${value.toStringAsFixed(0)} g',
    _ => '${value.toStringAsFixed(2)} m',
  };
}

/// The label of a binary sensor for `hi` true or false.
String formatBinary(ChannelFunction function, bool? hi) {
  if (hi == null) return noValue;
  final (whenHi, whenLo) = switch (function) {
    ChannelFunction.noLiquidSensor ||
    ChannelFunction.containerLevelSensor ||
    ChannelFunction.floodSensor => ('Alarm', 'OK'),
    ChannelFunction.motionSensor => ('Motion', 'No motion'),
    ChannelFunction.mailSensor => ('Mail', 'Empty'),
    ChannelFunction.hotelCardSensor => ('Card in', 'No card'),
    ChannelFunction.alarmArmamentSensor => ('Armed', 'Disarmed'),
    ChannelFunction.binarySensor => ('On', 'Off'),
    _ => ('Closed', 'Open'),
  };
  return hi ? whenHi : whenLo;
}

String formatTank(TankState s) {
  if (s.invalidSensor == true) return 'Sensor error';
  final level = s.fillLevel == null ? noValue : '${s.fillLevel} %';
  final flag = s.alarm == true
      ? 'Alarm'
      : s.warning == true
      ? 'Warning'
      : null;
  return flag == null ? level : '$level, $flag';
}

/// A number with its unit and decimals; [noValue] when null.
String formatMeasure(double? value, String unit, int decimals) =>
    value == null ? noValue : '${value.toStringAsFixed(decimals)} $unit';

String formatImpulseCounter(ImpulseCounterState s) {
  final value = s.calculatedValue;
  if (value == null) return noValue;
  final unit = s.unit;
  final text = value.toStringAsFixed(3);
  return unit == null || unit.isEmpty ? text : '$text $unit';
}

/// The button label and confirmation verb of [kind] on [function].
String actionLabel(ChannelFunction function, ActionKind kind) {
  final garage = function == ChannelFunction.rollerGarageDoor;
  return switch (kind) {
    ActionKind.reveal => garage ? 'Open' : 'Reveal',
    ActionKind.shut => garage ? 'Close' : 'Shut',
    ActionKind.stop => 'Stop',
    ActionKind.shutPartially => 'Set position',
    ActionKind.open => 'Open',
    ActionKind.close => 'Close',
    ActionKind.openClose => 'Open/close',
    ActionKind.turnOn => 'Turn on',
    ActionKind.turnOff => 'Turn off',
    ActionKind.setTemperature ||
    ActionKind.setTemperatures => 'Set temperature',
    ActionKind.switchToProgram => 'Switch to schedule',
    ActionKind.switchToManual => 'Switch to manual',
    ActionKind.setLight => 'Set light',
  };
}

/// The text for a pending action; null when nothing is pending.
String? pendingText(PendingStatus? status) => switch (status) {
  PendingStatus.pending => 'pending',
  PendingStatus.notConfirmed => 'Not confirmed by the device',
  null => null,
};

/// The built-in leading icon of a function.
IconData builtInIcon(ChannelFunction function) => switch (function) {
  ChannelFunction.humidity => Icons.water_drop,
  ChannelFunction.windSensor => Icons.air,
  ChannelFunction.pressureSensor => Icons.speed,
  ChannelFunction.rainSensor => Icons.umbrella,
  ChannelFunction.weightSensor => Icons.scale,
  ChannelFunction.icGasMeter ||
  ChannelFunction.icHeatMeter => Icons.local_fire_department,
  ChannelFunction.icWaterMeter => Icons.water,
  ChannelFunction.gatewayLock || ChannelFunction.doorLock => Icons.lock,
  ChannelFunction.gate => Icons.fence,
  ChannelFunction.garageDoor ||
  ChannelFunction.rollerGarageDoor => Icons.garage,
  ChannelFunction.valve => Icons.plumbing,
  _ => switch (function.kind) {
    StateKind.switchKind => Icons.power_settings_new,
    StateKind.light => Icons.lightbulb,
    StateKind.shutter => Icons.blinds,
    StateKind.thermostat || StateKind.climate => Icons.thermostat,
    StateKind.scalar => Icons.straighten,
    StateKind.binary => Icons.sensors,
    StateKind.tank => Icons.propane_tank,
    StateKind.valve => Icons.plumbing,
    StateKind.electricityMeter || StateKind.impulseCounter => Icons.bolt,
    StateKind.unsupported => Icons.help_outline,
  },
};

/// Shown under the chart when the range holds no samples.
const noHistory = 'No history for this period';

String historyRangeLabel(HistoryRange range) => switch (range) {
  HistoryRange.day => '24 h',
  HistoryRange.week => '7 d',
  HistoryRange.month => '30 d',
};

String historySeriesLabel(HistorySeries series) => switch (series) {
  HistorySeries.temperature => 'Temperature',
  HistorySeries.humidity => 'Humidity',
};

/// A line's value with its unit; temperature unless [humidity].
String formatHistoryValue(double? value, {required bool humidity}) =>
    humidity ? formatHumidity(value) : formatTemperature(value);

/// An energy total or counter amount; the counter shows its unit when set.
String formatHistoryAmount(double value, HistoryKind kind, {String? unit}) =>
    kind == HistoryKind.energy
    ? formatMeasure(value, 'kWh', 2)
    : formatMeasure(value, unit ?? '', 3).trim();

/// The text under the chart. [unit] is an impulse counter's current unit.
String historySummary(
  HistoryChart chart, {
  required HistoryKind kind,
  required bool humidity,
  String? unit,
}) => switch (chart) {
  HistoryLine(:final min, :final max, :final latest) =>
    'Min ${formatHistoryValue(min, humidity: humidity)} · '
        'Max ${formatHistoryValue(max, humidity: humidity)} · '
        'Latest ${formatHistoryValue(latest, humidity: humidity)}',
  HistoryBars(:final total) =>
    'Total ${formatHistoryAmount(total, kind, unit: unit)}',
};

/// "off", "unknown", or "on" followed by the levels the function has.
String formatLight(ChannelFunction function, LightState s) {
  if (s.on == null) return 'unknown';
  if (!s.on!) return 'off';
  return [
    'on',
    if (function.hasDimmer && s.brightness != null) '${s.brightness} %',
    if (function.hasRgb && s.colorBrightness != null)
      'colour ${s.colorBrightness} %',
  ].join(', ');
}

/// "Shut 40 %" or "unknown", plus ", tilt 20 %"; "Not calibrated" when so.
String formatShutter(ShutterState s) {
  if (s.notCalibrated) return 'Not calibrated';
  final shut = s.shutPercent == null ? 'unknown' : 'Shut ${s.shutPercent} %';
  return s.tiltPercent == null ? shut : '$shut, tilt ${s.tiltPercent} %';
}

/// The value line of a channel card (its semantics value): primary and secondary text joined by a comma.
String tileValueText(Channel channel) => switch (channel.state) {
  ClimateState(:final temperature, :final humidity) =>
    switch (channel.function) {
      ChannelFunction.humidity => formatHumidity(humidity),
      ChannelFunction.humidityAndTemperature =>
        '${formatTemperature(temperature)}, ${formatHumidity(humidity)}',
      _ => formatTemperature(temperature),
    },
  SwitchState(:final on) => switch (on) {
    true => 'on',
    false => 'off',
    null => 'unknown',
  },
  final LightState s => formatLight(channel.function, s),
  final ShutterState s => formatShutter(s),
  ThermostatState(:final temperature) =>
    '${formatTemperature(temperature)}, ${cardSecondary(channel)}',
  ScalarState(:final value) => formatScalar(channel.function, value),
  BinaryState(:final hi) => formatBinary(channel.function, hi),
  final TankState s => formatTank(s),
  ValveState() => [cardPrimary(channel), ?cardSecondary(channel)].join(', '),
  ElectricityMeterState() =>
    '${cardPrimary(channel)}, ${cardSecondary(channel)}',
  final ImpulseCounterState s => formatImpulseCounter(s),
  UnsupportedState() => 'unsupported in this version',
};

/// The large value on a card.
String cardPrimary(Channel channel) => switch (channel.state) {
  ThermostatState(:final temperature) => formatTemperature(temperature),
  ClimateState(:final temperature)
      when channel.function == ChannelFunction.humidityAndTemperature =>
    formatTemperature(temperature),
  ValveState(:final closed) => switch (closed) {
    true => 'Closed',
    false => 'Open',
    null => noValue,
  },
  ElectricityMeterState(:final totalForwardActiveEnergy) => formatMeasure(
    totalForwardActiveEnergy,
    'kWh',
    2,
  ),
  _ => tileValueText(channel),
};

/// The small line under the primary value; null when the card has none.
String? cardSecondary(Channel channel) => switch (channel.state) {
  final ThermostatState s => _thermostatLine(channel.function, s),
  ClimateState(:final humidity)
      when channel.function == ChannelFunction.humidityAndTemperature =>
    formatHumidity(humidity),
  ElectricityMeterState(:final totalPowerActive) => formatMeasure(
    totalPowerActive,
    'W',
    0,
  ),
  ValveState(:final flooding, :final manuallyClosed, :final motorProblem) =>
    flooding == true
        ? 'Flood alarm'
        : manuallyClosed == true
        ? 'Closed by hand'
        : motorProblem == true
        ? 'Motor problem'
        : null,
  _ => null,
};

String _thermostatLine(ChannelFunction function, ThermostatState s) {
  if (s.isOn == false) return 'off';
  final heat = s.targetTemperature;
  final cool = s.targetCool;
  final targets = function == ChannelFunction.thermostatHeatCool
      ? [
          if (s.mode != ThermostatMode.cool && heat != null)
            'heat ${formatTemperature(heat)}',
          if (s.mode != ThermostatMode.heat && cool != null)
            'cool ${formatTemperature(cool)}',
        ].join(', ')
      : heat == null
      ? ''
      : 'target ${formatTemperature(heat)}';
  return '${s.scheduleRunning == true ? 'schedule, ' : ''}'
      '${targets.isEmpty ? 'no target set' : targets}';
}

/// The spoken word for what a thermostat is doing.
String thermostatActivityWord(ThermostatActivity a) => switch (a) {
  ThermostatActivity.heating => 'heating',
  ThermostatActivity.cooling => 'cooling',
};

/// The thermostat screen's state line; a 422 adds its mode, and an online
/// thermostat adds " · heating" or " · cooling".
String thermostatStateLine(
  ChannelFunction function,
  ThermostatState s, {
  required bool online,
}) {
  final base = _thermostatMode(function, s);
  if (!online) return base;
  final a = s.activity;
  return a == null ? base : '$base · ${thermostatActivityWord(a)}';
}

String _thermostatMode(ChannelFunction function, ThermostatState s) {
  if (s.isOn == false) return 'Off';
  final running = s.scheduleRunning;
  if (s.mode == null || running == null) return 'unknown';
  final base = !running
      ? 'Manual'
      : s.temporaryChange
      ? 'Schedule, temporary change'
      : 'Schedule';
  if (function != ChannelFunction.thermostatHeatCool) return base;
  final mode = switch (s.mode!) {
    ThermostatMode.heat => 'heat',
    ThermostatMode.cool => 'cool',
    _ => 'heat and cool',
  };
  return '$base, $mode';
}

/// "06:00" for minutes of the day; 1440 is "24:00".
String clockText(int minutes) =>
    '${(minutes ~/ 60).toString().padLeft(2, '0')}:'
    '${(minutes % 60).toString().padLeft(2, '0')}';

/// "06:00–08:00  Program 1 · 21.0 °C"; program 0 is "off".
String scheduleRangeText(ScheduleRange range, WeeklySchedule schedule) {
  final time = '${clockText(range.start)}–${clockText(range.end)}';
  if (range.program == 0) return '$time  off';
  return '$time  ${programText(range.program, schedule.programs[range.program])}';
}

/// "Program 1 · 21.0 °C" (the setpoint the mode uses), "Program 1 · heat
/// 20.0 °C, cool 24.0 °C" or "Program 1".
String programText(int key, Program? program) {
  final heat = program?.heat;
  final cool = program?.cool;
  final setpoints = switch (program?.mode) {
    ThermostatMode.heat => [if (heat != null) formatTemperature(heat)],
    ThermostatMode.cool => [if (cool != null) formatTemperature(cool)],
    ThermostatMode.heatCool => [
      if (heat != null) 'heat ${formatTemperature(heat)}',
      if (cool != null) 'cool ${formatTemperature(cool)}',
    ],
    _ => <String>[],
  };
  return 'Program $key${setpoints.isEmpty ? '' : ' · ${setpoints.join(', ')}'}';
}

/// One line for a group card, from its [GroupSummary].
String groupSummaryText(GroupSummary s) {
  if (s.total > 0 && s.offline == s.total) return 'All offline';
  final parts = [
    if (s.known > 0) '${s.active} of ${s.known} ${s.word}',
    if (s.offline > 0) '${s.offline} offline',
  ];
  return parts.isEmpty ? 'No state' : parts.join(' · ');
}
