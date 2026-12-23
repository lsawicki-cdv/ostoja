import 'dart:convert';
import 'dart:io';

import 'package:ostoja_proxy/entry/adapters/proxy_server.dart';
import 'package:supla_fake_cloud/supla_fake_cloud.dart';
import 'package:test/test.dart';

const _token = 'made-up-token.aHR0cDovL2V4YW1wbGUuaW52YWxpZA';
const _email = 'someone@example.invalid';
const _password = 'made-up-password';
const _base = '/cloud/svr1.supla.org/api';

void main() {
  late FakeSuplaCloud fake;
  late ProxyServer proxy;
  late HttpClient http;

  setUp(() async {
    fake = await FakeSuplaCloud.start(
      token: _token,
      email: _email,
      password: _password,
    );
    proxy = await ProxyServer.start(port: 0, devUpstream: Uri.parse(fake.url));
    http = HttpClient();
  });

  tearDown(() async {
    http.close(force: true);
    await proxy.close();
    await fake.close();
  });

  Future<(int, Object?)> call(
    String base,
    String method,
    String path, {
    String? token,
    Object? body,
  }) async {
    final request = await http.openUrl(
      method,
      Uri.parse('http://127.0.0.1:$base$path'),
    );
    if (token != null) request.headers.set('Authorization', 'Bearer $token');
    if (body != null) {
      final bytes = utf8.encode(jsonEncode(body));
      request.headers.contentType = ContentType.json;
      request.contentLength = bytes.length;
      request.add(bytes);
    }
    final response = await request.close();
    final text = await utf8.decodeStream(response);
    return (response.statusCode, text.isEmpty ? null : jsonDecode(text));
  }

  Future<(int, Object?)> viaProxy(
    String method,
    String path, {
    String? token,
    Object? body,
  }) => call('${proxy.port}', method, '$_base$path', token: token, body: body);

  Future<(int, Object?)> direct(String method, String path) =>
      call('${fake.port}', method, path);

  test('the channel list with a token is the fake\'s', () async {
    final (status, body) = await viaProxy(
      'GET',
      '/3/channels?include=location,state',
      token: _token,
    );
    expect(status, 200);
    final (_, own) = await call(
      '${fake.port}',
      'GET',
      '/api/3/channels?include=location,state',
      token: _token,
    );
    expect(body, isA<List<dynamic>>());
    expect(body, isNotEmpty);
    expect(body, own);
  });

  test('an action on a switch reaches the fake', () async {
    final (_, list) = await viaProxy('GET', '/3/channels', token: _token);
    final id = (list! as List).cast<Map<String, dynamic>>().firstWhere(
      (c) => (c['function'] as Map)['name'] == 'POWERSWITCH',
    )['id'];
    final (status, _) = await viaProxy(
      'PATCH',
      '/3/channels/$id',
      token: _token,
      body: {'action': 'TURN_ON'},
    );
    expect(status, 202);
    final (_, actions) = await direct('GET', '/_control/actions');
    expect(
      actions,
      contains(
        allOf(containsPair('channelId', id), containsPair('action', 'TURN_ON')),
      ),
    );
  });

  test('sign-in, a personal token and token-info', () async {
    final (status, auth) = await viaProxy(
      'POST',
      '/webapp-auth',
      body: {'username': _email, 'password': _password},
    );
    expect(status, 200);
    final webapp = (auth! as Map)['access_token'] as String;
    final (created, pat) = await viaProxy(
      'POST',
      '/3/oauth-personal-tokens',
      token: webapp,
      body: {'name': 'proxy flow', 'scope': 'channels_r'},
    );
    expect(created, 200);
    final minted = (pat! as Map)['token'] as String;
    expect((await viaProxy('GET', '/3/token-info', token: minted)).$1, 200);
  });

  test('a webapp token reads token-info until logout', () async {
    final (_, auth) = await viaProxy(
      'POST',
      '/webapp-auth',
      body: {'username': _email, 'password': _password},
    );
    final webapp = (auth! as Map)['access_token'] as String;
    expect((await viaProxy('GET', '/3/token-info', token: webapp)).$1, 200);
    final (status, body) = await viaProxy('POST', '/3/logout', token: webapp);
    expect(status, 204);
    expect(body, isNull);
    expect((await viaProxy('GET', '/3/token-info', token: webapp)).$1, 401);
  });

  test('a wrong token gives the fake\'s 401 unchanged', () async {
    final (status, body) = await viaProxy(
      'GET',
      '/3/channels',
      token: 'wrong-token',
    );
    final (ownStatus, ownBody) = await call(
      '${fake.port}',
      'GET',
      '/api/3/channels',
      token: 'wrong-token',
    );
    expect(status, 401);
    expect(ownStatus, 401);
    expect(body, ownBody);
  });
}
