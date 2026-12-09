import 'package:flutter_test/flutter_test.dart';
import 'package:ostoja_mobile/domain/entities/action_kind.dart';
import 'package:ostoja_mobile/domain/entities/channel_function.dart';
import 'package:ostoja_mobile/domain/entities/channel_group.dart';
import 'package:ostoja_mobile/domain/entities/location.dart';
import 'package:ostoja_mobile/domain/errors/errors.dart';
import 'package:ostoja_mobile/use_cases/list_channel_groups.dart';

import 'fake_channel_group_repository.dart';

void main() {
  late FakeChannelGroupRepository repo;
  setUp(() => repo = FakeChannelGroupRepository());

  test('returns the repository list', () async {
    repo.groups = [
      const ChannelGroup(
        id: 9,
        caption: 'g',
        location: Location(id: 1, caption: 'Home'),
        function: ChannelFunction.powerSwitch,
        actions: {ActionKind.turnOn},
        members: [],
      ),
    ];
    expect(await ListChannelGroups(repo)(), repo.groups);
  });

  test('lets a domain error through', () async {
    repo.error = const ServerError('x');
    await expectLater(ListChannelGroups(repo)(), throwsA(isA<ServerError>()));
  });
}
