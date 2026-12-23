@Tags(['live'])
library;

import 'dart:convert';
import 'dart:io';

import 'package:ostoja_proxy/entry/adapters/proxy_server.dart';
import 'package:test/test.dart';

const _required = {
  'channels_r',
  'channels_rw',
  'channels_ea',
  'locations_r',
  'scenes_r',
  'scenes_ea',
  'channelgroups_r',
  'channelgroups_ea',
  'schedules_r',
  'schedules_rw',
  'iodevices_r',
  'clientapps_r',
  'accessids_r',
  'account_r',
};

// Read-only: one GET token-info. Prints nothing; failures show status or
// missing scope names only, never the token, host or body.
void main() {
  test('token-info through the proxy grants the fourteen scopes', () async {
    final token = Platform.environment['OSTOJA_LIVE_TOKEN'];
    if (token == null || token.isEmpty) fail('OSTOJA_LIVE_TOKEN is not set');
    // FormatException messages quote their source, so none is passed on.
    late final String host;
    try {
      final cloudUrl = utf8.decode(
        base64.decode(base64.normalize(token.split('.').last)),
      );
      host = Uri.parse(cloudUrl).host;
    } on FormatException {
      fail('the token could not be decoded');
    }

    final proxy = await ProxyServer.start(port: 0);
    final http = HttpClient();
    addTearDown(() async {
      http.close(force: true);
      await proxy.close();
    });

    final req = await http.getUrl(
      Uri.parse('http://127.0.0.1:${proxy.port}/cloud/$host/api/3/token-info'),
    );
    req.headers.set('Authorization', 'Bearer $token');
    final res = await req.close();
    expect(res.statusCode, 200, reason: 'status through the proxy');
    final body = await utf8.decodeStream(res);

    late final String scope;
    try {
      scope = (jsonDecode(body) as Map<String, dynamic>)['scope'] as String;
    } on FormatException {
      fail('the token-info body could not be decoded');
    }
    final granted = scope.split(' ').toSet();
    final missing = _required.difference(granted);
    expect(missing, isEmpty, reason: 'missing scopes');
  });
}
