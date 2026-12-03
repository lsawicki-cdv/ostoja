import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:isolate';

import 'history.dart';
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
    String? fixturesDir,
  }) async => FakeSuplaCloud._(
    await HttpServer.bind(InternetAddress.loopbackIPv4, port),
    token,
    scopes,
    CloudState(fixturesDir ?? await defaultFixturesDir()),
  );

  /// The package's own `fixtures/`, independent of the working directory.
  static Future<String> defaultFixturesDir() async {
    final Uri? lib;
    try {
      lib = await Isolate.resolvePackageUri(
        Uri.parse('package:supla_fake_cloud/supla_fake_cloud.dart'),
      );
    } on UnsupportedError {
      // `flutter test` cannot resolve package URIs; read the package config.
      return _fixturesFromPackageConfig();
    }
    return lib!.resolve('../fixtures').toFilePath();
  }

  static String _fixturesFromPackageConfig() {
    var dir = Directory.current.absolute;
    while (true) {
      final file = File('${dir.path}/.dart_tool/package_config.json');
      if (file.existsSync()) {
        final config = jsonDecode(file.readAsStringSync()) as Map;
        for (final p in (config['packages'] as List).cast<Map>()) {
          if (p['name'] == 'supla_fake_cloud') {
            final root = file.uri.resolve('${p['rootUri']}/');
            return root.resolve('fixtures').toFilePath();
          }
        }
      }
      if (dir.parent.path == dir.path) {
        throw StateError('supla_fake_cloud not found in a package config');
      }
      dir = dir.parent;
    }
  }

  InternetAddress get address => _server.address;
  int get port => _server.port;
  String get url => 'http://127.0.0.1:$port';

  /// Replaces a channel's stored schedule, as another client would.
  void setSchedule(int channelId, Map<String, dynamic> schedule) =>
      _state.setSchedule(channelId, schedule);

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
    } on TypeError {
      req.response.statusCode = 400;
    } on Object {
      req.response.statusCode = 500;
    }
    await req.response.close();
  }

  Future<Map<String, dynamic>> _json(HttpRequest req) async {
    final text = await utf8.decoder.bind(req).join();
    if (text.isEmpty) return {};
    final body = jsonDecode(text);
    if (body is! Map<String, dynamic>)
      throw const FormatException('not an object');
    return body;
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
      case ['actions']:
        _send(req, 200, _state.actions);
        return;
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
      case ('GET', ['user-icons']):
        final q = req.uri.queryParameters;
        final ids = (q['ids'] ?? '')
            .split(',')
            .map(int.tryParse)
            .whereType<int>()
            .toSet();
        final images = (q['include'] ?? '').split(',').contains('images');
        _send(req, 200, _state.iconsFor(ids, images: images));
      case ('GET', ['channels', final id, 'measurement-logs']):
        final channel = _state.channels
            .where((c) => c['id'] == int.tryParse(id))
            .firstOrNull;
        if (channel == null) throw Rejected(404);
        final q = req.uri.queryParameters;
        final limit = int.tryParse(q['limit'] ?? '$maxHistoryLimit');
        final after = int.tryParse(q['afterTimestamp'] ?? '0');
        if (limit == null ||
            limit < 1 ||
            limit > maxHistoryLimit ||
            after == null) {
          throw Rejected(400);
        }
        final rows = historyRows(
          (channel['function'] as Map)['id'] as int,
          after: after,
          limit: limit,
          now: DateTime.now(),
        );
        if (rows == null) throw Rejected(400);
        _send(req, 200, rows);
      case ('PATCH', ['channels', final id]):
        _state.apply(int.parse(id), await _json(req));
        req.response.statusCode = 202;
      case ('PUT', ['channels', final id]):
        if (_scopes != null && !_scopes.contains('channels_rw')) {
          throw Rejected(403);
        }
        final body = await _json(req);
        final keys = body.keys.toSet();
        final Map<String, dynamic> result;
        if (keys.length == 1 && keys.contains('caption')) {
          result = _state.rename(int.parse(id), body);
        } else if (keys.contains('config') &&
            keys.difference({'config', 'configBefore'}).isEmpty) {
          result = _state.writeConfig(int.parse(id), body);
        } else {
          throw Rejected(400);
        }
        _send(req, 200, result);
      default:
        throw Rejected(404);
    }
  }
}
