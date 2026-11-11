/// Records sanitised fixtures from the real Supla Cloud (three read-only GETs).
///
/// Reads OSTOJA_LIVE_TOKEN. Never prints the token, the host or any reply.
library;

import 'dart:convert';
import 'dart:io';

import 'package:supla_fake_cloud/src/sanitiser.dart';

const _fixtures = 'fixtures';

Never _fail(String message) {
  stderr.writeln(message);
  exit(1);
}

// The last '.'-segment of the token is the base64 of the cloud address.
Uri _apiBase(String token) {
  try {
    final segment = token
        .split('.')
        .last
        .replaceAll('-', '+')
        .replaceAll('_', '/');
    final uri = Uri.parse(
      utf8.decode(base64.decode(base64.normalize(segment))),
    );
    if (uri.scheme != 'https' || uri.host.isEmpty)
      throw const FormatException();
    return Uri(
      scheme: 'https',
      host: uri.host,
      port: uri.hasPort ? uri.port : null,
      path: '/api/3',
    );
  } on FormatException {
    _fail('The token does not carry a usable cloud address.');
  }
}

Future<Object?> _get(
  HttpClient client,
  Uri base,
  String token,
  String path, [
  String? query,
]) async {
  final uri = base.replace(path: '${base.path}$path', query: query);
  final request = await client.getUrl(uri);
  request.headers.set(HttpHeaders.authorizationHeader, 'Bearer $token');
  final response = await request.close();
  final body = await utf8.decodeStream(response);
  if (response.statusCode != 200) {
    _fail('GET $path answered ${response.statusCode}.');
  }
  return jsonDecode(body);
}

void _write(String name, Object? json) {
  File(
    '$_fixtures/$name',
  ).writeAsStringSync('${const JsonEncoder.withIndent('  ').convert(json)}\n');
}

Future<void> main() async {
  final token = Platform.environment['OSTOJA_LIVE_TOKEN'];
  if (token == null || token.isEmpty) _fail('OSTOJA_LIVE_TOKEN is not set.');
  final base = _apiBase(token);
  final client = HttpClient();
  try {
    final info = await _get(client, base, token, '/token-info');
    final channels = await _get(
      client,
      base,
      token,
      '/channels',
      'include=location,state',
    );
    final states = await _get(client, base, token, '/channels/states');
    final sanitiser = Sanitiser();
    final channelFixture = sanitiser.channels(
      (channels! as List).cast<Object?>(),
    );
    final stateFixture = sanitiser.states(
      (states! as Map).cast<String, Object?>(),
    );
    sanitiser.addHandmade(channelFixture, stateFixture);
    Directory(_fixtures).createSync(recursive: true);
    _write(
      'token_info.json',
      sanitiser.tokenInfo((info! as Map).cast<String, Object?>()),
    );
    _write('channels.json', channelFixture);
    _write('states.json', stateFixture);
    stdout.writeln('Recorded ${channelFixture.length} channels.');
  } on SocketException {
    _fail('The cloud could not be reached.');
  } on HandshakeException {
    _fail('The TLS handshake failed.');
  } on TypeError {
    _fail('A reply had an unexpected shape.');
  } finally {
    client.close();
  }
}
