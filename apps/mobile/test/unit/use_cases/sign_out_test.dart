import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:ostoja_mobile/domain/entities/cloud_account.dart';
import 'package:ostoja_mobile/domain/repositories/access_token_store.dart';
import 'package:ostoja_mobile/use_cases/sign_out.dart';

import 'fake_history.dart';
import 'fake_live.dart';

class _Store implements AccessTokenStore {
  Object? clearError;
  List<String>? log;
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
    log?.add('token');
    if (clearError != null) throw clearError!;
    saved = null;
  }
}

class _ThrowingHistory extends FakeHistoryStore {
  @override
  Future<void> clear() async => throw const FileSystemException('boom');
}

class _LoggingHistory extends FakeHistoryStore {
  _LoggingHistory(this.log);
  final List<String> log;
  @override
  Future<void> clear() async {
    log.add('history');
    await super.clear();
  }
}

class _Identity extends FakeLiveIdentityStore {
  Object? clearError;
  List<String>? log;
  @override
  Future<void> clearIdentity() async {
    log?.add('identity');
    await super.clearIdentity();
    if (clearError != null) throw clearError!;
  }
}

void main() {
  test('clears the token and the history store', () async {
    final store = _Store();
    final history = FakeHistoryStore();
    await SignOut(store, _Identity(), history)();
    expect(store.saved, isNull);
    expect(history.cleared, isTrue);
  });

  test(
    'still clears the token and completes when the history throws',
    () async {
      final store = _Store();
      await SignOut(store, _Identity(), _ThrowingHistory())();
      expect(store.saved, isNull);
    },
  );

  test('still clears the history when the token store throws', () async {
    final store = _Store()..clearError = StateError('boom');
    final history = FakeHistoryStore();
    await expectLater(SignOut(store, _Identity(), history)(), throwsStateError);
    expect(history.cleared, isTrue);
  });

  test('clears the token, then the identity, then the history', () async {
    final log = <String>[];
    final store = _Store()..log = log;
    final identity = _Identity()..log = log;
    await SignOut(store, identity, _LoggingHistory(log))();
    expect(log, ['token', 'identity', 'history']);
  });

  test('clears identity and history when the token clear fails', () async {
    final store = _Store()..clearError = StateError('token');
    final identity = _Identity();
    final history = FakeHistoryStore();
    await expectLater(
      SignOut(store, identity, history)(),
      throwsA(isA<StateError>().having((e) => e.message, 'm', 'token')),
    );
    expect(identity.clears, 1);
    expect(history.cleared, isTrue);
  });

  test('clears history when the identity clear fails', () async {
    final identity = _Identity()..clearError = ArgumentError('identity');
    final history = FakeHistoryStore();
    await expectLater(
      SignOut(_Store(), identity, history)(),
      throwsArgumentError,
    );
    expect(history.cleared, isTrue);
  });

  test('rethrows the token error when both fail', () async {
    final store = _Store()..clearError = StateError('token');
    final identity = _Identity()..clearError = ArgumentError('identity');
    await expectLater(
      SignOut(store, identity, FakeHistoryStore())(),
      throwsStateError,
    );
  });
}
