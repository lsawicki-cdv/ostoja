import 'dart:async';
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:ostoja_mobile/domain/entities/personal_token.dart';
import 'package:ostoja_mobile/domain/errors/errors.dart';
import 'package:ostoja_mobile/domain/repositories/password_sign_in.dart';
import 'package:ostoja_mobile/entry/adapters/supla_password_sign_in_client.dart';
import 'package:supla_fake_cloud/supla_fake_cloud.dart';

const _email = 'a@b.example';
const _password = 'p-secret';
const _webapp = 'webapp-token-xyz';
const _pat = 'pat-token-xyz';

http.Response _json(Object body, [int status = 200]) =>
    http.Response(jsonEncode(body), status);

void main() {
  late List<http.Request> seen;

  SuplaPasswordSignInClient client(
    http.Response Function(http.Request) handler, {
    bool allowCleartext = false,
  }) {
    seen = [];
    return SuplaPasswordSignInClient(
      allowCleartext: allowCleartext,
      httpClient: MockClient((r) async {
        seen.add(r);
        return handler(r);
      }),
    );
  }

  final session = WebappSession(
    baseUrl: Uri.parse('https://svr'),
    token: _webapp,
  );

  Future<Object?> thrown(Future<Object?> Function() f) async {
    try {
      await f();
    } on Object catch (e) {
      return e;
    }
    fail('expected an exception');
  }

  group('signIn', () {
    test('posts to the origin even when the server has a path', () async {
      final c = client((_) => _json({'access_token': _webapp}));
      await c.signIn(Uri.parse('https://h/some/path/'), _email, 'p');
      expect(seen.single.method, 'POST');
      expect(seen.single.url.toString(), 'https://h/api/webapp-auth');
      expect(jsonDecode(seen.single.body), {
        'username': 'a@b.example',
        'password': 'p',
      });
    });

    test('uses target_url when present', () async {
      final c = client(
        (_) => _json({
          'access_token': _webapp,
          'target_url': 'https://other.example/x',
        }),
      );
      final s = await c.signIn(Uri.parse('https://h'), _email, _password);
      expect(s.baseUrl.toString(), 'https://other.example');
      expect(s.token, _webapp);
    });

    test('without target_url the session is at the server', () async {
      final c = client((_) => _json({'access_token': _webapp}));
      final s = await c.signIn(Uri.parse('https://h/p'), _email, _password);
      expect(s.baseUrl.toString(), 'https://h');
    });

    test('rejects cleartext target_url when not allowed', () async {
      final c = client(
        (_) =>
            _json({'access_token': _webapp, 'target_url': 'http://x.example'}),
      );
      expect(
        await thrown(() => c.signIn(Uri.parse('https://h'), _email, _password)),
        isA<ServerError>(),
      );
    });

    test('accepts cleartext target_url when allowed', () async {
      final c = client(
        (_) =>
            _json({'access_token': _webapp, 'target_url': 'http://x.example'}),
        allowCleartext: true,
      );
      final s = await c.signIn(Uri.parse('https://h'), _email, _password);
      expect(s.baseUrl.scheme, 'http');
    });

    test('maps refusals', () async {
      for (final (status, reason) in [
        (401, SignInRefusal.wrongCredentials),
        (429, SignInRefusal.locked),
        (409, SignInRefusal.notConfirmed),
      ]) {
        final c = client((_) => http.Response('{}', status));
        final e = await thrown(
          () => c.signIn(Uri.parse('https://h'), _email, _password),
        );
        expect(
          e,
          isA<SignInRefused>().having((r) => r.reason, 'reason', reason),
        );
      }
    });

    test('500 and other 4xx are ServerError', () async {
      for (final status in [500, 400]) {
        final c = client((_) => http.Response('', status));
        expect(
          await thrown(
            () => c.signIn(Uri.parse('https://h'), _email, _password),
          ),
          isA<ServerError>(),
        );
      }
    });

    test('a timeout is NotReachable', () async {
      final c = SuplaPasswordSignInClient(
        allowCleartext: false,
        timeout: const Duration(milliseconds: 20),
        httpClient: MockClient((_) => Completer<http.Response>().future),
      );
      expect(
        await thrown(() => c.signIn(Uri.parse('https://h'), _email, _password)),
        isA<NotReachable>(),
      );
    });

    test('an undecodable 200 is ServerError', () async {
      for (final body in ['not json', '[]', '{"target_url":"https://h"}']) {
        final c = client((_) => http.Response(body, 200));
        expect(
          await thrown(
            () => c.signIn(Uri.parse('https://h'), _email, _password),
          ),
          isA<ServerError>(),
        );
      }
    });
  });

  group('expires_in', () {
    Future<WebappSession> signIn(Map<String, Object?> extra) =>
        client((_) => _json({'access_token': _webapp, ...extra}))
            .signIn(Uri.parse('https://h'), _email, _password);

    test('is read in seconds', () async {
      final s = await signIn({'expires_in': 1200});
      expect(s.expiresIn, const Duration(seconds: 1200));
    });

    test('is null when missing or unusable', () async {
      for (final extra in <Map<String, Object?>>[
        {},
        {'expires_in': 0},
        {'expires_in': -1},
        {'expires_in': 1.5},
        {'expires_in': '1200'},
        {'expires_in': null},
      ]) {
        final s = await signIn(extra);
        expect(s.expiresIn, isNull, reason: '$extra');
        expect(s.token, _webapp);
      }
    });
  });

  group('accountId', () {
    final cloud = Uri.parse('https://h.example/some/path/');

    test('reads the user id of the token', () async {
      final c = client((_) => _json({'userShortUniqueId': 'u-1'}));
      expect(await c.accountId(cloud, _pat), 'u-1');
      expect(seen.single.method, 'GET');
      expect(seen.single.url.toString(), 'https://h.example/api/3/token-info');
      expect(seen.single.headers['Authorization'], 'Bearer $_pat');
    });

    test('401 and 403 are Unauthorized', () async {
      for (final status in [401, 403]) {
        final c = client((_) => http.Response('{}', status));
        final e = await thrown(() => c.accountId(cloud, _pat));
        expect(e, isA<Unauthorized>());
        expect(
          (e! as Unauthorized).message,
          'The cloud refused the token (HTTP $status).',
        );
      }
    });

    test('a bad body or a 500 is ServerError', () async {
      for (final response in [
        _json({}),
        _json({'userShortUniqueId': ''}),
        _json({'userShortUniqueId': 7}),
        _json([]),
        http.Response('not json', 200),
        _json({'userShortUniqueId': 'u-1'}, 500),
      ]) {
        final c = client((_) => response);
        expect(
          await thrown(() => c.accountId(cloud, _pat)),
          isA<ServerError>(),
          reason: '${response.statusCode} ${response.body}',
        );
      }
    });

    test('no connection is NotReachable', () async {
      final c = client((_) => throw http.ClientException('down'));
      expect(await thrown(() => c.accountId(cloud, _pat)), isA<NotReachable>());
    });
  });

  group('revoke', () {
    test('posts to logout with the session token and no body', () async {
      final c = client((_) => http.Response('', 204));
      await c.revoke(session);
      expect(seen.single.method, 'POST');
      expect(seen.single.url.toString(), 'https://svr/api/3/logout');
      expect(seen.single.headers['Authorization'], 'Bearer $_webapp');
      expect(seen.single.body, isEmpty);
    });

    test('401, 403 and 500 are ServerError', () async {
      for (final status in [401, 403, 500]) {
        final c = client((_) => http.Response('{}', status));
        expect(await thrown(() => c.revoke(session)), isA<ServerError>());
      }
    });
  });

  test('a session token is refused after revoke (fake cloud)', () async {
    final cloud = await FakeSuplaCloud.start(
      token: 'test-token',
      email: _email,
      password: _password,
    );
    addTearDown(cloud.close);
    final c = SuplaPasswordSignInClient(allowCleartext: true);
    addTearDown(c.close);
    final url = Uri.parse(cloud.url);

    final s = await c.signIn(url, _email, _password);
    expect(s.expiresIn, const Duration(seconds: 1200));
    expect(
      await c.accountId(url, s.token),
      await c.accountId(url, 'test-token'),
    );
    await c.revoke(s);
    expect(await thrown(() => c.accountId(url, s.token)), isA<Unauthorized>());
  });

  group('personal token routes', () {
    test('create', () async {
      final c = client((_) => _json({'id': 12, 'token': _pat}, 201));
      final r = await c.createPersonalToken(session, 'Ostoja · 0a1b2c3d', {
        'channels_r',
        'channels_rw',
        'channels_ea',
        'locations_r',
      });
      expect(r, (id: 12, token: _pat));
      final req = seen.single;
      expect(req.method, 'POST');
      expect(req.url.toString(), 'https://svr/api/3/oauth-personal-tokens');
      expect(req.headers['Authorization'], 'Bearer $_webapp');
      expect(jsonDecode(req.body), {
        'name': 'Ostoja · 0a1b2c3d',
        'scope': 'channels_r channels_rw channels_ea locations_r',
      });
    });

    test('list', () async {
      final c = client(
        (_) => _json([
          {'id': 1, 'name': 'a', 'extra': 1},
          {'id': 2, 'name': 'b'},
        ]),
      );
      final l = await c.personalTokens(session);
      expect([for (final t in l) (t.id, t.name)], [(1, 'a'), (2, 'b')]);
      expect(seen.single.method, 'GET');
    });

    test('delete', () async {
      final c = client((_) => http.Response('', 204));
      await c.deletePersonalToken(session, 12);
      expect(seen.single.method, 'DELETE');
      expect(
        seen.single.url.toString(),
        'https://svr/api/3/oauth-personal-tokens/12',
      );
    });

    test('401 and 403 are a ServerError, never Unauthorized', () async {
      for (final status in [401, 403]) {
        final c = client((_) => http.Response('{}', status));
        for (final call in <Future<Object?> Function()>[
          () => c.createPersonalToken(session, 'n', {'channels_r'}),
          () => c.personalTokens(session),
          () => c.deletePersonalToken(session, 1),
        ]) {
          final e = await thrown(call);
          expect(e, isA<ServerError>());
          expect(
            (e! as ServerError).message,
            'The cloud refused to create a token.',
          );
        }
      }
    });

    test('an undecodable body is ServerError', () async {
      final c = client((_) => http.Response('nope', 200));
      expect(
        await thrown(() => c.createPersonalToken(session, 'n', {'a'})),
        isA<ServerError>(),
      );
      expect(await thrown(() => c.personalTokens(session)), isA<ServerError>());
    });
  });

  test('no error text holds a secret, the host or the body', () async {
    final secrets = [_email, _password, _webapp, _pat, 'svr', 'echo'];
    final cloud = Uri.parse('https://svr');
    final failures = <Future<Object?> Function()>[];
    for (final status in [401, 403, 409, 429, 400, 500]) {
      final c = client(
        (_) =>
            http.Response(jsonEncode({'echo': secrets, 'token': _pat}), status),
      );
      failures
        ..add(() => c.signIn(Uri.parse('https://h'), _email, _password))
        ..add(() => c.createPersonalToken(session, 'n', {'a'}))
        ..add(() => c.personalTokens(session))
        ..add(() => c.deletePersonalToken(session, 1))
        ..add(() => c.accountId(cloud, _pat))
        ..add(() => c.revoke(session));
    }
    final c = client((_) => http.Response('$_pat $_email', 200));
    failures
      ..add(() => c.signIn(Uri.parse('https://h'), _email, _password))
      ..add(() => c.createPersonalToken(session, 'n', {'a'}))
      ..add(() => c.personalTokens(session))
      ..add(() => c.accountId(cloud, _pat));
    for (final f in failures) {
      final text = (await thrown(f)).toString();
      for (final s in secrets) {
        expect(text, isNot(contains(s)));
      }
    }
  });
}
