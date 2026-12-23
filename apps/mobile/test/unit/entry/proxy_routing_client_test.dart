import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:ostoja_mobile/domain/entities/cloud_account.dart';
import 'package:ostoja_mobile/domain/entities/personal_token.dart';
import 'package:ostoja_mobile/domain/errors/errors.dart';
import 'package:ostoja_mobile/entry/adapters/supla_cloud_rest_client.dart';
import 'package:ostoja_mobile/entry/adapters/supla_password_sign_in_client.dart';
import 'package:ostoja_mobile/entry/adapters/web/proxy_routing_client.dart';

const _origin = 'http://127.0.0.1:8080';

void main() {
  late List<http.BaseRequest> seen;
  late bool closed;
  late ProxyRoutingClient routing;

  setUp(() {
    seen = [];
    closed = false;
    routing = ProxyRoutingClient(
      _Inner(
        MockClient((r) async {
          seen.add(r);
          return http.Response('[]', 200);
        }),
        () => closed = true,
      ),
      origin: _origin,
    );
  });

  Future<void> get(String url) => routing.get(Uri.parse(url));

  group('rewrites', () {
    test('an https cloud URL to the proxy path, query kept', () async {
      await get('https://svr1.supla.org/api/3/channels?include=location,state');
      expect(
        seen.single.url.toString(),
        '$_origin/cloud/svr1.supla.org/api/3/channels?include=location,state',
      );
    });

    test('the webapp-auth URL on cloud.supla.org', () async {
      await get('https://cloud.supla.org/api/webapp-auth');
      expect(
        seen.single.url.toString(),
        '$_origin/cloud/cloud.supla.org/api/webapp-auth',
      );
    });

    test('keeps %20 in the path and %2C in the query encoded', () async {
      await get('https://svr1.supla.org/api/3/a%20b?x=1%2C2');
      expect(
        seen.single.url.toString(),
        '$_origin/cloud/svr1.supla.org/api/3/a%20b?x=1%2C2',
      );
    });

    test('allows an explicit port 443', () async {
      await get('https://svr1.supla.org:443/api/3/token-info');
      expect(
        seen.single.url.toString(),
        '$_origin/cloud/svr1.supla.org/api/3/token-info',
      );
    });

    test('keeps method, headers and body', () async {
      final response = await routing.patch(
        Uri.parse('https://svr1.supla.org/api/3/channels/7'),
        headers: {
          'Authorization': 'Bearer t',
          'Content-Type': 'application/json',
        },
        body: '{"action":"STOP"}',
      );
      expect(response.statusCode, 200);
      final r = seen.single as http.Request;
      expect(r.method, 'PATCH');
      expect(r.headers['Authorization'], 'Bearer t');
      expect(r.headers['Content-Type'], startsWith('application/json'));
      expect(r.body, '{"action":"STOP"}');
    });
  });

  group('refuses before any request', () {
    for (final url in [
      'http://svr1.supla.org/api/3/channels',
      'https://evil.example/api/3/channels',
      'https://user@svr1.supla.org/api/3/channels',
      'https://svr1.supla.org:444/api/3/channels',
    ]) {
      test(url, () async {
        await expectLater(get(url), throwsA(isA<http.ClientException>()));
        expect(seen, isEmpty);
      });
    }
  });

  test('a refused cloud becomes NotReachable in the REST client', () async {
    final client = SuplaCloudRestClient(
      CloudAccount(baseUrl: Uri.parse('https://evil.example'), token: 't'),
      httpClient: routing,
    );
    await expectLater(client.listChannels(), throwsA(isA<NotReachable>()));
    expect(seen, isEmpty);
  });

  test('token-info and logout of the sign-in client go by the proxy', () async {
    final urls = <String>[];
    final client = SuplaPasswordSignInClient(
      allowCleartext: false,
      httpClient: ProxyRoutingClient(
        MockClient((r) async {
          urls.add('${r.method} ${r.url}');
          return http.Response('{"userShortUniqueId":"u"}', 200);
        }),
        origin: _origin,
      ),
    );
    final cloud = Uri.parse('https://svr1.supla.org');
    await client.accountId(cloud, 't');
    await client.revoke(WebappSession(baseUrl: cloud, token: 't'));
    expect(urls, [
      'GET $_origin/cloud/svr1.supla.org/api/3/token-info',
      'POST $_origin/cloud/svr1.supla.org/api/3/logout',
    ]);
  });

  test('close closes the inner client', () {
    routing.close();
    expect(closed, isTrue);
  });
}

class _Inner extends http.BaseClient {
  _Inner(this._client, this._onClose);
  final http.Client _client;
  final void Function() _onClose;

  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) =>
      _client.send(request);

  @override
  void close() {
    _onClose();
    _client.close();
  }
}
