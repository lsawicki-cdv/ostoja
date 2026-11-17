import 'package:flutter_test/flutter_test.dart';
import 'package:ostoja_mobile/domain/entities/cloud_account.dart';

void main() {
  test('toString never contains the token', () {
    final account = CloudAccount(
      baseUrl: Uri.parse('https://cloud.example.com'),
      token: 'secret-token-123',
    );
    expect(account.toString(), isNot(contains('secret-token-123')));
    expect(account.toString(), contains('cloud.example.com'));
  });

  test('accounts with the same url and token are equal', () {
    final url = Uri.parse('https://cloud.example.com');
    expect(
      CloudAccount(baseUrl: url, token: 't'),
      CloudAccount(baseUrl: url, token: 't'),
    );
    expect(
      CloudAccount(baseUrl: url, token: 't').hashCode,
      CloudAccount(baseUrl: url, token: 't').hashCode,
    );
  });
}
