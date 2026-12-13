import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:ostoja_proxy/entry/adapters/proxy_server.dart';
import 'package:test/test.dart';

class _Seen {
  _Seen(this.method, this.path, this.headers, this.body);

  final String method;
  final String path;
  final Map<String, List<String>> headers;
  final List<int> body;
}

typedef _Answer = Future<void> Function(HttpRequest request);

Future<void> _ok(HttpRequest request) async {
  request.response
    ..statusCode = 200
    ..write('ok');
  await request.response.close();
}

/// A loopback upstream that records every request.
class _Stub {
  _Stub._(this.server) {
    server.listen((request) async {
      final body = await request.fold<List<int>>([], (a, b) => a..addAll(b));
      final headers = <String, List<String>>{};
      request.headers.forEach((name, values) => headers[name] = values);
      seen.add(_Seen(request.method, request.uri.path, headers, body));
      await answer(request);
    });
  }

  static Future<_Stub> start() async =>
      _Stub._(await HttpServer.bind(InternetAddress.loopbackIPv4, 0));

  final HttpServer server;
  final seen = <_Seen>[];
  _Answer answer = _ok;

  Uri get url => Uri.parse('http://127.0.0.1:${server.port}');
  Future<void> close() => server.close(force: true);
}

class _Reply {
  _Reply(this.status, this.headers, this.body);

  final int status;
  final HttpHeaders headers;
  final List<int> body;
  String get text => utf8.decode(body);
}

Future<_Reply> _fetch(
  ProxyServer proxy,
  String method,
  String path, {
  Map<String, String> headers = const {},
  List<int> body = const [],
}) async {
  final client = HttpClient();
  try {
    final request = await client.openUrl(
      method,
      Uri.parse('http://127.0.0.1:${proxy.port}$path'),
    );
    headers.forEach(request.headers.set);
    if (body.isNotEmpty) {
      request.contentLength = body.length;
      request.add(body);
    }
    final response = await request.close();
    final bytes = await response.fold<List<int>>([], (a, b) => a..addAll(b));
    return _Reply(response.statusCode, response.headers, bytes);
  } finally {
    client.close(force: true);
  }
}

/// Sends [text] on a raw socket and returns the response's status line.
Future<String> _raw(int port, String text) async {
  final socket = await Socket.connect(InternetAddress.loopbackIPv4, port);
  socket.write(text);
  final answer = await utf8.decodeStream(socket);
  socket.destroy();
  return answer.split('\r\n').first;
}

void main() {
  late _Stub stub;
  late ProxyServer proxy;

  Future<ProxyServer> startProxy(Uri upstream, {Duration? responseTimeout}) =>
      ProxyServer.start(
        port: 0,
        devUpstream: upstream,
        responseTimeout: responseTimeout ?? const Duration(seconds: 30),
      );

  setUp(() async {
    stub = await _Stub.start();
    proxy = await startProxy(stub.url);
  });

  tearDown(() async {
    await proxy.close();
    await stub.close();
  });

  const api = '/cloud/svr1.supla.org/api/3/channels';

  group('request', () {
    test(
      'only the three headers and the client\'s own reach the stub',
      () async {
        await _fetch(
          proxy,
          'GET',
          api,
          headers: {
            'Authorization': 'Bearer t',
            'Content-Type': 'application/json',
            'Accept': 'application/json',
            'Cookie': 'a=b',
            'Origin': 'http://127.0.0.1:${proxy.port}',
            'Referer': 'http://127.0.0.1/x',
            'X-Forwarded-For': '1.2.3.4',
          },
        );
        final names = stub.seen.single.headers.keys.toSet();
        expect(
          names.difference({
            'authorization',
            'content-type',
            'accept',
            'host',
            'content-length',
            'accept-encoding',
          }),
          isEmpty,
          reason: '$names',
        );
        expect(names, containsAll(['authorization', 'content-type', 'accept']));
        expect(stub.seen.single.headers['host'], [
          '127.0.0.1:${stub.server.port}',
        ]);
      },
    );

    test(
      'a 10-byte body arrives with Content-Length and not chunked',
      () async {
        final body = List<int>.generate(10, (i) => i + 65);
        await _fetch(proxy, 'PATCH', '$api/1', body: body);
        final seen = stub.seen.single;
        expect(seen.method, 'PATCH');
        expect(seen.body, body);
        expect(seen.headers['content-length'], ['10']);
        expect(seen.headers.containsKey('transfer-encoding'), isFalse);
      },
    );

    test('a body over 1 MiB gives 413 and no upstream request', () async {
      final reply = await _fetch(
        proxy,
        'POST',
        api,
        body: List<int>.filled(1024 * 1024 + 1, 0),
      );
      expect(reply.status, 413);
      expect(stub.seen, isEmpty);
    });
  });

  group('response', () {
    test('status, body and allowed headers pass, the rest do not', () async {
      stub.answer = (request) async {
        request.response
          ..statusCode = 201
          ..headers.set('Content-Type', 'application/json')
          ..headers.set('X-Total-Count', '5')
          ..headers.set('X-Count', '2')
          ..headers.set('X-Min-Timestamp', '10')
          ..headers.set('X-Max-Timestamp', '20')
          ..headers.set('SUPLA-MQTT-Password', 'pw')
          ..headers.set('Set-Cookie', 'a=b')
          ..headers.set('Access-Control-Allow-Origin', '*')
          ..headers.set('Server', 'nginx')
          ..headers.set('Cache-Control', 'max-age=60')
          ..write('[1]');
        await request.response.close();
      };
      final reply = await _fetch(proxy, 'GET', api);
      expect(reply.status, 201);
      expect(reply.text, '[1]');
      final h = reply.headers;
      expect(h.value('content-type'), 'application/json');
      expect(h.value('x-total-count'), '5');
      expect(h.value('x-count'), '2');
      expect(h.value('x-min-timestamp'), '10');
      expect(h.value('x-max-timestamp'), '20');
      expect(h.value('supla-mqtt-password'), 'pw');
      expect(h.value('set-cookie'), isNull);
      expect(h.value('access-control-allow-origin'), isNull);
      expect(h.value('server'), isNull);
      expect(h['cache-control'], ['no-store']);
    });

    test('a large multi-chunk body passes intact', () async {
      final data = List<int>.generate(600 * 1024, (i) => i % 251);
      stub.answer = (request) async {
        request.response.statusCode = 200;
        for (var i = 0; i < data.length; i += 64 * 1024) {
          request.response.add(
            data.sublist(i, min(i + 64 * 1024, data.length)),
          );
          await request.response.flush();
        }
        await request.response.close();
      };
      final reply = await _fetch(proxy, 'GET', api);
      expect(reply.status, 200);
      expect(reply.body, data);
    });

    test('204 and 205 reach the client with no body', () async {
      for (final status in [204, 205]) {
        stub.answer = (request) async {
          request.response.statusCode = status;
          await request.response.close();
        };
        final reply = await _fetch(proxy, 'GET', api);
        expect(reply.status, status);
        expect(reply.body, isEmpty);
      }
    });

    test('no-store also on a refusal', () async {
      final reply = await _fetch(
        proxy,
        'GET',
        '/cloud/evil.example/api/3/channels',
      );
      expect(reply.status, 403);
      expect(reply.headers['cache-control'], ['no-store']);
    });

    test('every response carries the three security headers', () async {
      for (final path in [api, '/cloud/evil.example/api', '/index.html']) {
        final h = (await _fetch(proxy, 'GET', path)).headers;
        expect(h.value('x-content-type-options'), 'nosniff', reason: path);
        expect(h.value('referrer-policy'), 'no-referrer', reason: path);
        expect(h.value('x-frame-options'), 'DENY', reason: path);
      }
    });
  });

  group('failures', () {
    test('a 302 with Location gives 502', () async {
      stub.answer = (request) async {
        request.response
          ..statusCode = 302
          ..headers.set('Location', 'https://evil.example/');
        await request.response.close();
      };
      final reply = await _fetch(proxy, 'GET', api);
      expect(reply.status, 502);
      expect(reply.headers.value('location'), isNull);
      expect(stub.seen, hasLength(1));
    });

    test('a closed upstream gives 502', () async {
      final closed = await _Stub.start();
      final url = closed.url;
      await closed.close();
      final other = await startProxy(url);
      addTearDown(other.close);
      expect((await _fetch(other, 'GET', api)).status, 502);
    });

    test('a slow upstream gives 504', () async {
      stub.answer = (request) async {
        await Future<void>.delayed(const Duration(seconds: 2));
        await _ok(request).catchError((_) {});
      };
      final fast = await startProxy(
        stub.url,
        responseTimeout: const Duration(milliseconds: 100),
      );
      addTearDown(fast.close);
      expect((await _fetch(fast, 'GET', api)).status, 504);
    });

    test(
      'the stub sees its connection closed when the client leaves',
      () async {
        final listener = await ServerSocket.bind(
          InternetAddress.loopbackIPv4,
          0,
        );
        addTearDown(listener.close);
        final closed = Completer<void>();
        listener.listen((socket) {
          socket.listen(
            (_) {},
            onDone: () {
              if (!closed.isCompleted) closed.complete();
            },
            onError: (_) {
              if (!closed.isCompleted) closed.complete();
            },
          );
        });
        final other = await startProxy(
          Uri.parse('http://127.0.0.1:${listener.port}'),
        );
        addTearDown(other.close);

        final client = await Socket.connect(
          InternetAddress.loopbackIPv4,
          other.port,
        );
        client.write(
          'GET $api HTTP/1.1\r\nHost: 127.0.0.1:${other.port}\r\n\r\n',
        );
        await client.flush();
        await Future<void>.delayed(const Duration(milliseconds: 200));
        client.destroy();
        await closed.future.timeout(const Duration(seconds: 3));
      },
    );
  });

  group('client exit', () {
    test('the proxy closes its side when the client half-closes', () async {
      final listener = await ServerSocket.bind(InternetAddress.loopbackIPv4, 0);
      addTearDown(listener.close);
      listener.listen((socket) {
        socket.listen((_) {}, onError: (_) {});
        // Headers and part of a body, then silence: the stream is open.
        socket.write('HTTP/1.1 200 OK\r\ncontent-length: 100\r\n\r\npartial');
      });
      final other = await startProxy(
        Uri.parse('http://127.0.0.1:${listener.port}'),
      );
      addTearDown(other.close);
      final client = await Socket.connect(
        InternetAddress.loopbackIPv4,
        other.port,
      );
      client.write(
        'GET $api HTTP/1.1\r\nHost: 127.0.0.1:${other.port}\r\n\r\n',
      );
      await client.flush();
      await Future<void>.delayed(const Duration(milliseconds: 300));
      await client.close();
      // Without socket.destroy() the proxy keeps its end open.
      await client.drain<void>().timeout(const Duration(seconds: 3));
      client.destroy();
    });
  });

  group('mid-stream', () {
    test('an upstream cut mid-body closes the client connection', () async {
      final listener = await ServerSocket.bind(InternetAddress.loopbackIPv4, 0);
      addTearDown(listener.close);
      listener.listen((socket) {
        socket.listen((_) {
          socket
            ..write('HTTP/1.1 200 OK\r\ncontent-length: 100\r\n\r\npartial')
            ..flush().then((_) => socket.destroy());
        });
      });
      final other = await startProxy(
        Uri.parse('http://127.0.0.1:${listener.port}'),
      );
      addTearDown(other.close);
      final client = await Socket.connect(
        InternetAddress.loopbackIPv4,
        other.port,
      );
      client.write(
        'GET $api HTTP/1.1\r\nHost: 127.0.0.1:${other.port}\r\n\r\n',
      );
      final text = await utf8
          .decodeStream(client)
          .timeout(const Duration(seconds: 5));
      client.destroy();
      expect('HTTP/1.1'.allMatches(text), hasLength(1));
      expect(text, startsWith('HTTP/1.1 200'));
      // decodeStream ended: the connection is closed, with a short body.
      expect(text.split('\r\n\r\n').last.length, lessThan(100));
    });
  });

  group('host and path', () {
    test(
      'a foreign Host or Origin gets 403 and nothing is forwarded',
      () async {
        final port = proxy.port;
        expect(
          await _raw(
            port,
            'GET $api HTTP/1.1\r\nHost: evil.example:$port\r\n'
            'Connection: close\r\n\r\n',
          ),
          contains('403'),
        );
        expect(
          await _raw(
            port,
            'GET $api HTTP/1.1\r\nHost: 127.0.0.1:$port\r\n'
            'Origin: https://evil.example\r\nConnection: close\r\n\r\n',
          ),
          contains('403'),
        );
        expect(stub.seen, isEmpty);
      },
    );

    test(
      'encoded dots never reach the stub, an encoded slash gives 400',
      () async {
        final port = proxy.port;
        expect(
          await _raw(
            port,
            'GET /cloud/svr1.supla.org/%2e%2e/%2e%2e/etc HTTP/1.1\r\n'
            'Host: 127.0.0.1:$port\r\nConnection: close\r\n\r\n',
          ),
          contains('404'),
        );
        expect(
          await _raw(
            port,
            'GET /cloud/svr1.supla.org/api/3/a%2Fb HTTP/1.1\r\n'
            'Host: 127.0.0.1:$port\r\nConnection: close\r\n\r\n',
          ),
          contains('400'),
        );
        expect(stub.seen, isEmpty);
      },
    );
  });

  test('the server is bound to 127.0.0.1', () {
    expect(proxy.address, InternetAddress.loopbackIPv4);
  });

  test('nothing is written to stdout, stderr or print per request', () async {
    final captured = StringBuffer();
    await runZoned(
      () => IOOverrides.runZoned(
        () async {
          final local = await startProxy(stub.url);
          await _fetch(local, 'GET', api);
          await _fetch(local, 'GET', '/cloud/evil.example/api');
          stub.answer = (request) async {
            request.response.statusCode = 302;
            await request.response.close();
          };
          await _fetch(local, 'GET', api);
          await local.close();
        },
        stdout: () => _Sink(captured),
        stderr: () => _Sink(captured),
      ),
      zoneSpecification: ZoneSpecification(
        print: (self, parent, zone, line) => captured.writeln(line),
      ),
    );
    expect(captured.toString(), isEmpty);
  });
}

class _Sink implements Stdout {
  _Sink(this.buffer);

  final StringBuffer buffer;

  @override
  void write(Object? object) => buffer.write(object);

  @override
  void writeln([Object? object = '']) => buffer.writeln(object);

  @override
  void add(List<int> data) => buffer.write(utf8.decode(data));

  @override
  dynamic noSuchMethod(Invocation invocation) => null;
}
