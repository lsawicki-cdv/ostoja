import 'action_kind.dart';

sealed class ChannelAction {
  const ChannelAction();

  ActionKind get kind;
}

class TurnOn extends ChannelAction {
  const TurnOn();

  @override
  ActionKind get kind => ActionKind.turnOn;
}

class TurnOff extends ChannelAction {
  const TurnOff();

  @override
  ActionKind get kind => ActionKind.turnOff;
}

class Reveal extends ChannelAction {
  const Reveal();

  @override
  ActionKind get kind => ActionKind.reveal;
}

class Shut extends ChannelAction {
  const Shut();

  @override
  ActionKind get kind => ActionKind.shut;
}

class Stop extends ChannelAction {
  const Stop();

  @override
  ActionKind get kind => ActionKind.stop;
}

class SetTemperature extends ChannelAction {
  const SetTemperature(this.celsius);

  final double celsius;

  @override
  ActionKind get kind => ActionKind.setTemperature;
}

/// Moves a cover to an absolute position. Refuses anything outside 0-100, so
/// the app never sends a relative move.
class ShutPartially extends ChannelAction {
  ShutPartially({this.percent, this.tilt}) {
    if (percent == null && tilt == null) {
      throw ArgumentError('percent or tilt is required');
    }
    for (final (name, v) in [('percent', percent), ('tilt', tilt)]) {
      if (v != null && (v < 0 || v > 100)) {
        throw ArgumentError.value(v, name, 'must be 0-100');
      }
    }
  }

  final int? percent;
  final int? tilt;

  @override
  ActionKind get kind => ActionKind.shutPartially;
}
