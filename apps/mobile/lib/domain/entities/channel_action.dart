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

class Open extends ChannelAction {
  const Open();

  @override
  ActionKind get kind => ActionKind.open;
}

class Close extends ChannelAction {
  const Close();

  @override
  ActionKind get kind => ActionKind.close;
}

class OpenClose extends ChannelAction {
  const OpenClose();

  @override
  ActionKind get kind => ActionKind.openClose;
}

class SetTemperature extends ChannelAction {
  const SetTemperature(this.celsius);

  final double celsius;

  @override
  ActionKind get kind => ActionKind.setTemperature;
}

class SwitchToProgram extends ChannelAction {
  const SwitchToProgram();

  @override
  ActionKind get kind => ActionKind.switchToProgram;
}

class SwitchToManual extends ChannelAction {
  const SwitchToManual();

  @override
  ActionKind get kind => ActionKind.switchToManual;
}

/// Sets a heat/cool thermostat's targets; at least one is required.
class SetTemperatures extends ChannelAction {
  SetTemperatures({this.heat, this.cool}) {
    if (heat == null && cool == null) {
      throw ArgumentError('heat or cool is required');
    }
  }

  final double? heat;
  final double? cool;

  @override
  ActionKind get kind => ActionKind.setTemperatures;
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

/// Sets a light's levels. Refuses anything outside the cloud's ranges, and a
/// hue without its colour brightness (or the reverse).
class SetLight extends ChannelAction {
  SetLight({
    this.brightness,
    this.whiteTemperature,
    this.hue,
    this.colorBrightness,
  }) {
    if (brightness == null &&
        whiteTemperature == null &&
        hue == null &&
        colorBrightness == null) {
      throw ArgumentError('a value is required');
    }
    if ((hue == null) != (colorBrightness == null)) {
      throw ArgumentError('hue and colorBrightness go together');
    }
    for (final (name, v, max) in [
      ('brightness', brightness, 100),
      ('whiteTemperature', whiteTemperature, 100),
      ('colorBrightness', colorBrightness, 100),
      ('hue', hue, 359),
    ]) {
      if (v != null && (v < 0 || v > max)) {
        throw ArgumentError.value(v, name, 'must be 0-$max');
      }
    }
  }

  final int? brightness;
  final int? whiteTemperature;
  final int? hue;
  final int? colorBrightness;

  @override
  ActionKind get kind => ActionKind.setLight;
}
