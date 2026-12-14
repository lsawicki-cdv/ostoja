import 'dart:async';
import 'dart:convert';
import 'dart:io';

import '../../domain/proxy_route.dart';
import '../../use_cases/route_request.dart';
import 'headers.dart';
import 'static_files.dart';

/// Local HTTP server that forwards `/cloud/` requests (design 5.3).
class ProxyServer {
  ProxyServer._(
    this._server,
    this._route,
    this._client,
    this._responseTimeout,
    this._files,
  ) {
    _server.listen(_handle);
  }

  static const _maxBody = 1024 * 1024;

  /// Binds `127.0.0.1:[port]` (0 picks a free port).
  static Future<ProxyServer> start({
    required int port,
    String? webDir,
    Uri? devUpstream,
    Duration connectTimeout = const Duration(seconds: 10),
    Duration responseTimeout = const Duration(seconds: 30),
  }) async {
    final server = await HttpServer.bind(InternetAddress.loopbackIPv4, port);
    final client = HttpClient()
      ..userAgent = null
      ..connectionTimeout = connectTimeout;
    return ProxyServer._(
      server,
      RouteRequest(port: server.port, devUpstream: devUpstream),
      client,
      responseTimeout,
      StaticFiles(webDir),
    );
  }

  final HttpServer _server;
  final RouteRequest _route;
  final HttpClient _client;
  final Duration _responseTimeout;
  final StaticFiles _files;

  int get port => _server.port;
  InternetAddress get address => _server.address;

  Future<void> close() async {
    _client.close(force: true);
    await _server.close(force: true);
  }

  Future<void> _handle(HttpRequest req) async {
    final res = req.response;
    setSecurityHeaders(res.headers);
    if (req.uri.path == '/cloud' || req.uri.path.startsWith('/cloud/')) {
      res.headers.set('cache-control', 'no-store');
    }
    try {
      final route = _route(
        req.method,
        req.uri.path,
        req.uri.query,
        req.headers.value('host'),
        req.headers.value('origin'),
      );
      switch (route) {
        case Refuse(:final status, :final reason):
          await _reply(res, status, reason);
        case ServeFile(:final relativePath):
          await _serveFile(req, relativePath);
        case Forward(:final target):
          await _forward(req, target);
      }
    } on Object catch (e) {
      // Type only: no URL, header or body in any log.
      stderr.writeln('proxy: unexpected ${e.runtimeType}');
      try {
        await _reply(res, 500, 'proxy: error');
      } on Object {
        // The client is gone.
      }
    }
  }

  Future<void> _serveFile(HttpRequest req, String relativePath) async {
    final res = req.response;
    final file = await _files.find(relativePath);
    if (file == null) return _reply(res, 404, 'proxy: not found');
    res
      ..headers.set('content-type', StaticFiles.contentType(file.path))
      ..contentLength = await file.length();
    if (relativePath == 'index.html') {
      res.headers.set('cache-control', 'no-cache');
    }
    if (req.method != 'HEAD') await res.addStream(file.openRead());
    await res.close();
  }

  Future<void> _forward(HttpRequest req, Uri target) async {
    final body = await _readBody(req);
    if (body == null) return _reply(req.response, 413, 'proxy: body too large');

    // dart:io stops watching the socket while a response is pending, so
    // the answer is written on the detached socket to notice a client
    // that leaves (a half-closed client counts as gone; browsers do not
    // half-close). The body is close-delimited: no chunk framing.
    final socket = await req.response.detachSocket(writeHeaders: false);
    var gone = false;
    var headersSent = false;
    HttpClientRequest? upstream;
    StreamSubscription<List<int>>? stream;
    final streamEnded = Completer<void>();
    void onGone() {
      gone = true;
      socket.destroy();
      upstream?.abort();
      stream?.cancel();
      if (!streamEnded.isCompleted) streamEnded.complete();
    }

    socket.listen((_) {}, onDone: onGone, onError: (Object _) => onGone());

    try {
      upstream = await _client.openUrl(req.method, target);
      if (gone) return upstream.abort();
      upstream
        ..followRedirects = false
        ..contentLength = body.length;
      copyRequestHeaders(req.headers, upstream.headers);
      upstream.add(body);
      final HttpClientResponse answer;
      try {
        answer = await upstream.close().timeout(_responseTimeout);
      } on TimeoutException {
        upstream.abort();
        return await _finish(socket, 504, 'proxy: upstream timeout');
      }
      if (gone) return;
      final status = answer.statusCode;
      if (status >= 300 && status < 400) {
        await answer.drain<void>();
        return await _finish(socket, 502, 'proxy: bad upstream answer');
      }
      headersSent = true;
      socket.write(_head(status, responseHeaders(answer.headers)));
      if (_bodyless(status)) {
        await answer.drain<void>();
      } else {
        stream = answer.listen(
          socket.add,
          onDone: () {
            if (!streamEnded.isCompleted) streamEnded.complete();
          },
          onError: (Object _) {
            // Headers are out: all that is left is to cut the connection.
            socket.destroy();
            onGone();
          },
          cancelOnError: true,
        );
        await streamEnded.future;
      }
      if (gone) return;
      await socket.close();
    } on Object catch (e) {
      if (gone || headersSent) {
        socket.destroy();
      } else if (e is SocketException ||
          e is HttpException ||
          e is TlsException) {
        await _finish(socket, 502, 'proxy: upstream not reachable');
      } else {
        stderr.writeln('proxy: unexpected ${e.runtimeType}');
        await _finish(socket, 500, 'proxy: error');
      }
    }
  }

  static bool _bodyless(int status) =>
      status < 200 || status == 204 || status == 205 || status == 304;

  /// Status line and headers of a response on the detached socket; the body
  /// ends when the connection closes unless [length] is given.
  String _head(int status, Iterable<(String, String)> headers, {int? length}) {
    final out = StringBuffer('HTTP/1.1 $status \r\n');
    for (final (name, value) in headers) {
      out.write('$name: $value\r\n');
    }
    securityHeaders.forEach((name, value) => out.write('$name: $value\r\n'));
    out
      ..write('cache-control: no-store\r\n')
      ..write('connection: close\r\n');
    if (length != null) out.write('content-length: $length\r\n');
    out.write('\r\n');
    return out.toString();
  }

  /// A short plain-text answer on the detached socket.
  Future<void> _finish(Socket socket, int status, String text) async {
    try {
      final bytes = utf8.encode(text);
      socket
        ..write(
          _head(status, [
            ('content-type', 'text/plain; charset=utf-8'),
          ], length: bytes.length),
        )
        ..add(bytes);
      await socket.close();
    } on Object {
      socket.destroy();
    }
  }

  /// Reads at most 1 MiB; null when the body is larger.
  Future<List<int>?> _readBody(HttpRequest req) async {
    if (req.contentLength > _maxBody) return null;
    final bytes = <int>[];
    await for (final chunk in req) {
      bytes.addAll(chunk);
      if (bytes.length > _maxBody) return null;
    }
    return bytes;
  }

  Future<void> _reply(HttpResponse res, int status, String text) {
    res
      ..statusCode = status
      ..headers.contentType = ContentType.text
      ..write(text);
    return res.close();
  }
}
