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
  thermostatHeatCool(422),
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
  dimmer(180),
  dimmerCct(185),
  rgbLighting(190),
  dimmerAndRgb(200),
  dimmerCctAndRgb(205),
  staircaseTimer(300),
  gatewayLock(10),
  gate(20),
  garageDoor(30),
  doorLock(90),
  valve(500),
  rollerGarageDoor(950),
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
    heatOrColdSourceSwitch ||
    staircaseTimer => StateKind.switchKind,
    dimmer ||
    dimmerCct ||
    rgbLighting ||
    dimmerAndRgb ||
    dimmerCctAndRgb => StateKind.light,
    rollerShutter ||
    roofWindow ||
    facadeBlind ||
    terraceAwning ||
    projectorScreen ||
    curtain ||
    verticalBlind ||
    rollerGarageDoor => StateKind.shutter,
    thermostat || thermostatHeatCool => StateKind.thermostat,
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
    binarySensor ||
    gatewayLock ||
    gate ||
    garageDoor ||
    doorLock => StateKind.binary,
    valve => StateKind.valve,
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
    lightSwitch ||
    staircaseTimer => kind == ActionKind.turnOn || kind == ActionKind.turnOff,
    dimmer || dimmerCct || rgbLighting || dimmerAndRgb || dimmerCctAndRgb =>
      kind == ActionKind.turnOn ||
          kind == ActionKind.turnOff ||
          kind == ActionKind.setLight,
    rollerShutter ||
    roofWindow ||
    facadeBlind ||
    terraceAwning ||
    projectorScreen ||
    curtain ||
    verticalBlind ||
    rollerGarageDoor =>
      kind == ActionKind.reveal ||
          kind == ActionKind.shut ||
          kind == ActionKind.stop ||
          kind == ActionKind.shutPartially,
    gatewayLock || doorLock => kind == ActionKind.open,
    gate || garageDoor =>
      kind == ActionKind.open ||
          kind == ActionKind.close ||
          kind == ActionKind.openClose,
    valve => kind == ActionKind.open || kind == ActionKind.close,
    thermostat || thermostatHeatCool =>
      kind == ActionKind.turnOn ||
          kind == ActionKind.turnOff ||
          kind == ActionKind.switchToProgram ||
          kind == ActionKind.switchToManual ||
          kind ==
              (this == thermostat
                  ? ActionKind.setTemperature
                  : ActionKind.setTemperatures),
    _ => false,
  };

  /// Whether the app asks before sending [kind] to this function (ADR-0013).
  bool needsConfirmation(ActionKind kind) =>
      kind != ActionKind.stop &&
      switch (this) {
        gatewayLock ||
        gate ||
        garageDoor ||
        doorLock ||
        valve ||
        rollerGarageDoor => true,
        _ => false,
      };

  /// Whether the cover has slats whose tilt can be set.
  bool get hasTilt => this == facadeBlind || this == verticalBlind;

  /// Whether the light has a brightness (dimmer) part.
  bool get hasDimmer =>
      this == dimmer ||
      this == dimmerCct ||
      this == dimmerAndRgb ||
      this == dimmerCctAndRgb;

  /// Whether the light has a white temperature part.
  bool get hasCct => this == dimmerCct || this == dimmerCctAndRgb;

  /// Whether the light has a colour part.
  bool get hasRgb =>
      this == rgbLighting || this == dimmerAndRgb || this == dimmerCctAndRgb;
}
