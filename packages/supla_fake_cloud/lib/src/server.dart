import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:isolate';
import 'dart:math';

import 'history.dart';
import 'srpc_server.dart';
import 'state.dart';
import 'test_certs.dart';

/// Fake Supla Cloud on 127.0.0.1; `/api/3/*` mimics the cloud, `/_control/*`
/// lets tests steer it.
class FakeSuplaCloud {
  FakeSuplaCloud._(
    this._server,
    this._token,
    this._scopes,
    this._state,
    this._email,
    this._password,
    this._advertiseUrl,
    this._srpc,
    this.srpcCerts,
    this._certsDir,
  ) {
    _server.listen(_handle);
  }

  final HttpServer _server;
  final String _token;
  final List<String>? _scopes;
  final CloudState _state;
  final String? _email;
  final String? _password;
  final String? _advertiseUrl;
  final SrpcServer? _srpc;
  final Directory? _certsDir;

  /// The test certificates of the SRPC server, when it runs; they live in a
  /// temporary directory removed by [close].
  final TestCerts? srpcCerts;
  bool _revoked = false;
  int? _failStatus;
  Duration _failDelay = Duration.zero;

  /// With [srpc] the cloud also serves SRPC over TLS on [srpcPort], with
  /// certificates [srpcCerts] made by `openssl`.
  static Future<FakeSuplaCloud> start({
    required String token,
    List<String>? scopes,
    int port = 0,
    String? fixturesDir,
    String? email,
    String? password,
    String? advertiseUrl,
    bool srpc = false,
    Duration srpcActivityTimeout = srpcRealActivityTimeout,
    Duration srpcUnregisteredTimeout = srpcRealUnregisteredTimeout,
    Duration srpcRefusalHold = srpcRealRefusalHold,
  }) async {
    final state = CloudState(fixturesDir ?? await defaultFixturesDir());
    SrpcServer? server;
    TestCerts? certs;
    Directory? certsDir;
    if (srpc) {
      certsDir = await Directory.systemTemp.createTemp('fake_cloud_srpc');
      certs = await generateTestCerts(certsDir);
      server = await SrpcServer.start(
        state: state,
        context: SecurityContext()
          ..useCertificateChain(certs.serverCert)
          ..usePrivateKey(certs.serverKey),
        email: email,
        password: password,
        activityTimeout: srpcActivityTimeout,
        unregisteredTimeout: srpcUnregisteredTimeout,
        refusalHold: srpcRefusalHold,
      );
    }
    return FakeSuplaCloud._(
      await HttpServer.bind(InternetAddress.loopbackIPv4, port),
      token,
      scopes,
      state,
      email,
      password,
      advertiseUrl,
      server,
      certs,
      certsDir,
    );
  }

  // The cloud's scope names a token may carry.
  static const _scopeNames = {
    'account_r',
    'channels_r',
    'channels_rw',
    'channels_ea',
    'channels_files',
    'locations_r',
    'locations_rw',
    'iodevices_r',
    'iodevices_rw',
    'offline_access',
    'scenes_r',
    'scenes_rw',
    'scenes_ea',
    'channelgroups_r',
    'channelgroups_rw',
    'channelgroups_ea',
    'schedules_r',
    'schedules_rw',
    'clientapps_r',
    'accessids_r',
  };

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

  /// The SRPC server's port; null unless started with `srpc: true`.
  int? get srpcPort => _srpc?.port;

  /// Test hook: sends a frame with [callId] and an empty body to every
  /// registered SRPC client.
  void sendRawSrpc(int callId) => _srpc?.sendRaw(callId);

  /// Test hook: pings the SRPC server has received.
  int get srpcPingsReceived => _srpc?.pingsReceived ?? 0;

  String get _advertised => _advertiseUrl ?? url;

  /// Replaces a channel's stored schedule, as another client would.
  void setSchedule(int channelId, Map<String, dynamic> schedule) =>
      _state.setSchedule(channelId, schedule);

  Future<void> close() async {
    await _srpc?.close();
    await _server.close(force: true);
    await _certsDir?.delete(recursive: true);
  }

  Future<void> _handle(HttpRequest req) async {
    try {
      final path = req.uri.path;
      if (path.startsWith('/_control/')) {
        await _control(req, path.substring('/_control/'.length));
      } else if (path == '/api/webapp-auth') {
        await _webappAuth(req);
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
        _srpc?.reset();
        _revoked = false;
        _failStatus = null;
        _failDelay = Duration.zero;
      case ['account-disabled']:
        _state.accountDisabled = true;
      case ['personal-tokens']:
        _send(req, 200, [
          for (final t in _state.personalTokens.values)
            {'id': t.id, 'name': t.name},
        ]);
        return;
      case ['actions']:
        _send(req, 200, _state.actions);
        return;
      case ['revoke-token']:
        _revoked = true;
      case ['fail']:
        final body = await _json(req);
        _failStatus = body['status'] as int?;
        _failDelay = Duration(milliseconds: body['delayMs'] as int? ?? 0);
      case ['scenes', final id, 'running']:
        final body = await _json(req);
        final ms = body['ms'];
        if (ms is! int || ms < 0) throw Rejected(400);
        _state.setSceneRunning(int.parse(id), ms);
      case ['srpc', 'value']:
        final body = await _json(req);
        final id = body['channelId'];
        final value = body['state'];
        if (id is! int || value is! Map) throw Rejected(400);
        final srpc = _srpc ?? (throw Rejected(404));
        final state = _state.states[id]?['state'] as Map<String, dynamic>?;
        if (state == null) throw Rejected(404);
        state.addAll(value.cast<String, dynamic>());
        srpc.pushValue(id);
      case ['srpc', 'drop']:
        (_srpc ?? (throw Rejected(404))).drop();
      case ['srpc', 'refuse']:
        final code = (await _json(req))['code'];
        if (code is! int) throw Rejected(400);
        (_srpc ?? (throw Rejected(404))).refuseNext = code;
      case ['srpc', 'registration']:
        final open = (await _json(req))['open'];
        if (open is! bool) throw Rejected(400);
        (_srpc ?? (throw Rejected(404))).registrationOpen = open;
      case ['srpc', 'clients']:
        _send(req, 200, (_srpc ?? (throw Rejected(404))).clientNames);
        return;
      case ['devices', final id, 'offline']:
        _state.setOffline(int.parse(id));
      default:
        throw Rejected(404);
    }
    req.response.statusCode = 204;
  }

  // `<random>.<base64 of the advertised url>`, as the cloud's tokens.
  String _mint() {
    final random = Random.secure();
    final bytes = List.generate(18, (_) => random.nextInt(256));
    return '${base64Url.encode(bytes).replaceAll('=', '')}.'
        '${base64Url.encode(utf8.encode(_advertised)).replaceAll('=', '')}';
  }

  Future<void> _webappAuth(HttpRequest req) async {
    if (_email == null || _password == null || req.method != 'POST') {
      throw Rejected(404);
    }
    final body = await _json(req);
    if (_state.authFailures >= 3) {
      _send(req, 429, {'error': 'locked'});
      return;
    }
    if (body['username'] != _email || body['password'] != _password) {
      if (++_state.authFailures >= 3) {
        _send(req, 429, {'error': 'locked'});
        return;
      }
      throw Rejected(401);
    }
    _state.authFailures = 0;
    if (_state.accountDisabled) throw Rejected(409);
    final token = _mint();
    _state.webappTokens.add(token);
    _send(req, 200, {
      'access_token': token,
      'expires_in': 1200,
      'target_url': _advertised,
    });
  }

  Future<void> _personalTokens(
    HttpRequest req,
    List<String> parts,
    bool webapp,
  ) async {
    if (!webapp) throw Rejected(403);
    final tokens = _state.personalTokens;
    switch ((req.method, parts)) {
      case ('GET', []):
        _send(req, 200, [
          for (final t in tokens.values) {'id': t.id, 'name': t.name},
        ]);
      case ('POST', []):
        final body = await _json(req);
        final name = body['name'];
        final scope = body['scope'];
        if (name is! String ||
            name.isEmpty ||
            scope is! String ||
            scope.isEmpty ||
            !_scopeNames.containsAll(scope.split(' '))) {
          throw Rejected(400);
        }
        final t = MintedToken(_state.nextPatId(), name, scope, _mint());
        tokens[t.id] = t;
        _send(req, 200, {'id': t.id, 'name': t.name, 'token': t.token});
      case ('DELETE', [final id]):
        if (tokens.remove(int.tryParse(id)) == null) throw Rejected(404);
        req.response.statusCode = 204;
      default:
        throw Rejected(404);
    }
  }

  void _need(List<String>? scopes, String scope) {
    if (scopes != null && !scopes.contains(scope)) throw Rejected(403);
  }

  List<Map<String, dynamic>> _withState(
    HttpRequest req,
    List<Map<String, dynamic>> list,
  ) {
    final include = req.uri.queryParameters['include'] ?? '';
    if (!include.split(',').contains('state')) {
      for (final e in list) {
        e.remove('state');
      }
    }
    return list;
  }

  // `closestExecutions` in `include` adds both `subject` and
  // `closestExecutions`; `include=subject` alone adds neither.
  bool _includesRuns(HttpRequest req) =>
      (req.uri.queryParameters['include'] ?? '')
          .split(',')
          .contains('closestExecutions');

  // The management reads refuse an include they do not know, so a request for
  // `password` fails a test.
  Set<String> _include(HttpRequest req, [Set<String> known = const {}]) {
    final include = (req.uri.queryParameters['include'] ?? '')
        .split(',')
        .where((i) => i.isNotEmpty)
        .toSet();
    if (!known.containsAll(include)) throw Rejected(400);
    return include;
  }

  Future<void> _api(HttpRequest req, String route) async {
    final delay = _failDelay;
    final status = _failStatus;
    _failDelay = Duration.zero;
    _failStatus = null;
    if (delay > Duration.zero) await Future<void>.delayed(delay);
    if (status != null) throw Rejected(status);
    final bearer = req.headers.value('authorization');
    final given = bearer != null && bearer.startsWith('Bearer ')
        ? bearer.substring(7)
        : null;
    final pat = _state.personalTokens.values
        .where((t) => t.token == given)
        .firstOrNull;
    final webapp = _state.webappTokens.contains(given);
    if (_revoked || !(given == _token || webapp || pat != null)) {
      throw Rejected(401);
    }
    final parts = route.split('/');
    if (parts.first == 'oauth-personal-tokens') {
      return _personalTokens(req, parts.sublist(1), webapp);
    }
    switch ((req.method, parts)) {
      case ('POST', ['logout']):
        if (!webapp) throw Rejected(403);
        _state.webappTokens.remove(given);
        req.response.statusCode = 204;
        return;
      case ('GET', ['token-info']) when webapp:
        // The cloud's webapp token has every scope but a few, offline_access
        // among them.
        _send(req, 200, {
          ..._state.tokenInfo,
          'scope': _scopeNames.where((s) => s != 'offline_access').join(' '),
        });
        return;
    }
    if (webapp) throw Rejected(401);
    final scopes = pat?.scope.split(' ') ?? _scopes;
    switch ((req.method, parts)) {
      case ('GET', ['token-info']):
        final info = {..._state.tokenInfo};
        if (scopes != null) info['scope'] = scopes.join(' ');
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
      case ('GET', ['iodevices']):
        _need(scopes, 'iodevices_r');
        final include = _include(req, {
          'channels',
          'location',
          'connected',
          'state',
        });
        _send(req, 200, _state.devicesView(include));
      case ('GET', ['locations']):
        _need(scopes, 'locations_r');
        final include = _include(req, {'iodevices', 'accessids', 'channels'});
        _send(req, 200, _state.locationsView(include));
      case ('GET', ['client-apps']):
        _need(scopes, 'clientapps_r');
        final include = _include(req, {'accessId', 'connected'});
        _send(req, 200, _state.clientAppsView(include));
      case ('GET', ['accessids']):
        _need(scopes, 'accessids_r');
        final include = _include(req, {'locations', 'clientApps', 'activeNow'});
        _send(req, 200, _state.accessIdsView(include));
      case ('GET', ['notifications']):
        _send(req, 200, _state.notificationsView(_include(req, {'accessIds'})));
      case ('GET', ['users', 'current']):
        _need(scopes, 'account_r');
        _include(req);
        // The cloud also describes the calling token, never its value.
        _send(req, 200, {
          ..._state.account(),
          'accessToken': {
            'name': pat?.name ?? 'Start token',
            'scope': scopes?.join(' ') ?? _state.tokenInfo['scope'],
          },
        });
      case ('GET', ['scenes']):
        _need(scopes, 'scenes_r');
        _send(req, 200, _withState(req, _state.scenesWithState()));
      case ('GET', ['channel-groups']):
        _need(scopes, 'channelgroups_r');
        _send(req, 200, _withState(req, _state.groupsWithState()));
      case ('GET', ['schedules']):
        _need(scopes, 'schedules_r');
        _send(req, 200, _state.schedulesView(include: _includesRuns(req)));
      case ('GET', ['schedules', final id]):
        _need(scopes, 'schedules_r');
        _send(
          req,
          200,
          _state.scheduleView(int.parse(id), include: _includesRuns(req)),
        );
      case ('PATCH', ['schedules']):
        _need(scopes, 'schedules_rw');
        final enable = (await _json(req))['enable'];
        if (enable is! List) throw Rejected(400);
        _state.enableSchedules(enable.cast<int>());
        req.response.statusCode = 204;
      case ('PUT', ['schedules', final id]):
        _need(scopes, 'schedules_rw');
        _send(req, 200, _state.putSchedule(int.parse(id), await _json(req)));
      case ('PATCH', ['scenes', final id]):
        _need(scopes, 'scenes_ea');
        _state.sceneAction(int.parse(id), await _json(req));
        req.response.statusCode = 202;
      case ('PATCH', ['channel-groups', final id]):
        _need(scopes, 'channelgroups_ea');
        _state.groupAction(int.parse(id), await _json(req));
        req.response.statusCode = 202;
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
        if (scopes != null && !scopes.contains('channels_rw')) {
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
