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
    expect(ShutPartially(percent: 1).kind, ActionKind.shutPartially);
    expect(const SetTemperature(20).kind, ActionKind.setTemperature);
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
