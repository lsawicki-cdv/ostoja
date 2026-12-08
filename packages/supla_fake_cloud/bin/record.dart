/// Records sanitised fixtures from the real Supla Cloud (five read-only GETs).
///
/// Reads OSTOJA_LIVE_TOKEN. Never prints the token, the host or any reply.
library;

import 'dart:convert';
import 'dart:io';

import 'package:supla_fake_cloud/src/sanitiser.dart';

const _fixtures = 'fixtures';
const _timeout = Duration(seconds: 30);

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
    if (uri.scheme != 'https' || uri.host.isEmpty) {
      throw const FormatException();
    }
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
  request.followRedirects = false;
  request.headers.set(HttpHeaders.authorizationHeader, 'Bearer $token');
  final response = await request.close().timeout(_timeout);
  final body = await utf8.decodeStream(response).timeout(_timeout);
  if (response.statusCode != 200) {
    _fail('A request did not answer 200.');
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
  final client = HttpClient()..connectionTimeout = const Duration(seconds: 15);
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
    final scenes = await _get(
      client,
      base,
      token,
      '/scenes',
      'include=location',
    );
    final groups = await _get(
      client,
      base,
      token,
      '/channel-groups',
      'include=location',
    );
    final sanitiser = Sanitiser();
    final channelFixture = sanitiser.channels(
      (channels! as List).cast<Object?>(),
    );
    final stateFixture = sanitiser.states(
      (states! as Map).cast<String, Object?>(),
    );
    final sceneFixture = sanitiser.scenes((scenes! as List).cast<Object?>());
    final groupFixture = sanitiser.groups((groups! as List).cast<Object?>());
    final scheduleFixture = <Map<String, Object?>>[];
    sanitiser.addHandmade(
      channelFixture,
      stateFixture,
      scenes: sceneFixture,
      groups: groupFixture,
      schedules: scheduleFixture,
    );
    Directory(_fixtures).createSync(recursive: true);
    _write(
      'token_info.json',
      sanitiser.tokenInfo((info! as Map).cast<String, Object?>()),
    );
    _write('channels.json', channelFixture);
    _write('states.json', stateFixture);
    _write('scenes.json', sceneFixture);
    _write('channel_groups.json', groupFixture);
    _write('schedules.json', scheduleFixture);
    stdout.writeln(
      'Recorded ${channelFixture.length} channels, ${sceneFixture.length} scenes and ${groupFixture.length} groups.',
    );
  } on Exception {
    _fail('The recording failed; no detail is shown to protect private data.');
  } on Error {
    _fail('The recording failed; no detail is shown to protect private data.');
  } finally {
    client.close();
  }
}
