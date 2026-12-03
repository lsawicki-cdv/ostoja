import 'package:flutter_test/flutter_test.dart';
import 'package:ostoja_mobile/domain/entities/action_kind.dart';
import 'package:ostoja_mobile/domain/entities/channel_action.dart';

void main() {
  test('each action has its kind', () {
    expect(const TurnOn().kind, ActionKind.turnOn);
    expect(const TurnOff().kind, ActionKind.turnOff);
    expect(const Reveal().kind, ActionKind.reveal);
    expect(const Shut().kind, ActionKind.shut);
    expect(const Stop().kind, ActionKind.stop);
    expect(const Open().kind, ActionKind.open);
    expect(const Close().kind, ActionKind.close);
    expect(const OpenClose().kind, ActionKind.openClose);
    expect(ShutPartially(percent: 1).kind, ActionKind.shutPartially);
    expect(const SetTemperature(20).kind, ActionKind.setTemperature);
    expect(SetLight(brightness: 1).kind, ActionKind.setLight);
    expect(const SwitchToProgram().kind, ActionKind.switchToProgram);
    expect(const SwitchToManual().kind, ActionKind.switchToManual);
    expect(SetTemperatures(heat: 20).kind, ActionKind.setTemperatures);
  });

  group('SetTemperatures', () {
    test('refuses no value', () {
      expect(() => SetTemperatures(), throwsArgumentError);
    });

    test('accepts one value', () {
      expect(SetTemperatures(heat: 20).cool, isNull);
      expect(SetTemperatures(cool: 24).heat, isNull);
    });
  });

  group('SetLight', () {
    test('refuses no value', () {
      expect(() => SetLight(), throwsArgumentError);
    });

    test('refuses a value out of range', () {
      for (final f in <SetLight Function()>[
        () => SetLight(brightness: -1),
        () => SetLight(brightness: 101),
        () => SetLight(whiteTemperature: -1),
        () => SetLight(whiteTemperature: 101),
        () => SetLight(hue: 0, colorBrightness: -1),
        () => SetLight(hue: 0, colorBrightness: 101),
        () => SetLight(hue: -1, colorBrightness: 50),
        () => SetLight(hue: 360, colorBrightness: 50),
      ]) {
        expect(f, throwsArgumentError);
      }
    });

    test('refuses hue and colorBrightness apart', () {
      expect(() => SetLight(hue: 10), throwsArgumentError);
      expect(() => SetLight(colorBrightness: 10), throwsArgumentError);
    });

    test('accepts the bounds', () {
      expect(SetLight(brightness: 0, whiteTemperature: 100).brightness, 0);
      final c = SetLight(hue: 359, colorBrightness: 0);
      expect(c.hue, 359);
      expect(SetLight(hue: 0, colorBrightness: 100).colorBrightness, 100);
    });
  });

  group('ShutPartially', () {
    test('refuses no value', () {
      expect(() => ShutPartially(), throwsArgumentError);
    });

    test('refuses a value outside 0-100', () {
      expect(() => ShutPartially(percent: -1), throwsArgumentError);
      expect(() => ShutPartially(percent: 101), throwsArgumentError);
      expect(() => ShutPartially(tilt: -1), throwsArgumentError);
      expect(() => ShutPartially(tilt: 101), throwsArgumentError);
    });

    test('accepts 0 and 100', () {
      expect(ShutPartially(percent: 0, tilt: 100).percent, 0);
      expect(ShutPartially(percent: 100, tilt: 0).tilt, 0);
    });
  });
}
