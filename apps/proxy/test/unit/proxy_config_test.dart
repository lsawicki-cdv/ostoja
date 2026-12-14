import 'package:ostoja_proxy/entry/config/proxy_config.dart';
import 'package:test/test.dart';

void main() {
  test('defaults', () {
    final c = ProxyConfig.parse([]);
    expect(c.port, 8080);
    expect(c.webDir, isNull);
    expect(c.devUpstream, isNull);
  });

  test('accepts port 0 and a web dir', () {
    final c = ProxyConfig.parse(['--port', '0', '--web-dir', 'some/dir']);
    expect(c.port, 0);
    expect(c.webDir, 'some/dir');
  });

  for (final bad in ['abc', '70000', '-1', '']) {
    test('refuses port "$bad"', () {
      expect(
        () => ProxyConfig.parse(['--port', bad]),
        throwsA(isA<FormatException>()),
      );
    });
  }

  for (final ok in ['http://127.0.0.1:9000', 'http://localhost:9000']) {
    test('accepts dev upstream $ok', () {
      expect(
        ProxyConfig.parse(['--dev-upstream', ok]).devUpstream,
        Uri.parse(ok),
      );
    });
  }

  for (final bad in [
    'https://127.0.0.1:9000',
    'http://10.0.0.2:9000',
    'http://svr1.supla.org',
    'http://127.0.0.1:9000/x',
    'http://127.0.0.1',
    'http://localhost',
    'http://user@127.0.0.1:9000',
    'http://127.0.0.1:9000?a=b',
    'not a url',
  ]) {
    test('refuses dev upstream $bad', () {
      expect(
        () => ProxyConfig.parse(['--dev-upstream', bad]),
        throwsA(isA<FormatException>()),
      );
    });
  }

  test('refuses unknown flags and missing values', () {
    expect(
      () => ProxyConfig.parse(['--nope']),
      throwsA(isA<FormatException>()),
    );
    expect(
      () => ProxyConfig.parse(['--port']),
      throwsA(isA<FormatException>()),
    );
  });
}
