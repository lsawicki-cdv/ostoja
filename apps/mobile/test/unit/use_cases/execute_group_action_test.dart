import 'package:flutter_test/flutter_test.dart';
import 'package:ostoja_mobile/domain/entities/action_kind.dart';
import 'package:ostoja_mobile/domain/entities/channel_action.dart';
import 'package:ostoja_mobile/domain/entities/channel_function.dart';
import 'package:ostoja_mobile/domain/entities/channel_group.dart';
import 'package:ostoja_mobile/domain/entities/location.dart';
import 'package:ostoja_mobile/domain/errors/errors.dart';
import 'package:ostoja_mobile/use_cases/execute_group_action.dart';

import 'fake_channel_group_repository.dart';

ChannelGroup group() => const ChannelGroup(
  id: 9,
  caption: 'g',
  location: Location(id: 1, caption: 'Home'),
  function: ChannelFunction.powerSwitch,
  actions: {ActionKind.turnOn},
  members: [],
);

void main() {
  late FakeChannelGroupRepository repo;
  setUp(() => repo = FakeChannelGroupRepository());

  test('executes an offered kind', () async {
    await ExecuteGroupAction(repo)(group(), const TurnOn());
    expect(repo.executed.single.$1, 9);
    expect(repo.executed.single.$2, isA<TurnOn>());
  });

  test('refuses a kind the group does not offer, sending nothing', () async {
    await expectLater(
      ExecuteGroupAction(repo)(group(), const TurnOff()),
      throwsA(isA<ActionRejected>()),
    );
    expect(repo.executed, isEmpty);
  });
}
