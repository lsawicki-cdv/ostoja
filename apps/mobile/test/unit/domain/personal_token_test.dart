import 'package:flutter_test/flutter_test.dart';
import 'package:ostoja_mobile/domain/entities/personal_token.dart';
import 'package:ostoja_mobile/domain/errors/errors.dart';
import 'package:ostoja_mobile/domain/repositories/password_sign_in.dart';

void main() {
  test('WebappSession.toString shows neither the token nor the host', () {
    final s = WebappSession(
      baseUrl: Uri.parse('https://h.example'),
      token: 'webapp-secret',
    );
    expect(s.toString(), isNot(contains('webapp-secret')));
    expect(s.toString(), isNot(contains('h.example')));
  });

  test('WrongAccount names no host or id', () {
    const wrong = WrongAccount();
    expect(
      wrong.message,
      'These are the credentials of another account. '
      'Use the account you signed in with.',
    );
    expect(wrong.toString(), 'WrongAccount');
    expect(wrong, isNot(isA<DomainError>()));
  });

  test('CloudMismatch carries the host in its message', () {
    expect(
      const CloudMismatch('h.example').message,
      'The server reports its address as h.example. '
      'Enter h.example as the server.',
    );
  });

  test('SignInRefused is not a DomainError', () {
    const refused = SignInRefused(SignInRefusal.locked);
    expect(refused, isA<Exception>());
    expect(refused, isNot(isA<DomainError>()));
    expect(refused.reason, SignInRefusal.locked);
  });
}
