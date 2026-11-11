import 'channel_action.dart';

/// The Supla channel functions this app knows, by cloud function id.
enum ChannelFunction {
  thermometer(40),
  humidityAndTemperature(45),
  rollerShutter(110),
  powerSwitch(130),
  lightSwitch(140),
  thermostat(420),
  pumpSwitch(960),
  heatOrColdSourceSwitch(970),
  unsupported(-1);

  const ChannelFunction(this.id);

  final int id;

  static ChannelFunction fromId(int id) => values.firstWhere(
    (f) => f != unsupported && f.id == id,
    orElse: () => unsupported,
  );

  bool get isControllable => switch (this) {
    powerSwitch || lightSwitch || rollerShutter || thermostat => true,
    _ => false,
  };

  /// Whether the UI offers [action] for this function.
  bool offers(ChannelAction action) => switch (this) {
    powerSwitch || lightSwitch => action is TurnOn || action is TurnOff,
    rollerShutter => action is Reveal || action is Shut || action is Stop,
    thermostat => action is SetTemperature,
    _ => false,
  };
}
