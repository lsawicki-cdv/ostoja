import 'package:flutter_test/flutter_test.dart';
import 'package:ostoja_mobile/domain/entities/cloud_account.dart';
import 'package:ostoja_mobile/domain/entities/personal_token.dart';
import 'package:ostoja_mobile/domain/errors/errors.dart';
import 'package:ostoja_mobile/domain/repositories/password_sign_in.dart';
import 'package:ostoja_mobile/use_cases/unlock_management.dart';

import 'fake_password_sign_in.dart';

const _pat = 'pat-token';
const _webapp = 'webapp-token';

final _account = CloudAccount(
  baseUrl: Uri.parse('https://svr1.supla.org/some/path'),
  token: _pat,
);

WebappSession _session({
  String host = 'svr1.supla.org',
  Duration? expiresIn = const Duration(seconds: 1200),
}) => WebappSession(
  baseUrl: Uri.parse('https://$host'),
  token: _webapp,
  expiresIn: expiresIn,
);

void main() {
  late FakePasswordSignIn signIn;

  setUp(() {
    signIn = FakePasswordSignIn(session: _session(), token: 'unused');
  });

  Future<WebappSession> unlock() =>
      UnlockManagement(signIn, _account)('user@example.test', 'secret');

  /// The unlock fails as [error] and the session's token is revoked.
  Future<void> expectRevoked(
    Matcher error, {
    required List<String> calls,
  }) async {
    await expectLater(unlock(), throwsA(error));
    expect(signIn.calls, calls);
    expect(signIn.revoked, [_webapp]);
  }

  test(
    'checks the PAT, signs in on its origin and checks the session',
    () async {
      final session = await unlock();

      expect(session, same(signIn.session));
      expect(signIn.calls, ['accountId', 'signIn', 'accountId']);
      expect(signIn.signInServers, [Uri.parse('https://svr1.supla.org')]);
      expect(signIn.revoked, isEmpty);
    },
  );

  for (final error in const [Unauthorized('no'), NotReachable('no')]) {
    test(
      '${error.runtimeType} for the PAT stops before the password',
      () async {
        signIn.accountIdErrors[_pat] = error;

        await expectLater(unlock(), throwsA(same(error)));
        expect(signIn.calls, ['accountId']);
      },
    );
  }

  test('a refused sign-in is rethrown', () async {
    const refused = SignInRefused(SignInRefusal.wrongCredentials);
    signIn.signInError = refused;

    await expectLater(unlock(), throwsA(same(refused)));
    expect(signIn.calls, ['accountId', 'signIn']);
  });

  test('nothing is sent to a session on another cloud', () async {
    signIn.session = _session(host: 'svr2.supla.org');

    await expectLater(unlock(), throwsA(isA<WrongAccount>()));
    expect(signIn.calls, ['accountId', 'signIn']);
  });

  for (final seconds in [null, 59, 60]) {
    test('expiresIn of $seconds seconds is refused and revoked', () async {
      signIn.session = _session(
        expiresIn: seconds == null ? null : Duration(seconds: seconds),
      );

      await expectRevoked(
        isA<ServerError>(),
        calls: ['accountId', 'signIn', 'revoke'],
      );
    });
  }

  test('expiresIn of 61 seconds is accepted', () async {
    signIn.session = _session(expiresIn: const Duration(seconds: 61));

    expect(await unlock(), same(signIn.session));
    expect(signIn.revoked, isEmpty);
  });

  const failedCheck = ['accountId', 'signIn', 'accountId', 'revoke'];

  test('another account is refused and revoked', () async {
    signIn.accountIds[_webapp] = 'user-2';

    await expectRevoked(isA<WrongAccount>(), calls: failedCheck);
  });

  test('Unauthorized for the session becomes ServerError', () async {
    signIn.accountIdErrors[_webapp] = const Unauthorized('no');

    await expectRevoked(isA<ServerError>(), calls: failedCheck);
  });

  test('NotReachable for the session is rethrown after a revoke', () async {
    const error = NotReachable('no');
    signIn.accountIdErrors[_webapp] = error;

    await expectRevoked(same(error), calls: failedCheck);
  });

  test('a failing revoke does not hide the first error', () async {
    signIn.accountIds[_webapp] = 'user-2';
    signIn.revokeError = const ServerError('revoke failed');

    await expectLater(unlock(), throwsA(isA<WrongAccount>()));
    expect(signIn.calls, failedCheck);
  });
}
