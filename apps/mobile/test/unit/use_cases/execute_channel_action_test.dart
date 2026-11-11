import 'package:flutter_test/flutter_test.dart';
import 'package:ostoja_mobile/domain/entities/channel_action.dart';
import 'package:ostoja_mobile/domain/errors/errors.dart';
import 'package:ostoja_mobile/use_cases/execute_channel_action.dart';

import 'fake_channel_repository.dart';

void main() {
  test('sends the action to the repository', () async {
    final repo = FakeChannelRepository();
    const action = Shut();
    await ExecuteChannelAction(repo)(7, action);
    expect(repo.executed, hasLength(1));
    expect(repo.executed.single.$1, 7);
    expect(repo.executed.single.$2, same(action));
  });

  test('passes errors through unchanged', () async {
    final repo = FakeChannelRepository()..error = const ActionRejected('no');
    expect(
      ExecuteChannelAction(repo)(7, const TurnOn()),
      throwsA(same(repo.error)),
    );
  });
}
