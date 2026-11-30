import 'action_kind.dart';
import 'history.dart';
import 'state_kind.dart';

/// The Supla channel functions this app knows, by cloud function id.
enum ChannelFunction {
  thermometer(40),
  humidity(42),
  humidityAndTemperature(45),
  openingSensorGateway(50),
  gateSensor(60),
  garageDoorSensor(70),
  noLiquidSensor(80),
  doorSensor(100),
  rollerShutter(110),
  roofWindow(115),
  rollerShutterSensor(120),
  roofWindowSensor(125),
  powerSwitch(130),
  lightSwitch(140),
  depthSensor(210),
  distanceSensor(220),
  windowSensor(230),
  hotelCardSensor(235),
  alarmArmamentSensor(236),
  mailSensor(240),
  windSensor(250),
  pressureSensor(260),
  rainSensor(270),
  weightSensor(280),
  electricityMeter(310),
  icElectricityMeter(315),
  icGasMeter(320),
  icWaterMeter(330),
  icHeatMeter(340),
  thermostat(420),
  pumpSwitch(960),
  container(980),
  septicTank(981),
  waterTank(982),
  containerLevelSensor(990),
  floodSensor(1000),
  motionSensor(1010),
  binarySensor(1020),
  heatOrColdSourceSwitch(970),
  facadeBlind(900),
  terraceAwning(910),
  projectorScreen(920),
  curtain(930),
  verticalBlind(940),
  unsupported(-1);

  const ChannelFunction(this.id);

  final int id;

  static ChannelFunction fromId(int id) => values.firstWhere(
    (f) => f != unsupported && f.id == id,
    orElse: () => unsupported,
  );

  /// Which state subtype the cloud's reply for this function is parsed into.
  StateKind get kind => switch (this) {
    powerSwitch ||
    lightSwitch ||
    pumpSwitch ||
    heatOrColdSourceSwitch => StateKind.switchKind,
    rollerShutter ||
    roofWindow ||
    facadeBlind ||
    terraceAwning ||
    projectorScreen ||
    curtain ||
    verticalBlind => StateKind.shutter,
    thermostat => StateKind.thermostat,
    thermometer || humidity || humidityAndTemperature => StateKind.climate,
    depthSensor ||
    distanceSensor ||
    windSensor ||
    pressureSensor ||
    rainSensor ||
    weightSensor => StateKind.scalar,
    openingSensorGateway ||
    gateSensor ||
    garageDoorSensor ||
    doorSensor ||
    rollerShutterSensor ||
    roofWindowSensor ||
    windowSensor ||
    noLiquidSensor ||
    hotelCardSensor ||
    alarmArmamentSensor ||
    mailSensor ||
    containerLevelSensor ||
    floodSensor ||
    motionSensor ||
    binarySensor => StateKind.binary,
    container || septicTank || waterTank => StateKind.tank,
    electricityMeter => StateKind.electricityMeter,
    icElectricityMeter ||
    icGasMeter ||
    icWaterMeter ||
    icHeatMeter => StateKind.impulseCounter,
    unsupported => StateKind.unsupported,
  };

  /// What history the cloud logs for this function; null means no history.
  HistoryKind? get historyKind => switch (this) {
    thermometer => HistoryKind.temperature,
    humidity => HistoryKind.humidity,
    humidityAndTemperature => HistoryKind.climate,
    electricityMeter => HistoryKind.energy,
    icElectricityMeter ||
    icGasMeter ||
    icWaterMeter ||
    icHeatMeter => HistoryKind.counter,
    _ => null,
  };

  /// Whether the app can draw a control for [kind] on this function.
  bool supports(ActionKind kind) => switch (this) {
    powerSwitch ||
    lightSwitch => kind == ActionKind.turnOn || kind == ActionKind.turnOff,
    rollerShutter ||
    roofWindow ||
    facadeBlind ||
    terraceAwning ||
    projectorScreen ||
    curtain ||
    verticalBlind =>
      kind == ActionKind.reveal ||
          kind == ActionKind.shut ||
          kind == ActionKind.stop ||
          kind == ActionKind.shutPartially,
    thermostat => kind == ActionKind.setTemperature,
    _ => false,
  };

  /// Whether the cover has slats whose tilt can be set.
  bool get hasTilt => this == facadeBlind || this == verticalBlind;
}
