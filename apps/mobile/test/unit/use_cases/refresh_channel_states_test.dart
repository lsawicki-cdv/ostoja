import 'package:flutter_test/flutter_test.dart';
import 'package:ostoja_mobile/domain/entities/channel.dart';
import 'package:ostoja_mobile/domain/entities/channel_function.dart';
import 'package:ostoja_mobile/domain/entities/channel_state.dart';
import 'package:ostoja_mobile/domain/entities/location.dart';
import 'package:ostoja_mobile/domain/errors/errors.dart';
import 'package:ostoja_mobile/domain/entities/weekly_schedule.dart';
import 'package:ostoja_mobile/use_cases/refresh_channel_states.dart';

import 'fake_channel_repository.dart';
import '../../support/channel_actions.dart';

final _schedule = WeeklySchedule(
  quarters: List.filled(672, 1),
  programs: const {1: Program(mode: ThermostatMode.heat, heat: 21)},
);

Channel _channel(int id, {bool on = false, bool online = true}) => Channel(
  id: id,
  caption: 'Ch $id',
  location: const Location(id: 1, caption: 'Hall'),
  function: ChannelFunction.thermostat,
  state: SwitchState(on: on),
  online: online,
  actions: actionsFor(ChannelFunction.thermostat),
  temperatureRange: (min: 5, max: 30),
  schedule: _schedule,
  heatCoolOffset: 2,
  userIconId: 7,
);

void main() {
  test('merges state and online by id, keeping other fields', () async {
    final repo = FakeChannelRepository()
      ..states = {
        1: (state: const ThermostatState(targetTemperature: 21), online: false),
      };
    final result = await RefreshChannelStates(repo)([_channel(1), _channel(2)]);

    expect(result[0].id, 1);
    expect(result[0].state, const ThermostatState(targetTemperature: 21));
    expect(result[0].online, isFalse);
    expect(result[0].caption, 'Ch 1');
    expect(result[0].temperatureRange, (min: 5.0, max: 30.0));
    expect(result[0].userIconId, 7);
    expect(result[0].schedule, same(_schedule));
    expect(result[0].heatCoolOffset, 2.0);
    expect(result[0].actions, actionsFor(ChannelFunction.thermostat));
  });

  test('passes the function of every loaded channel', () async {
    final repo = FakeChannelRepository();
    await RefreshChannelStates(repo)([_channel(1), _channel(2)]);
    expect(repo.lastFunctions, {
      1: ChannelFunction.thermostat,
      2: ChannelFunction.thermostat,
    });
  });

  test('keeps a channel the cloud sent no state for', () async {
    final repo = FakeChannelRepository();
    final channel = _channel(2, on: true);
    final result = await RefreshChannelStates(repo)([channel]);
    expect(result.single, same(channel));
  });

  test('ignores states of unknown ids', () async {
    final repo = FakeChannelRepository()
      ..states = {99: (state: const SwitchState(on: true), online: true)};
    final result = await RefreshChannelStates(repo)([_channel(1)]);
    expect(result, hasLength(1));
    expect(result.single.id, 1);
    expect(result.single.state, const SwitchState(on: false));
  });

  test('passes errors through unchanged', () async {
    final repo = FakeChannelRepository()..error = const Unauthorized('401');
    expect(
      RefreshChannelStates(repo)([_channel(1)]),
      throwsA(same(repo.error)),
    );
  });
}
