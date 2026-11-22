import 'package:flutter/material.dart';

import '../../domain/entities/channel_function.dart';
import '../../domain/entities/channel_state.dart';
import '../../domain/entities/history.dart';
import '../../domain/entities/state_kind.dart';
import 'pending_tracker.dart';

/// Banners for a failed refresh or history sync.
const cannotReachBanner =
    'Cannot reach the Supla Cloud. Showing the last known state.';
const serverErrorBanner = 'The Supla Cloud had a server error. Will retry.';

/// Shown for a value the cloud reported no reading for.
const noValue = '—';

/// Texts the channel tile and the thermostat screen share.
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

String formatElectricityMeter(ElectricityMeterState s) {
  final energy = s.totalForwardActiveEnergy;
  final power = s.totalPowerActive;
  return '${energy == null ? noValue : '${energy.toStringAsFixed(2)} kWh'}, '
      '${power == null ? noValue : '${power.toStringAsFixed(0)} W'}';
}

String formatImpulseCounter(ImpulseCounterState s) {
  final value = s.calculatedValue;
  if (value == null) return noValue;
  final unit = s.unit;
  final text = value.toStringAsFixed(3);
  return unit == null || unit.isEmpty ? text : '$text $unit';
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
  _ => switch (function.kind) {
    StateKind.switchKind => Icons.power_settings_new,
    StateKind.shutter => Icons.blinds,
    StateKind.thermostat || StateKind.climate => Icons.thermostat,
    StateKind.scalar => Icons.straighten,
    StateKind.binary => Icons.sensors,
    StateKind.tank => Icons.propane_tank,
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
    kind == HistoryKind.energy
        ? 'Total ${formatMeasure(total, 'kWh', 2)}'
        : unit == null || unit.isEmpty
        ? 'Total ${total.toStringAsFixed(3)}'
        : 'Total ${formatMeasure(total, unit, 3)}',
};
