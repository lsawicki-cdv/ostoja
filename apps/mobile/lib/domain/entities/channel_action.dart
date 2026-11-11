sealed class ChannelAction {
  const ChannelAction();
}

class TurnOn extends ChannelAction {
  const TurnOn();
}

class TurnOff extends ChannelAction {
  const TurnOff();
}

class Reveal extends ChannelAction {
  const Reveal();
}

class Shut extends ChannelAction {
  const Shut();
}

class Stop extends ChannelAction {
  const Stop();
}

class SetTemperature extends ChannelAction {
  const SetTemperature(this.celsius);

  final double celsius;
}
