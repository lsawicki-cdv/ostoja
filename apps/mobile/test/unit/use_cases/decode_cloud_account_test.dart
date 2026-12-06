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

  group('parseCloudUrl', () {
    Uri parse(String t, {bool cleartext = false}) =>
        parseCloudUrl(t, allowCleartext: cleartext);

    test('accepts https with port and path', () {
      expect(parse('https://h'), Uri.parse('https://h'));
      expect(parse('https://h:8443/x/'), Uri.parse('https://h:8443/x/'));
    });

    test('throws UrlNeeded for other schemes, no host and empty text', () {
      for (final t in ['ftp://h', 'https://', '']) {
        expect(() => parse(t), throwsA(isA<UrlNeeded>()), reason: t);
      }
    });

    test('http needs cleartext', () {
      expect(() => parse('http://h'), throwsA(isA<CleartextRejected>()));
      expect(parse('http://h', cleartext: true), Uri.parse('http://h'));
    });

    test('refuses user info', () {
      expect(() => parse('https://u@h'), throwsA(isA<SuspiciousAddress>()));
    });
  });

  group('sameCloud', () {
    test('ignores host case, default port, path and trailing slash', () {
      expect(
        sameCloud(
          Uri.parse('https://H.example'),
          Uri.parse('https://h.example:443/'),
        ),
        isTrue,
      );
      expect(
        sameCloud(Uri.parse('http://h/a'), Uri.parse('http://h:80/b?q=1')),
        isTrue,
      );
    });

    test('differs across scheme, host or port', () {
      final a = Uri.parse('https://h');
      expect(sameCloud(a, Uri.parse('http://h')), isFalse);
      expect(sameCloud(a, Uri.parse('https://g')), isFalse);
      expect(sameCloud(a, Uri.parse('https://h:8443')), isFalse);
    });
  });

  test('origin drops path, query and trailing slash', () {
    expect(
      origin(Uri.parse('https://h:8443/x/?q=1')),
      Uri.parse('https://h:8443'),
    );
    expect(origin(Uri.parse('https://h/')), Uri.parse('https://h'));
  });

  test('suplaCloud is the production cloud', () {
    expect(suplaCloud, Uri.parse('https://cloud.supla.org'));
  });
}
