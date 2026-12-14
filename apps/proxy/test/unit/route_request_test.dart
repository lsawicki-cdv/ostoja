import 'package:ostoja_proxy/domain/proxy_route.dart';
import 'package:ostoja_proxy/use_cases/route_request.dart';
import 'package:test/test.dart';

void main() {
  const port = 8080;
  const route = RouteRequest(port: port);
  const okHost = '127.0.0.1:$port';

  ProxyRoute go(
    String path, {
    String method = 'GET',
    String query = '',
    String? host = okHost,
    String? origin,
    RouteRequest r = route,
  }) => r(method, path, query, host, origin);

  Matcher refused(int status) => isA<Refuse>()
      .having((r) => r.status, 'status', status)
      .having((r) => r.reason, 'reason', startsWith('proxy: '));

  group('host', () {
    for (final h in ['127.0.0.1:$port', 'localhost:$port']) {
      test('passes $h', () => expect(go('/', host: h), isA<ServeFile>()));
    }
    for (final h in ['127.0.0.1:9', 'evil.example:$port', 'localhost', null]) {
      test('refuses $h', () => expect(go('/', host: h), refused(403)));
    }
  });

  group('origin', () {
    for (final o in [
      null,
      'http://127.0.0.1:$port',
      'http://localhost:$port',
    ]) {
      test('passes $o', () => expect(go('/', origin: o), isA<ServeFile>()));
    }
    for (final o in ['https://evil.example', 'null', 'http://127.0.0.1:9']) {
      test('refuses $o', () => expect(go('/', origin: o), refused(403)));
    }
  });

  group('path', () {
    for (final p in [
      '/a//b',
      '//a',
      '/a/./b',
      '/a/../b',
      '/a/%2e%2e/b',
      '/a%2Fb',
      '/a%5Cb',
      '/a/%zz',
    ]) {
      test('refuses $p', () => expect(go(p), refused(400)));
    }
    test('allows a trailing slash', () => expect(go('/a/'), isA<ServeFile>()));
  });

  group('files', () {
    test('/ is index.html', () {
      expect((go('/') as ServeFile).relativePath, 'index.html');
    });
    test('a file path', () {
      expect((go('/main.dart.js') as ServeFile).relativePath, 'main.dart.js');
    });
    test(
      'POST is 405',
      () => expect(go('/main.dart.js', method: 'POST'), refused(405)),
    );
    test(
      'HEAD is allowed',
      () => expect(go('/', method: 'HEAD'), isA<ServeFile>()),
    );
  });

  group('cloud host', () {
    for (final h in ['evil.com', 'SVR1.supla.org']) {
      test(
        'refuses $h',
        () => expect(go('/cloud/$h/api/3/channels'), refused(403)),
      );
    }
  });

  group('cloud path', () {
    test(
      'not api is 404',
      () => expect(go('/cloud/svr1.supla.org/index.html'), refused(404)),
    );
    for (final m in ['HEAD', 'OPTIONS']) {
      test(
        '$m is 405',
        () => expect(
          go('/cloud/svr1.supla.org/api/3/x', method: m),
          refused(405),
        ),
      );
    }
    for (final m in ['GET', 'POST', 'PUT', 'PATCH', 'DELETE']) {
      test(
        '$m is forwarded',
        () => expect(
          go('/cloud/svr1.supla.org/api/3/x', method: m),
          isA<Forward>(),
        ),
      );
    }
  });

  group('target', () {
    test('uses the raw path and query', () {
      final f = go(
        '/cloud/svr1.supla.org/api/3/channels',
        query: 'include=location,state',
      ) as Forward;
      expect(
        f.target.toString(),
        'https://svr1.supla.org/api/3/channels?include=location,state',
      );
    });
    test('keeps %20', () {
      final f =
          go('/cloud/svr1.supla.org/api/a%20b', query: 'q=a%20b') as Forward;
      expect(f.target.toString(), 'https://svr1.supla.org/api/a%20b?q=a%20b');
    });
    test('no query adds no ?', () {
      final f = go('/cloud/svr1.supla.org/api/3/x') as Forward;
      expect(f.target.toString(), 'https://svr1.supla.org/api/3/x');
    });
  });

  group('dev upstream', () {
    final dev = RouteRequest(
      port: port,
      devUpstream: Uri.parse('http://127.0.0.1:9000'),
    );
    test('maps to the upstream', () {
      final f = go(
        '/cloud/svr1.supla.org/api/3/channels',
        query: 'include=location,state',
        r: dev,
      ) as Forward;
      expect(
        f.target.toString(),
        'http://127.0.0.1:9000/api/3/channels?include=location,state',
      );
    });
    test('still refuses a bad host', () {
      expect(go('/cloud/evil.com/api/3/x', r: dev), refused(403));
    });
  });

  test('refusal text names no host or path', () {
    final r = go('/cloud/evil.com/api/3/secret') as Refuse;
    expect(r.reason, isNot(contains('evil')));
    expect(r.reason, isNot(contains('secret')));
  });
}
