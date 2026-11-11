import 'package:flutter_test/flutter_test.dart';
import 'package:ostoja_mobile/domain/entities/channel_action.dart';
import 'package:ostoja_mobile/domain/errors/errors.dart';
import 'package:ostoja_mobile/use_cases/set_thermostat_temperature.dart';

import 'fake_channel_repository.dart';

void main() {
  test('executes SetTemperature on the channel', () async {
    final repo = FakeChannelRepository();
    await SetThermostatTemperature(repo)(9, 21.5);
    expect(repo.executed.single.$1, 9);
    final action = repo.executed.single.$2;
    expect(action, isA<SetTemperature>());
    expect((action as SetTemperature).celsius, 21.5);
  });

  test('passes errors through unchanged', () async {
    final repo = FakeChannelRepository()..error = const ServerError('boom');
    expect(SetThermostatTemperature(repo)(9, 21), throwsA(same(repo.error)));
  });
}
