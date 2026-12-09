import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:ostoja_mobile/domain/entities/user_icon.dart';
import 'package:ostoja_mobile/domain/errors/errors.dart';
import 'package:ostoja_mobile/domain/repositories/user_icon_repository.dart';
import 'package:ostoja_mobile/use_cases/load_user_icons.dart';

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

void main() {
  test('asks for the distinct non-null icon ids', () async {
    final repo = FakeIcons();
    final icons = await LoadUserIcons(repo)([5, null, 5, 7]);
    expect(repo.asked, [
      {5, 7},
    ]);
    expect(icons.keys, {5, 7});
  });

  test('makes no request when there are no ids', () async {
    final repo = FakeIcons();
    expect(await LoadUserIcons(repo)([null]), isEmpty);
    expect(repo.asked, isEmpty);
  });

  test('propagates a failure', () async {
    final repo = FakeIcons()..error = const NotReachable('x');
    await expectLater(LoadUserIcons(repo)([5]), throwsA(isA<NotReachable>()));
  });
}
