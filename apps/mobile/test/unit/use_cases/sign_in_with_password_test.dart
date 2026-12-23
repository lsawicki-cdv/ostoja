import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:ostoja_mobile/domain/entities/cloud_account.dart';
import 'package:ostoja_mobile/domain/entities/personal_token.dart';
import 'package:ostoja_mobile/domain/errors/errors.dart';
import 'package:ostoja_mobile/domain/repositories/access_token_store.dart';
import 'package:ostoja_mobile/domain/repositories/cloud_account_verifier.dart';
import 'package:ostoja_mobile/domain/repositories/password_sign_in.dart';
import 'package:ostoja_mobile/use_cases/decode_cloud_account.dart';
import 'package:ostoja_mobile/use_cases/save_access_token.dart';
import 'package:ostoja_mobile/use_cases/sign_in_with_password.dart';

import 'fake_password_sign_in.dart';

class _Store implements AccessTokenStore {
  _Store(this.calls);
  final List<String> calls;
  CloudAccount? saved;

  @override
  Future<CloudAccount?> load() async => saved;
  @override
  Future<void> save(CloudAccount account) async {
    calls.add('save');
    saved = account;
  }

  @override
  Future<String> installId() async {
    calls.add('installId');
    return 'a1b2c3d4';
  }

  @override
  Future<void> clear() async => saved = null;
}

class _Verifier implements CloudAccountVerifier {
  _Verifier(this.calls);
  final List<String> calls;
  Set<String> scopes = requiredScopes;
  Object? error;

  @override
  Future<Set<String>> verify(CloudAccount account) async {
    calls.add('verify');
    if (error != null) throw error!;
    return scopes;
  }
}

String _pat(String url) =>
    'abc.${base64Url.encode(utf8.encode(url)).replaceAll('=', '')}';

void main() {
  late FakePasswordSignIn api;
  late _Store store;
  late _Verifier verifier;
  late SignInWithPassword useCase;

  void build(String sessionUrl, String patUrl) {
    api = FakePasswordSignIn(
      session: WebappSession(baseUrl: Uri.parse(sessionUrl), token: 'w'),
      token: patUrl.isEmpty ? 'nosuffix' : _pat(patUrl),
    );
    final calls = api.calls;
    store = _Store(calls);
    verifier = _Verifier(calls);
    useCase = SignInWithPassword(
      api,
      store,
      const DecodeCloudAccount(),
      SaveAccessToken(verifier, store),
    );
  }

  Future<CloudAccount> run([Uri? server]) =>
      useCase(server ?? suplaCloud, 'a@b.c', 'pw');

  setUp(() => build('https://svr9.supla.org', 'https://svr9.supla.org'));

  test('happy path: order, name, scopes and account', () async {
    api.existing = [
      const PersonalToken(id: 3, name: 'Ostoja · a1b2c3d4'),
      const PersonalToken(id: 10, name: 'Ostoja · a1b2c3d4'),
      const PersonalToken(id: 4, name: 'Other'),
    ];
    final account = await run();
    expect(api.calls, [
      'installId',
      'signIn',
      'createPersonalToken',
      'verify',
      'save',
      'personalTokens',
      'deletePersonalToken',
    ]);
    expect(api.createdName, 'Ostoja · a1b2c3d4');
    expect(api.createdScopes, {
      'channels_r',
      'channels_rw',
      'channels_ea',
      'locations_r',
      'scenes_r',
      'scenes_ea',
      'channelgroups_r',
      'channelgroups_ea',
      'schedules_r',
      'schedules_rw',
      'iodevices_r',
      'clientapps_r',
      'accessids_r',
      'account_r',
    });
    expect(account.token, api.token);
    expect(account.baseUrl, Uri.parse('https://svr9.supla.org'));
    expect(store.saved, same(account));
    expect(api.deleted, [3]);
  });

  test('a failing delete or personalTokens is ignored', () async {
    api.existing = [const PersonalToken(id: 3, name: 'Ostoja · a1b2c3d4')];
    api.deleteError = const NotReachable('x');
    await run();
    api.personalTokensError = const ServerError('x');
    await run();
  });

  group('the *.supla.org check', () {
    for (final bad in [
      'https://evil.example',
      'https://evilsupla.org',
      'https://supla.org.evil.example',
    ]) {
      test('refuses a session at $bad', () async {
        build(bad, bad);
        await expectLater(run(), throwsA(isA<ServerError>()));
        expect(api.calls, ['installId', 'signIn']);
      });
    }

    test('passes svr9.supla.org', () async {
      await run();
      expect(store.saved, isNotNull);
    });

    test('a typed server goes through the same check', () async {
      build('https://evil.example', 'https://evil.example');
      await expectLater(
        run(Uri.parse('https://CLOUD.supla.org/')),
        throwsA(isA<ServerError>()),
      );
      expect(api.calls, ['installId', 'signIn']);
    });

    test('another server needs no *.supla.org host', () async {
      build('https://my.cloud', 'https://my.cloud');
      await run(Uri.parse('https://my.cloud'));
      expect(store.saved, isNotNull);
    });
  });

  group('step 5', () {
    test('a PAT for another host gives CloudMismatch', () async {
      build('https://svr9.supla.org', 'https://svr1.supla.org');
      await expectLater(
        run(),
        throwsA(
          isA<CloudMismatch>().having((e) => e.host, 'host', 'svr1.supla.org'),
        ),
      );
      expect(api.deleted, [10]);
      expect(store.saved, isNull);
    });

    test('a PAT with no URL suffix gives ServerError', () async {
      build('https://svr9.supla.org', '');
      await expectLater(run(), throwsA(isA<ServerError>()));
      expect(api.deleted, [10]);
    });
  });

  group('save failures', () {
    test('missing channels_rw', () async {
      verifier.scopes = requiredScopes.difference({'channels_rw'});
      await expectLater(run(), throwsA(isA<MissingScopes>()));
      expect(api.deleted, [10]);
      expect(store.saved, isNull);
    });

    test('NotReachable passes through', () async {
      verifier.error = const NotReachable('x');
      await expectLater(run(), throwsA(isA<NotReachable>()));
      expect(api.deleted, [10]);
      expect(store.saved, isNull);
    });
  });

  test('SignInRefused passes through and nothing else is called', () async {
    api.signInError = const SignInRefused(SignInRefusal.locked);
    await expectLater(
      run(),
      throwsA(
        isA<SignInRefused>().having(
          (e) => e.reason,
          'reason',
          SignInRefusal.locked,
        ),
      ),
    );
    expect(api.calls, ['installId', 'signIn']);
  });
}
