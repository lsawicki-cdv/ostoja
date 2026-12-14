import 'dart:convert';
import 'dart:io';

import 'package:ostoja_proxy/entry/adapters/proxy_server.dart';
import 'package:test/test.dart';

void main() {
  late Directory root;
  late Directory web;
  late ProxyServer proxy;
  late HttpClient client;

  setUp(() async {
    root = await Directory.systemTemp.createTemp('proxy_files');
    web = await Directory('${root.path}/web').create();
    File('${web.path}/index.html').writeAsStringSync('<html>hi</html>');
    File('${web.path}/main.dart.js').writeAsStringSync('var a;');
    File('${web.path}/x.wasm').writeAsStringSync('w');
    File('${web.path}/x.weird').writeAsStringSync('?');
    File('${root.path}/secret').writeAsStringSync('top secret');
    Link('${web.path}/out').createSync('${root.path}/secret');
    proxy = await ProxyServer.start(port: 0, webDir: web.path);
    client = HttpClient();
  });

  tearDown(() async {
    client.close(force: true);
    await proxy.close();
    await root.delete(recursive: true);
  });

  Future<(HttpClientResponse, String)> get(
    String path, {
    String method = 'GET',
  }) async {
    final req = await client.openUrl(
      method,
      Uri.parse('http://127.0.0.1:${proxy.port}$path'),
    );
    final res = await req.close();
    return (res, await res.transform(utf8.decoder).join());
  }

  test('/ serves index.html, html, no-cache, security headers', () async {
    final (res, body) = await get('/');
    expect(res.statusCode, 200);
    expect(body, '<html>hi</html>');
    expect(res.headers.contentType?.mimeType, 'text/html');
    expect(res.headers.value('cache-control'), 'no-cache');
    expect(res.headers.value('x-content-type-options'), 'nosniff');
    expect(res.headers.value('referrer-policy'), 'no-referrer');
    expect(res.headers.value('x-frame-options'), 'DENY');
  });

  test('content types by extension', () async {
    expect(
      (await get('/main.dart.js')).$1.headers.contentType?.mimeType,
      'text/javascript',
    );
    expect(
      (await get('/x.wasm')).$1.headers.contentType?.mimeType,
      'application/wasm',
    );
    expect(
      (await get('/x.weird')).$1.headers.contentType?.mimeType,
      'application/octet-stream',
    );
  });

  test('HEAD gives headers and no body', () async {
    final (res, body) = await get('/main.dart.js', method: 'HEAD');
    expect(res.statusCode, 200);
    expect(res.headers.contentLength, 6);
    expect(res.headers.value('x-frame-options'), 'DENY');
    expect(body, isEmpty);
  });

  test('missing file is 404 with security headers', () async {
    final (res, _) = await get('/nope.js');
    expect(res.statusCode, 404);
    expect(res.headers.value('x-content-type-options'), 'nosniff');
  });

  test('a directory is 404', () async {
    Directory('${web.path}/sub').createSync();
    expect((await get('/sub')).$1.statusCode, 404);
  });

  test('without a web directory every file path is 404', () async {
    final bare = await ProxyServer.start(port: 0);
    addTearDown(bare.close);
    for (final p in ['/', '/index.html']) {
      final req = await client.getUrl(
        Uri.parse('http://127.0.0.1:${bare.port}$p'),
      );
      final res = await req.close();
      await res.drain<void>();
      expect(res.statusCode, 404);
    }
  });

  test('a symbolic link out of the directory is 404', () async {
    final (res, body) = await get('/out');
    expect(res.statusCode, 404);
    expect(body, isNot(contains('top secret')));
  });

  test('raw %2e%2e/secret never serves the file', () async {
    final socket = await Socket.connect(
      InternetAddress.loopbackIPv4,
      proxy.port,
    );
    socket.write(
      'GET /%2e%2e/secret HTTP/1.1\r\nHost: 127.0.0.1:${proxy.port}\r\n'
      'Connection: close\r\n\r\n',
    );
    final text = await utf8.decodeStream(socket);
    expect(text, isNot(contains('top secret')));
    expect(text, startsWith('HTTP/1.1 4'));
  });
}
