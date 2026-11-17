import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:ostoja_mobile/use_cases/decode_cloud_account.dart';

String _token(String url) => 'test-token.${base64.encode(utf8.encode(url))}';

void main() {
  test('decodes the https URL from the last token segment', () {
    final account = const DecodeCloudAccount()(_token('https://cloud.example'));
    expect(account.baseUrl, Uri.parse('https://cloud.example'));
    expect(account.token, _token('https://cloud.example'));
  });

  test('accepts unpadded and URL-safe base64', () {
    final url = 'https://cloud.example/?a=>>>';
    final raw = base64Url.encode(utf8.encode(url)).replaceAll('=', '');
    final account = const DecodeCloudAccount()('test-token.$raw');
    expect(account.baseUrl, Uri.parse(url));
  });

  test('a suffix that is not a URL needs a manual URL', () {
    expect(
      () => const DecodeCloudAccount()('test-token.!!!'),
      throwsA(isA<UrlNeeded>()),
    );
    expect(
      () => const DecodeCloudAccount()('no-suffix'),
      throwsA(isA<UrlNeeded>()),
    );
  });

  test('a manual URL replaces the decoded one and is validated', () {
    final account = const DecodeCloudAccount()(
      'test-token.!!!',
      manualUrl: 'https://manual.example',
    );
    expect(account.baseUrl, Uri.parse('https://manual.example'));
    expect(
      () => const DecodeCloudAccount()('t', manualUrl: 'not a url'),
      throwsA(isA<UrlNeeded>()),
    );
    expect(
      () => const DecodeCloudAccount()('t', manualUrl: 'http://x.example'),
      throwsA(isA<CleartextRejected>()),
    );
  });

  test('rejects http unless cleartext is allowed', () {
    final token = _token('http://10.0.2.2:8080');
    expect(
      () => const DecodeCloudAccount()(token),
      throwsA(isA<CleartextRejected>()),
    );
    final account = const DecodeCloudAccount(allowCleartext: true)(token);
    expect(account.baseUrl, Uri.parse('http://10.0.2.2:8080'));
  });

  test('rejects an address that carries user info', () {
    expect(
      () => const DecodeCloudAccount()(_token('https://cloud@evil.example')),
      throwsA(isA<SuspiciousAddress>()),
    );
    expect(
      () => const DecodeCloudAccount()('t', manualUrl: 'https://a:b@x.example'),
      throwsA(isA<SuspiciousAddress>()),
    );
  });
}
