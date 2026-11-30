import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:ostoja_mobile/domain/entities/channel.dart';
import 'package:ostoja_mobile/domain/entities/channel_function.dart';
import 'package:ostoja_mobile/domain/entities/channel_state.dart';
import 'package:ostoja_mobile/domain/entities/location.dart';
import 'package:ostoja_mobile/domain/entities/user_icon.dart';
import 'package:ostoja_mobile/domain/errors/errors.dart';
import 'package:ostoja_mobile/domain/repositories/user_icon_repository.dart';
import 'package:ostoja_mobile/use_cases/load_user_icons.dart';

import '../../support/channel_actions.dart';

class FakeIcons implements UserIconRepository {
  final asked = <Set<int>>[];
  Object? error;

  @override
  Future<Map<int, UserIcon>> userIcons(Set<int> ids) async {
    asked.add(ids);
    if (error != null) throw error!;
    return {
      for (final id in ids) id: UserIcon(id: id, images: [Uint8List(1)]),
    };
  }
}

Channel channel(int id, int? iconId) => Channel(
  id: id,
  caption: 'c$id',
  location: const Location(id: 1, caption: 'Home'),
  function: ChannelFunction.powerSwitch,
  state: const SwitchState(on: true),
  online: true,
  actions: actionsFor(ChannelFunction.powerSwitch),
  userIconId: iconId,
);

void main() {
  test('asks for the distinct non-null icon ids', () async {
    final repo = FakeIcons();
    final icons = await LoadUserIcons(repo)([
      channel(1, 5),
      channel(2, null),
      channel(3, 5),
      channel(4, 7),
    ]);
    expect(repo.asked, [
      {5, 7},
    ]);
    expect(icons.keys, {5, 7});
  });

  test('makes no request when no channel has an icon', () async {
    final repo = FakeIcons();
    expect(await LoadUserIcons(repo)([channel(1, null)]), isEmpty);
    expect(repo.asked, isEmpty);
  });

  test('propagates a failure', () async {
    final repo = FakeIcons()..error = const NotReachable('x');
    await expectLater(
      LoadUserIcons(repo)([channel(1, 5)]),
      throwsA(isA<NotReachable>()),
    );
  });
}
