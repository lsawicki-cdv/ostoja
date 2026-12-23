/// What a channel reports, by the kind of its function. Null fields mean the
/// cloud reported no value. [batteryLevel] and [signalStrength] are 0–100 or
/// null.
sealed class ChannelState {
  const ChannelState({this.batteryLevel, this.signalStrength});

  final int? batteryLevel;
  final int? signalStrength;

  /// The fields that make two states equal, the base class's included.
  List<Object?> get _fields;

  @override
  bool operator ==(Object other) =>
      other.runtimeType == runtimeType &&
      other is ChannelState &&
      _listEquals(other._fields, _fields);

  @override
  int get hashCode => Object.hash(runtimeType, Object.hashAll(_fields));
}

bool _listEquals(List<Object?> a, List<Object?> b) {
  if (a.length != b.length) return false;
  for (var i = 0; i < a.length; i++) {
    if (a[i] != b[i]) return false;
  }
  return true;
}

/// `on` null is "unknown".
final class SwitchState extends ChannelState {
  const SwitchState({this.on, super.batteryLevel, super.signalStrength});

  final bool? on;

  @override
  List<Object?> get _fields => [on, batteryLevel, signalStrength];
}

/// `on` null is "unknown". A level the function lacks, or the cloud did not
/// report, is null: brightness, whiteTemperature and colorBrightness 0-100,
/// hue 0-359.
final class LightState extends ChannelState {
  const LightState({
    this.on,
    this.brightness,
    this.whiteTemperature,
    this.hue,
    this.colorBrightness,
    super.batteryLevel,
    super.signalStrength,
  });

  final bool? on;
  final int? brightness;
  final int? whiteTemperature;
  final int? hue;
  final int? colorBrightness;

  @override
  List<Object?> get _fields => [
    on,
    brightness,
    whiteTemperature,
    hue,
    colorBrightness,
    batteryLevel,
    signalStrength,
  ];
}

final class ShutterState extends ChannelState {
  const ShutterState({
    this.shutPercent,
    this.tiltPercent,
    this.notCalibrated = false,
    super.batteryLevel,
    super.signalStrength,
  });

  final int? shutPercent;
  final int? tiltPercent;
  final bool notCalibrated;

  @override
  List<Object?> get _fields => [
    shutPercent,
    tiltPercent,
    notCalibrated,
    batteryLevel,
    signalStrength,
  ];
}

enum ThermostatMode { off, heat, cool, heatCool, notSet }

/// `targetTemperature` null is "no target set"; [targetCool] is the 422's
/// second target. [mode] and [scheduleRunning] null are "unknown".
final class ThermostatState extends ChannelState {
  const ThermostatState({
    this.temperature,
    this.targetTemperature,
    this.mode,
    this.scheduleRunning,
    this.temporaryChange = false,
    this.targetCool,
    this.heating,
    this.cooling,
    super.batteryLevel,
    super.signalStrength,
  });

  final double? temperature;
  final double? targetTemperature;
  final ThermostatMode? mode;
  final bool? scheduleRunning;
  final bool temporaryChange;
  final double? targetCool;

  /// The cloud's flags; null when the key is missing.
  final bool? heating;
  final bool? cooling;

  /// What the device is doing now; heating wins, null when off or unknown.
  ThermostatActivity? get activity {
    if (isOn != true) return null;
    if (heating == true) return ThermostatActivity.heating;
    if (cooling == true) return ThermostatActivity.cooling;
    return null;
  }

  /// Null when [mode] is unknown; false for off and not set.
  bool? get isOn => switch (mode) {
    null => null,
    ThermostatMode.off || ThermostatMode.notSet => false,
    _ => true,
  };

  @override
  List<Object?> get _fields => [
    temperature,
    targetTemperature,
    mode,
    scheduleRunning,
    temporaryChange,
    targetCool,
    heating,
    cooling,
    batteryLevel,
    signalStrength,
  ];
}

enum ThermostatActivity { heating, cooling }

final class ClimateState extends ChannelState {
  const ClimateState({
    this.temperature,
    this.humidity,
    super.batteryLevel,
    super.signalStrength,
  });

  final double? temperature;
  final double? humidity;

  @override
  List<Object?> get _fields => [
    temperature,
    humidity,
    batteryLevel,
    signalStrength,
  ];
}

final class ScalarState extends ChannelState {
  const ScalarState({this.value, super.batteryLevel, super.signalStrength});

  final double? value;

  @override
  List<Object?> get _fields => [value, batteryLevel, signalStrength];
}

final class BinaryState extends ChannelState {
  const BinaryState({this.hi, super.batteryLevel, super.signalStrength});

  final bool? hi;

  @override
  List<Object?> get _fields => [hi, batteryLevel, signalStrength];
}

/// A water valve. A flag the cloud did not report is null.
final class ValveState extends ChannelState {
  const ValveState({
    this.closed,
    this.manuallyClosed,
    this.flooding,
    this.motorProblem,
    super.batteryLevel,
    super.signalStrength,
  });

  final bool? closed;
  final bool? manuallyClosed;
  final bool? flooding;
  final bool? motorProblem;

  /// The cloud refuses to open a valve closed by hand or flooded; a flag not
  /// reported counts as set.
  bool get canOpen => manuallyClosed == false && flooding == false;

  @override
  List<Object?> get _fields => [
    closed,
    manuallyClosed,
    flooding,
    motorProblem,
    batteryLevel,
    signalStrength,
  ];
}

final class TankState extends ChannelState {
  const TankState({
    this.fillLevel,
    this.warning,
    this.alarm,
    this.invalidSensor,
    super.batteryLevel,
    super.signalStrength,
  });

  final int? fillLevel;
  final bool? warning;
  final bool? alarm;
  final bool? invalidSensor;

  @override
  List<Object?> get _fields => [
    fillLevel,
    warning,
    alarm,
    invalidSensor,
    batteryLevel,
    signalStrength,
  ];
}

final class ElectricityMeterPhase {
  const ElectricityMeterPhase({
    required this.number,
    this.voltage,
    this.current,
    this.powerActive,
    this.totalForwardActiveEnergy,
  });

  final int number;
  final double? voltage;
  final double? current;
  final double? powerActive;
  final double? totalForwardActiveEnergy;

  @override
  bool operator ==(Object other) =>
      other is ElectricityMeterPhase &&
      other.number == number &&
      other.voltage == voltage &&
      other.current == current &&
      other.powerActive == powerActive &&
      other.totalForwardActiveEnergy == totalForwardActiveEnergy;

  @override
  int get hashCode => Object.hash(
    number,
    voltage,
    current,
    powerActive,
    totalForwardActiveEnergy,
  );
}

final class ElectricityMeterState extends ChannelState {
  const ElectricityMeterState({
    this.phases = const [],
    this.totalCost,
    this.pricePerUnit,
    this.currency,
    super.batteryLevel,
    super.signalStrength,
  });

  final List<ElectricityMeterPhase> phases;
  final double? totalCost;
  final double? pricePerUnit;
  final String? currency;

  /// Sum over the kept phases in kWh; null when no phase reports it.
  double? get totalForwardActiveEnergy =>
      _sum(phases.map((p) => p.totalForwardActiveEnergy));

  /// Sum over the kept phases in W; null when no phase reports it.
  double? get totalPowerActive => _sum(phases.map((p) => p.powerActive));

  @override
  List<Object?> get _fields => [
    phases.length,
    ...phases,
    totalCost,
    pricePerUnit,
    currency,
    batteryLevel,
    signalStrength,
  ];
}

double? _sum(Iterable<double?> values) {
  final reported = values.whereType<double>();
  return reported.isEmpty ? null : reported.reduce((a, b) => a + b);
}

final class ImpulseCounterState extends ChannelState {
  const ImpulseCounterState({
    this.calculatedValue,
    this.unit,
    this.counter,
    this.totalCost,
    this.pricePerUnit,
    this.currency,
    super.batteryLevel,
    super.signalStrength,
  });

  final double? calculatedValue;
  final String? unit;
  final int? counter;
  final double? totalCost;
  final double? pricePerUnit;
  final String? currency;

  @override
  List<Object?> get _fields => [
    calculatedValue,
    unit,
    counter,
    totalCost,
    pricePerUnit,
    currency,
    batteryLevel,
    signalStrength,
  ];
}

/// A function this version does not read; carries no values.
final class UnsupportedState extends ChannelState {
  const UnsupportedState({super.batteryLevel, super.signalStrength});

  @override
  List<Object?> get _fields => [batteryLevel, signalStrength];
}
