import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:ostoja_mobile/domain/entities/cloud_account.dart';
import 'package:ostoja_mobile/domain/repositories/access_token_store.dart';
import 'package:ostoja_mobile/use_cases/sign_out.dart';

import 'fake_history.dart';

class _Store implements AccessTokenStore {
  Object? clearError;
  CloudAccount? saved = CloudAccount(
    baseUrl: Uri.parse('https://cloud.example'),
    token: 'test-token',
  );

  @override
  Future<CloudAccount?> load() async => saved;
  @override
  Future<void> save(CloudAccount account) async => saved = account;
  @override
  Future<String> installId() async => 'a1b2c3d4';
  @override
  Future<void> clear() async {
    if (clearError != null) throw clearError!;
    saved = null;
  }
}

class _ThrowingHistory extends FakeHistoryStore {
  @override
  Future<void> clear() async => throw const FileSystemException('boom');
}

void main() {
  test('clears the token and the history store', () async {
    final store = _Store();
    final history = FakeHistoryStore();
    await SignOut(store, history)();
    expect(store.saved, isNull);
    expect(history.cleared, isTrue);
  });

  test(
    'still clears the token and completes when the history throws',
    () async {
      final store = _Store();
      await SignOut(store, _ThrowingHistory())();
      expect(store.saved, isNull);
    },
  );

  test('still clears the history when the token store throws', () async {
    final store = _Store()..clearError = StateError('boom');
    final history = FakeHistoryStore();
    await expectLater(SignOut(store, history)(), throwsStateError);
    expect(history.cleared, isTrue);
  });
}
