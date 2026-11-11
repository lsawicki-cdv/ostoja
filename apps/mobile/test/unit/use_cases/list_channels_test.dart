import 'package:flutter_test/flutter_test.dart';
import 'package:ostoja_mobile/domain/entities/channel.dart';
import 'package:ostoja_mobile/domain/entities/channel_function.dart';
import 'package:ostoja_mobile/domain/entities/channel_state.dart';
import 'package:ostoja_mobile/domain/entities/location.dart';
import 'package:ostoja_mobile/domain/errors/errors.dart';
import 'package:ostoja_mobile/use_cases/list_channels.dart';

import 'fake_channel_repository.dart';

void main() {
  test('returns the repository channels', () async {
    final repo = FakeChannelRepository()
      ..channels = [
        const Channel(
          id: 1,
          caption: 'Lamp',
          location: Location(id: 1, caption: 'Hall'),
          function: ChannelFunction.lightSwitch,
          state: ChannelState(on: true),
          online: true,
        ),
      ];
    expect(await ListChannels(repo)(), same(repo.channels));
  });

  test('passes errors through unchanged', () async {
    final repo = FakeChannelRepository()..error = const NotReachable('down');
    expect(ListChannels(repo)(), throwsA(same(repo.error)));
  });
}
