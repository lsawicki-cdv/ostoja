import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:ostoja_mobile/domain/entities/cloud_account.dart';
import 'package:ostoja_mobile/domain/entities/personal_token.dart';
import 'package:ostoja_mobile/domain/errors/errors.dart';
import 'package:ostoja_mobile/domain/repositories/access_token_store.dart';
import 'package:ostoja_mobile/domain/repositories/password_sign_in.dart';
import 'package:ostoja_mobile/entry/flutter/sign_in/sign_in_controller.dart';
import 'package:ostoja_mobile/use_cases/decode_cloud_account.dart';
import 'package:ostoja_mobile/use_cases/save_access_token.dart';

import 'package:ostoja_mobile/use_cases/register_live_updates.dart';

import '../use_cases/fake_live.dart';
import '../use_cases/fake_password_sign_in.dart';

class _Store implements AccessTokenStore {
  CloudAccount? saved;

  @override
  Future<CloudAccount?> load() async => saved;
  @override
  Future<void> save(CloudAccount account) async => saved = account;
  @override
  Future<String> installId() async => 'a1b2c3d4';
  @override
  Future<void> clear() async => saved = null;
}

class _Save implements SaveAccessToken {
  _Save(this.store);
  final _Store store;
  Object? failure;

  @override
  Future<void> call(CloudAccount account) async {
    if (failure != null) throw failure!;
    await store.save(account);
  }
}

class _RecordingApi extends FakePasswordSignIn {
  _RecordingApi({required super.session, required super.token});

  final passwords = <String>[];
  final servers = <Uri>[];

  @override
  Future<WebappSession> signIn(Uri server, String email, String password) {
    servers.add(server);
    passwords.add(password);
    return super.signIn(server, email, password);
  }
}

void main() {
  const cloudUrl = 'https://cloud.example.test';
  final token = 'FAKE-TOKEN-NOT-REAL.${base64.encode(utf8.encode(cloudUrl))}';
  late _Store store;
  late _Save save;
  late _RecordingApi api;
  late List<CloudAccount> signedIn;
  late int built;
  late FakeLiveRegistration live;

  setUp(() {
    store = _Store();
    save = _Save(store);
    api = _RecordingApi(
      session: WebappSession(baseUrl: Uri.parse(cloudUrl), token: 'w'),
      token: token,
    );
    signedIn = [];
    built = 0;
    live = FakeLiveRegistration();
  });

  SignInController make({Uri? server}) {
    final c = SignInController(
      decodeCloudAccount: const DecodeCloudAccount(),
      saveAccessToken: save,
      store: store,
      passwordSignInFactory: () {
        built++;
        return api;
      },
      defaultSignInServer: server ?? Uri.parse(cloudUrl),
      registerLiveUpdates: () => RegisterLiveUpdates(
        live,
        FakeLiveIdentityStore(),
        FakeInstallStore(),
      ),
      onSignedIn: signedIn.add,
    );
    addTearDown(c.dispose);
    return c;
  }

  SignInController filled() => make()
    ..setEmail('a@b.test')
    ..setPassword('pw');

  test('the mode defaults to email', () {
    expect(make().mode, SignInMode.email);
  });

  group('when a sign-in can start', () {
    test('not with an empty e-mail or password', () {
      final c = make();
      expect(c.canSignIn, isFalse);
      c.setEmail('a@b.test');
      expect(c.canSignIn, isFalse);
      c.setPassword('pw');
      expect(c.canSignIn, isTrue);
      c.setEmail('');
      expect(c.canSignIn, isFalse);
    });

    test('Other server: an unparseable address gives no host', () {
      final c = filled()..showOtherServer();
      expect(c.serverHost, isNull);
      expect(c.canSignIn, isFalse);
      c.setServer('not a url');
      expect(c.serverHost, isNull);
      expect(c.canSignIn, isFalse);
      c.setServer('https://other.example.test');
      expect(c.serverHost, 'other.example.test');
      expect(c.canSignIn, isTrue);
    });

    test('the default server gives its host', () {
      expect(make().serverHost, 'cloud.example.test');
    });

    test('a second call while busy does nothing', () async {
      final c = filled();
      final first = c.signInWithPassword();
      final second = c.signInWithPassword();
      await Future.wait([first, second]);
      expect(built, 1);
      expect(api.passwords, hasLength(1));
    });
  });

  group('live updates', () {
    test('registers after sign-in, with the typed credentials', () async {
      final c = filled();
      await c.signInWithPassword();
      expect(live.calls, hasLength(1));
      expect(live.calls.single.password, 'pw');
      expect(live.calls.single.identity.email, 'a@b.test');
      expect(live.calls.single.identity.host, 'cloud.example.test');
      expect(c.password, '');
      expect(signedIn, hasLength(1));
    });

    for (final failure in <Object>[
      const LiveRefused(1),
      const NotReachable('x'),
      const LiveProtocolError(),
      StateError('pw'),
    ]) {
      test('${failure.runtimeType} still signs in, with no error', () async {
        live.error = failure;
        final c = filled();
        await c.signInWithPassword();
        expect(signedIn, hasLength(1));
        expect(c.error, isNull);
        expect(c.password, '');
        expect(api.closes, 1);
      });
    }

    test('a failed sign-in never registers', () async {
      api.signInError = const SignInRefused(SignInRefusal.wrongCredentials);
      await filled().signInWithPassword();
      expect(live.calls, isEmpty);
    });

    test('token sign-in never registers', () async {
      final c = make()
        ..setToken(token)
        ..decode();
      await c.confirm();
      expect(signedIn, hasLength(1));
      expect(live.calls, isEmpty);
    });
  });

  group('messages', () {
    Future<String?> failWith(Object failure) async {
      api.signInError = failure;
      final c = filled();
      await c.signInWithPassword();
      return c.error;
    }

    test('wrongCredentials', () async {
      expect(
        await failWith(const SignInRefused(SignInRefusal.wrongCredentials)),
        'Wrong e-mail or password.',
      );
    });

    test('locked', () async {
      expect(
        await failWith(const SignInRefused(SignInRefusal.locked)),
        'Too many failed attempts. Supla Cloud blocks sign-in for this '
        'e-mail for 20 minutes.',
      );
    });

    test('notConfirmed', () async {
      expect(
        await failWith(const SignInRefused(SignInRefusal.notConfirmed)),
        'This Supla account is not activated yet. Open the link in the '
        'e-mail from Supla.',
      );
    });

    test('CloudMismatch gives its message', () async {
      expect(
        await failWith(const CloudMismatch('x.example.test')),
        const CloudMismatch('x.example.test').message,
      );
    });

    test('MissingScopes gives the e-mail text', () async {
      save.failure = const MissingScopes({'locations_r', 'channels_rw'});
      final c = filled();
      await c.signInWithPassword();
      expect(
        c.error,
        'Supla Cloud gave the new token fewer permissions than needed: '
        'channels_rw, locations_r.',
      );
    });

    test('a DomainError gives its message', () async {
      expect(
        await failWith(const NotReachable('Cannot reach the server.')),
        'Cannot reach the server.',
      );
    });

    test('anything else gives a fixed text', () async {
      expect(await failWith(StateError('secret-pw')), 'Could not sign in');
    });
  });

  group('client lifecycle', () {
    test('the client is closed after success', () async {
      await filled().signInWithPassword();
      expect(api.closes, 1);
    });

    test('the client is closed after failure', () async {
      api.signInError = StateError('x');
      await filled().signInWithPassword();
      expect(api.closes, 1);
    });
  });

  group('password copy', () {
    test('after a failure it is kept and a retry sends it again', () async {
      api.signInError = const NotReachable('down');
      final c = filled();
      await c.signInWithPassword();
      expect(c.password, 'pw');
      await c.signInWithPassword();
      expect(api.passwords, ['pw', 'pw']);
      expect(built, 2);
    });

    test(
      'after success it is cleared and onSignedIn gets the account',
      () async {
        final c = filled();
        await c.signInWithPassword();
        expect(c.password, isEmpty);
        expect(signedIn.single, store.saved);
        expect(signedIn.single.token, token);
      },
    );

    test('dispose clears it', () {
      final c = SignInController(
        decodeCloudAccount: const DecodeCloudAccount(),
        saveAccessToken: save,
        store: store,
        passwordSignInFactory: () => api,
        onSignedIn: signedIn.add,
      )..setPassword('pw');
      c.dispose();
      expect(c.password, isEmpty);
    });
  });

  test('the footer id is loaded from the store', () async {
    final c = make();
    expect(c.installId, isNull);
    await pumpEventQueue();
    expect(c.installId, 'a1b2c3d4');
  });

  test('the e-mail is not kept after sign-in and sign-out', () async {
    await filled().signInWithPassword();
    await store.clear();
    final next = make();
    expect(next.email, isEmpty);
    expect(store.saved, isNull);
    expect(store.toString(), isNot(contains('a@b.test')));
  });
}
