import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'state.dart';

/// Fake Supla Cloud on 127.0.0.1; `/api/3/*` mimics the cloud, `/_control/*`
/// lets tests steer it.
class FakeSuplaCloud {
  FakeSuplaCloud._(this._server, this._token, this._scopes, this._state) {
    _server.listen(_handle);
  }

  final HttpServer _server;
  final String _token;
  final List<String>? _scopes;
  final CloudState _state;
  bool _revoked = false;
  int? _failStatus;
  Duration _failDelay = Duration.zero;

  static Future<FakeSuplaCloud> start({
    required String token,
    List<String>? scopes,
    int port = 0,
    String fixturesDir = 'fixtures',
  }) async => FakeSuplaCloud._(
    await HttpServer.bind(InternetAddress.loopbackIPv4, port),
    token,
    scopes,
    CloudState(fixturesDir),
  );

  InternetAddress get address => _server.address;
  int get port => _server.port;
  String get url => 'http://127.0.0.1:$port';

  Future<void> close() => _server.close(force: true);

  Future<void> _handle(HttpRequest req) async {
    try {
      final path = req.uri.path;
      if (path.startsWith('/_control/')) {
        await _control(req, path.substring('/_control/'.length));
      } else if (path.startsWith('/api/3/')) {
        await _api(req, path.substring('/api/3/'.length));
      } else {
        req.response.statusCode = 404;
      }
    } on Rejected catch (e) {
      req.response.statusCode = e.status;
    } on FormatException {
      req.response.statusCode = 400;
    }
    await req.response.close();
  }

  Future<Map<String, dynamic>> _json(HttpRequest req) async {
    final text = await utf8.decoder.bind(req).join();
    return text.isEmpty ? {} : jsonDecode(text) as Map<String, dynamic>;
  }

  void _send(HttpRequest req, int status, Object body) {
    req.response
      ..statusCode = status
      ..headers.contentType = ContentType.json
      ..write(jsonEncode(body));
  }

  Future<void> _control(HttpRequest req, String route) async {
    final parts = route.split('/');
    switch (parts) {
      case ['reset']:
        _state.reset();
        _revoked = false;
        _failStatus = null;
        _failDelay = Duration.zero;
      case ['revoke-token']:
        _revoked = true;
      case ['fail']:
        final body = await _json(req);
        _failStatus = body['status'] as int?;
        _failDelay = Duration(milliseconds: body['delayMs'] as int? ?? 0);
      case ['devices', final id, 'offline']:
        _state.setOffline(int.parse(id));
      default:
        throw Rejected(404);
    }
    req.response.statusCode = 204;
  }

  Future<void> _api(HttpRequest req, String route) async {
    final delay = _failDelay;
    final status = _failStatus;
    _failDelay = Duration.zero;
    _failStatus = null;
    if (delay > Duration.zero) await Future<void>.delayed(delay);
    if (status != null) throw Rejected(status);
    if (_revoked || req.headers.value('authorization') != 'Bearer $_token') {
      throw Rejected(401);
    }
    final parts = route.split('/');
    switch ((req.method, parts)) {
      case ('GET', ['token-info']):
        final info = {..._state.tokenInfo};
        if (_scopes != null) info['scope'] = _scopes.join(' ');
        _send(req, 200, info);
      case ('GET', ['channels']):
        final include = req.uri.queryParameters['include'] ?? '';
        final list = _state.channelsWithState();
        if (!include.split(',').contains('state')) {
          for (final c in list) {
            c.remove('state');
          }
        }
        _send(req, 200, list);
      case ('GET', ['channels', 'states']):
        _send(req, 200, _state.statesReply());
      case ('PATCH', ['channels', final id]):
        _state.apply(int.parse(id), await _json(req));
        req.response.statusCode = 202;
      default:
        throw Rejected(404);
    }
  }
}
